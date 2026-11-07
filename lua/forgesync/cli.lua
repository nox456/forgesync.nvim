local M = {}

M.cache = {}

M.get_projects = function(on_done)
	if M.cache.projects then
		vim.schedule(function()
			on_done(nil, M.cache.projects)
		end)
		return
	end
	local on_exit = function(result)
		local ok, decoded
		vim.schedule(function()
			if result.code == 0 then
				ok, decoded = pcall(vim.json.decode, result.stdout)
			else
				on_done(result.stderr, nil)
				return
			end

			if not ok then
				on_done("Failed to decode JSON", nil)
				return
			end

			if not decoded.projects or decoded.projects == vim.NIL then
				on_done("Missing projects key", nil)
				return
			end

			for _, project in ipairs(decoded.projects) do
				if type(project.scope) ~= "string" or type(project.provider) ~= "string" then
					on_done("forgesync >= 1.0.0 is required: run `forgesync update`", nil)
					return
				end
			end

			M.cache.projects = decoded.projects
			on_done(nil, decoded.projects)
		end)
	end

	vim.system({ "forgesync", "projects", "--json" }, { text = true }, on_exit)
end

local filter_flags = {
	github = "--repo",
	linear = "--team",
}

---@class forgesync.SyncError
---@field message string
---@field provider? string
---@field project? string
---@field identifier? string

--- Runs `forgesync sync --json`, scoped with --repo (github) or --team (linear) when a target is given.
--- on_done receives the report: created, updated, skipped, unchanged and errors (forgesync.SyncError[]).
---@param on_done fun(err: string|nil, report: table|nil)
---@param target? forgesync.Target nil syncs every project
M.sync = function(on_done, target)
	local cmd = { "forgesync", "sync", "--json" }

	if target ~= nil then
		local flag = type(target) == "table" and filter_flags[target.provider] or nil

		if not flag then
			vim.schedule(function()
				on_done("Invalid sync target: " .. vim.inspect(target), nil)
			end)
			return
		end

		table.insert(cmd, flag)
		table.insert(cmd, target.scope)
	end

	local on_exit = function(result)
		local ok, decoded
		vim.schedule(function()
			if result.code == 0 then
				ok, decoded = pcall(vim.json.decode, result.stdout)
			else
				on_done(result.stderr, nil)
				return
			end

			if not ok then
				on_done("Failed to decode JSON", nil)
				return
			end

			if not decoded.report then
				on_done("Missing report key", nil)
				return
			end

			on_done(nil, decoded.report)
		end)
	end

	vim.system(cmd, { text = true }, on_exit)
end

M.resolve_repo = function(path, on_done)
	local on_exit = function(result)
		vim.schedule(function()
			if result.code == 0 then
				on_done(nil, vim.trim(result.stdout))
				return
			end

			on_done(result.stderr, nil)
		end)
	end

	vim.system(
		{ "gh", "repo", "view", "--json", "nameWithOwner", "-q", ".nameWithOwner" },
		{ text = true, cwd = path },
		on_exit
	)
end

return M
