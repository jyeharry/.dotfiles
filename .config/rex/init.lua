-- Resume the programs that project.lua starts after a server restart.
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

rex.action({
	name = "then_normal",
	title = "Run an action and return to normal mode",
	args = { action = "string", args = "object?" },
	run = function(ctx, args)
		rex.client.queue(args.action, args.args or {})
		rex.client.queue("client.mode.exit_all")
	end,
})

-- zellij locked (Rex: no mode)
rex.bind("ctrl+s", "client.mode.enter", { name = "command" })

-- send ctrl-s
rex.bind("command/ctrl+s", "then_normal", { action = "pane.send_key", args = { key = "ctrl+s" } })

-- modes
local all_modes = { "command", "pane", "tab", "scroll", "session", "exec", "resize" }

-- Keys that switch between the modes. Pressing a mode's own key from inside
-- it goes back to command mode.
local mode_keys = { o = "session", p = "pane", s = "scroll", t = "tab", r = "resize" }
local switchable = {}
for _, mode in ipairs(all_modes) do
	if mode ~= "exec" then
		switchable[#switchable + 1] = mode
	end
end

-- exec mode: ctrl+s then x, then a letter runs a script from scripts/.
for _, mode in ipairs(all_modes) do
	rex.mode(mode, { exclusive = true })
	for _, key in ipairs({ "enter", "esc" }) do
		rex.bind(mode .. "/" .. key, "client.mode.exit_all")
	end
	rex.bind(mode .. "/" .. "backspace", "client.mode.exit")
end

for _, mode in ipairs(switchable) do
	for key, target in pairs(mode_keys) do
		rex.bind(mode .. "/" .. key, "client.mode.enter", { name = target == mode and "command" or target })
	end
	rex.bind(mode .. "/x", "client.mode.enter", { name = "exec" })
end

-- The repository the focused pane is working in, or nil.
local function focused_repo(block_id)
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

-- Runs scripts/<script>.lua for the focused repo in a background tab of its
-- own, with any extra key=value args.
local function script_action(name, title, script, args)
	rex.action({
		name = name,
		title = title,
		run = function(ctx)
			rex.client.queue("client.mode.exit_all")
			local repo = focused_repo(ctx.block_id)
			if not repo then
				error("The focused pane is not inside a git repository", 0)
			end
			local path = os.getenv("HOME") .. "/.config/rex/scripts/" .. script .. ".lua"
			local command = { "rex", "do", "-s", ctx.session_id, path, "dir=" .. repo }
			for _, arg in ipairs(args or {}) do
				table.insert(command, arg)
			end

			local _, err = rex.session.new_window({
				window_label = title .. " · " .. repo:match("([^/]+)$"),
				focus = false,
				layout = rex.layout.block({
					flavor = "com.superlogical.terminal.shell",
					options = { cwd = repo, command = command, exit = { on_completion = false } },
				}),
			})
			if err then
				error(err, 0)
			end
		end,
	})
end

-- gates closes its tab itself when every gate passed.
script_action("gates", "Gates", "gates", { "close=1" })
script_action("ci_watch", "CI", "ci-watch")

rex.bind("exec/g", "gates")
rex.bind("exec/c", "ci_watch")
rex.bind("exec/p", "open_project")

rex.bind("pane/r", "then_normal", { action = "pane.rename" })
rex.bind("pane/f", "pane.zoom")
rex.bind("pane/h", "pane.focus.left")
rex.bind("pane/k", "pane.focus.up")
rex.bind("pane/l", "pane.focus.right")
rex.bind("pane/j", "pane.focus.down")

rex.bind("tab/r", "then_normal", { action = "client.tab.rename" })
rex.bind("tab/[", "client.tab.previous")
rex.bind("tab/h", "client.tab.previous")
rex.bind("tab/k", "client.tab.previous")
rex.bind("tab/]", "client.tab.next")
rex.bind("tab/l", "client.tab.next")
rex.bind("tab/j", "client.tab.next")

rex.bind("cmd+[", "client.tab.previous")
rex.bind("cmd+]", "client.tab.next")

rex.bind("resize/left", "pane.resize", { direction = "left" })
rex.bind("resize/h", "pane.resize", { direction = "left" })
rex.bind("resize/right", "pane.resize", { direction = "right" })
rex.bind("resize/l", "pane.resize", { direction = "right" })
rex.bind("resize/up", "pane.resize", { direction = "up" })
rex.bind("resize/k", "pane.resize", { direction = "up" })
rex.bind("resize/down", "pane.resize", { direction = "down" })
rex.bind("resize/j", "pane.resize", { direction = "down" })

-- Hold shift for bigger steps
rex.bind("resize/shift+left", "pane.resize", {
	direction = "left",
	amount = 15,
})
rex.bind("resize/shift+h", "pane.resize", {
	direction = "left",
	amount = 15,
})
rex.bind("resize/shift+right", "pane.resize", {
	direction = "right",
	amount = 15,
})
rex.bind("resize/shift+l", "pane.resize", {
	direction = "right",
	amount = 15,
})
rex.bind("resize/shift+up", "pane.resize", {
	direction = "up",
	amount = 15,
})
rex.bind("resize/shift+k", "pane.resize", {
	direction = "up",
	amount = 15,
})
rex.bind("resize/shift+down", "pane.resize", {
	direction = "down",
	amount = 15,
})
rex.bind("resize/shift+j", "pane.resize", {
	direction = "down",
	amount = 15,
})

rex.bind("resize/=", "pane.balance")

rex.bind("scroll/pagedown", "client.scroll.page_down")
rex.bind("scroll/right", "client.scroll.page_down")
rex.bind("scroll/ctrl+f", "client.scroll.page_down")
rex.bind("scroll/f", "client.scroll.page_down")

rex.bind("scroll/pageup", "client.scroll.page_up")
rex.bind("scroll/left", "client.scroll.page_up")
rex.bind("scroll/ctrl+b", "client.scroll.page_up")
rex.bind("scroll/b", "client.scroll.page_up")

rex.bind("scroll/down", "client.scroll.lines", { count = 1 })
rex.bind("scroll/j", "client.scroll.lines", { count = 1 })
rex.bind("scroll/up", "client.scroll.lines", { count = -1 })
rex.bind("scroll/k", "client.scroll.lines", { count = -1 })

rex.bind("scroll/ctrl+c", "then_normal", { action = "client.scroll.bottom" })
rex.bind("scroll/shift+g", "client.scroll.bottom")
rex.bind("scroll/d", "client.scroll.pages", { count = 0.5 })
rex.bind("scroll/u", "client.scroll.pages", { count = -0.5 })

rex.bind("session/]", "session.next")
rex.bind("session/l", "session.next")
rex.bind("session/j", "session.next")
rex.bind("session/[", "session.previous")
rex.bind("session/h", "session.previous")
rex.bind("session/k", "session.previous")
rex.bind("session/r", "then_normal", { action = "session.rename" })
rex.bind("session/n", "then_normal", { action = "session.new" })
rex.bind("session/cmd+w", "session.close")
rex.bind("session/shift+cmd+t", "session.undo_close")
