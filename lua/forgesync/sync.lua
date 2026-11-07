local notify = require("utils.notify")

local M = {}

local cli = require("forgesync.cli")
local targets = require("forgesync.targets")
local is_syncing = false
---@type forgesync.Target|nil
local last_auto_target = nil

--- Formats a report error the way the CLI prints it in text mode.
---@param err forgesync.SyncError
---@return string
local format_error = function(err)
	local label

	if err.identifier then
		label = err.provider and (err.provider .. " " .. err.identifier) or err.identifier
	else
		label = err.project or err.provider
	end

	if label then
		return label .. ": " .. tostring(err.message)
	end

	return tostring(err.message)
end

---@param target? forgesync.Target nil syncs every project
---@return boolean started false when another sync is already running
M.run = function(target)
	if is_syncing then
		notify.warn("Already syncing...")
		return false
	end
	is_syncing = true
	notify.info(target and ("Syncing " .. targets.describe(target) .. "...") or "Syncing...")

	local on_done = function(err, report)
		is_syncing = false
		if err then
			notify.error("Sync failed: " .. err)
			return
		end

		local errors = type(report.errors) == "table" and report.errors or {}

		if #errors > 0 then
			local lines = vim.tbl_map(format_error, errors)
			local noun = #errors == 1 and "error" or "errors"
			notify.warn(string.format("Synced with %d %s:\n%s", #errors, noun, table.concat(lines, "\n")))
		else
			notify.info("Synced!")
		end

		local created = report.created
		local updated = report.updated
		local unchanged = report.unchanged

		notify.info(created .. " created, " .. updated .. " updated, " .. unchanged .. " unchanged")
	end

	cli.sync(on_done, target)
	return true
end

local silent = function() end

--- Syncs the Notion project behind a directory: gh repo, then its `repos` override, then one sync.
--- Manual mode notifies every outcome. Automatic mode stays silent until a sync starts, and skips
--- a target equal to the last one an automatic sync started.
---@param path string
---@param opts? { auto?: boolean }
M.run_repository = function(path, opts)
	local auto = opts ~= nil and opts.auto == true
	local report_error = auto and silent or notify.error
	local report_warn = auto and silent or notify.warn

	path = vim.fs.normalize(path)

	if vim.fn.isdirectory(path) == 0 then
		report_error("Not a directory: " .. path)
		return
	end

	if not auto then
		notify.info("Trying to sync repository...")
	end

	cli.resolve_repo(path, function(err_resolve, repo)
		if err_resolve then
			report_error(err_resolve)
			return
		end

		local options = require("forgesync").options or {}
		local target = targets.for_repo(repo, options.repos)

		if auto and targets.equal(target, last_auto_target) then
			return
		end

		cli.get_projects(function(err_projects, projects)
			if err_projects or not projects then
				report_error(err_projects or "No projects found")
				return
			end

			local project = targets.find(projects, target)

			if not project then
				local mapped = not targets.equal(target, { provider = "github", scope = repo })
				local suffix = mapped and (" (" .. repo .. ")") or ""
				report_warn("No project found for " .. targets.describe(target) .. suffix)
				return
			end

			local project_target = targets.from_project(project)

			if M.run(project_target) and auto then
				last_auto_target = project_target
			end
		end)
	end)
end

return M
