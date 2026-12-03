package.path = "src/?.lua;" .. package.path
unpack = unpack or table.unpack

local localization = require("script.starting_army_presets.text")
local presets = require("script.starting_army_presets.presets")
local language = arg[1] or "CN"
local text = localization.for_language(language)
local expected = {
	CN = { title = "自定义初始部队", edit = "编辑部队" },
	ZH = { title = "自訂初始部隊", edit = "編輯部隊" }
}
local english = localization.for_language("en")
local captions = expected[language] or { title = "Custom Starting Army", edit = "Edit Army" }

for key in pairs(english) do
	assert(type(text[key]) == "string" and text[key] ~= "", key)
end

assert(localization.for_language(" zh-Hans-CN ") == localization.for_language("CN"))
assert(localization.for_language(" zh-Hant-HK ") == localization.for_language("ZH"))
assert(localization.for_language(false) == english)
assert(localization.for_language(nil) == english)

local component = {}
component.__index = component

local function new_component(parent, id, width, height)
	local item = setmetatable({
		parent = parent,
		children = {},
		width = width or 400,
		height = height or 100,
		x = 0,
		y = 0,
		visible = true
	}, component)
	if parent then
		parent.children[id] = item
	end
	return item
end

function UIComponent(item)
	return item
end

function component:Find(id)
	return self.children[id]
end

function component:Address()
	return self
end

function component:Visible()
	return self.visible
end

function component:VisibleFromRoot()
	return self.visible and (not self.parent or self.parent:VisibleFromRoot())
end

function component:SetVisible(visible)
	self.visible = visible
end

function component:Position()
	return self.x, self.y
end

function component:MoveTo(x, y)
	self.x, self.y = x, y
end

function component:Dimensions()
	return self.width, self.height
end

function component:Width()
	return self.width
end

function component:Height()
	return self.height
end

function component:Resize(width, height, resize_children)
	self.width, self.height = width, height
	self.resized_children = resize_children == true
end

function component:SetCurrentStateImageDockingPoint(index, point)
	self.background_dock = { index, point }
end

function component:SetCurrentStateImageDockOffset(index, x, y)
	self.background_offset = { index, x, y }
end

function component:ResizeCurrentStateImage(index, width, height)
	self.image_sizes = self.image_sizes or {}
	self.image_sizes[index] = { width, height }
end

function component:SetDisabled(disabled)
	self.disabled = disabled
end

function component:IsDisabled()
	return self.disabled == true
end

function component:SetState(state)
	self.state = state
end

function component:SetInteractive(interactive)
	self.interactive = interactive
end

function component:IsInteractive()
	return self.interactive == true
end

function component:SetImagePath(path)
	self.image_path = path
end

function component:GetImagePath()
	return self.image_path
end

function component:GetImageDimensions()
	return 60, 130
end

function component:SetStateText(value)
	self.text = value
end

function component:GetStateText()
	return self.text
end

function component:TextDimensionsForText(value)
	return #value * 7, 16
end

local function ignore()
end

component.Layout = ignore
component.SetCanResizeWidth = ignore
component.SetCanResizeHeight = ignore
component.SetCanResizeCurrentStateImageWidth = ignore
component.SetCanResizeCurrentStateImageHeight = ignore
component.SetText = component.SetStateText

local root = new_component(nil, "root", 2560, 1440)
local view = new_component(root, "campaign_select_new")
local list = view
for _, id in ipairs({
	"right_holder", "tab_lord", "lord_details_panel", "lord_info",
	"tab_details", "holder_lord_details", "list_clip", "list_box"
}) do
	list = new_component(list, id)
end

local units = new_component(list, "units")
local stock_cards = new_component(units, "start_units", 400, 90)
stock_cards:MoveTo(0, 30)
local start = new_component(new_component(view, "button_start_parent"), "button_start_campaign")
local faction
local leader = {}

function leader:Call(expression)
	if expression == "FactionRecordContext.Key" or expression == "FactionRecordContext.Name"
		or expression == "FrontendFactionLeaderRecordContext.Key" then
		return faction
	end
	return 0
