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

--[[
	A button kind says where the artwork of a button is:
	"icon" buttons (action, pet, stance) draw an icon texture with state textures over it
	"art" buttons (micro menu) draw the whole button in their state atlases, or in a portrait
]]
local kinds = {}

kinds.icon = {
	-- icons are whole square textures
	tracksSource = false,
	-- the textures which show the artwork, cropped inside the border
	art = function(button)
		return { button.icon }
	end,
	-- textures drawn over the artwork, which follow it inside the border
	-- spell alerts and cast animations stay on the whole button
	overlays = function(button)
		return {
			button.cooldown,
			button.AutoCastOverlay,
			button.CooldownFlash,
			button.SlotBackground,
			button.Flash,
			button.SpellHighlightTexture,
			button.NewActionTexture,
			button:GetHighlightTexture(),
			button:GetPushedTexture(),
			button:GetCheckedTexture(),
		}
	end,
	-- the frame the border is replacing
	hidden = function(button)
		return { button:GetNormalTexture() }
	end,
	-- the modern button states are rounded frames, which do not fit a square border
	-- the framed style uses the square textures of the classic buttons instead
	states = function(button)
		return {
			{ region = button:GetHighlightTexture(), file = [[Interface\Buttons\ButtonHilight-Square]], blendMode = "ADD" },
			{ region = button:GetCheckedTexture(), file = [[Interface\Buttons\CheckButtonHilight]], blendMode = "ADD" },
			{ region = button:GetPushedTexture(), file = [[Interface\Buttons\UI-Quickslot-Depress]], blendMode = "BLEND" },
		}
	end,
	-- masks which round the artwork, and are taken off inside the border
	masks = function(button)
		return { { texture = button.icon, mask = button.IconMask } }
	end,
	-- button methods which lay out the artwork again
	layouts = {},
}

kinds.art = {
	-- the art is a part of a larger texture, which the button changes with its state
	tracksSource = true,
	-- the highlight and the flash are copies of the symbol, the character button shows a portrait instead
	art = function(button)
		return {
			button:GetNormalTexture(),
			button:GetPushedTexture(),
			button:GetDisabledTexture(),
			button:GetHighlightTexture(),
			button.FlashContent,
			button.Portrait,
		}
	end,
	overlays = function()
		return {}
	end,
	-- the plates behind the symbol, and the latency bar of the game menu, which does not fit a small button
	hidden = function(button)
		return { button.Background, button.PushedBackground, button.Shadow, button.PushedShadow, button.MainMenuBarPerformanceBar }
	end,
	states = function()
		return {}
	end,
	masks = function(button)
		return { { texture = button.Portrait, mask = button.PortraitMask } }
	end,
	layouts = { "SetNormal", "SetPushed" },
}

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

-- the part of a texture which fills the given size without stretching, after trimming each edge by `crop`
-- `aspect` is the width of the texture divided by its height
function ButtonSkin.TexCoords(width, height, crop, aspect)
	local w, h = 1 - 2 * crop, 1 - 2 * crop
	local visible, target = aspect * w / h, width / height
	if visible > target then
		w = w * target / visible
	else
		h = h * visible / target
	end
	return 0.5 - w / 2, 0.5 + w / 2, 0.5 - h / 2, 0.5 + h / 2
end

local FULL_SOURCE = { left = 0, right = 1, top = 0, bottom = 1, aspect = 1 }

-- the part of its texture a region shows, as the button set it
local function readSource(region, aspect)
	local left, top, _, _, _, _, right, bottom = region:GetTexCoord()
	return { left = left, right = right, top = top, bottom = bottom, aspect = aspect, atlas = region:GetAtlas() }
end

local function setTexCoord(state, region, left, right, top, bottom)
	state.cropping = true
	region:SetTexCoord(left, right, top, bottom)
	state.cropping = false
end

-- crops a texture inside the part of its texture the button set
local function cropTexture(region, state)
	local source = state.sources[region]
	local left, right, top, bottom = ButtonSkin.TexCoords(state.iconWidth, state.iconHeight, state.crop, source.aspect)
	local width, height = source.right - source.left, source.bottom - source.top
	setTexCoord(state, region, source.left + left * width, source.left + right * width,
		source.top + top * height, source.top + bottom * height)
end

-- takes the part of its texture the button just set, and crops it
-- setting the atlas a texture already has may keep the cropped coordinates, then the known part is cropped again
local function updateSource(state, region, fromAtlas)
	if not state.active or state.cropping then return end
	local source = state.sources[region]
	if not (fromAtlas and region:GetAtlas() == source.atlas) then
		state.sources[region] = readSource(region, source.aspect)
	end
	cropTexture(region, state)
