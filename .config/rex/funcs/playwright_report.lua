-- Reads Playwright JSON reports (report.json) and compares two attempts.
-- A test's key is "project  file  describe > ... > title".
local util = require("funcs.util")

local M = {}

-- Returns { [key] = passed } for every test that was not skipped.
function M.parse(path)
	local text = util.read_file(path)
	if not text then
		return nil, path .. " is missing"
	end
	local ok, report = pcall(rex.json.decode, text)
	if not ok then
		return nil, "could not parse " .. path .. ": " .. tostring(report)
	end

	local results = {}
	local function walk(suite, titles)
		for _, spec in ipairs(suite.specs or {}) do
			local name = table.concat(titles, " > ")
			name = name == "" and spec.title or name .. " > " .. spec.title
			for _, test in ipairs(spec.tests or {}) do
				if test.status ~= "skipped" then
					results[test.projectName .. "  " .. spec.file .. "  " .. name] = test.status == "expected"
				end
			end
		end
		for _, child in ipairs(suite.suites or {}) do
			local child_titles = {}
			for i, title in ipairs(titles) do
				child_titles[i] = title
			end
			table.insert(child_titles, child.title)
			walk(child, child_titles)
		end
	end
	-- Top-level suites are files, which spec.file already names.
	for _, suite in ipairs(report.suites or {}) do
		walk(suite, {})
	end
	return results
end

-- The sorted keys of the tests that failed.
function M.failures(results)
	local list = {}
	for key, passed in pairs(results) do
		if not passed then
			table.insert(list, key)
		end
	end
	table.sort(list)
	return list
end

-- Sorts the tests that failed before by how they did in after:
-- flaky (passed), both (failed again) and unknown (not in after).
function M.compare(before, after)
	local flaky, both, unknown = {}, {}, {}
	for _, key in ipairs(before) do
		if after[key] == true then
			table.insert(flaky, key)
		elseif after[key] == false then
			table.insert(both, key)
		else
			table.insert(unknown, key)
		end
	end
	return { flaky = flaky, both = both, unknown = unknown }
end

return M
