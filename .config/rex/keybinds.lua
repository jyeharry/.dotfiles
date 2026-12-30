-- command mode lets us switch to other modes and perform shortcuts and actions
rex.bind("ctrl+s", "client.mode.enter", { name = "command" })

-- ctrl-s is now highjacked; double press to send ctrl-s
rex.bind("command/ctrl+s", "then_normal", { action = "pane.send_key", args = { key = "ctrl+s" } })

local all_modes = { "command", "pane", "tab", "scroll", "session", "exec", "resize" }

-- Keys that switch between the modes. Pressing a mode's own key from inside it
-- goes back to command mode. exec is excluded so that we have more keys for
-- mapping to actions
local mode_keys = { o = "session", p = "pane", s = "scroll", t = "tab", r = "resize" }
local switchable = {}
for _, mode in ipairs(all_modes) do
	if mode ~= "exec" then
		switchable[#switchable + 1] = mode
	end
end

-- set the mappings which allow switching between non-command modes.
-- exec excluded as per above
for _, mode in ipairs(switchable) do
	for key, target in pairs(mode_keys) do
		rex.bind(mode .. "/" .. key, "client.mode.enter", { name = target == mode and "command" or target })
	end
	rex.bind(mode .. "/x", "client.mode.enter", { name = "exec" })
end

-- set exit mappings for each mode
for _, mode in ipairs(all_modes) do
	rex.mode(mode, { exclusive = true })
	for _, key in ipairs({ "enter", "esc" }) do
		rex.bind(mode .. "/" .. key, "client.mode.exit_all")
	end
	rex.bind(mode .. "/" .. "backspace", "client.mode.exit")
end

-- EXEC MAPPINGS
rex.bind("exec/g", "gates")
rex.bind("exec/c", "ci_watch")
rex.bind("exec/p", "open_project")

-- PANE MAPPINGS
rex.bind("pane/r", "then_normal", { action = "pane.rename" })
rex.bind("pane/f", "pane.zoom")
rex.bind("pane/h", "pane.focus.left")
rex.bind("pane/k", "pane.focus.up")
rex.bind("pane/l", "pane.focus.right")
rex.bind("pane/j", "pane.focus.down")

-- TAB MAPPINGS
rex.bind("tab/r", "then_normal", { action = "client.tab.rename" })
rex.bind("tab/]", "client.tab.next")
rex.bind("tab/l", "client.tab.next")
rex.bind("tab/j", "client.tab.next")
rex.bind("cmd+]", "client.tab.next")
rex.bind("tab/[", "client.tab.previous")
rex.bind("tab/h", "client.tab.previous")
rex.bind("tab/k", "client.tab.previous")
rex.bind("cmd+[", "client.tab.previous")

-- RESIZE MAPPINGS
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

-- SCROLL MAPPINGS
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

-- SESSION MAPPINGS
rex.bind("session/]", "session.next")
rex.bind("shift+cmd+]", "session.next")
rex.bind("session/l", "session.next")
rex.bind("session/j", "session.next")
rex.bind("session/[", "session.previous")
rex.bind("shift+cmd+[", "session.previous")
rex.bind("session/h", "session.previous")
rex.bind("session/k", "session.previous")
rex.bind("session/r", "then_normal", { action = "session.rename" })
rex.bind("session/n", "then_normal", { action = "session.new" })
rex.bind("session/cmd+w", "then_normal", { action = "session.close" })
rex.bind("session/shift+cmd+t", "session.undo_close")
