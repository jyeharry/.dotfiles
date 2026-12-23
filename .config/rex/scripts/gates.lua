-- Runs the repo's store-free CI gates side by side before a push.
-- Usage: rex do [-s SESSION] ~/.config/rex/scripts/gates.lua dir=<repo root> [close=1]
--
-- The pane running the script becomes the summary, with one pane per gate
-- split off to its right (or a background window of its own when not run
-- from a Rex pane). It only ever closes panes it created: a gate that passes
-- closes its pane, a failed one stays open with the output. With close=1
-- (used by the ctrl+s x g action) the summary pane closes too when every gate
-- passed. The script exits 1 when any gate failed, was closed by hand, or ran
-- past the time limit, and sends a macOS notification at the end.

package.path = os.getenv("HOME") .. "/.config/rex/?.lua;" .. package.path
local util = require("funcs.util")

local dir = assert(rex.args.dir, "pass dir=<repo root>")
local repo = dir:match("([^/]+)/*$")
local shell = "com.superlogical.terminal.shell"
local terminal = "com.superlogical.terminal"
local timeout_seconds = 30 * 60
local summary_block = os.getenv("REX_BLOCK")
if summary_block == "" then
	summary_block = nil
end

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

-- The gates in two columns, to the right of the summary pane when there is one.
local half = math.ceil(#gates / 2)
local layout = rex.layout.horizontal(0.5, column(1, half), column(half + 1, #gates))
local created
if summary_block then
	created = assert(rex.call("session.new_split", {
		session_id = rex.session_id,
		anchor_id = summary_block,
		direction = "horizontal",
		side = "after",
		ratio = 0.25,
		layout = layout,
	}))
else
	created = assert(rex.session.new_window({ window_label = "Gates · " .. repo, focus = false, layout = layout }))
end

-- block_ids come back in layout order, which is the order of gates.
local running = {}
for index, gate in ipairs(gates) do
	running[created.block_ids[index]] = gate
end

local function close(block_id)
	rex.call("block.close", { session_id = rex.session_id, block_id = block_id })
end

-- "passed", "failed (exit n)", "closed", or nil while the gate is still running.
local function outcome(block_id)
	local process = rex.block.call(terminal, "process", { block_id = block_id })
	if not process then
		return "closed"
	end
	if process.child ~= nil or not process.last_exit then
		return nil
	end
	local code = process.last_exit.exit_code
	return code == 0 and "passed" or "failed (exit " .. tostring(code) .. ")"
end

print("Gates for " .. repo .. " (" .. dir .. ")")
local failed = {}
local deadline = os.time() + timeout_seconds
while next(running) do
	rex.sleep(1)
	for block_id, gate in pairs(running) do
		local result = outcome(block_id)
		if result then
			running[block_id] = nil
			if result == "passed" then
				print("  ✓ " .. gate.name)
				close(block_id)
			else
				print("  ✗ " .. gate.name .. " " .. result)
				table.insert(failed, gate.name)
			end
		end
	end
	if os.time() > deadline then
		for _, gate in pairs(running) do
			print("  ✗ " .. gate.name .. " timed out")
			table.insert(failed, gate.name)
		end
		break
	end
end

if #failed == 0 then
	print("All gates passed")
	util.notify("Gates passed: " .. repo)
	if rex.args.close and summary_block then
		-- Give the terminal a moment to deliver the notification before the pane closes.
		rex.sleep(1)
		close(summary_block)
	end
else
	local summary = #failed .. " failed (" .. table.concat(failed, ", ") .. ")"
	print("\n" .. summary)
	util.notify("Gates: " .. summary)
	rex.stop(1)
end
