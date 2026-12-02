return {
	dir = vim.fn.stdpath("config"),
	name = "dory",
	event = "VeryLazy",
	config = function()
		if not vim.env.DORY_THREAD_ID then
			return
		end

		local function get_context(is_visual)
			local file = vim.fn.expand("%:.")
			if file == "" then
				return nil
			end
			if not is_visual then
				return { file = file }
			end

			local start_line = vim.fn.line("v")
			local end_line = vim.fn.line(".")
			if start_line > end_line then
				start_line, end_line = end_line, start_line
			end
			local lines = vim.api.nvim_buf_get_lines(0, start_line - 1, end_line, false)
			-- Salir de modo visual inmediatamente para no mandar <Esc> al prompt
			vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
			return {
				file = file,
				start_line = start_line,
				end_line = end_line,
				snippet = table.concat(lines, "\n"),
			}
		end

		local function run_dory(subcmd, ctx, extra_args)
			local bin = vim.env.DORY_BIN or "dory"
			local argv = { bin, subcmd, "--file", ctx.file }
			if ctx.start_line then
				table.insert(argv, "--lines")
				table.insert(argv, ctx.start_line .. "-" .. ctx.end_line)
			end
			if extra_args then
				vim.list_extend(argv, extra_args)
			end

			local opts = {}
			if ctx.snippet then
				opts.stdin = ctx.snippet
			end

			vim.system(argv, opts, function(res)
				vim.schedule(function()
					if res.code == 0 then
						local label = ctx.start_line
							and string.format("%s:%d-%d", ctx.file, ctx.start_line, ctx.end_line)
							or ctx.file
						local msg = subcmd == "send"
							and ("Enviado a Dory (" .. label .. ")")
							or ("Añadido al composer de Dory (" .. label .. ")")
						vim.notify(msg, vim.log.levels.INFO, { title = "Dory" })
					else
						vim.notify(
							"Error Dory: " .. vim.trim(res.stderr or ""),
							vim.log.levels.ERROR,
							{ title = "Dory" }
						)
					end
				end)
			end)
		end

		local function ask_dory(is_visual)
			local ctx = get_context(is_visual)
			if not ctx then
				vim.notify("El buffer actual no tiene archivo asociado", vim.log.levels.WARN, { title = "Dory" })
				return
			end
			local label = ctx.start_line
				and string.format("%s:%d-%d", ctx.file, ctx.start_line, ctx.end_line)
				or ctx.file
			vim.ui.input({ prompt = "Dory (" .. label .. "): " }, function(input)
				if input and vim.trim(input) ~= "" then
					run_dory("send", ctx, { input })
				end
			end)
		end

		local function attach_dory(is_visual)
			local ctx = get_context(is_visual)
			if not ctx then
				vim.notify("El buffer actual no tiene archivo asociado", vim.log.levels.WARN, { title = "Dory" })
				return
			end
			run_dory("attach", ctx)
		end

		-- Preguntar y enviar directamente al chat del hilo actual
		vim.keymap.set("n", "<C-x>", function() ask_dory(false) end, { desc = "Preguntar a Dory (archivo actual)…" })
		vim.keymap.set("x", "<C-x>", function() ask_dory(true) end, { desc = "Preguntar a Dory (selección)…" })

		-- Adjuntar referencia al composer de Dory sin enviar todavía
		vim.keymap.set("n", "<leader>da", function() attach_dory(false) end, { desc = "Adjuntar archivo al composer de Dory" })
		vim.keymap.set("x", "<leader>da", function() attach_dory(true) end, { desc = "Adjuntar selección al composer de Dory" })
	end,
}
