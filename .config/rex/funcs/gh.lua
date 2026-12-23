-- GitHub CLI calls used by ci-watch. Every function takes the repo dir and
-- returns nil and an error message when gh fails.
local util = require("funcs.util")

local M = {}

local function json(argv, dir)
	local out, err = util.run(argv, dir)
	if not out then
		return nil, err
	end
	local ok, decoded = pcall(rex.json.decode, out)
	if not ok then
		return nil, "could not parse gh output: " .. tostring(decoded)
	end
	return decoded
end

function M.current_branch(dir)
	local out, err = util.run({ "git", "branch", "--show-current" }, dir)
	if not out then
		return nil, err
	end
	return util.trim(out)
end

-- The newest run of workflow on branch, or nil (with no error) when there is none.
function M.latest_run(dir, branch, workflow)
	local runs, err = json({
		"gh", "run", "list", "--branch", branch, "--workflow", workflow, "--limit", "1",
		"--json", "databaseId,attempt,status,conclusion,headSha,url",
	}, dir)
	if not runs then
		return nil, err
	end
	return runs[1]
end

function M.run_details(dir, id)
	return json({
		"gh", "run", "view", tostring(id),
		"--json", "status,conclusion,attempt,jobs,url,headBranch,headSha",
	}, dir)
end

function M.failed_log(dir, id)
	return util.run({ "gh", "run", "view", tostring(id), "--log-failed" }, dir)
end

function M.rerun_failed(dir, id)
	return util.run({ "gh", "run", "rerun", tostring(id), "--failed" }, dir)
end

-- Names of the run's artifacts. --jq runs per page, so paginating stays valid.
function M.artifact_names(dir, id)
	local out, err = util.run({
		"gh", "api", "repos/{owner}/{repo}/actions/runs/" .. id .. "/artifacts",
		"--paginate", "--jq", ".artifacts[].name",
	}, dir)
	if not out then
		return nil, err
	end
	local names = {}
	for name in out:gmatch("[^\n]+") do
		table.insert(names, name)
	end
	return names
end

-- Downloads artifact name of run id into target, replacing what was there.
function M.download_artifact(dir, id, name, target)
	util.run({ "rm", "-rf", target }, dir)
	return util.run({ "gh", "run", "download", tostring(id), "-n", name, "-D", target }, dir)
end

return M
