-- Opens OpenCode in plan mode on a prompt file, so it investigates without
-- changing files.
local util = require("funcs.util")

local M = {}

local message = "Investigate the CI failure described in the attached file. Plan only, do not modify files."

-- Splits to the right of the pane running this script ($REX_BLOCK), or opens
-- a background window titled title when there is no such pane.
function M.investigate(dir, title, prompt_file)
	-- $1 and $2 are passed as arguments so the title and path are never parsed by sh.
	local script = "opencode run --agent plan --title \"$1\" --file \"$2\" '" .. message .. "' && exec opencode --continue"

	local block = os.getenv("REX_BLOCK")
	local argv
	if block and block ~= "" then
		argv = { "rex", "split", "--split=right", "--focus=false", "-c", dir, "-b", block }
	else
		argv = { "rex", "window", "new", title, "--focus=false", "-c", dir }
	end
	for _, word in ipairs({ "--", "sh", "-c", script, "sh", title, prompt_file }) do
		table.insert(argv, word)
	end
	return util.run(argv, dir)
end

return M