end

--[[
	Blizzard made the cast animation, the interrupt display and the target reticle for a 45px button with a rounded icon.
	On framed buttons they are fitted to the icon inside the border.
]]
local BLIZZARD_ICON_SIZE = 45
local SQUARE_MASK = [[Interface\Buttons\WHITE8X8]]

-- the parts of the cast effects which are laid out once, nil if the button has none
local function getEffectRegions(button)
	local cast, interrupt = button.SpellCastAnimFrame, button.InterruptDisplay
	if not (cast and interrupt) then return nil end
	return {
		-- frames which cover the icon
		frames = { cast.Fill, cast.EndBurst, interrupt.Base, interrupt.Highlight },
		-- textures which cover their frame
		fills = { cast.Fill.InnerGlowTexture, interrupt.Base.Base },
		-- rounded masks, which become square
		masks = { cast.Fill.FillMask, cast.EndBurst.EndMask, interrupt.Highlight.Mask },
		-- the interrupt sweep, which slides down over the icon
		sweep = interrupt.Highlight.HighlightTexture,
		sweepAnim = interrupt.Highlight.AnimIn.Translation,
	}
end

local function fitCastEffects(button, state)
	local effects = getEffectRegions(button)
	if effects then
		for _, frame in ipairs(effects.frames) do
			frame:ClearAllPoints()
			frame:SetAllPoints(button.icon)
		end
		for _, region in ipairs(effects.fills) do
			region:ClearAllPoints()
			region:SetAllPoints(region:GetParent())
		end
		for _, mask in ipairs(effects.masks) do
			mask:SetTexture(SQUARE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			mask:ClearAllPoints()
			mask:SetAllPoints(mask:GetParent())
		end

		local scaleX, scaleY = state.iconWidth / BLIZZARD_ICON_SIZE, state.iconHeight / BLIZZARD_ICON_SIZE
		local sweep = state.sweep
		effects.sweep:SetSize(sweep.width * scaleX, sweep.height * scaleY)
		effects.sweep:ClearAllPoints()
		effects.sweep:SetPoint("CENTER", sweep.x * scaleX, sweep.y * scaleY)
		effects.sweepAnim:SetOffset(sweep.offsetX * scaleX, sweep.offsetY * scaleY)
	end

	if button.TargetReticleAnimFrame then
		button.TargetReticleAnimFrame:SetScale(math.min(state.iconWidth, state.iconHeight) / BLIZZARD_ICON_SIZE)
	end
end

-- the fill slides across the icon, Blizzard sets its size, start and distance for every cast
local function fitCastFill(button, state)
	if not state.active then return end
	local fill = button.SpellCastAnimFrame.Fill
	local scaleX, scaleY = state.iconWidth / BLIZZARD_ICON_SIZE, state.iconHeight / BLIZZARD_ICON_SIZE

	local width, height = fill.CastFill:GetSize()
	local _, _, _, x = fill.CastFill:GetPoint(1)
	fill.CastFill:SetSize(width * scaleX, height * scaleY)
	fill.CastFill:SetPoint("CENTER", x * scaleX, 0)

	local translation = fill.CastingAnim.CastFillTranslation
	translation:SetOffset(translation:GetOffset() * scaleX, 0)
end

local function saveCastEffects(button, state)
	local effects = getEffectRegions(button)
	if not effects then return end
	for _, list in ipairs({ effects.frames, effects.fills, effects.masks, { effects.sweep } }) do
		for _, region in ipairs(list) do
			state.regions[region] = saveRegion(region)
		end
	end
	state.effectMasks = {}
	for _, mask in ipairs(effects.masks) do
		state.effectMasks[mask] = mask:GetAtlas()
	end

	local _, _, _, x, y = effects.sweep:GetPoint(1)
	local offsetX, offsetY = effects.sweepAnim:GetOffset()
	state.sweep = { width = effects.sweep:GetWidth(), height = effects.sweep:GetHeight(), x = x, y = y, offsetX = offsetX, offsetY = offsetY }
end

local function restoreCastEffects(button, state)
	for mask, atlas in pairs(state.effectMasks or {}) do
		mask:SetAtlas(atlas)
	end
	if state.sweep then
		button.InterruptDisplay.Highlight.AnimIn.Translation:SetOffset(state.sweep.offsetX, state.sweep.offsetY)
	end
	if button.TargetReticleAnimFrame then
		button.TargetReticleAnimFrame:SetScale(1)
	end
end

local function createState(button, kind)
	local state = { kind = kinds[kind], regions = {}, sources = {} }

	state.background = button:CreateTexture(nil, "BACKGROUND", nil, -8)

	-- above the cooldown swipe, so the border is never covered
	state.border = CreateFrame("Frame", nil, button, "BackdropTemplate")
	state.border:SetAllPoints(button)

	-- new texture coordinates or a new atlas show another part of the texture, crop that part
	if state.kind.tracksSource then
		for _, region in pairs(state.kind.art(button)) do
			hooksecurefunc(region, "SetTexCoord", function() updateSource(state, region) end)
			hooksecurefunc(region, "SetAtlas", function() updateSource(state, region, true) end)
		end
		local atlasSetters = {
			SetNormalAtlas = button:GetNormalTexture(),
			SetPushedAtlas = button:GetPushedTexture(),
			SetDisabledAtlas = button:GetDisabledTexture(),
			SetHighlightAtlas = button:GetHighlightTexture(),
		}
		for method, region in pairs(atlasSetters) do
			if button[method] then
				hooksecurefunc(button, method, function() updateSource(state, region, true) end)
			end
		end
	end

	if button.SpellCastAnimFrame then
		hooksecurefunc(button.SpellCastAnimFrame, "SetupAnimAtlases", function() fitCastFill(button, state) end)
	end

	for _, method in ipairs(state.kind.layouts) do
		if button[method] then
			hooksecurefunc(button, method, function() ButtonSkin.Refresh(button) end)
		end
	end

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
	border:SetFrameLevel((button.cooldown or button):GetFrameLevel() + 1)
	border:Show()
end

-- frames the button at the given size, `kind` is a key of the kinds table
function ButtonSkin.Apply(button, skin, width, height, kind)
	local state = states[button] or createState(button, kind)

	if not state.active then
		state.width, state.height = button:GetSize()
		for _, list in ipairs({ state.kind.art(button), state.kind.overlays(button) }) do
			for _, region in pairs(list) do
				state.regions[region] = saveRegion(region)
			end
		end
		for _, region in pairs(state.kind.art(button)) do
			local saved = state.regions[region]
			local aspect = saved.height > 0 and saved.width / saved.height or 1
			state.sources[region] = state.kind.tracksSource and readSource(region, aspect) or FULL_SOURCE
		end
		state.states = {}
		for _, art in ipairs(state.kind.states(button)) do
			if art.region then
				state.states[art.region] = saveArt(art.region)
				art.region:SetTexture(art.file)
				art.region:SetTexCoord(0, 1, 0, 1)
				art.region:SetBlendMode(art.blendMode)
			end
		end
		saveCastEffects(button, state)
		state.active = true
	end

	state.padding = math.min(skin.Padding, (math.min(width, height) - 2) / 2)
	state.iconWidth, state.iconHeight = width - 2 * state.padding, height - 2 * state.padding
	state.crop = skin.Crop

	button:SetSize(width, height)
	applyBackground(state, skin)
	applyBorder(state, skin, button)
	ButtonSkin.Refresh(button)
	fitCastEffects(button, state)
end

-- puts the artwork and its overlays back inside the border, after the button moved or replaced them
function ButtonSkin.Refresh(button)
	local state = states[button]
	if not (state and state.active) then return end

	local padding, first = state.padding, nil
	for _, region in pairs(state.kind.art(button)) do
		region:ClearAllPoints()
		region:SetPoint("TOPLEFT", button, "TOPLEFT", padding, -padding)
		region:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -padding, padding)
		cropTexture(region, state)
		first = first or region
	end
	for _, masked in ipairs(state.kind.masks(button)) do
		if masked.texture and masked.mask then
			masked.texture:RemoveMaskTexture(masked.mask)
		end
	end

	for _, region in pairs(state.kind.hidden(button)) do
		region:SetAlpha(0)
	end

	for _, region in pairs(state.kind.overlays(button)) do
		region:ClearAllPoints()
		region:SetAllPoints(first)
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
	for region, saved in pairs(state.states) do
		restoreArt(region, saved)
	end
	restoreCastEffects(button, state)
	for region, saved in pairs(state.regions) do
		restoreRegion(region, saved)
	end
	for _, region in pairs(state.kind.art(button)) do
		local source = state.sources[region]
		setTexCoord(state, region, source.left, source.right, source.top, source.bottom)
	end

	for _, masked in ipairs(state.kind.masks(button)) do
		if masked.texture and masked.mask then
			masked.texture:AddMaskTexture(masked.mask)
		end
	end

	for _, region in pairs(state.kind.hidden(button)) do
		region:SetAlpha(1)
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
