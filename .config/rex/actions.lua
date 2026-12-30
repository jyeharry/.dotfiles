local project = require("funcs.project-layout")
local util = require("funcs.util")

local PROJECTS_PATH = os.getenv("HOME") .. "/projects"

rex.action({
	name = "then_normal",
	title = "Run an action and return to normal mode",
	args = { action = "string", args = "object?" },
	run = function(ctx, args)
		rex.client.queue(args.action, args.args or {})
		rex.client.queue("client.mode.exit_all")
	end,
})

rex.action({
	name = "open_project",
	title = "Open Project",
	run = function(ctx, args)
		rex.client.queue("client.mode.exit_all")

		local out, err = rex.exec({ "sh", "-c", "find ~/projects -mindepth 1 -maxdepth 1 -type d" })
		if type(out) == "table" then
			out, err = out.stdout, out.stderr
		end

		local process = rex.block.call("com.superlogical.terminal", "process", { block_id = ctx.block_id })
		local default = process and process.foreground and process.foreground.cwd
		local dir_choices = {
			{
				id = default,
				title = default:match("[^/]+$"),
				subtitle = default,
				icon = "folder",
			},
		}
		for d in (out or ""):gmatch("[^\n]+") do
			local project_name = d:match("[^/]+$")
			dir_choices[#dir_choices + 1] = {
				id = PROJECTS_PATH .. "/" .. project_name,
				title = project_name,
				subtitle = "~/projects/" .. project_name,
				icon = "folder",
			}
		end

		local dir, why = rex.ui.pick({
			title = "Open project",
			placeholder = "Filter projects",
			items = dir_choices,
		})

		if dir ~= nil then
			local s = project.layout(dir)
			rex.client.queue("session.select", { session_id = s })
		end
	end,
})

-- Runs scripts/<script>.lua for the focused repo in a background tab of its
-- own, with any extra key=value args.
-- The reason for this is because function is because scripts can continuously
-- run/poll. Normal actions or functions can't. If the action is a simple
-- function that runs once, script_action is not needed.
local function script_action(name, title, script, args)
	rex.action({
		name = name,
		title = title,
		run = function(ctx)
			rex.client.queue("client.mode.exit_all")
			local repo = util.focused_repo(ctx.block_id)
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
script_action("ci_watch", "CI Watch", "ci-watch")
