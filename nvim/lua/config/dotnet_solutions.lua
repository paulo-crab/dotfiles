local M = {}

local visits = require("mini.visits")
local solution_label = "bookbeat-dotnet-solution"
local solution_section = "Solutions"
local max_recent_solutions = 10
local active_solution
local recent_sort = visits.gen_sort.default({ recency_weight = 1 })
local function normalize(path)
	return vim.fs.normalize(vim.fn.fnamemodify(path, ":p"))
end

local function bookbeat_repo_for(path)
	local directory = vim.fn.isdirectory(path) == 1 and path or vim.fs.dirname(path)
	local repo_root = vim.fs.root(directory, ".git")
	if not repo_root then
		return nil
	end

	repo_root = normalize(repo_root)
	if not vim.fs.basename(repo_root):lower():match("^bb%-monorepo") then
		return nil
	end
	return repo_root
end

local function bookbeat_service_path(path)
	path = normalize(path)
	local repo_root = bookbeat_repo_for(path)
	if not repo_root then
		return nil
	end

	local relative = vim.fs.relpath(repo_root, path)
	if not relative or not relative:match("^services/") then
		return nil
	end
	return repo_root, relative
end

local function solution_context(path)
	path = normalize(path)
	if not path:match("%.slnx?$") or vim.fn.filereadable(path) ~= 1 then
		return nil
	end

	return bookbeat_service_path(path)
end

local function visit_filter(entry)
	return entry.labels ~= nil
		and entry.labels[solution_label] == true
		and entry.path:match("%.slnx?$") ~= nil
		and vim.fn.filereadable(entry.path) == 1
end

local function visit_paths()
	local cwd = bookbeat_repo_for(vim.fn.getcwd()) or ""
	return visits.list_paths(cwd, { filter = visit_filter, sort = recent_sort })
end

local function display_name(path)
	local repo_root, relative = solution_context(path)
	if not repo_root then
		return vim.fs.basename(path)
	end

	local solution_name = vim.fs.basename(path):gsub("%.slnx?$", "")
	local service_dir = vim.fs.dirname(relative)
	return string.format("%s  ·  %s", solution_name, service_dir)
end

local function discover_solutions(repo_root)
	local services_dir = vim.fs.joinpath(repo_root, "services")
	if vim.fn.isdirectory(services_dir) ~= 1 then
		return {}
	end

	return vim.fs.find(function(name)
		return name:match("%.slnx?$") ~= nil
	end, { path = services_dir, type = "file", upward = false })
end

local function ensure_label(path, repo_root)
	local index = visits.get_index()
	local existing = index[repo_root] and index[repo_root][path]
	if not existing or not existing.labels or existing.labels[solution_label] ~= true then
		visits.add_label(solution_label, path, repo_root)
	end
end

local function record_solution(path)
	local repo_root = solution_context(path)
	if not repo_root then
		return false
	end

	path = normalize(path)
	ensure_label(path, repo_root)
	visits.register_visit(path, repo_root)
	active_solution = path
	return true
end

local function start_roslyn(solution_dir)
	local existing = vim.lsp.get_clients({ name = "easy_dotnet", root_dir = solution_dir })
	if #existing > 0 then
		return
	end

	local config = vim.lsp.config.easy_dotnet
	if not config then
		vim.notify("EasyDotnet Roslyn LSP is not configured", vim.log.levels.WARN)
		return
	end

	local client_config = vim.tbl_deep_extend("force", config, { root_dir = solution_dir })
	vim.lsp.start(client_config, { attach = false })
end

function M.activate(path)
	local repo_root = solution_context(path)
	if not repo_root then
		vim.notify("That is not a solution under bb-monorepo/services", vim.log.levels.WARN)
		return
	end

	path = normalize(path)
	local starter_buf = vim.api.nvim_get_current_buf()
	local from_starter = vim.bo[starter_buf].filetype == "ministarter"
	local previous_cwd = vim.fn.getcwd()
	local solution_dir = vim.fs.dirname(path)
	vim.cmd("tcd " .. vim.fn.fnameescape(solution_dir))

	local ok, err = pcall(function()
		require("easy-dotnet").solution_select(path)
	end)
	if not ok then
		vim.cmd("tcd " .. vim.fn.fnameescape(previous_cwd))
		vim.notify("Could not select .NET solution: " .. tostring(err), vim.log.levels.ERROR)
		return
	end
	start_roslyn(solution_dir)

	if from_starter then
		-- Close Starter while its buffer is still valid, then show an ordinary
		-- unnamed editing buffer in its place.
		require("mini.starter").close(starter_buf)
		vim.cmd("enew")
	end

	-- Keep the file explorer rooted at the selected solution and leave focus in
	-- the editor. When activation came from an existing file, preserve that file.
	local editor_win = vim.api.nvim_get_current_win()
	local tree_ok, tree_err = pcall(function()
		require("nvim-tree.api").tree.open({ path = solution_dir })
	end)
	if tree_ok and vim.api.nvim_win_is_valid(editor_win) then
		vim.api.nvim_set_current_win(editor_win)
	elseif not tree_ok then
		vim.notify("Could not open the solution file tree: " .. tostring(tree_err), vim.log.levels.WARN)
	end

	if record_solution(path) then
		visits.write_index()
		vim.notify("Selected " .. display_name(path), vim.log.levels.INFO)
	end
