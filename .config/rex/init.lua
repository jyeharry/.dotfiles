-- programs that are trusted to remove
local resumable = {
	nvim = { command = { "nvim" } },
	lazygit = { command = { "lazygit" } },
	-- OpenCode doesn't report a session, so detect a bare `opencode`
	-- and reopen the last session in that directory.
	opencode_detect = { command = { "opencode" }, run = { "opencode", "--continue" } },
}
for name, program in pairs(resumable) do
	program.dir = "~/projects"
	program.detect = true
	rex.set("resume.trust." .. name, program)
end

require("actions")
require("keybinds")
require("rex-navigator").setup()
