-- Watches the pull request CI for the repo's current branch, every push.
-- Usage: rex do ~/.config/rex/scripts/ci-watch.lua dir=<repo root>
--
-- Every 30 seconds it finds the newest "pull request" workflow run for the
-- branch checked out in dir and follows it to the end, then sends a macOS
-- notification.
--
-- When only Playwright jobs (component, e2e) failed on attempt 1, it reads
-- the failed tests from the run's merged report, reruns the failed jobs once,
-- and on attempt 2 sorts those tests into flaky (passed on rerun) and failed
-- both times (needs investigation). Any other failure is reported, not rerun.
--
-- Non-Playwright failures (lint, prettier, ...) and Playwright tests that
-- failed both times open OpenCode in plan mode in a split to the right, with
-- the failed logs or downloaded reports, to investigate without changing files.

package.path = os.getenv("HOME") .. "/.config/rex/?.lua;" .. package.path
local util = require("funcs.util")
local gh = require("funcs.gh")
local playwright = require("funcs.playwright_report")
local opencode = require("funcs.opencode")

local dir = assert(rex.args.dir, "pass dir=<repo root>")
local workflow = "pull-request.yml"
local poll_seconds = 30
local say, notify = util.say, util.notify

local function is_playwright_job(name)
	return name:match("^component") or name:match("^e2e")
end

-- audit and merge-reports fail as a consequence of other jobs failing.
local function is_summary_job(name)
	return name == "audit" or name == "merge-reports"
end

local function failed_jobs(details)
	local pw, other = {}, {}
	for _, job in ipairs(details.jobs or {}) do
		if job.conclusion == "failure" and not is_summary_job(job.name) then
			table.insert(is_playwright_job(job.name) and pw or other, job.name)
		end
	end
	return pw, other
end

local function run_path(id, attempt, suffix)
	return util.tmp_path("ci-watch", id, attempt) .. (suffix or "")
end

-- Downloads the run's reports-pr-<n>-<attempt> artifact and parses its report.json.
-- Returns { results = { [key] = passed }, dir = <download dir> }, or nil and an error.
local function fetch_report(id, attempt)
	local names, err = gh.artifact_names(dir, id)
	if not names then
		return nil, err
	end
	local name
	for _, candidate in ipairs(names) do
		if candidate:match("^reports%-pr%-%d+%-" .. attempt .. "$") then
			name = candidate
		end
	end
	if not name then
		return nil, "no reports artifact for attempt " .. attempt
	end

	local target = run_path(id, attempt)
	local ok
	ok, err = gh.download_artifact(dir, id, name, target)
	if not ok then
		return nil, err
	end
	local results
	results, err = playwright.parse(target .. "/test-results/report.json")
	if not results then
		return nil, err
	end
	return { results = results, dir = target }
end

-- Attempt 1's failed tests and report dir, kept per run for attempt 2.
local first_attempts = {}

local function print_list(title, keys)
	if #keys > 0 then
		print("  " .. title .. ":")
		for _, key in ipairs(keys) do
			print("    " .. key)
		end
	end
end

local function investigate(id, details, sections)
	local prompt_file = run_path(id, details.attempt, "-prompt.md")
	util.write_file(prompt_file, table.concat({
		"# CI failure on " .. tostring(details.headBranch) .. " (" .. tostring(details.headSha) .. ")",
		"",
		"Run: " .. details.url .. " (attempt " .. details.attempt .. ")",
		"",
		table.concat(sections, "\n\n"),
		"",
		"Investigate why this failed and propose a fix. Do not modify any files;",
		"only plan. I will tell you if and when to make changes.",
	}, "\n"))

	local ok, err = opencode.investigate(dir, "CI " .. id .. " attempt " .. details.attempt, prompt_file)
	if ok then
		say("→ OpenCode (plan mode) is investigating, prompt: " .. prompt_file)
	else
		say("! could not start OpenCode: " .. tostring(err))
	end
end

