# Rex config

Personal Lua config for the Rex terminal (`rex` global API). Not a git repo; no build, tests, or linter. Indent with tabs.

- `init.lua`: auto-loaded config: modes, keybinds, resume rules, and actions that launch `scripts/` for the focused pane's git repo (`ctrl+s x g` = gates, `ctrl+s x c` = ci-watch).
- `project.lua`: one-off session layout, run with `rex do ~/.config/rex/project.lua dir=<path> [name=...]`.
- `scripts/*.lua`: standalone `rex do` scripts that take `dir=<repo root>`. The `init.lua` actions run each one in a background tab of its own. Each one prepends `~/.config/rex/?.lua` to `package.path` so it can `require("funcs.x")`. New scripts need that line too.
- `funcs/`: shared modules. Helpers return `nil, err` on failure instead of throwing (`util.run`, `gh.*`).

Gotchas:
- `gates.lua` uses the pane it runs in (`REX_BLOCK`) as the summary and splits the gate panes off it. It closes that pane only with `close=1`, which only the `ctrl+s x g` action passes, so running it from an agent's pane never closes the agent.
- `gates.lua` hardcodes npm scripts for one target repo. `build` must run before `check:budgets`.
- `ci-watch.lua` assumes workflow `pull-request.yml` and Playwright jobs named `component*` or `e2e*`. It ignores `audit` and `merge-reports` failures.
- Notifications use OSC 9 (`util.notify`). They only show up if terminal notifications are enabled in Rex settings.
- To check a script, run it with `rex do <path> dir=<repo>`. Nothing else validates it.
