-- Small helpers shared by the scripts in scripts/.
local M = {}

M.tmp = os.getenv("TMPDIR") or "/tmp"

-- A path in the temp directory, e.g. M.tmp_path("ci-watch", id, 1) -> $TMPDIR/ci-watch-<id>-1
function M.tmp_path(...)
	local parts = {}
	for i = 1, select("#", ...) do
		parts[i] = tostring((select(i, ...)))
	end
	return M.tmp .. "/" .. table.concat(parts, "-")
end

-- Sends a macOS notification through the terminal (OSC 9, needs
-- Settings > Notifications > Terminal notifications). Writes to out, or stdout.
function M.notify(message, out)
	out = out or io.stdout
	out:write("\27]9;" .. message .. "\7")
	out:flush()
end

function M.say(line)
	print(os.date("%H:%M:%S") .. "  " .. line)
end

function M.write_file(path, text)
	local file = assert(io.open(path, "w"))
	file:write(text)
	file:close()
end

function M.read_file(path)
	local file = io.open(path)
	if not file then
		return nil
	end
	local text = file:read("*a")
	file:close()
	return text
end

-- Runs argv in cwd. Returns stdout, or nil and the error (stderr, else stdout).
function M.run(argv, cwd)
	local result, err = rex.exec(argv, { cwd = cwd, timeout = 120 })
	if not result then
		return nil, err
	end
	if not result.ok then
		return nil, (result.stderr ~= "" and result.stderr or result.stdout)
	end
	return result.stdout
end

function M.trim(text)
	return (text:gsub("%s+$", ""))
end

-- The repository the focused pane is working in, or nil.
function M.focused_repo(block_id)
	local process = rex.block.call("com.superlogical.terminal", "process", { block_id = block_id })
	local cwd = process and process.foreground and process.foreground.cwd
	if not cwd and process and process.ancestors and process.ancestors[1] then
		cwd = process.ancestors[1].cwd
	end
	if not cwd then
		return nil
	end
	local git = rex.exec({ "git", "rev-parse", "--show-toplevel" }, { cwd = cwd })
	return git and git.ok and (git.stdout:gsub("%s+$", "")) or nil
end

return M
