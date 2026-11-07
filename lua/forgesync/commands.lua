local sync = require("forgesync.sync")
local cli = require("forgesync.cli")
local targets = require("forgesync.targets")
local notify = require("utils.notify")

cli.get_projects(function(err, projects)
	if err then
		notify.error(err)
		return
	end

	if #projects == 0 then
		notify.warn("No projects found")
	end
end)

vim.api.nvim_create_user_command("ForgeSync", function(opts)
	local scope = opts.fargs[1]

	cli.get_projects(function(err, projects)
		if err then
			notify.error(err)
			return
		end

		local project = targets.find_by_scope(projects, scope)

		if not project then
			notify.warn("No project found for " .. scope)
			return
		end

		sync.run(targets.from_project(project))
	end)
end, {
	desc = "Perform a ForgeSync sync process",
	nargs = 1,
	complete = function()
		return vim.tbl_map(function(project)
			return project.scope
		end, cli.cache.projects or {})
	end,
})

vim.api.nvim_create_user_command("ForgeSyncRepository", function(opts)
	sync.run_repository(opts.args)
end, {
	desc = "Perform a ForgeSync sync process for the given repository",
	complete = "dir",
	nargs = 1,
})
