-- Watches the pull request CI for the repo's current branch, every push.
-- Usage: rex do ~/.config/rex/scripts/ci-watch.lua dir=<repo root>
--
-- Every 30 seconds it finds the newest "pull request" workflow run for the
-- branch checked out in dir and follows it to the end, then sends a macOS
-- notification (OSC 9, needs Settings > Notifications > Terminal
-- notifications).
--
-- When only Playwright jobs (component, e2e) failed on attempt 1, it reads
-- the failed tests from the run's merged report, reruns the failed jobs once,
-- and on attempt 2 sorts those tests into flaky (passed on rerun) and failed
-- both times (needs investigation). Any other failure is reported, not rerun.
--
-- Non-Playwright failures (lint, prettier, ...) and Playwright tests that
-- failed both times open OpenCode in plan mode in a split to the right, with
-- the failed logs or downloaded reports, to investigate without changing files.

local dir = assert(rex.args.dir, "pass dir=<repo root>")
local workflow = "pull-request.yml"
local poll_seconds = 30
local tmp = os.getenv("TMPDIR") or "/tmp"

local function notify(message)
	io.write("\27]9;" .. message .. "\7")
	io.flush()
end

local function say(line)
	print(os.date("%H:%M:%S") .. "  " .. line)
end

local function run(argv)
	local result, err = rex.exec(argv, { cwd = dir, timeout = 120 })
	if not result then
		return nil, err
	end
	if not result.ok then
		return nil, (result.stderr ~= "" and result.stderr or result.stdout)
	end
	return result.stdout
end

local function gh_json(argv)
	local out, err = run(argv)
	if not out then
		return nil, err
	end
	return rex.json.decode(out)
end

local function current_branch()
	local out = run({ "git", "branch", "--show-current" })
	return out and out:gsub("%s+$", "") or nil
end

local function latest_run(branch)
	local runs = gh_json({
		"gh", "run", "list", "--branch", branch, "--workflow", workflow, "--limit", "1",
		"--json", "databaseId,attempt,status,conclusion,headSha,url",
	})
	return runs and runs[1]
end

local function run_details(id)
	return gh_json({ "gh", "run", "view", tostring(id), "--json", "status,conclusion,attempt,jobs,url,headBranch,headSha" })
end

local function is_playwright_job(name)
	return name:match("^component") or name:match("^e2e")
end

-- audit and merge-reports fail as a consequence of other jobs failing.
local function is_summary_job(name)
	return name == "audit" or name == "merge-reports"
end

local function failed_jobs(details)
	local playwright, other = {}, {}
	for _, job in ipairs(details.jobs or {}) do
		if job.conclusion == "failure" and not is_summary_job(job.name) then
			table.insert(is_playwright_job(job.name) and playwright or other, job.name)
		end
	end
	return playwright, other
end

-- Reads report.json from the run's reports-pr-<n>-<attempt> artifact.
-- Returns a table keyed by "project  file  title", each true when it passed.
local function report_results(id, attempt)
	local artifacts = gh_json({
		"gh", "api", "repos/{owner}/{repo}/actions/runs/" .. id .. "/artifacts", "--paginate",
	})
	local name
	for _, artifact in ipairs(artifacts and artifacts.artifacts or {}) do
		if artifact.name:match("^reports%-pr%-%d+%-" .. attempt .. "$") then
			name = artifact.name
		end
	end
	if not name then
		return nil, "no reports artifact for attempt " .. attempt
	end

	local target = tmp .. "/ci-watch-" .. id .. "-" .. attempt
	run({ "rm", "-rf", target })
	local ok, err = run({ "gh", "run", "download", tostring(id), "-n", name, "-D", target })
	if not ok then
		return nil, err
	end
	local file = io.open(target .. "/test-results/report.json")
	if not file then
		return nil, "report.json missing from " .. name
	end
	local report = rex.json.decode(file:read("*a"))
	file:close()

	local results = {}
	local function walk(suite)
		for _, spec in ipairs(suite.specs or {}) do
			for _, test in ipairs(spec.tests or {}) do
				if test.status ~= "skipped" then
					local key = test.projectName .. "  " .. spec.file .. "  " .. spec.title
					results[key] = test.status == "expected"
				end
			end
		end
		for _, child in ipairs(suite.suites or {}) do
			walk(child)
		end
	end
	for _, suite in ipairs(report.suites or {}) do
		walk(suite)
	end
	return results, nil, target