end

function start:GetContextObject(kind)
	assert(kind == "CcoFrontendFactionLeader")
	if faction then
		return leader
	end
end

local function roster(_, faction_key)
	local low = { key = faction_key .. "_low", name = "Basic", cost = 375, icon = "ui/units/icons/test.png" }
	local high = { key = faction_key .. "_high", name = "Elite", cost = 8000 }
	local groups = { { name = "Infantry", units = { low, high } } }
	if faction_key == "paged" then
		for index = 2, 13 do
			groups[index] = { name = "Group " .. index, units = { low, high, low } }
		end
		groups[2].name = "Missile Cavalry and Chariots"
	end

	return { [low.key] = low, [high.key] = high }, groups
end

package.loaded["script.starting_army_presets.catalog"] = { roster = roster }

local stored, on_init, sync, accepts_click, on_click
local timer = {}
local storage = {}
local test_path = "frontend-presets"

function storage.path()
	return test_path
end

function storage.load(path, registry)
	assert(path == test_path and registry == core)
	return presets.decode(stored)
end

function storage.save(path, data, expected)
	assert(path == test_path and expected == presets.encode(presets.decode(stored)))
	stored = presets.encode(data)
	return true
end

package.loaded["script.starting_army_presets.storage"] = storage

function timer:repeat_real_callback(callback, _, name)
	assert(name == "starting_army_presets_frontend")
	sync = callback
end

local function get_context_value(expression)
	assert(expression == "LocLanguage")
	return language
end

core = {}
common = { get_context_value = get_context_value }

function core:add_ui_created_callback(callback)
	on_init = callback
end

function core:add_listener(_, event, accepts, handler)
	assert(event == "ComponentLClickUp")
	accepts_click, on_click = accepts, handler
end

function core:get_ui_root()
	return root
end

function core:get_tm()
	return timer
end

local native_templates = {
	["ui/templates/panel_frame"] = { 418, 530 },
	["ui/templates/square_medium_text_button"] = { 340, 34 },
	["ui/templates/cycle_button_arrow_previous"] = { 49, 45 },
	["ui/templates/cycle_button_arrow_next"] = { 49, 45 }
}

function core:get_or_create_component(id, layout, parent)
	local existing = parent.children[id]
	if existing then
		assert(existing.layout == layout)
		return existing
	end

	local native_size = native_templates[layout]
	if not native_size then
		local file = assert(io.open("src/" .. layout .. ".twui.xml", "rb"), layout)
		file:close()
	end

	local item = new_component(parent, id, native_size and native_size[1], native_size and native_size[2])
	item.layout = layout
	if layout == "ui/templates/square_medium_text_button" then
		new_component(item, "button_txt", 287, 30)
	end

	return item
end

local function click(id, parent)
	local item = assert(parent:Find(id), id)
	assert(item:VisibleFromRoot())
	assert(not item:IsDisabled())
	local context = { string = id, component = item }
	assert(accepts_click(context))
	on_click(context)
end

local function budget_label(parent, id, remaining, total)
	assert(parent:Find(id).text == string.format(text.remaining, tostring(remaining), total))
end

dofile("src/script/frontend/mod/starting_army_presets_frontend.lua")
on_init()
sync()
assert(units:Find("sap_strip") == nil)

