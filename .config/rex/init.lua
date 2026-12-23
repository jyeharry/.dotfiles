-- Resume the programs that project.lua starts after a server restart.
rex.set("resume.trust.nvim", {
  command = { "nvim" },
  dir     = "~/projects",
  detect  = true,
})

rex.set("resume.trust.lazygit", {
  command = { "lazygit" },
  dir     = "~/projects",
  detect  = true,
})

-- OpenCode doesn't report a session, so detect a bare `opencode`
-- and reopen the last session in that directory.
rex.set("resume.trust.opencode_detect", {
  command = { "opencode" },
  run     = { "opencode", "--continue" },
  dir     = "~/projects",
  detect  = true,
})

-- Migrated from zellij (~/.config/zellij/config.kdl) and iTerm2.
-- zellij starts in locked mode, so Rex with no mode active is zellij's locked mode,
-- and zellij's normal mode is the Rex mode "command" (entered with ctrl+s).

-- rex.action{
--   name  = "then_normal",
--   title = "Run an action and return to normal mode",
--   args  = { action = "string", args = "object?" },
--   run   = function(ctx, args)
--     rex.client.queue(args.action, args.args or {})
--     rex.client.queue("client.mode.exit_all")
--   end,
-- }
--
-- local modes = { "command", "pane", "tab", "resize", "move", "scroll", "search", "session" }
-- for _, m in ipairs(modes) do
--   rex.mode(m, { exclusive = true })
-- end
--
-- -- zellij locked (Rex: no mode)
-- rex.bind("ctrl+s", "client.mode.enter", { name = "command" })
--
-- -- shared_among "normal" "locked"
-- for _, prefix in ipairs({ "", "command/" }) do
--   rex.bind(prefix .. "alt+left", "pane.focus", { direction = "left" })
--   rex.bind(prefix .. "alt+down", "pane.focus", { direction = "down" })
--   rex.bind(prefix .. "alt+up", "pane.focus", { direction = "up" })
--   rex.bind(prefix .. "alt+right", "pane.focus", { direction = "right" })
--   rex.bind(prefix .. "alt+h", "pane.focus", { direction = "left" })
--   rex.bind(prefix .. "alt+j", "pane.focus", { direction = "down" })
--   rex.bind(prefix .. "alt+k", "pane.focus", { direction = "up" })
--   rex.bind(prefix .. "alt+l", "pane.focus", { direction = "right" })
--   rex.bind(prefix .. "alt+i", "client.tab.move", { direction = "backward" })
--   rex.bind(prefix .. "alt+o", "client.tab.move", { direction = "forward" })
--   rex.bind(prefix .. "alt+n", "pane.split", { direction = "auto" })
-- end
--
-- -- Keys shared by several modes (shared_except / shared_among)
-- local function shared(mode, keys)
--   for key, target in pairs(keys) do
--     if target == "exit" then
--       rex.bind(mode .. "/" .. key, "client.mode.exit_all")
--     else
--       rex.bind(mode .. "/" .. key, "client.mode.enter", { name = target })
--     end
--   end
-- end
--
-- shared("command", { ["ctrl+s"] = "exit", enter = "exit", esc = "exit",
--   m = "move", o = "session", t = "tab", p = "pane", s = "scroll", r = "resize" })
-- shared("pane",    { ["ctrl+s"] = "exit", enter = "exit", esc = "exit",
--   m = "move", o = "session", t = "tab", p = "command" })
-- shared("tab",     { ["ctrl+s"] = "exit", enter = "exit", esc = "exit",
--   m = "move", o = "session", t = "command", p = "pane" })
-- shared("resize",  { ["ctrl+s"] = "exit", enter = "exit", esc = "exit",
--   m = "move", o = "session", t = "tab", p = "pane", s = "scroll", r = "command" })
-- shared("move",    { ["ctrl+s"] = "exit", enter = "exit", esc = "exit",
--   m = "command", o = "session", t = "tab", s = "scroll", r = "resize" })
-- shared("scroll",  { ["ctrl+s"] = "exit", enter = "exit", esc = "exit",
--   m = "move", o = "session", t = "tab", p = "pane", s = "command", r = "resize" })
-- shared("search",  { ["ctrl+s"] = "exit", enter = "exit", esc = "exit",
--   m = "move", t = "tab", s = "scroll", r = "resize" })
-- shared("session", { ["ctrl+s"] = "exit", enter = "exit", esc = "exit",
--   m = "move", o = "command", t = "tab", r = "resize" })
--
-- -- pane
-- for key, dir in pairs({ left = "left", down = "down", up = "up", right = "right",
--                         h = "left", j = "down", k = "up", l = "right" }) do
--   rex.bind("pane/" .. key, "pane.focus", { direction = dir })
-- end
-- rex.bind("pane/c", "then_normal", { action = "pane.rename" })
-- rex.bind("pane/d", "then_normal", { action = "pane.split", args = { direction = "down" } })
-- rex.bind("pane/f", "then_normal", { action = "pane.zoom" })
-- rex.bind("pane/n", "then_normal", { action = "pane.split", args = { direction = "auto" } })
-- rex.bind("pane/r", "then_normal", { action = "pane.split", args = { direction = "right" } })
-- rex.bind("pane/x", "then_normal", { action = "pane.close" })
-- rex.bind("pane/tab", "pane.focus_next")
--
-- -- tab
-- for _, key in ipairs({ "left", "up", "h", "k" }) do rex.bind("tab/" .. key, "client.tab.previous") end
-- for _, key in ipairs({ "right", "down", "l", "j" }) do rex.bind("tab/" .. key, "client.tab.next") end
-- for i = 1, 9 do
--   rex.bind("tab/" .. i, "then_normal", { action = "client.tab.goto", args = { index = i } })
-- end
-- rex.bind("tab/b", "then_normal", { action = "pane.move_to_new_tab" })
-- rex.bind("tab/n", "then_normal", { action = "client.tab.new" })
-- rex.bind("tab/r", "then_normal", { action = "client.tab.rename" })
-- rex.bind("tab/x", "then_normal", { action = "client.tab.close" })
--
-- -- resize
-- for key, dir in pairs({ left = "left", down = "down", up = "up", right = "right",
--                         h = "left", j = "down", k = "up", l = "right" }) do
--   rex.bind("resize/" .. key, "pane.resize", { direction = dir })
-- end
--
-- -- move
-- for key, dir in pairs({ left = "left", down = "down", up = "up", right = "right",
--                         h = "left", j = "down", k = "up", l = "right" }) do
--   rex.bind("move/" .. key, "pane.move", { direction = dir })
-- end
-- rex.bind("move/shift+h", "client.tab.move", { direction = "backward" })
-- rex.bind("move/shift+l", "client.tab.move", { direction = "forward" })
--
-- -- scroll
-- for key, dir in pairs({ ["alt+left"] = "left", ["alt+down"] = "down", ["alt+up"] = "up",
--                         ["alt+right"] = "right", ["alt+h"] = "left", ["alt+j"] = "down",
--                         ["alt+k"] = "up", ["alt+l"] = "right" }) do
--   rex.bind("scroll/" .. key, "then_normal", { action = "pane.focus", args = { direction = dir } })
-- end
--
-- -- shared_among "scroll" "search"
-- for _, m in ipairs({ "scroll", "search" }) do
--   rex.bind(m .. "/pagedown", "client.scroll.page_down")
--   rex.bind(m .. "/pageup", "client.scroll.page_up")
--   rex.bind(m .. "/left", "client.scroll.page_up")
--   rex.bind(m .. "/down", "client.scroll.lines", { count = 1 })
--   rex.bind(m .. "/up", "client.scroll.lines", { count = -1 })
--   rex.bind(m .. "/right", "client.scroll.page_down")
--   rex.bind(m .. "/ctrl+b", "client.scroll.page_up")
--   rex.bind(m .. "/ctrl+c", "then_normal", { action = "client.scroll.bottom" })
--   rex.bind(m .. "/d", "client.scroll.pages", { count = 0.5 })
--   rex.bind(m .. "/ctrl+f", "client.scroll.page_down")
--   rex.bind(m .. "/h", "client.scroll.page_up")
--   rex.bind(m .. "/j", "client.scroll.lines", { count = 1 })
--   rex.bind(m .. "/k", "client.scroll.lines", { count = -1 })
--   rex.bind(m .. "/l", "client.scroll.page_down")
--   rex.bind(m .. "/u", "client.scroll.pages", { count = -0.5 })
-- end
--
-- -- iTerm2 (GlobalKeyMap and profile Keyboard Map)
-- rex.bind("cmd+l", "pane.focus_next")
-- rex.bind("cmd+backspace", "pane.send_key", { key = "ctrl+u" })
-- rex.bind("alt+backspace", "pane.send_key", { key = "alt+backspace" })
-- rex.bind("cmd+left", "pane.send_key", { key = "ctrl+a" })
-- rex.bind("cmd+right", "pane.send_key", { key = "ctrl+e" })
-- rex.bind("delete", "pane.send_key", { key = "ctrl+d" })
