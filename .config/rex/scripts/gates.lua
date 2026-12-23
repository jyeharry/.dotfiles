-- Runs the repo's store-free CI gates side by side before a push.
-- Usage: rex do [-s SESSION] ~/.config/rex/scripts/gates.lua dir=<repo root>
--
-- Opens its own background Gates tab: a summary pane and one pane per gate.
-- It only ever closes panes it created. A gate that passes closes its pane; a
-- failed gate keeps its pane open with the output. When every gate passed the
-- summary pane closes too, which removes the tab. The summary also prints
-- where the script was run, and the script exits 1 when any gate failed.
-- The summary pane sends a macOS notification at the end (OSC 9, needs
-- Settings > Notifications > Terminal notifications).

local dir = assert(rex.args.dir, "pass dir=<repo root>")
local repo = dir:match("([^/]+)/*$")
local shell = "com.superlogical.terminal.shell"
local terminal = "com.superlogical.terminal"

-- build runs before check:budgets because budgets measures the built files.
local gates = {
	{ name = "prettier", command = { "npm", "run", "prettier:check" } },
	{ name = "json", command = { "npm", "run", "check:json" } },
	{ name = "unit", command = { "npm", "run", "test:unit" } },
	{ name = "types", command = { "npm", "run", "check:types" } },
	{ name = "theme check", command = { "npm", "run", "check:theme" } },
	{ name = "lint", command = { "npm", "run", "lint" } },
	{ name = "build + budgets", command = { "sh", "-c", "npm run build && exec npm run check:budgets" } },
}

-- The summary pane shows this file as the script appends to it.
local summary_path = (os.getenv("TMPDIR") or "/tmp") .. "/rex-gates-" .. os.time() .. "-" .. math.random(1e6) .. ".log"
local summary_file = assert(io.open(summary_path, "w"))

local function report(line)
	print(line)
	summary_file:write(line .. "\n")
	summary_file:flush()
end

local function notify(message)
	summary_file:write("\27]9;" .. message .. "\7")
	summary_file:flush()
end

local function pane(command)
	return rex.layout.block({
		flavor = shell,
		options = { cwd = dir, command = command, exit = { on_completion = false } },
	})
end

-- Stacks gate panes top to bottom in equal shares.
local function column(first, last)
	if first == last then
		return pane(gates[first].command)
	end
	local count = last - first + 1
	return rex.layout.vertical(1 / count, pane(gates[first].command), column(first + 1, last))
end

-- Summary on the left, gates in two columns to its right.
local half = math.ceil(#gates / 2)
local window = assert(rex.session.new_window({
	window_label = "Gates · " .. repo,
	focus = false,
	layout = rex.layout.horizontal(
		0.25,
		pane({ "tail", "-n", "+1", "-f", summary_path }),
		rex.layout.horizontal(0.5, column(1, half), column(half + 1, #gates))
	),
}))

-- block_ids come back in layout order: the summary, then the gates in order.
local summary_block = window.block_ids[1]
local running = {}
for index, gate in ipairs(gates) do
	gate.block_id = window.block_ids[index + 1]
	running[gate.block_id] = gate
end

local function close(block_id)
	rex.call("block.close", { session_id = rex.session_id, block_id = block_id })
end

-- The exit code of a gate's command, or nil while it is still running.
local function exit_code(gate)
	local process = rex.block.call(terminal, "process", { block_id = gate.block_id })
	return process and process.child == nil and process.last_exit and process.last_exit.exit_code or nil
end

report("Gates for " .. repo)
local remaining, failed = #gates, {}
while remaining > 0 do
	rex.sleep(1)
	for block_id, gate in pairs(running) do
		local code = exit_code(gate)
		if code then
			running[block_id] = nil
			remaining = remaining - 1
			if code == 0 then
				report("  ✓ " .. gate.name)
				close(block_id)
			else
				report("  ✗ " .. gate.name .. " (exit " .. tostring(code) .. ")")
				table.insert(failed, gate.name)
			end
		end
	end
end

if #failed == 0 then
	report("All gates passed")
	notify("Gates passed: " .. repo)
	-- Give tail a moment to deliver the notification before its pane closes.
	rex.sleep(1)
	close(summary_block)
	summary_file:close()
	os.remove(summary_path)
else
	local summary = #failed .. " failed (" .. table.concat(failed, ", ") .. ")"
	report("\n" .. summary)
	notify("Gates: " .. summary)
	summary_file:close()
	rex.stop(1)
end
