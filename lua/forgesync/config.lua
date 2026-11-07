local M = {}

---@alias forgesync.Provider "github"|"linear"

---@class forgesync.Target
---@field provider forgesync.Provider
---@field scope string "owner/name" for github, team key for linear

---@class forgesync.RepoOverride Exactly one field set
---@field team? string Linear team key, e.g. "ENG"
---@field repo? string GitHub repo, "owner/name"

M.defaults = {
	auto_sync = true,
	---@type table<string, forgesync.RepoOverride> Keyed by GitHub repo, "owner/name"
	repos = {},
}

M.merge = function(opts)
	return vim.tbl_deep_extend("force", {}, M.defaults, opts)
end

local is_repo_name = function(value)
	return type(value) == "string" and value:match("^[^/%s]+/[^/%s]+$") ~= nil
end

local is_filled = function(value)
	return type(value) == "string" and vim.trim(value) ~= ""
end

---@return forgesync.Target|nil target
---@return string|nil err
local to_target = function(key, override)
	if not is_repo_name(key) then
		return nil, 'key must be "owner/name"'
	end

	if type(override) ~= "table" or (override.team == nil) == (override.repo == nil) then
		return nil, 'set exactly one of team = "KEY" or repo = "owner/name"'
	end

	if override.team ~= nil then
		if not is_filled(override.team) then
			return nil, "team must be a non-empty string"
		end
		return { provider = "linear", scope = vim.trim(override.team) }
	end

	if not is_repo_name(override.repo) then
		return nil, 'repo must be "owner/name"'
	end
	return { provider = "github", scope = override.repo }
end

--- Validates opts.repos and turns each entry into a target keyed by the lowercased repo.
--- Invalid entries, and keys that collide once lowercased, are dropped and described in errors.
---@param repos table<string, forgesync.RepoOverride>
---@return table<string, forgesync.Target> targets
---@return string[] errors
M.normalize_repos = function(repos)
	local targets = {}
	local errors = {}

	if type(repos) ~= "table" then
		return targets, { "repos must be a table" }
	end

	local keys = vim.tbl_keys(repos)
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)

	local keys_by_id = {}

	for _, key in ipairs(keys) do
		local target, err = to_target(key, repos[key])

		if err then
			table.insert(errors, string.format("repos[%s]: %s", vim.inspect(key), err))
		else
			local id = key:lower()
			keys_by_id[id] = keys_by_id[id] or {}
			table.insert(keys_by_id[id], key)
			targets[id] = target
		end
	end

	for id, colliding in pairs(keys_by_id) do
		if #colliding > 1 then
			targets[id] = nil
			local labels = vim.tbl_map(function(key)
				return string.format("repos[%s]", vim.inspect(key))
			end, colliding)
			table.insert(errors, table.concat(labels, ", ") .. ": same repo in different case")
		end
	end

	return targets, errors
end

return M