end

local function failures_of(results)
	local list = {}
	for key, passed in pairs(results) do
		if not passed then
			table.insert(list, key)
		end
	end
	table.sort(list)
	return list
end

-- Tests that failed on attempt 1, kept per run for the attempt 2 comparison.
local first_failures = {}
-- Where attempt 1's report was downloaded, kept per run for the investigation.
local first_reports = {}

local function write_file(path, text)
	local file = assert(io.open(path, "w"))
	file:write(text)
	file:close()
end

-- Opens OpenCode in plan mode in a split to the right of the watcher, with a
-- prompt describing the failure. Plan mode keeps it from changing files.
local function investigate(id, details, sections)
	local base = tmp .. "/ci-watch-" .. id .. "-" .. details.attempt
	local prompt = table.concat({
		"# CI failure on " .. tostring(details.headBranch) .. " (" .. tostring(details.headSha) .. ")",
		"",
		"Run: " .. details.url .. " (attempt " .. details.attempt .. ")",
		"",
		table.concat(sections, "\n\n"),
		"",
		"Investigate why this failed and propose a fix. Do not modify any files;",
		"only plan. I will tell you if and when to make changes.",
	}, "\n")
	local prompt_file = base .. "-prompt.md"
	write_file(prompt_file, prompt)

	local title = "CI " .. id .. " attempt " .. details.attempt
	local script = "opencode run --agent plan --title \"$1\" --file \"$2\" "
		.. "'Investigate the CI failure described in the attached file. Plan only, do not modify files.' "
		.. "&& exec opencode --continue"
	local argv = { "rex", "split", "--split=right", "--focus=false", "-c", dir }
	local block = os.getenv("REX_BLOCK")
	if block and block ~= "" then
		table.insert(argv, "-b")
		table.insert(argv, block)
	else
		argv = { "rex", "window", "new", title, "--focus=false", "-c", dir }
	end
	for _, word in ipairs({ "--", "sh", "-c", script, "sh", title, prompt_file }) do
		table.insert(argv, word)
	end

	local ok, err = run(argv)
	if ok then
		say("→ OpenCode (plan mode) is investigating, prompt: " .. prompt_file)
	else
		say("! could not start OpenCode: " .. tostring(err))
	end
end

