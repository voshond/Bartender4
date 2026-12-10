--[[
	Copyright (c) 2009-2017, Hendrik "Nevcairiel" Leppkes < h.leppkes at gmail dot com >
	All rights reserved.
]]
--[[ Framed button style: a border and background around a cropped, inset icon ]]
local _, Bartender4 = ...
local LSM = LibStub("LibSharedMedia-3.0")

LSM:Register("border", "Bartender4 Pixel", [[Interface\Buttons\WHITE8X8]])

local ButtonSkin = {}
Bartender4.ButtonSkin = ButtonSkin

-- a media path, nil for LibSharedMedia's empty "None" entries
local function fetchMedia(mediatype, key)
	local file = LSM:Fetch(mediatype, key, true)
	if file == "" then return nil end
	return file
end

-- the button state of every button which was framed once
local states = setmetatable({}, {__mode = "k"})

-- textures drawn over the icon, which follow it inside the border
-- spell alerts, cast animations and autocast art stay on the whole button
local function getIconRegions(button)
	return {
		button.cooldown,
		button.SlotBackground,
		button.Flash,
		button.SpellHighlightTexture,
		button.NewActionTexture,
		button:GetHighlightTexture(),
		button:GetPushedTexture(),
		button:GetCheckedTexture(),
	}
end

-- the modern button states are rounded frames, which do not fit a square border
-- the framed style uses the square textures of the classic buttons instead
local function getStateTextures(button)
	return {
		{ region = button:GetHighlightTexture(), file = [[Interface\Buttons\ButtonHilight-Square]], blendMode = "ADD" },
		{ region = button:GetCheckedTexture(), file = [[Interface\Buttons\CheckButtonHilight]], blendMode = "ADD" },
		{ region = button:GetPushedTexture(), file = [[Interface\Buttons\UI-Quickslot-Depress]], blendMode = "BLEND" },
	}
end

local function saveArt(region)
	return { atlas = region:GetAtlas(), texture = region:GetTexture(), blendMode = region:GetBlendMode() }
end

local function restoreArt(region, saved)
	if saved.atlas then
		region:SetAtlas(saved.atlas)
	else
		region:SetTexture(saved.texture)
		region:SetTexCoord(0, 1, 0, 1)
	end
	region:SetBlendMode(saved.blendMode)
end

local function saveRegion(region)
	local points = {}
	for i = 1, region:GetNumPoints() do
		points[i] = { region:GetPoint(i) }
	end
	return { points = points, width = region:GetWidth(), height = region:GetHeight() }
end

local function restoreRegion(region, saved)
	region:ClearAllPoints()
	if saved.width > 0 and saved.height > 0 then
		region:SetSize(saved.width, saved.height)
	end
	for _, point in ipairs(saved.points) do
		region:SetPoint(unpack(point))
	end
end

-- trims the baked icon edge, then crops the longer side so the artwork fills a non-square icon without stretching
local ICON_TRIM = 0.08
function ButtonSkin.TexCoords(width, height)
	local cropX, cropY = ICON_TRIM, ICON_TRIM
	if width > height then
		cropY = 0.5 - (0.5 - ICON_TRIM) * height / width
	elseif height > width then
		cropX = 0.5 - (0.5 - ICON_TRIM) * width / height
	end
	return cropX, 1 - cropX, cropY, 1 - cropY
end

local function createState(button)
	local state = { regions = {} }

	state.background = button:CreateTexture(nil, "BACKGROUND", nil, -8)

	-- above the cooldown swipe, so the border is never covered
	state.border = CreateFrame("Frame", nil, button, "BackdropTemplate")
	state.border:SetAllPoints(button)

	states[button] = state
	return state
end

local function applyBackground(state, skin)
	local background = state.background
	local file = fetchMedia("background", skin.Background)
	background:SetTexture(file)
	background:SetVertexColor(skin.BackgroundColor.r, skin.BackgroundColor.g, skin.BackgroundColor.b, skin.BackgroundColor.a)
	background:ClearAllPoints()
	background:SetPoint("TOPLEFT", skin.BackgroundInset, -skin.BackgroundInset)
	background:SetPoint("BOTTOMRIGHT", -skin.BackgroundInset, skin.BackgroundInset)
	background:SetShown(file ~= nil)
end

local function applyBorder(state, skin, button)
	local border = state.border
	local file = fetchMedia("border", skin.Border)
	if file then
		border:SetBackdrop({ edgeFile = file, edgeSize = skin.BorderSize })
		border:SetBackdropBorderColor(skin.BorderColor.r, skin.BorderColor.g, skin.BorderColor.b, skin.BorderColor.a)
	else
		border:ClearBackdrop()
	end
	border:SetFrameLevel(button.cooldown:GetFrameLevel() + 1)
	border:Show()
end

-- frames the button at the given size
function ButtonSkin.Apply(button, skin, width, height)
	local state = states[button] or createState(button)

	if not state.active then
		state.width, state.height = button:GetSize()
		state.regions[button.icon] = saveRegion(button.icon)
		for _, region in pairs(getIconRegions(button)) do
			state.regions[region] = saveRegion(region)
		end
		state.art = {}
		for _, art in ipairs(getStateTextures(button)) do
			if art.region then
				state.art[art.region] = saveArt(art.region)
				art.region:SetTexture(art.file)
				art.region:SetTexCoord(0, 1, 0, 1)
				art.region:SetBlendMode(art.blendMode)
			end
		end
		state.active = true
	end

	state.padding = math.min(skin.Padding, (math.min(width, height) - 2) / 2)
	state.iconWidth, state.iconHeight = width - 2 * state.padding, height - 2 * state.padding

	button:SetSize(width, height)
	applyBackground(state, skin)
	applyBorder(state, skin, button)
	ButtonSkin.Refresh(button)
end

-- puts the icon and its overlays back inside the border, after the button library moved them
function ButtonSkin.Refresh(button)
	local state = states[button]
	if not (state and state.active) then return end

	local icon, padding = button.icon, state.padding
	icon:ClearAllPoints()
	icon:SetPoint("TOPLEFT", button, "TOPLEFT", padding, -padding)
	icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -padding, padding)
	icon:SetTexCoord(ButtonSkin.TexCoords(state.iconWidth, state.iconHeight))
	if button.IconMask then
		icon:RemoveMaskTexture(button.IconMask)
	end

	local normal = button:GetNormalTexture()
	if normal then
		normal:SetAlpha(0)
	end

	for _, region in pairs(getIconRegions(button)) do
		region:ClearAllPoints()
		region:SetAllPoints(icon)
	end
end

-- restores the button as it was before it was framed, returns true if it was framed
function ButtonSkin.Remove(button)
	local state = states[button]
	if not (state and state.active) then return false end

	state.active = false
	state.background:Hide()
	state.border:Hide()

	button:SetSize(state.width, state.height)
	for region, saved in pairs(state.art) do
		restoreArt(region, saved)
	end
	for region, saved in pairs(state.regions) do
		restoreRegion(region, saved)
	end
	button.icon:SetTexCoord(0, 1, 0, 1)

	local normal = button:GetNormalTexture()
	if normal then
		normal:SetAlpha(1)
	end

	return true
end

-- the size of the button without the framed style
function ButtonSkin.GetDefaultSize(button)
	local state = states[button]
	if state and state.active then
		return state.width, state.height
	end
	return button:GetSize()
end