faction = "first"
sync()
local strip = assert(units:Find("sap_strip"))
assert(strip.y >= stock_cards.y + stock_cards.height)
budget_label(strip, "sap_strip_budget", 8000, 8000)
local open = assert(strip:Find("sap_open"))
assert(open.layout == "ui/templates/square_medium_text_button" and open:Height() == 34)
assert(strip:Find("sap_strip_title"):GetStateText() == captions.title)
assert(open.resized_children and open:Find("button_txt"):GetStateText() == captions.edit)
open:SetState("hover")
click("sap_open", strip)
local shade = assert(view:Find("sap_shade"))
local panel = assert(shade:Find("sap_editor_panel"))
assert(panel:VisibleFromRoot())
assert(panel.background_dock[1] == 0 and panel.background_dock[2] == 1)
assert(panel.background_offset[2] == 0 and panel.background_offset[3] == 0)
assert(panel.image_sizes[0][1] == panel:Width() and panel.image_sizes[0][2] == panel:Height())
assert(panel:Find("sap_budget_input"):GetStateText() == "")
assert(panel:Find("sap_editor_title"):GetStateText() == captions.title .. "  /  " .. faction)
assert(panel:Find("sap_budget_help"):GetStateText() == text.reset_help)
local buy = assert(panel:Find("sap_buy_1"))
assert(buy:Find("sap_buy_1_art").interactive)
click("sap_buy_1_art", buy)
assert(not strip:Find("sap_strip_card1"):Find("sap_strip_card1_art").interactive)
assert(open.state == "hover")
budget_label(panel, "sap_remaining", 7625, 8000)
click("sap_buy_2", panel)
budget_label(panel, "sap_remaining", 7625, 8000)
assert(panel:Find("sap_editor_status").text == text.over_budget)
local preview = assert(panel:Find("sap_editor_preview"))
click("sap_remove_1_art", assert(preview:Find("sap_remove_1")))
budget_label(panel, "sap_remaining", 8000, 8000)
click("sap_buy_2", panel)
click("sap_editor_save", panel)
assert(storage.load(test_path, core).armies.first[1] == "first_high")

faction = "second"
sync()
assert(not shade:Visible())
budget_label(strip, "sap_strip_budget", 8000, 8000)
click("sap_open", strip)
click("sap_buy_1", panel)
click("sap_editor_save", panel)
local armies = storage.load(test_path, core).armies
assert(armies.first[1] == "first_high" and armies.second[1] == "second_low")
click("sap_editor_clear", panel)
assert(storage.load(test_path, core).armies.second == nil and storage.load(test_path, core).armies.first[1] == "first_high")

panel:Find("sap_budget_input"):SetStateText("350")
click("sap_budget_apply", panel)
budget_label(panel, "sap_remaining", 350, 350)
assert(next(storage.load(test_path, core).armies) == nil)
click("sap_buy_1", panel)
budget_label(panel, "sap_remaining", 350, 350)

faction = "paged"
sync()
click("sap_open", strip)
local long_group = assert(panel:Find("sap_group_3"))
local long_caption = assert(long_group:Find("button_txt"))
assert(long_caption:Width() >= long_caption:TextDimensionsForText("[ Missile Cavalry and Chariots ]"))
assert(panel:Find("sap_buy_1").x > long_group.x + long_group:Width())
local previous = assert(panel:Find("sap_units_previous"))
local following = assert(panel:Find("sap_units_next"))
assert(previous.layout == "ui/templates/cycle_button_arrow_previous")
assert(following.layout == "ui/templates/cycle_button_arrow_next")
assert(previous.state == "inactive" and previous:IsDisabled() and previous:Visible())
assert(previous:Height() == 45 and following:Width() == 49)
following:SetState("hover")
click("sap_units_next", panel)
assert(panel:Find("sap_units_page"):GetStateText() == "2 / 2")
assert(previous.state == "active" and not previous:IsDisabled())
assert(following.state == "inactive" and following:IsDisabled())
click("sap_units_previous", panel)
assert(panel:Find("sap_units_page"):GetStateText() == "1 / 2")
click("sap_category_next", panel)
assert(panel:Find("sap_category_page"):GetStateText() == "2 / 2")
click("sap_group_1", panel)
assert(not previous:Visible() and not following:Visible())

click("sap_close", panel)
root:Resize(1024, 768)
click("sap_open", strip)
assert(panel:Width() < 1170 and panel:Height() < 760)
assert(panel.image_sizes[0][1] == panel:Width() and panel.image_sizes[0][2] == panel:Height())

stock_cards:SetVisible(false)
sync()
assert(not panel:VisibleFromRoot())
