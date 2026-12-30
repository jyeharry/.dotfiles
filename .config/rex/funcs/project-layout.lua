-- Usage: rex do ~/.config/rex/project.lua dir=~/code/myapp [name=myapp]
local M = {}

-- A shell in the project folder. If cmd is given, it's typed in and run,
-- so quitting the program leaves you at a prompt.
local function term(cmd)
	return rex.layout.block({
		flavor = "com.superlogical.terminal.shell",
		options = {
			cwd = dir,
			initial_input = cmd and (cmd .. "\r") or nil,
		},
	})
end

function M.layout(dir, name)
	local dir = (dir or os.getenv("PWD")):gsub("^~", os.getenv("HOME"))
	local name = name or dir:match("([^/]+)/*$")
	local s = assert(rex.call("session.create", {
		label = name,
		initial_windows = { { window_label = "neovim", layout = term("nvim") } },
	}))
	assert(rex.call("session.attach", { session_id = s.session_id }))

	local rest = {
		{ "lazygit", term("lazygit") },
		{ "run", rex.layout.vertical(0.5, term(), term()) },
		-- e.g. term("npm run dev") to start a command in a pane
		{ "opencode", term("opencode") },
	}
	for _, t in ipairs(rest) do
		assert(rex.session.new_window({ session_id = s.session_id, window_label = t[1], layout = t[2], focus = false }))
	end

	return s.session_id
end

return M