local function handle_attempt_one_failure(id, details)
	local playwright, other = failed_jobs(details)
	if #other > 0 then
		say("✗ failed: " .. table.concat(other, ", "))
		local log = run({ "gh", "run", "view", tostring(id), "--log-failed" })
		if log then
			print(log)
		end
		notify("CI failed: " .. table.concat(other, ", ") .. ", OpenCode investigating")
		local log_file = tmp .. "/ci-watch-" .. id .. "-1-failed.log"
		write_file(log_file, log or "")
		investigate(id, details, {
			"Failed jobs: " .. table.concat(other, ", "),
			"The failed job logs (`gh run view " .. id .. " --log-failed`) are in " .. log_file,
		})
		return
	end
	if #playwright == 0 then
		say("✗ failed: " .. details.url)
		notify("CI failed")
		return
	end

	local results, err, report_dir = report_results(id, 1)
	if results then
		first_failures[id] = failures_of(results)
		first_reports[id] = report_dir
		say("✗ " .. #first_failures[id] .. " Playwright test(s) failed:")
		for _, key in ipairs(first_failures[id]) do
			print("    " .. key)
		end
	else
		say("! could not read the report: " .. tostring(err))
	end

	local ok, rerun_err = run({ "gh", "run", "rerun", tostring(id), "--failed" })
	if ok then
		say("↻ rerunning the failed Playwright jobs once")
		notify("CI flaked? Rerunning " .. #playwright .. " Playwright job(s)")
	else
		say("! rerun failed: " .. tostring(rerun_err))
		notify("CI failed: Playwright, rerun did not start")
	end
end

local function handle_attempt_two(id, details)
	local before = first_failures[id]
	if not before then
		say((details.conclusion == "success" and "✓ passed on rerun" or "✗ rerun failed") .. ": " .. details.url)
		notify("CI rerun " .. details.conclusion)
		return
	end

	local results, _, second_report = report_results(id, 2)
	results = results or {}
	local flaky, both, unknown = {}, {}, {}
	for _, key in ipairs(before) do
		if results[key] == true then
			table.insert(flaky, key)
		elseif results[key] == false then
			table.insert(both, key)
		else
			table.insert(unknown, key)
		end
	end

	local function list(title, keys)
		if #keys > 0 then
			print("  " .. title .. ":")
			for _, key in ipairs(keys) do
				print("    " .. key)
			end
		end
	end
	say("rerun finished (" .. details.conclusion .. ")")
	list("Flaky, passed on rerun", flaky)
	list("\27[1;31mFailed both times, needs investigation\27[0m", both)
	list("Not in the rerun report", unknown)

	notify("CI rerun: " .. #flaky .. " flaky, " .. #both .. " failed both times")

	if #both > 0 then
		local reports = {}
		for attempt, path in pairs({ first_reports[id], second_report }) do
			table.insert(reports, "- attempt " .. attempt .. ": " .. path
				.. " (test-results/report.json, plus traces and screenshots)")
		end
		investigate(id, details, {
			"These Playwright tests (project  file  title) failed on attempt 1 and again on the rerun, so they are probably not flaky:\n\n    "
				.. table.concat(both, "\n    "),
			"Downloaded Playwright reports:\n" .. (#reports > 0 and table.concat(reports, "\n") or "- none could be downloaded"),
		})
	end
	first_failures[id] = nil
	first_reports[id] = nil
end

local function handle_finished(id, details)
	if details.conclusion == "success" then
		say("✓ passed: " .. details.url)
		notify("CI passed")
	elseif details.conclusion ~= "failure" then
		say("– " .. tostring(details.conclusion) .. ": " .. details.url)
	elseif details.attempt == 1 then
		handle_attempt_one_failure(id, details)
	elseif details.attempt == 2 then
		handle_attempt_two(id, details)
	else
		say("✗ attempt " .. details.attempt .. " failed: " .. details.url)
		notify("CI failed (attempt " .. details.attempt .. ")")
	end
end

-- Runs finished before the watcher started are seen, never acted on.
local handled, watching = {}, nil
local branch = current_branch()
local first = branch and latest_run(branch)
if first and first.status == "completed" then
	handled[first.databaseId .. ":" .. first.attempt] = true
	say("latest run on " .. branch .. ": " .. tostring(first.conclusion) .. " " .. first.url)
end
say("watching " .. workflow .. " for " .. tostring(branch))

while true do
	local now = current_branch()
	if now ~= branch then
		branch = now
		say("branch changed to " .. tostring(branch))
	end

	local latest = branch and latest_run(branch)
	if not latest and watching ~= "none:" .. tostring(branch) then
		watching = "none:" .. tostring(branch)
		say("no " .. workflow .. " run for " .. tostring(branch) .. " yet (is there an open PR?)")
	end
	if latest then
		local key = latest.databaseId .. ":" .. latest.attempt
		if not handled[key] then
			if watching ~= key then
				watching = key
				say("run " .. latest.databaseId .. " attempt " .. latest.attempt .. " (" .. latest.headSha:sub(1, 7) .. ") " .. latest.url)
			end
			if latest.status == "completed" then
				handled[key] = true
				local details = run_details(latest.databaseId)
				if details then
					handle_finished(latest.databaseId, details)
				end
			end
		end
	end
	rex.sleep(poll_seconds)
end
