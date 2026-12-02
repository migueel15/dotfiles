vim.o.autoread = true

local uv = vim.uv or vim.loop
local watchers = {}

local function stop_watcher(buf)
	local handle = watchers[buf]
	if handle then
		pcall(handle.stop, handle)
		pcall(handle.close, handle)
		watchers[buf] = nil
	end
end

local function watch_buffer(buf)
	stop_watcher(buf)

	if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" then
		return
	end

	local filepath = vim.api.nvim_buf_get_name(buf)
	if filepath == "" then
		return
	end

	local dir = vim.fn.fnamemodify(filepath, ":h")
	local filename = vim.fn.fnamemodify(filepath, ":t")
	if vim.fn.isdirectory(dir) == 0 then
		return
	end

	local handle = uv.new_fs_event()
	if not handle then
		return
	end

	local pending = false
	local ok = handle:start(dir, {}, function(err, fname)
		if err or (fname and fname ~= filename) or pending then
			return
		end
		pending = true
		vim.schedule(function()
			pending = false
			if vim.api.nvim_buf_is_valid(buf) and vim.fn.mode() ~= "c" then
				pcall(vim.cmd, "checktime " .. buf)
			end
		end)
	end)

	if ok then
		watchers[buf] = handle
	else
		handle:close()
	end
end

local group = vim.api.nvim_create_augroup("CustomAutoReload", { clear = true })

vim.api.nvim_create_autocmd({ "BufReadPost", "BufNewFile", "BufFilePost" }, {
	group = group,
	callback = function(args)
		watch_buffer(args.buf)
	end,
})

vim.api.nvim_create_autocmd({ "BufWipeout", "BufDelete" }, {
	group = group,
	callback = function(args)
		stop_watcher(args.buf)
	end,
})

vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter" }, {
	group = group,
	callback = function()
		if vim.fn.mode() ~= "c" then
			pcall(vim.cmd, "checktime")
		end
	end,
})

vim.api.nvim_create_autocmd("VimLeavePre", {
	group = group,
	callback = function()
		for buf in pairs(watchers) do
			stop_watcher(buf)
		end
	end,
})

for _, buf in ipairs(vim.api.nvim_list_bufs()) do
	if vim.api.nvim_buf_is_loaded(buf) then
		watch_buffer(buf)
	end
end
