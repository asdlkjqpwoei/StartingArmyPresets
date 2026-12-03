local widgets = {}
local layout_path = "ui/starting_army_presets/"
local template_path = "ui/templates/"

function widgets.fit(component, parent, x, y, width, height, resize_children)
	local w, h = component:Dimensions()
	width, height = math.floor(width), math.floor(height)
	if w ~= width or h ~= height then
		component:SetCanResizeWidth(w ~= width)
		component:SetCanResizeHeight(h ~= height)
		component:Resize(width, height, resize_children == true)
	end

	local px, py = parent:Position()
	local cx, cy = component:Position()
	x, y = math.floor(px + x), math.floor(py + y)
	if cx ~= x or cy ~= y then
		component:MoveTo(x, y)
	end
end

function widgets.resize_image(component, index, width, height)
	component:SetCanResizeCurrentStateImageWidth(index, true)
	component:SetCanResizeCurrentStateImageHeight(index, true)
	component:ResizeCurrentStateImage(index, width, height)
end

function widgets.find(parent, ...)
	local component = parent
	for index = 1, select("#", ...) do
		if not component then
			return nil
		end

		local address = component:Find(select(index, ...), false)
		if not address then
			return nil
		end
		component = UIComponent(address)
	end
	return component
end

function widgets.component(parent, id, template)
	local component = core:get_or_create_component("sap_" .. id, layout_path .. template, parent)
	return component
end

function widgets.box(parent, id, x, y, width, height, interactive)
	local box = widgets.component(parent, id, "container")
	widgets.fit(box, parent, x, y, width, height)
	box:SetInteractive(interactive == true)
	box:SetVisible(true)
	return box
end

function widgets.label(parent, id, value, x, y, width, height, state)
	local label = widgets.component(parent, id, "label")
	label:SetState(state or "NewState")
	widgets.fit(label, parent, x, y, width, height)
	label:SetStateText(tostring(value))
	label:SetVisible(true)
	return label
end

function widgets.button(parent, id, text, x, y, width)
	local button = core:get_or_create_component("sap_" .. id, template_path .. "square_medium_text_button", parent)
	widgets.fit(button, parent, x, y, width, button:Height(), true)

	local caption = widgets.find(button, "button_txt")
	local inset, caption_height = 14, caption:Height()
	widgets.fit(caption, button, inset, (button:Height() - caption_height) / 2, width - 2 * inset, caption_height)

	if caption:GetStateText() ~= text then
		caption:SetText(text, "")
	end

	if not button:Visible() then
		button:SetVisible(true)
	end

	return button
end

function widgets.page_arrow(parent, id, x, y, forward, enabled, visible)
	local template = forward and "cycle_button_arrow_next" or "cycle_button_arrow_previous"
	local button = core:get_or_create_component("sap_" .. id, template_path .. template, parent)
	widgets.fit(button, parent, x, y, button:Dimensions())

	if button:IsDisabled() ~= (not enabled) then
		button:SetDisabled(not enabled)
		button:SetState(enabled and "active" or "inactive")
	end

	if button:Visible() ~= visible then
		button:SetVisible(visible)
	end
end

function widgets.card(parent, id, unit, x, y, width, height, clickable, show_name, unavailable, can_buy)
	local card = widgets.box(parent, id, x, y, width, height, clickable)
	local figure = widgets.component(card, id .. "_art", "art")
	local art_height = height - (show_name and 57 or 21)

	if unit.icon and unit.icon ~= "" then
		if figure:GetImagePath(0) ~= unit.icon then
			figure:SetImagePath(unit.icon, 0, false)
		end

		local natural_w, natural_h = figure:GetImageDimensions(0)
		local ratio = natural_w > 0 and natural_h > 0 and natural_w / natural_h or 0.67
		local art_width = math.min(width - 4, math.floor(art_height * ratio))
		widgets.fit(figure, card, (width - art_width) / 2, 0, art_width, art_height)
		if figure:IsInteractive() ~= (clickable == true) then
			figure:SetInteractive(clickable == true)
		end
		figure:SetVisible(true)
	else
		figure:SetVisible(false)
	end

	local price = unit.cost or unavailable
	widgets.label(card, id .. "_price", price, 0, art_height, width, 21, can_buy == false and "unavailable" or "price")
	if show_name then
		widgets.label(card, id .. "_name", unit.name, 0, art_height + 21, width, 36, "caption")
	end

	return card
end

function widgets.hide_unused(parent, name, first, last)
	for index = first, last do
		local address = parent:Find("sap_" .. name .. index)
		if address then
			UIComponent(address):SetVisible(false)
		end
	end
end

return widgets