end

function M.open_recent(index)
	local path = visit_paths()[index]
	if path then
		M.activate(path)
	end
end

function M.open_all()
	local paths = visit_paths()
	local repo_root = bookbeat_repo_for(vim.fn.getcwd())
	if repo_root then
		local seen = {}
		for _, path in ipairs(paths) do
			seen[path] = true
		end
		for _, path in ipairs(discover_solutions(repo_root)) do
			if not seen[path] and solution_context(path) then
				paths[#paths + 1] = path
			end
		end
	end
	if #paths == 0 then
		vim.notify("No BookBeat .NET solutions found in this workspace or visit history", vim.log.levels.INFO)
		return
	end

	local items, path_by_name = {}, {}
	for _, path in ipairs(paths) do
		local label = display_name(path)
		if path_by_name[label] then
			label = label .. "  ·  " .. vim.fs.basename(bookbeat_repo_for(path) or "")
		end
		items[#items + 1] = label
		path_by_name[label] = path
	end

	require("mini.pick").start({
		source = {
			items = items,
			name = "BookBeat .NET solutions",
			preview = function(buf_id, item)
				vim.api.nvim_buf_set_lines(buf_id, 0, -1, false, { path_by_name[item] or "" })
			end,
			choose = function(item)
				local path = path_by_name[item]
				if path then
					vim.schedule(function()
						M.activate(path)
					end)
				end
			end,
		},
	})
end

function M.starter_items()
	local paths = visit_paths()
	local items = {}
	for i = 0, math.min(max_recent_solutions, #paths) - 1 do
		local path = paths[i + 1]
		items[#items + 1] = {
			name = display_name(path),
			shortcut = tostring(i),
			icon = "󰘐",
			action = function()
				M.activate(path)
			end,
			section = solution_section,
		}
	end

	items[#items + 1] = {
		name = "Browse all solutions",
		shortcut = "SPC sO",
		icon = "",
		action = M.open_all,
		section = solution_section,
	}
	return items
end

local function solution_for_client(client)
	local root_dir = client.config.root_dir
	if type(root_dir) ~= "string" then
		return nil
	end
	root_dir = normalize(root_dir)

	local entries = vim.fn.readdir(root_dir)
	local candidates = {}
	for _, entry in ipairs(entries) do
		if entry:match("%.slnx?$") then
			candidates[#candidates + 1] = vim.fs.joinpath(root_dir, entry)
		end
	end

	if #candidates == 1 then
		return candidates[1]
	end

	if #candidates > 1 then
		local ok, selected = pcall(require("easy-dotnet").try_get_selected_solution)
		if ok and selected and selected.path then
			local selected_path = normalize(selected.path)
			if vim.fs.dirname(selected_path) == root_dir then
				return selected_path
			end
		end
	end
end

local function record_buffer_solution(bufnr)
	local filepath = vim.api.nvim_buf_get_name(bufnr)
	if filepath == "" or not bookbeat_service_path(filepath) then
		return
	end

	for _, client in ipairs(vim.lsp.get_clients({ bufnr = bufnr, name = "easy_dotnet" })) do
		local path = solution_for_client(client)
		if path and path ~= active_solution then
			record_solution(path)
			return
		end
	end
end

vim.api.nvim_create_autocmd({ "LspAttach", "BufEnter" }, {
	group = vim.api.nvim_create_augroup("BookBeatDotnetSolutionVisits", { clear = true }),
	callback = function(args)
		local bufnr = args.buf
		if args.event == "LspAttach" then
			local client = vim.lsp.get_client_by_id(args.data.client_id)
			if not client or client.name ~= "easy_dotnet" then
				return
			end
		end
		record_buffer_solution(bufnr)
	end,
})

vim.api.nvim_create_autocmd("User", {
	pattern = "MiniStarterOpened",
	group = vim.api.nvim_create_augroup("BookBeatDotnetStarterKeys", { clear = true }),
	callback = function()
		local bufnr = vim.api.nvim_get_current_buf()
		if vim.bo[bufnr].filetype ~= "ministarter" then
			return
		end

		for i = 0, math.min(max_recent_solutions, #visit_paths()) - 1 do
			local shortcut = i
			vim.keymap.set("n", tostring(shortcut), function()
				M.open_recent(shortcut + 1)
			end, { buffer = bufnr, desc = "Open recent .NET solution " .. shortcut })
		end
	end,
})

return M
