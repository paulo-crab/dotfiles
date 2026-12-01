require("mini.icons").setup()
require("mini.icons").mock_nvim_web_devicons()
require("mini.extra").setup()
require("mini.visits").setup()
require("mini.sessions").setup()
require("mini.git").setup()
require("mini.diff").setup()

local starter = require("mini.starter")
local mini_config_dir = vim.fs.dirname(debug.getinfo(1, "S").source:sub(2))

local function bookbeat_header()
	return table.concat(vim.fn.readfile(vim.fs.joinpath(mini_config_dir, "bookbeat_ascii.txt")), "\n")
end

local bookbeat_glyph_highlights = {
	["?"] = "MiniStarterBookBeatBackground",
	["$"] = "MiniStarterBookBeatLogo",
	B = "MiniStarterBookBeatLogo",
	["#"] = "MiniStarterBookBeatLogo",
	["&"] = "MiniStarterBookBeatLogo",
	W = "MiniStarterBookBeatLogo",
	X = "MiniStarterBookBeatLogo",
	["%"] = "MiniStarterBookBeatLogo",
	["0"] = "MiniStarterBookBeatPurpleDark",
	C = "MiniStarterBookBeatPurpleDark",
	Q = "MiniStarterBookBeatPurpleDark",
	m = "MiniStarterBookBeatPurpleDark",
	z = "MiniStarterBookBeatPurpleDark",
	x = "MiniStarterBookBeatPurpleDark",
	["*"] = "MiniStarterBookBeatPurple",
	k = "MiniStarterBookBeatPurple",
	n = "MiniStarterBookBeatPurple",
	u = "MiniStarterBookBeatPurple",
	t = "MiniStarterBookBeatPurple",
	j = "MiniStarterBookBeatPurple",
	["["] = "MiniStarterBookBeatPurpleLight",
	["]"] = "MiniStarterBookBeatPurpleLight",
	["("] = "MiniStarterBookBeatPurpleLight",
	[")"] = "MiniStarterBookBeatPurpleLight",
	["/"] = "MiniStarterBookBeatPurpleLight",
	["|"] = "MiniStarterBookBeatPurpleLight",
	["}"] = "MiniStarterBookBeatPurpleLight",
}

local function colorize_bookbeat_header(content)
	for line_index, line in ipairs(content) do
		local units = {}
		for _, unit in ipairs(line) do
			if unit.type ~= "header" then
				table.insert(units, unit)
			else
				local text, pos = unit.string, 1
				while pos <= #text do
					local group = bookbeat_glyph_highlights[text:sub(pos, pos)] or "MiniStarterBookBeatPurple"
					local start = pos
					while pos <= #text and (bookbeat_glyph_highlights[text:sub(pos, pos)] or "MiniStarterBookBeatPurple") == group do
						pos = pos + 1
					end
					local segment = vim.deepcopy(unit)
					segment.string = text:sub(start, pos - 1)
					segment.hl = group
					table.insert(units, segment)
				end
			end
		end
		content[line_index] = units
	end
	return content
end

local function apply_starter_highlights()
	-- Keep the logo glyphs bright against the dark starter background.
	vim.api.nvim_set_hl(0, "MiniStarterHeader", { fg = "#000000", bg = "NONE" })
	vim.api.nvim_set_hl(0, "MiniStarterBookBeatBackground", { fg = "#B69AF7", bg = "NONE" })
	vim.api.nvim_set_hl(0, "MiniStarterBookBeatLogo", { fg = "#FFFFFF", ctermfg = 15, bg = "NONE" })
	vim.api.nvim_set_hl(0, "MiniStarterBookBeatPurpleDark", { fg = "#8869C9", bg = "NONE" })
	vim.api.nvim_set_hl(0, "MiniStarterBookBeatPurple", { fg = "#A487E8", bg = "NONE" })
	vim.api.nvim_set_hl(0, "MiniStarterBookBeatPurpleLight", { fg = "#D1C2F3", bg = "NONE" })
	vim.api.nvim_set_hl(0, "MiniStarterSection", { fg = "#FFD500", bold = true })
	vim.api.nvim_set_hl(0, "MiniStarterItemBullet", { fg = "#B69AF7" })
	vim.api.nvim_set_hl(0, "MiniStarterShortcut", { fg = "#B69AF7", bold = true })
end

local starter_highlights = vim.api.nvim_create_augroup("ConfigMiniStarterHighlights", { clear = true })

local function open_last_session()
	local name = MiniSessions.get_latest()
	if not name then
		vim.notify("No saved Neovim sessions yet", vim.log.levels.INFO)
		return
	end
	MiniSessions.read(name)
end

