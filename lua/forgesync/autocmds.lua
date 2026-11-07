local sync = require("forgesync.sync")

local M = {}

--- Recreates the ForgeSync augroup. With auto_sync on, a global or tab directory change syncs the
--- project it lands in; window-local changes (`:lcd`) and window switches are ignored.
---@param options { auto_sync: boolean }
M.setup = function(options)
	local group = vim.api.nvim_create_augroup("ForgeSync", { clear = true })

	if not options.auto_sync then
		return
	end

	vim.api.nvim_create_autocmd("DirChanged", {
		group = group,
		desc = "Sync the forgesync project of the new working directory",
		callback = function()
			local event = vim.v.event

			if event.scope == "window" or event.changed_window then
				return
			end

			sync.run_repository(event.cwd, { auto = true })
		end,
	})
end

return M
