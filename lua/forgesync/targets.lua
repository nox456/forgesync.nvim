local M = {}

local same = function(a, b)
	return type(a) == "string" and type(b) == "string" and a:lower() == b:lower()
end

--- Target for a Notion project from `forgesync projects --json`.
---@param project { name: string, scope: string, provider: string }
---@return forgesync.Target
M.from_project = function(project)
	return { provider = project.provider, scope = project.scope }
end

--- The `repos` override for a repo resolved by gh, or the repo itself.
---@param repo string "owner/name"
---@param repos table<string, forgesync.Target> Normalized options.repos
---@return forgesync.Target
M.for_repo = function(repo, repos)
	return (repos or {})[repo:lower()] or { provider = "github", scope = repo }
end

---@param a forgesync.Target|nil
---@param b forgesync.Target|nil
---@return boolean
M.equal = function(a, b)
	return a ~= nil and b ~= nil and same(a.provider, b.provider) and same(a.scope, b.scope)
end

--- First project whose provider and scope match the target.
---@return table|nil
M.find = function(projects, target)
	for _, project in ipairs(projects) do
		if M.equal(M.from_project(project), target) then
			return project
		end
	end

	return nil
end

--- First project whose scope matches, whatever its provider.
---@return table|nil
M.find_by_scope = function(projects, scope)
	for _, project in ipairs(projects) do
		if same(project.scope, scope) then
			return project
		end
	end

	return nil
end

---@param target forgesync.Target
---@return string
M.describe = function(target)
	if target.provider == "linear" then
		return "team " .. target.scope
	end

	return "repo " .. target.scope
end

return M