local function starter_item(name, shortcut, icon, action)
	return {
		name = name,
		shortcut = shortcut,
		icon = icon,
		action = action,
		section = "",
	}
end

local starter_items = {
	starter_item("New file", "SPC en", "󰈔", function()
		vim.cmd.enew()
	end),
	starter_item("Find file", "SPC ff", "", function()
		require("fff").find_files()
	end),
	starter_item("Recently opened files", "SPC fh", "", function()
		require("mini.extra").pickers.oldfiles()
	end),
	starter_item("Frequency / MRU", "SPC fv", "", function()
		require("mini.extra").pickers.visit_paths()
	end),
	starter_item("Find word", "SPC fg", "󰍉", function()
		require("fff").live_grep()
	end),
	starter_item("Jump to bookmarks", "SPC fj", "", function()
		require("mini.extra").pickers.marks({ scope = "global" })
	end),
	starter_item("Open last session", "SPC sl", "󰋚", open_last_session),
}

local function add_starter_icons_and_shortcuts(content)
	local separator_before = {}
	local separator_after = {}
	local previous_section
	for line_index, line in ipairs(content) do
		local unit = line[1]
		if unit.type == "section" then
			previous_section = nil
			if unit.string == "BookBeat .NET Solutions" then
				separator_after[line_index] = true
			end
		elseif unit.type == "item" then
			if (unit.item.section == "" and unit.item.section == previous_section)
				or (unit.item.name == "Browse all solutions" and previous_section == "BookBeat .NET Solutions")
			then
				separator_before[line_index] = true
			end
			previous_section = unit.item.section
		end
	end

	local name_width, shortcut_width = 30, 0
	for _, line in ipairs(content) do
		local unit = line[1]
		local item = unit.type == "item" and unit.item or nil
		if item and item.shortcut then
			name_width = math.max(name_width, vim.fn.strdisplaywidth(item.name))
			shortcut_width = math.max(shortcut_width, vim.fn.strdisplaywidth(item.shortcut))
		end
	end

	for line_index = #content, 1, -1 do
		local line = content[line_index]
		for i = #line, 1, -1 do
			local unit = line[i]
			local item = unit.type == "item" and unit.item or nil
			if item and item.shortcut then
				local name_padding = string.rep(" ", name_width - vim.fn.strdisplaywidth(item.name) + 1)
				local shortcut_padding = string.rep(" ", shortcut_width - vim.fn.strdisplaywidth(item.shortcut))
				unit.string = item.name .. name_padding
				table.insert(line, i + 1, {
					type = "footer",
					string = shortcut_padding .. item.shortcut,
					hl = "MiniStarterShortcut",
				})
				table.insert(line, i, { type = "item_bullet", string = item.icon .. "  ", hl = "MiniStarterItemBullet" })
			end
		end
		if separator_before[line_index] then
			table.insert(content, line_index, { { type = "empty", string = "" } })
		end
		if separator_after[line_index] then
			table.insert(content, line_index + 1, { { type = "empty", string = "" } })
		end
	end
	return content
end

local function center_menu_under_logo(content)
	local logo_width = 0
	for _, line in ipairs(content) do
		if line[1] and line[1].type == "header" then
			logo_width = math.max(logo_width, vim.fn.strdisplaywidth(starter.content_to_lines({ line })[1]))
		end
	end

	for _, line in ipairs(content) do
		local is_menu_line = false
		for _, unit in ipairs(line) do
			if unit.type == "item" or unit.type == "section" then
				is_menu_line = true
				break
			end
		end
		if is_menu_line then
			local width = vim.fn.strdisplaywidth(starter.content_to_lines({ line })[1])
			local padding = math.max(math.floor((logo_width - width) / 2), 0)
			if padding > 0 then
				table.insert(line, 1, { type = "empty", string = string.rep(" ", padding) })
			end
		end
	end
	return content
end

starter.setup({
	evaluate_single = false,
	items = {
		starter_items,
		function()
			return require("config.dotnet_solutions").starter_items()
		end,
	},
	header = bookbeat_header,
	footer = "",
	content_hooks = {
		colorize_bookbeat_header,
		add_starter_icons_and_shortcuts,
		center_menu_under_logo,
		starter.gen_hook.aligning("center", "center"),
	},
})

vim.api.nvim_create_autocmd("ColorScheme", {
	group = starter_highlights,
	callback = function()
		vim.schedule(apply_starter_highlights)
	end,
})
apply_starter_highlights()

local MiniAnimate = require("mini.animate")
MiniAnimate.setup({
	cursor = {
		enable = true,
		timing = MiniAnimate.gen_timing.linear({ duration = 100, unit = "total" }),
	},
	scroll = {
		enable = false,
	},
	resize = { enable = false },
	open = { enable = false },
	close = { enable = false },
})
