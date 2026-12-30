local project = require("funcs.project-layout")

local PROJECTS_PATH = os.getenv("HOME") .. "/projects"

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
