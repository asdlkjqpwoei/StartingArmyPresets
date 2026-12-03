local presets = require("script.starting_army_presets.presets")
local catalog = require("script.starting_army_presets.catalog")
local ui = require("script.starting_army_presets.widgets")
local localization = require("script.starting_army_presets.text")
local storage = require("script.starting_army_presets.storage")

local text, data, selection, editor
local preset_path, saved_snapshot
local drafts, catalogs = {}, {}
local button_height = 34
local page_arrow_width, page_arrow_height = 49, 45
local detail_path = {
	"right_holder", "tab_lord", "lord_details_panel", "lord_info",
	"tab_details", "holder_lord_details", "list_clip", "list_box"
}

local function saved_units()
	return data.armies[selection.faction] or {}
end

local function load_catalog(faction)
	if not catalogs[faction] then
		local roster, groups = catalog.roster(common.get_context_value, faction, text.other)
		local all = {}
		for _, group in ipairs(groups) do
			for _, unit in ipairs(group.units) do
				all[#all + 1] = unit
			end
		end
		catalogs[faction] = { roster = roster, groups = groups, all = all }
	end
	return catalogs[faction]
end

local function budget_status(army, roster)
	local spent = presets.spent(army, roster)
	local available = spent and tostring(math.max(0, data.budget - spent)) or "-"
	return string.format(text.remaining, available, data.budget)
end

local function draw_preview(parent, army, roster, id, columns, width, height, y, clickable)
	for index, key in ipairs(army) do
		local unit = roster[key] or { name = key }
		local column = (index - 1) % columns
		local row = math.floor((index - 1) / columns)
		ui.card(parent, id .. index, unit, column * width, y + row * height,
			width, height, clickable, false, text.unavailable, roster[key] ~= nil)
	end

	ui.hide_unused(parent, id, #army + 1, presets.max_units)
end

local function draw_strip()
	local army = drafts[selection.faction]
	local roster = {}
	if #army > 0 then
		roster = load_catalog(selection.faction).roster
	end

	local unit_area = selection.units
	local width = unit_area:Width()
	local _, unit_y = unit_area:Position()
	local _, start_y = selection.native_cards:Position()
	local below = math.max(106, start_y - unit_y + selection.native_cards:Height() + 6)
	local columns = math.max(1, math.floor((width - 4) / 48))
	local rows = math.ceil(#army / columns)
	local preview_height = math.max(26, rows * 82)
	local block = ui.box(unit_area, "strip", 0, below, width, 88 + preview_height)

	ui.label(block, "strip_title", text.title, 1, 0, width, 26, "heading")
	ui.label(block, "strip_budget", budget_status(army, roster), 1, 26, width, 24)
	local status = selection.status
	if not status and not presets.equal(army, saved_units()) then
		status = text.draft
	end

	if #army == 0 then
		ui.label(block, "strip_empty", text.empty, 1, 50, width, 22)
	else
		local empty = ui.find(block, "sap_strip_empty")
		if empty then
			empty:SetVisible(false)
		end
	end

	draw_preview(block, army, roster, "strip_card", columns, 48, 82, 50, false)
	local gap = 4
	local button_width = math.floor((width - gap * 2) / 3)
	local buttons_y = 51 + preview_height
	ui.button(block, "open", text.edit, 0, buttons_y, button_width)
	ui.button(block, "strip_save", text.save, button_width + gap, buttons_y, button_width)
	ui.button(block, "strip_clear", text.clear, (button_width + gap) * 2, buttons_y, button_width)

	if status then
		ui.label(block, "strip_status", status, 0, buttons_y + button_height + 1, width, 24)
	else
		local status_label = ui.find(block, "sap_strip_status")
		if status_label then
			status_label:SetVisible(false)
		end
	end

	local total_height = below + buttons_y + button_height + (status and 28 or 5)
	if unit_area:Height() ~= total_height then
		unit_area:SetCanResizeHeight(true)
		unit_area:Resize(width, total_height, false)
		selection.list:Layout()
	end
end

local function page_buttons(parent, id, page, pages, x, y, width)
	local visible = pages > 1
	ui.page_arrow(parent, id .. "_previous", x, y, false, page > 1, visible)
	ui.page_arrow(parent, id .. "_next", x + width - page_arrow_width, y, true, page < pages, visible)

	local number = ui.label(parent, id .. "_page", page .. " / " .. pages,
		x + page_arrow_width, y, width - 2 * page_arrow_width, page_arrow_height, "center")
	number:SetVisible(visible)
end

local function category_column_width(button, groups, panel_width)
	local caption = ui.find(button, "button_txt")
	local widest = caption:TextDimensionsForText("[ " .. text.all .. " ]")
	for _, group in ipairs(groups) do
		local width = caption:TextDimensionsForText("[ " .. group.name .. " ]")
		widest = math.max(widest, width)
	end

	local padding = button:Width() - caption:Width()
	return math.max(162, math.min(math.ceil(widest) + padding + 2, math.floor(panel_width / 3)))
end

local function draw_categories(y, height, width)
	local groups = editor.catalog.groups
	local row_height = button_height + 4
	local rows = math.max(1, math.floor((height - page_arrow_height) / row_height))
	local pages = math.max(1, math.ceil((#groups + 1) / rows))
	editor.group_page = math.min(editor.group_page, pages)

	for index = 1, rows do
		local number = (editor.group_page - 1) * rows + index - 1
		if number <= #groups then
			local name = number == 0 and text.all or groups[number].name
			if number == editor.group then
				name = "[ " .. name .. " ]"
			end
			ui.button(editor.panel, "group_" .. index, name, 18, y + (index - 1) * row_height, width)
		end
	end

	ui.hide_unused(editor.panel, "group_", math.min(rows, #groups + 1 - (editor.group_page - 1) * rows) + 1, editor.category_widgets)
	editor.category_widgets = math.max(editor.category_widgets, rows)
	editor.group_rows = rows
	editor.group_pages = pages
	page_buttons(editor.panel, "category", editor.group_page, pages, 18, y + height - page_arrow_height, width)
end

local function draw_units(army, left, y, height, width)
	local group = editor.catalog.groups[editor.group]
	local units = group and group.units or editor.catalog.all
	local tile_w, tile_h = 101, 145
	local columns = math.max(1, math.floor(width / tile_w))
	local rows = math.max(1, math.floor((height - page_arrow_height - 2) / tile_h))
	local size = columns * rows
	local pages = math.max(1, math.ceil(#units / size))
	editor.page = math.min(editor.page, pages)

	local first = (editor.page - 1) * size
	editor.visible = {}
	for index = 1, math.min(size, #units - first) do
		local unit = units[first + index]
		local x = ((index - 1) % columns) * tile_w
		local yy = math.floor((index - 1) / columns) * tile_h
		local enabled = presets.can_add(army, editor.catalog.roster, data.budget, selection.slots, unit.key)
		ui.card(editor.panel, "buy_" .. index, unit, left + x, y + yy, tile_w - 4, tile_h - 4, true, true, text.unavailable, enabled)
		editor.visible[index] = unit.key
	end

	ui.hide_unused(editor.panel, "buy_", #editor.visible + 1, editor.unit_widgets)
	editor.unit_widgets = math.max(editor.unit_widgets, #editor.visible)
	editor.pages = pages

	local empty = ui.label(editor.panel, "roster_empty", text.empty_roster, left, y, width, 30, "center")
	empty:SetVisible(#units == 0)
	page_buttons(editor.panel, "units", editor.page, pages, left, y + height - page_arrow_height, width)
end

local function draw_editor()
	if not editor then
		return
	end

	local panel = editor.panel
	local w, h = panel:Dimensions()
	local army = drafts[selection.faction]
	local roster = editor.catalog.roster
	ui.label(panel, "editor_title", text.title .. "  /  " .. selection.name, 18, 11, w - 141, 33, "heading")
	ui.button(panel, "close", text.close, w - 110, 11, 92)
	ui.label(panel, "remaining", budget_status(army, roster), 18, 49, w - 375, 28)
	ui.label(panel, "slot_count", string.format(text.slots, #army, selection.slots), 18, 78, w - 375, 24)
	ui.label(panel, "budget_field", text.budget_field, w - 414, 48, 65, 32)
	local budget_button = ui.button(panel, "budget_apply", text.new_budget, w - 172, 47, 154)
	ui.label(panel, "budget_help", text.reset_help, w - 345, 81, 328, 26)

	ui.label(panel, "preview_title", text.preview, 18, 106, 158, 25, "heading")
	ui.label(panel, "instructions", text.instructions, 184, 106, w - 202, 25)
	local preview = ui.box(panel, "editor_preview", 18, 136, w - 36, 77)
	local card_width = math.min(57, math.floor((w - 36) / presets.max_units))
	draw_preview(preview, army, roster, "remove_", presets.max_units, card_width, 77, 0, true)
	local empty = ui.label(preview, "editor_empty", text.empty, 0, 0, w - 36, 36)
	empty:SetVisible(#army == 0)

	if not editor.category_width then
		editor.category_width = category_column_width(budget_button, editor.catalog.groups, w)
	end

	local browse_y = 223
	local browse_h = h - browse_y - 55
	local roster_x = 34 + editor.category_width
	draw_categories(browse_y, browse_h, editor.category_width)
	draw_units(army, roster_x, browse_y, browse_h, w - roster_x - 18)

	local status = selection.status
	if not status and not presets.equal(army, saved_units()) then
		status = text.draft
	end
	ui.label(panel, "editor_status", status or "", 18, h - 44, w - 320, 32)
	ui.button(panel, "editor_save", text.save, w - 288, h - 46, 130)
	ui.button(panel, "editor_clear", text.clear, w - 151, h - 46, 132)
end

local function close_editor()
	if editor then
		editor.shade:SetVisible(false)
		editor = nil
	end
end

local function open_editor()
	if editor or not selection then
		return
	end

	local root = core:get_ui_root()
	local root_w, root_h = root:Dimensions()
	local width = math.min(1170, math.floor(root_w * 0.92))
	local height = math.min(760, math.floor(root_h * 0.94))
	local shade = ui.component(selection.view, "shade", "shade")
	ui.fit(shade, root, 0, 0, root_w, root_h)
	ui.resize_image(shade, 0, root_w, root_h)
	shade:SetVisible(true)
	local panel = core:get_or_create_component("sap_editor_panel", "ui/templates/panel_frame", shade)
	ui.fit(panel, shade, (root_w - width) / 2, (root_h - height) / 2, width, height)

	-- The stock panel frame uses an inset background behind its border.
	local background, top_left = 0, 1
	panel:SetCurrentStateImageDockingPoint(background, top_left)
	panel:SetCurrentStateImageDockOffset(background, 0, 0)
	ui.resize_image(panel, background, width, height)
	panel:SetVisible(true)

	local input = ui.component(panel, "budget_input", "input")
	ui.fit(input, panel, width - 343, 48, 158, 32)
	input:SetStateText("")
	input:SetVisible(true)

	local old_visible = ui.find(panel, "sap_buy_1")
	editor = {
		shade = shade,
		panel = panel,
		input = input,
		catalog = load_catalog(selection.faction),
		group = 0,
		group_page = 1,
		page = 1,
		category_widgets = old_visible and 32 or 0,
		unit_widgets = old_visible and 80 or 0
	}
	selection.status = not saved_snapshot and text.load_failed or nil
	draw_editor()
end

local function refresh()
	draw_strip()
	draw_editor()
end

local function persist(changed)
	if not saved_snapshot then
		return false
	end

	local ok, problem = storage.save(preset_path, changed, saved_snapshot)
	if ok then
		saved_snapshot = presets.encode(changed)
	else
		out("[Starting Army Presets] Could not save presets. " .. problem)
	end
	return ok
end

local function save()
	local army = drafts[selection.faction]
	local roster = load_catalog(selection.faction).roster
	local spent = presets.spent(army, roster)
	if not spent then
		selection.status = text.missing
	elseif spent > data.budget then
		selection.status = text.over_budget
	elseif #army > selection.slots then
		selection.status = text.full
	else
		local previous = data.armies[selection.faction]
		data.armies[selection.faction] = #army > 0 and presets.copy(army) or nil
		if persist(data) then
			selection.status = text.saved
		else
			data.armies[selection.faction] = previous
			selection.status = text.write_failed
		end
	end
	refresh()
end

local function clear()
	local previous = data.armies[selection.faction]
	data.armies[selection.faction] = nil
	if persist(data) then
		drafts[selection.faction] = {}
		selection.status = text.cleared
	else
		data.armies[selection.faction] = previous
		selection.status = text.write_failed
	end
	refresh()
end

local function change_budget()
	local amount = presets.parse_budget(editor.input:GetStateText())
	if not amount then
		selection.status = text.bad_budget
	elseif amount ~= data.budget then
		local changed = { budget = amount, armies = {} }
		if persist(changed) then
			data = changed
			drafts = { [selection.faction] = {} }
			editor.input:SetStateText("")
			selection.status = text.reset_done
		else
			selection.status = text.write_failed
		end
	end
	refresh()
end

local function pick_unit(index)
	local key = editor.visible[index]
	if not key then
		return
	end

	local army = drafts[selection.faction]
	local can_add, error_key = presets.can_add(army, editor.catalog.roster, data.budget, selection.slots, key)
	if can_add then
		army[#army + 1] = key
		selection.status = nil
	else
		selection.status = text[error_key]
	end
	refresh()
end

local function remove_unit(index)
	local army = drafts[selection.faction]
	if army[index] then
		table.remove(army, index)
		selection.status = nil
		refresh()
	end
end

local function pick_group(index)
	local group = (editor.group_page - 1) * editor.group_rows + index - 1
	if group <= #editor.catalog.groups then
		editor.group = group
		editor.page = 1
		draw_editor()
	end
end

local function page_left()
	editor.page = math.max(1, editor.page - 1)
	draw_editor()
end

local function page_right()
	editor.page = math.min(editor.pages, editor.page + 1)
	draw_editor()
end

local function groups_left()
	editor.group_page = math.max(1, editor.group_page - 1)
	draw_editor()
end

local function groups_right()
	editor.group_page = math.min(editor.group_pages, editor.group_page + 1)
	draw_editor()
end

local strip_actions = {
	sap_open = open_editor,
	sap_strip_save = save,
	sap_strip_clear = clear
}

local editor_actions = {
	sap_close = close_editor,
	sap_budget_apply = change_budget,
	sap_editor_save = save,
	sap_editor_clear = clear,
	sap_units_previous = page_left,
	sap_units_next = page_right,
	sap_category_previous = groups_left,
	sap_category_next = groups_right
}

local function is_own_click(context)
	return selection and type(context.string) == "string" and string.sub(context.string, 1, 4) == "sap_"
end

local function on_click(context)
	local id = context.string
	if not editor then
		local action = strip_actions[id]
		if action then
			action()
		end
		return
	end

	local action = editor_actions[id]
	if action then
		action()
		return
	end

	local card_or_button = string.gsub(id, "_art$", "")
	local item, number = string.match(card_or_button, "^sap_(%a+)_(%d+)$")
	local index = tonumber(number)
	if item == "buy" then
		pick_unit(index)
	elseif item == "remove" then
		remove_unit(index)
	elseif item == "group" then
		pick_group(index)
	end
end

local function selected_leader(view)
	local start = ui.find(view, "button_start_parent", "button_start_campaign")
	if start then
		return start:GetContextObject("CcoFrontendFactionLeader")
	end
end

local function sync_selection()
	local view = ui.find(core:get_ui_root(), "campaign_select_new")
	if not view or not view:Visible() then
		if view then
			close_editor()
		else
			editor = nil
		end
		selection = nil
		return
	end

	local list = ui.find(view, unpack(detail_path))
	local units = list and ui.find(list, "units")
	local cards = units and ui.find(units, "start_units")
	if not cards or not cards:VisibleFromRoot() then
		close_editor()
		selection = nil
		return
	end

	local leader = selected_leader(view)
	if not leader then
		return
	end

	local faction = leader:Call("FactionRecordContext.Key")
	if type(faction) ~= "string" or faction == "" then
		return
	end

	local key = leader:Call("FrontendFactionLeaderRecordContext.Key")
	local address = units:Address()
	if selection and selection.key == key and selection.units_address == address then
		return
	end

	if not data then
		local result, problem = storage.load(preset_path, core)
		if result then
			data = result
			saved_snapshot = presets.encode(result)
		else
			data = presets.decode(nil)
			out("[Starting Army Presets] Could not load presets. " .. problem)
		end
	end

	close_editor()
	local reserved = tonumber(leader:Call('UnitList.Filter(UnitRecordContext.UiUnitGroupContext.ParentGroup.Key == "heroes_agents").Size')) or 0
	selection = {
		faction = faction,
		status = not saved_snapshot and text.load_failed or nil,
		name = leader:Call("FactionRecordContext.Name") or faction,
		key = key,
		slots = presets.max_units + 1 - math.max(1, reserved),
		view = view,
		list = list,
		units = units,
		units_address = address,
		native_cards = cards
	}

	if not drafts[faction] then
		drafts[faction] = presets.copy(saved_units())
	end
	draw_strip()
end

local function initialize()
	text = localization.for_language(common.get_context_value("LocLanguage"))
	preset_path = storage.path()

	core:add_listener("StartingArmyPresetsFrontendClick", "ComponentLClickUp", is_own_click, on_click, true)
	core:get_tm():repeat_real_callback(sync_selection, 250, "starting_army_presets_frontend")
end

core:add_ui_created_callback(initialize)
