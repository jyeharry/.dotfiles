-- Resume the programs that project.lua starts after a server restart.
rex.set("resume.trust.nvim", {
	command = { "nvim" },
	dir = "~/projects",
	detect = true,
})

rex.set("resume.trust.lazygit", {
	command = { "lazygit" },
	dir = "~/projects",
	detect = true,
})

-- OpenCode doesn't report a session, so detect a bare `opencode`
-- and reopen the last session in that directory.
rex.set("resume.trust.opencode_detect", {
	command = { "opencode" },
	run = { "opencode", "--continue" },
	dir = "~/projects",
	detect = true,
})

-- rex.set("resume.trust.hunk", {
--   command = { "hunk" },
--   run = { "hunk", "diff" },
--   dir = "~/projects",
--   detect = true,
-- })

rex.action({
	name = "then_normal",
	title = "Run an action and return to normal mode",
	args = { action = "string", args = "object?" },
	run = function(ctx, args)
		rex.client.queue(args.action, args.args or {})
		rex.client.queue("client.mode.exit_all")
	end,
})

local modes = {
	"command",
	"tab",
	"scroll",
	"session",
	"exec",
}
for _, m in ipairs(modes) do
	rex.mode(m, { exclusive = true })
end

-- zellij locked (Rex: no mode)
rex.bind("ctrl+s", "client.mode.enter", { name = "command" })

-- Keys shared by several modes (shared_except / shared_among)
local function shared(mode, keys)
	for key, target in pairs(keys) do
		if target == "exit" then
			rex.bind(mode .. "/" .. key, "client.mode.exit_all")
		else
			rex.bind(mode .. "/" .. key, "client.mode.enter", { name = target })
		end
	end
end

shared("command", {
	["ctrl+s"] = "exit",
	enter = "exit",
	esc = "exit",
	o = "session",
	s = "scroll",
	t = "tab",
})
shared("tab", {
	["ctrl+s"] = "exit",
	enter = "exit",
	esc = "exit",
	o = "session",
	s = "scroll",
	t = "command",
})
shared("scroll", {
	["ctrl+s"] = "exit",
	enter = "exit",
	esc = "exit",
	o = "session",
	s = "command",
	t = "tab",
})
shared("session", {
	["ctrl+s"] = "exit",
	enter = "exit",
	esc = "exit",
	o = "command",
	s = "scroll",
	t = "tab",
})

-- exec mode: ctrl+s then x, then a letter runs a script from scripts/.
shared("exec", {
	["ctrl+s"] = "exit",
	enter = "exit",
	esc = "exit",
})

for _, mode in ipairs({ "command", "tab", "scroll", "session" }) do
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

local rex_cli = os.getenv("HOME")
	.. "/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex"

-- Runs scripts/<script>.lua for the focused repo. With own_tab, the script runs
-- in a background tab of its own; without, it runs in the background and opens
-- whatever tabs it needs itself.
local function script_action(name, title, script, own_tab)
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

			if not own_tab then
				-- Background commands don't get the login shell's PATH, so rex needs its full path.
				command[1] = rex_cli
				local _, err = rex.exec.start(command, { cwd = repo, detach = true })
				if err then
					error(err, 0)
				end
				return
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

script_action("gates", "Gates", "gates", false)
script_action("ci_watch", "CI", "ci-watch", true)

rex.bind("exec/g", "gates")
rex.bind("exec/c", "ci_watch")

rex.bind("tab/r", "then_normal", { action = "client.tab.rename" })

rex.bind("scroll/pagedown", "client.scroll.page_down")
rex.bind("scroll/pageup", "client.scroll.page_up")
rex.bind("scroll/left", "client.scroll.page_up")
rex.bind("scroll/down", "client.scroll.lines", { count = 1 })
rex.bind("scroll/up", "client.scroll.lines", { count = -1 })
rex.bind("scroll/right", "client.scroll.page_down")
rex.bind("scroll/ctrl+b", "client.scroll.page_up")
rex.bind("scroll/ctrl+c", "then_normal", { action = "client.scroll.bottom" })
rex.bind("scroll/d", "client.scroll.pages", { count = 0.5 })
rex.bind("scroll/ctrl+f", "client.scroll.page_down")
rex.bind("scroll/h", "client.scroll.page_up")
rex.bind("scroll/j", "client.scroll.lines", { count = 1 })
rex.bind("scroll/k", "client.scroll.lines", { count = -1 })
rex.bind("scroll/l", "client.scroll.page_down")
rex.bind("scroll/u", "client.scroll.pages", { count = -0.5 })

rex.bind("session/]", "session.next")
rex.bind("session/l", "session.next")
rex.bind("session/j", "session.next")
rex.bind("session/[", "session.previous")
rex.bind("session/h", "session.previous")
rex.bind("session/k", "session.previous")
rex.bind("session/r", "then_normal", { action = "session.rename" })
rex.bind("session/cmd+w", "session.close")
rex.bind("session/shift+cmd+t", "session.undo_close")