local function handle_attempt_one_failure(id, details)
	local pw, other = failed_jobs(details)
	if #other > 0 then
		local jobs = table.concat(other, ", ")
		say("✗ failed: " .. jobs)
		local log = gh.failed_log(dir, id)
		if log then
			print(log)
		end
		notify("CI failed: " .. jobs .. ", OpenCode investigating")
		local log_file = run_path(id, 1, "-failed.log")
		util.write_file(log_file, log or "")
		investigate(id, details, {
			"Failed jobs: " .. jobs,
			"The failed job logs (`gh run view " .. id .. " --log-failed`) are in " .. log_file,
		})
		return
	end
	if #pw == 0 then
		say("✗ failed: " .. details.url)
		notify("CI failed")
		return
	end

	local report, err = fetch_report(id, 1)
	if report then
		local failures = playwright.failures(report.results)
		first_attempts[id] = { failures = failures, report_dir = report.dir }
		say("✗ " .. #failures .. " Playwright test(s) failed:")
		for _, key in ipairs(failures) do
			print("    " .. key)
		end
	else
		say("! could not read the report: " .. tostring(err))
	end

	local ok, rerun_err = gh.rerun_failed(dir, id)
	if ok then
		say("↻ rerunning the failed Playwright jobs once")
		notify("CI flaked? Rerunning " .. #pw .. " Playwright job(s)")
	else
		say("! rerun failed: " .. tostring(rerun_err))
		notify("CI failed: Playwright, rerun did not start")
	end
end

local function handle_attempt_two(id, details)
	local first = first_attempts[id]
	first_attempts[id] = nil
	if not first then
		say((details.conclusion == "success" and "✓ passed on rerun" or "✗ rerun failed") .. ": " .. details.url)
		notify("CI rerun " .. details.conclusion)
		return
	end

	local second, err = fetch_report(id, 2)
	if not second then
		say("! could not read the rerun report: " .. tostring(err))
	end
	local outcome = playwright.compare(first.failures, second and second.results or {})

	say("rerun finished (" .. details.conclusion .. ")")
	print_list("Flaky, passed on rerun", outcome.flaky)
	print_list("\27[1;31mFailed both times, needs investigation\27[0m", outcome.both)
	print_list("Not in the rerun report", outcome.unknown)
	notify("CI rerun: " .. #outcome.flaky .. " flaky, " .. #outcome.both .. " failed both times")

	if #outcome.both == 0 then
		return
	end
	local report_note = " (test-results/report.json, plus traces and screenshots)"
	local reports = { "- attempt 1: " .. first.report_dir .. report_note }
	if second then
		table.insert(reports, "- attempt 2: " .. second.dir .. report_note)
	end
	investigate(id, details, {
		"These Playwright tests (project  file  title) failed on attempt 1 and again on the rerun, so they are probably not flaky:\n\n    "
			.. table.concat(outcome.both, "\n    "),
		"Downloaded Playwright reports:\n" .. table.concat(reports, "\n"),
	})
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

local function run_key(run)
	return run.databaseId .. ":" .. run.attempt
end

-- What was last printed, so each state is announced once.
local announced = { run = nil, missing_branch = nil, error = nil }
-- Runs already acted on, by run_key. Runs finished before the watcher started
-- are seen, never acted on.
local handled = {}

local branch = gh.current_branch(dir)
local first = branch and gh.latest_run(dir, branch, workflow)
if first and first.status == "completed" then
	handled[run_key(first)] = true
	say("latest run on " .. branch .. ": " .. tostring(first.conclusion) .. " " .. first.url)
end
say("watching " .. workflow .. " for " .. tostring(branch))

local function poll()
	local now = gh.current_branch(dir)
	if now ~= branch then
		branch = now
		say("branch changed to " .. tostring(branch))
	end
	if not branch then
		return
	end

	local latest, err = gh.latest_run(dir, branch, workflow)
	if err then
		if announced.error ~= err then
			announced.error = err
			say("! gh failed: " .. util.trim(err))
		end
		return
	end
	announced.error = nil

	if not latest then
		if announced.missing_branch ~= branch then
			announced.missing_branch = branch
			say("no " .. workflow .. " run for " .. branch .. " yet (is there an open PR?)")
		end
		return
	end
	announced.missing_branch = nil

	local key = run_key(latest)
	if handled[key] then
		return
	end
	if announced.run ~= key then
		announced.run = key
		say("run " .. latest.databaseId .. " attempt " .. latest.attempt .. " (" .. latest.headSha:sub(1, 7) .. ") " .. latest.url)
	end
	if latest.status ~= "completed" then
		return
	end
	handled[key] = true
	local details, details_err = gh.run_details(dir, latest.databaseId)
	if details then
		handle_finished(latest.databaseId, details)
	else
		say("! could not read run " .. latest.databaseId .. ": " .. tostring(details_err))
	end
end

while true do
	poll()
	rex.sleep(poll_seconds)
end
