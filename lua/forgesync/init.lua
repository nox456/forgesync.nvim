local config = require("forgesync.config")
local notify = require("utils.notify")

local M = {}

function M.setup(opts)
	M.options = config.merge(opts or {})

	local repos, errors = config.normalize_repos(M.options.repos)
	M.options.repos = repos

	for _, err in ipairs(errors) do
		notify.error(err)
	end

	require("forgesync.commands")
	require("forgesync.autocmds").setup(M.options)
end

return M
