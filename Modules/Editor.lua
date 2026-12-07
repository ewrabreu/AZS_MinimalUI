local _, NS = ...
if type(NS) ~= "table" then NS = _G.AZS_MinimalUI_NS end
local floor, max, min, fmt, upper = math.floor, math.max, math.min, string.format, string.upper
local pairs, type = pairs, type
local Clamp, ApplyFlat, L = NS.Clamp, NS.ApplyFlatBackdrop, NS.L
local FONTS, BOX_ORDER = NS.FONTS, NS.BOX_ORDER

local THEME = {
	winBg      = { 0.045, 0.038, 0.030, 0.97 }, winBorder  = { 0.56, 0.44, 0.18, 0.95 },
	sideBg     = { 0.032, 0.026, 0.020, 0.98 }, bodyBg     = { 0.062, 0.052, 0.040, 0.95 },
	cardBg     = { 0.088, 0.074, 0.056, 0.92 }, cardBorder = { 0.32, 0.26, 0.16, 0.85 },
	divider    = { 0.30, 0.24, 0.14, 0.80 },
	activeBg   = { 0.24, 0.18, 0.05, 0.96 },    activeBorder = { 0.96, 0.78, 0.24, 1.00 },
	teal = { 0.96, 0.78, 0.24 }, gold = { 1.00, 0.82, 0.26 }, crimson = { 0.95, 0.30, 0.34 },
}
local function CopyRGBA(dst, src)
	if dst and src then dst[1], dst[2], dst[3], dst[4] = src[1], src[2], src[3], src[4] end
end
local function SyncEditorThemeTable(th)
	if not (th and th.editor) then return end
	local e = th.editor
	CopyRGBA(THEME.winBg, e.winBg); CopyRGBA(THEME.winBorder, e.winBorder)
	CopyRGBA(THEME.sideBg, e.sideBg); CopyRGBA(THEME.bodyBg, e.bodyBg)
	CopyRGBA(THEME.cardBg, e.cardBg); CopyRGBA(THEME.cardBorder, e.cardBorder)
	CopyRGBA(THEME.divider, e.divider)
	CopyRGBA(THEME.activeBg, e.activeBg); CopyRGBA(THEME.activeBorder, e.activeBorder)
	if th.colors and th.colors.accent then CopyRGBA(THEME.teal, th.colors.accent) end
end
local BTN_STYLES = {
	teal = { bg = { 0.04, 0.19, 0.18, 0.94 }, bd = { 0.00, 0.80, 0.68, 0.85 } },
	gold = { bg = { 0.20, 0.15, 0.04, 0.92 }, bd = { 0.82, 0.64, 0.22, 0.85 } },
	red  = { bg = { 0.22, 0.06, 0.08, 0.92 }, bd = { 0.88, 0.28, 0.32, 0.85 } },
	cyan = { bg = { 0.04, 0.18, 0.22, 0.94 }, bd = { 0.16, 0.82, 0.92, 0.88 } },
}
local MODE_META = {
	minimal  = { label = "Minimal",  bg = { 0.05, 0.26, 0.23, 0.98 }, br = { 0.00, 0.92, 0.78, 1.0 }, txt = { 0.85, 1.00, 0.96 }, barCol = THEME.teal },
	original = { label = "Original", bg = { 0.28, 0.20, 0.04, 0.98 }, br = { 1.00, 0.80, 0.24, 1.0 }, txt = { 1.00, 0.93, 0.62 }, barCol = THEME.gold },
	off      = { label = "Both OFF", bg = { 0.26, 0.07, 0.09, 0.98 }, br = { 0.95, 0.30, 0.34, 1.0 }, txt = { 1.00, 0.68, 0.70 }, barCol = THEME.crimson },
}

local EditorUI = { selectedBoxIdx = 0, activePage = 1, built = false, refreshables = {}, navButtons = {}, pageWrappers = {}, themeParts = {}, sectionLabels = {}, scrollThumbs = {} }

local AlignGrid = CreateFrame("Frame", "AZS_MinUI_AlignGrid", UIParent)
AlignGrid._azsMinUI = true
AlignGrid:SetAllPoints(UIParent)
AlignGrid:SetFrameStrata("BACKGROUND")
AlignGrid:EnableMouse(false)
AlignGrid:Hide()

local function BuildAlignGrid()
	if AlignGrid.built then return end
	AlignGrid.built = true
	local sw, sh = max(1024, floor(UIParent:GetWidth() or 1280)), max(768, floor(UIParent:GetHeight() or 720))
	local blank = NS.OwnMedia("blank")
	for offset = 64, floor(sw / 2), 64 do
		for sign = -1, 1, 2 do
			local line = AlignGrid:CreateTexture(nil, "BACKGROUND")
			line:SetTexture(blank); line:SetVertexColor(0.25, 0.88, 0.78, 0.11); line:SetWidth(1)
			line:SetPoint("TOP", AlignGrid, "TOP", sign * offset, 0)
			line:SetPoint("BOTTOM", AlignGrid, "BOTTOM", sign * offset, 0)
		end
	end
	for offset = 64, floor(sh / 2), 64 do
		for sign = -1, 1, 2 do
			local line = AlignGrid:CreateTexture(nil, "BACKGROUND")
			line:SetTexture(blank); line:SetVertexColor(0.25, 0.88, 0.78, 0.11); line:SetHeight(1)
			line:SetPoint("LEFT", AlignGrid, "LEFT", 0, sign * offset)
			line:SetPoint("RIGHT", AlignGrid, "RIGHT", 0, sign * offset)
		end
	end
	local cx = AlignGrid:CreateTexture(nil, "ARTWORK")
	cx:SetTexture(blank); cx:SetVertexColor(1.0, 0.82, 0.25, 0.34); cx:SetWidth(2)
	cx:SetPoint("TOP", AlignGrid, "TOP", 0, 0); cx:SetPoint("BOTTOM", AlignGrid, "BOTTOM", 0, 0)
	local cy = AlignGrid:CreateTexture(nil, "ARTWORK")
	cy:SetTexture(blank); cy:SetVertexColor(1.0, 0.82, 0.25, 0.34); cy:SetHeight(2)
	cy:SetPoint("LEFT", AlignGrid, "LEFT", 0, 0); cy:SetPoint("RIGHT", AlignGrid, "RIGHT", 0, 0)
end

local function UpdateAlignGridVisibility()
	if NS.DB and (not NS.DB.locked) and NS.DB.showGrid then BuildAlignGrid(); AlignGrid:Show() else AlignGrid:Hide() end
end

local function RefreshAllOverlays()
	local DB = NS.DB
	if not DB then return end
	local selKey = (EditorUI.selectedBoxIdx > 0 and BOX_ORDER[EditorUI.selectedBoxIdx]) and BOX_ORDER[EditorUI.selectedBoxIdx].key or nil
	for key, ov in pairs(NS.DragOverlays) do
		local cfg = DB.boxes and DB.boxes[key]
		local isSel, isHid = (selKey == key), NS.IsBoxHidden(key)
		if isHid then
			ov:SetBackdropColor(0.36, 0.08, 0.10, 0.50); ov:SetBackdropBorderColor(1.0, 0.32, 0.35, 0.95); ov.eyeBtn.txt:SetText("|cffff5555X|r")
		elseif isSel then
			ov:SetBackdropColor(0.34, 0.24, 0.05, 0.54); ov:SetBackdropBorderColor(1.0, 0.84, 0.28, 1.0); ov.eyeBtn.txt:SetText("|cff44ff88V|r")
		else
			ov:SetBackdropColor(0.0, 0.32, 0.30, 0.44); ov:SetBackdropBorderColor(0.0, 0.92, 0.78, 0.90); ov.eyeBtn.txt:SetText("|cff44ff88V|r")
		end
		local meta = (key == "Compass" and DB.compass) and fmt("Radius %dpx", DB.compass.radius or 152)
			or (cfg and fmt("%.0f%%  (%d, %d)", (cfg.scale or 1.0) * 100, cfg.x or 0, cfg.y or 0)) or ""
		local modKey = NS.BOX_TO_MODULE and NS.BOX_TO_MODULE[key]
		local modeTag = ""
		if modKey then
			local m = NS.GetModuleMode(modKey)
			if m == "original" then modeTag = " |cffffcc44[ORIGINAL]|r" elseif m == "off" or isHid then modeTag = " |cffff6666[OFF]|r" end
		elseif isHid then
			modeTag = " |cffff6666[HIDDEN]|r"
		end
		local titleCol = isSel and "|cffffea89" or "|cff00ffcc"
		if cfg and (cfg.height or 40) < 50 then
			ov.lbl:SetText(fmt("%s%s|r%s  |cffdddddd%s|r", titleCol, ov.boxTitle, modeTag, meta))
		else
			ov.lbl:SetText(fmt("%s%s|r%s\n|cffdddddd%s|r\n|cffaaaaaaCorner ↘ or Scroll to scale|r", titleCol, ov.boxTitle, modeTag, meta))
		end
	end
end

local function RefreshEditorControls()
	if not (NS.DB and EditorUI.built) then return end
	local list = EditorUI.refreshables
	for i = 1, #list do list[i]() end
end

function NS.SetUnlockState(unlocked)
	if not NS.DB then NS.InitializeDB() end
	NS.DB.locked = not unlocked
	for key, ov in pairs(NS.DragOverlays) do
		if unlocked then NS.MovableFrames[key]:Show(); ov:Show()
		else ov:Hide(); NS.RestoreBoxLayout(key, NS.MovableFrames[key]) end
	end
	UpdateAlignGridVisibility()
	RefreshAllOverlays()
	if NS.UpdateMinimalHUD then NS.UpdateMinimalHUD() end
	RefreshEditorControls()
end

local function OnBtnEnter(self)
	if self._hoverBorder then self:SetBackdropBorderColor(self._hoverBorder[1], self._hoverBorder[2], self._hoverBorder[3], 1.0)
	elseif not self._isActive then self:SetBackdropBorderColor(0.40, 0.48, 0.62, 0.95) end
end
local function OnBtnLeave(self)
	local rb = self._restBorder
	if rb then self:SetBackdropBorderColor(rb[1], rb[2], rb[3], rb[4] or 0.85) end
end
local function AttachHoverTint(btn) btn:SetScript("OnEnter", OnBtnEnter); btn:SetScript("OnLeave", OnBtnLeave) end
local function SetFlatBorder(f, r, g, b, a)
	a = a or 0.85
	local rb = f._restBorder
	if rb then rb[1], rb[2], rb[3], rb[4] = r, g, b, a else f._restBorder = { r, g, b, a } end
	f:SetBackdropBorderColor(r, g, b, a)
end
local function ApplyCardPanel(f, bg, bd)
	ApplyFlat(f, bg or THEME.cardBg, bd or THEME.cardBorder)
end

local EditorFrame = CreateFrame("Frame", "AZS_MinUI_Editor", UIParent)
EditorFrame._azsMinUI = true
EditorFrame:SetSize(724, 512)
EditorFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 18)
EditorFrame:SetFrameStrata("DIALOG")
EditorFrame:SetMovable(true)
EditorFrame:SetClampedToScreen(true)
EditorFrame:EnableMouse(true)
EditorFrame:RegisterForDrag("LeftButton")
EditorFrame:SetScript("OnDragStart", EditorFrame.StartMoving)
EditorFrame:SetScript("OnDragStop", EditorFrame.StopMovingOrSizing)
ApplyCardPanel(EditorFrame, THEME.winBg, THEME.winBorder)
EditorFrame:Hide()

if type(_G.UISpecialFrames) == "table" then
	local found = false
	for i = 1, #_G.UISpecialFrames do if _G.UISpecialFrames[i] == "AZS_MinUI_Editor" then found = true; break end end
	if not found then _G.UISpecialFrames[#_G.UISpecialFrames + 1] = "AZS_MinUI_Editor" end
end

local function ResetEntireUI()
	NS.ResetAllToDefaults()
	if NS.Modules.PlayerHUD then NS.Modules.PlayerHUD.ResetCache() end
	EditorUI.selectedBoxIdx = 0
	NS.SetUnlockState(false)
	NS.RefreshAllLayouts()
	NS.SuppressNativeAndBlizzardUI()
end

local SelectEditorPage, EnsureEditorBuilt

local NAV_PAGES = {
	{ id = 1, section = "MANAGEMENT", label = "Modules", title = "Module Manager",
	  subtitle = "Enable Minimal, restore the Original game UI, or turn both off independently.", icon = NS.OwnMedia("pin_diamond"),
	  badgeFn = function()
		local active = 0
		for i = 1, #NS.MODULE_DEFS do if NS.GetModuleMode(NS.MODULE_DEFS[i].key) ~= "off" then active = active + 1 end end
		return fmt("|cff00ffcc%d|r|cff667080/%d|r", active, #NS.MODULE_DEFS)
	  end },
	{ id = 2, label = "Layout & Boxes", title = "Layout, Scale & Positions",
	  subtitle = "Unlock to drag on screen, resize from the ↘ corner, or fine-tune below.", icon = NS.Media("config_button") },
	{ id = 3, section = "COMBAT & PARTY", label = "Combat & Plates", title = "Enemy Health, Elites & Damage",
	  subtitle = "Customize minimal nameplates, Elite Spawn Timer, and side damage feed.", icon = NS.Media("icon-combat") },
	{ id = 4, label = "HUD & Damage", title = "Center HUD, Meter & Class Extras",
	  subtitle = "Configure the 5-tab Damage/Heal meter, Center HUD, Summons, and Darkness button.", icon = NS.Media("grouprole-icons-dps") },
	{ id = 5, label = "Loot & Drops", title = "Monster Loot, 0.8.10 Drops, Chests & Gold",
	  subtitle = "Track 0.8.10 Stars, Sets, Upgrades, ground sacks, opened chests, and run gold.", icon = NS.Media("point_plate") },
	{ id = 6, label = "Compass & Map", title = "Minimap, 360° Compass & World Crystals",
	  subtitle = "Configure the styled WoW minimap, 360° compass, and tracking filters.", icon = NS.Media("group-finder-eye-green") },
	{ id = 7, section = "SYSTEM", label = "Themes & Fonts", title = "Language, Color Themes & Fonts",
	  subtitle = "Switch language (EN / PT-BR / 中文), expansion themes, fonts & resets.", icon = NS.Media("point_crystal") },
	{ id = 8, label = "Presets & Share", title = "Presets, Export & Import",
	  subtitle = "Save UI layouts locally and export a code string to share with friends.", icon = "Interface\\Icons\\INV_Scroll_03",
	  badgeFn = function()
		local list = NS.ListPresets and NS.ListPresets() or {}
		return fmt("|cff76e8d6%d|r", #list)
	  end },
}

EnsureEditorBuilt = function()
	if EditorUI.built then return end
	EditorUI.built = true
	SyncEditorThemeTable(NS.GetTheme and NS.GetTheme())
	ApplyCardPanel(EditorFrame, THEME.winBg, THEME.winBorder)
	local blank = NS.OwnMedia("blank")

	local topGlow = EditorFrame:CreateTexture(nil, "OVERLAY")
	topGlow:SetTexture(blank); topGlow:SetVertexColor(THEME.teal[1], THEME.teal[2], THEME.teal[3], 0.85); topGlow:SetHeight(2)
	topGlow:SetPoint("TOPLEFT", EditorFrame, "TOPLEFT", 1, -1); topGlow:SetPoint("TOPRIGHT", EditorFrame, "TOPRIGHT", -1, -1)

	local HeaderBar = CreateFrame("Frame", nil, EditorFrame)
	HeaderBar:SetHeight(46)
	HeaderBar:SetPoint("TOPLEFT", EditorFrame, "TOPLEFT", 1, -3); HeaderBar:SetPoint("TOPRIGHT", EditorFrame, "TOPRIGHT", -1, -3)

	local hdrDiv = EditorFrame:CreateTexture(nil, "ARTWORK")
	hdrDiv:SetTexture(blank); hdrDiv:SetVertexColor(THEME.divider[1], THEME.divider[2], THEME.divider[3], THEME.divider[4]); hdrDiv:SetHeight(1)
	hdrDiv:SetPoint("TOPLEFT", EditorFrame, "TOPLEFT", 1, -49); hdrDiv:SetPoint("TOPRIGHT", EditorFrame, "TOPRIGHT", -1, -49)

	local brandDot = HeaderBar:CreateTexture(nil, "ARTWORK")
	brandDot:SetSize(14, 14); brandDot:SetPoint("LEFT", HeaderBar, "LEFT", 16, 0)
	brandDot:SetTexture(NS.OwnMedia("pin_diamond")); brandDot:SetVertexColor(THEME.teal[1], THEME.teal[2], THEME.teal[3], 1.0)
	local brandTitle = NS.CreateFontText(HeaderBar, 2, "LEFT")
	brandTitle:SetPoint("LEFT", brandDot, "RIGHT", 8, 0); brandTitle:SetText("|cffffffffAZS Minimal UI|r")

	local verBadge = CreateFrame("Frame", nil, HeaderBar)
	verBadge:SetSize(82, 18); verBadge:SetPoint("LEFT", brandTitle, "RIGHT", 10, 0)
	ApplyCardPanel(verBadge, THEME.activeBg, THEME.activeBorder)
	verBadge.txt = NS.CreateFontText(verBadge, -3, "CENTER"); verBadge.txt:SetPoint("CENTER", 0, 0)
	local initTh = NS.GetTheme and NS.GetTheme()
	verBadge.txt:SetText(((initTh and initTh.hex and initTh.hex.accent) or "|cff00ffcc") .. "v" .. NS.VERSION .. " MOD|r")
	EditorUI.themeParts = { topGlow = topGlow, hdrDiv = hdrDiv, brandDot = brandDot, verBadge = verBadge }

	local closeBtn = CreateFrame("Button", nil, HeaderBar)
	closeBtn:SetSize(28, 26); closeBtn:SetPoint("RIGHT", HeaderBar, "RIGHT", -12, 0)
	ApplyCardPanel(closeBtn, { 0.18, 0.06, 0.08, 0.92 }, { 0.75, 0.25, 0.30, 0.85 })
	closeBtn._restBorder, closeBtn._hoverBorder = { 0.75, 0.25, 0.30, 0.85 }, { 1.0, 0.42, 0.45 }
	AttachHoverTint(closeBtn)
	closeBtn.txt = NS.CreateFontText(closeBtn, 0, "CENTER"); closeBtn.txt:SetPoint("CENTER", 0, 0); closeBtn.txt:SetText("|cffff6b6bX|r")
	closeBtn:SetScript("OnClick", function() NS.PlayUISound("igMainMenuClose"); EditorFrame:Hide() end)

	local hdrLock = CreateFrame("Button", nil, HeaderBar)
	hdrLock:SetSize(168, 26); hdrLock:SetPoint("RIGHT", closeBtn, "LEFT", -8, 0)
	ApplyCardPanel(hdrLock); AttachHoverTint(hdrLock)
	hdrLock.txt = NS.CreateFontText(hdrLock, -1, "CENTER"); hdrLock.txt:SetPoint("CENTER", 0, 0)
	hdrLock:SetScript("OnClick", function()
		NS.PlayUISound(NS.DB.locked and "igMainMenuOptionCheckBoxOn" or "igMainMenuOptionCheckBoxOff")
		NS.SetUnlockState(NS.DB.locked)
	end)
	EditorUI.refreshables[#EditorUI.refreshables + 1] = function()
		if NS.DB.locked then
			hdrLock:SetBackdropColor(0.05, 0.20, 0.16, 0.94); SetFlatBorder(hdrLock, 0.12, 0.80, 0.62, 0.90)
			hdrLock.txt:SetText("|cff44ffaa" .. L["Unlock & Move UI"] .. "|r")
		else
			hdrLock:SetBackdropColor(0.32, 0.20, 0.04, 0.96); SetFlatBorder(hdrLock, 1.00, 0.78, 0.20, 1.00)
			hdrLock.txt:SetText("|cffffd84d" .. L["Editing · Lock UI"] .. "|r")
		end
	end

	local Sidebar = CreateFrame("Frame", nil, EditorFrame)
	Sidebar:SetPoint("TOPLEFT", EditorFrame, "TOPLEFT", 1, -50); Sidebar:SetPoint("BOTTOMLEFT", EditorFrame, "BOTTOMLEFT", 1, 1); Sidebar:SetWidth(188)
	Sidebar.bg = Sidebar:CreateTexture(nil, "BACKGROUND"); Sidebar.bg:SetAllPoints(); Sidebar.bg:SetTexture(blank)
	Sidebar.bg:SetVertexColor(THEME.sideBg[1], THEME.sideBg[2], THEME.sideBg[3], THEME.sideBg[4])

	local sideDiv = EditorFrame:CreateTexture(nil, "ARTWORK")
	sideDiv:SetTexture(blank); sideDiv:SetVertexColor(THEME.divider[1], THEME.divider[2], THEME.divider[3], THEME.divider[4]); sideDiv:SetWidth(1)
	sideDiv:SetPoint("TOPLEFT", Sidebar, "TOPRIGHT", 0, 0); sideDiv:SetPoint("BOTTOMLEFT", Sidebar, "BOTTOMRIGHT", 0, 0)

	local RightPane = CreateFrame("Frame", nil, EditorFrame)
	RightPane:SetPoint("TOPLEFT", Sidebar, "TOPRIGHT", 1, 0); RightPane:SetPoint("BOTTOMRIGHT", EditorFrame, "BOTTOMRIGHT", -1, 1)
	RightPane.bg = RightPane:CreateTexture(nil, "BACKGROUND"); RightPane.bg:SetAllPoints(); RightPane.bg:SetTexture(blank)
	RightPane.bg:SetVertexColor(THEME.bodyBg[1], THEME.bodyBg[2], THEME.bodyBg[3], THEME.bodyBg[4])

	local PageBanner = CreateFrame("Frame", nil, RightPane)
	PageBanner:SetHeight(52); PageBanner:SetPoint("TOPLEFT", RightPane, "TOPLEFT", 0, 0); PageBanner:SetPoint("TOPRIGHT", RightPane, "TOPRIGHT", 0, 0)
	local bannerTitle = NS.CreateFontText(PageBanner, 2, "LEFT"); bannerTitle:SetPoint("TOPLEFT", PageBanner, "TOPLEFT", 16, -9)
	local bannerSub = NS.CreateFontText(PageBanner, -2, "LEFT"); bannerSub:SetPoint("TOPLEFT", PageBanner, "TOPLEFT", 16, -29); bannerSub:SetPoint("RIGHT", PageBanner, "RIGHT", -16, 0)
	local bannerDiv = RightPane:CreateTexture(nil, "ARTWORK")
	bannerDiv:SetTexture(blank); bannerDiv:SetVertexColor(THEME.divider[1], THEME.divider[2], THEME.divider[3], 0.70); bannerDiv:SetHeight(1)
	bannerDiv:SetPoint("TOPLEFT", PageBanner, "BOTTOMLEFT", 12, 0); bannerDiv:SetPoint("TOPRIGHT", PageBanner, "BOTTOMRIGHT", -12, 0)
	EditorUI.themeParts.sideBg = Sidebar.bg
	EditorUI.themeParts.sideDiv = sideDiv
	EditorUI.themeParts.bodyBg = RightPane.bg
	EditorUI.themeParts.bannerDiv = bannerDiv

	local RightBody = CreateFrame("Frame", nil, RightPane)
	RightBody:SetPoint("TOPLEFT", PageBanner, "BOTTOMLEFT", 0, -1); RightBody:SetPoint("BOTTOMRIGHT", RightPane, "BOTTOMRIGHT", 0, 0)

	local function CreateScrollablePage(contentHeight)
		local wrap = CreateFrame("Frame", nil, RightBody)
		wrap:SetAllPoints(RightBody); wrap:Hide()
		local scroll = CreateFrame("ScrollFrame", nil, wrap)
		scroll:SetPoint("TOPLEFT", wrap, "TOPLEFT", 14, -10); scroll:SetPoint("BOTTOMRIGHT", wrap, "BOTTOMRIGHT", -20, 10)
		scroll:EnableMouseWheel(true)
		local content = CreateFrame("Frame", nil, scroll)
		content:SetSize(498, max(380, contentHeight or 380))
		scroll:SetScrollChild(content)
		local track = CreateFrame("Frame", nil, wrap)
		track:SetWidth(6); track:SetPoint("TOPRIGHT", wrap, "TOPRIGHT", -7, -12); track:SetPoint("BOTTOMRIGHT", wrap, "BOTTOMRIGHT", -7, 12)
		track.bg = track:CreateTexture(nil, "BACKGROUND"); track.bg:SetAllPoints(); track.bg:SetTexture(blank); track.bg:SetVertexColor(0.10, 0.13, 0.18, 0.75)
		local thumb = CreateFrame("Button", nil, track)
		thumb:SetSize(6, 48); thumb:SetPoint("TOP", track, "TOP", 0, 0)
		thumb.tex = thumb:CreateTexture(nil, "ARTWORK"); thumb.tex:SetAllPoints(); thumb.tex:SetTexture(blank); thumb.tex:SetVertexColor(THEME.teal[1], THEME.teal[2], THEME.teal[3], 0.80)
		EditorUI.scrollThumbs[#EditorUI.scrollThumbs + 1] = thumb.tex
		local curScroll = 0
		local function UpdateScroll()
			local viewH, contH = scroll:GetHeight() or 388, content:GetHeight() or 388
			local maxS = max(0, contH - viewH)
			if maxS <= 2 then curScroll = 0; scroll:SetVerticalScroll(0); track:Hide(); return end
			track:Show()
			curScroll = Clamp(curScroll, 0, maxS)
			scroll:SetVerticalScroll(curScroll)
			local trackH = max(40, track:GetHeight() or 380)
			local thumbH = max(28, floor(trackH * (viewH / contH)))
			thumb:SetHeight(thumbH)
			thumb:ClearAllPoints()
			thumb:SetPoint("TOP", track, "TOP", 0, -(curScroll / maxS) * max(1, trackH - thumbH))
		end
		scroll:SetScript("OnMouseWheel", function(_, delta)
			local maxS = max(0, (content:GetHeight() or 388) - (scroll:GetHeight() or 388))
			if maxS <= 2 then return end
			curScroll = Clamp(curScroll - delta * 42, 0, maxS)
			UpdateScroll()
		end)
		thumb:SetScript("OnMouseDown", function(self, btn)
			if btn ~= "LeftButton" then return end
			local _, startY = GetCursorPosition()
			local scale, startScroll = UIParent:GetEffectiveScale(), curScroll
			self:SetScript("OnUpdate", function()
				local _, nowY = GetCursorPosition()
				local maxS = max(1, (content:GetHeight() or 388) - (scroll:GetHeight() or 388))
				local travel = max(1, max(40, track:GetHeight() or 380) - thumb:GetHeight())
				curScroll = Clamp(startScroll + (((startY - nowY) / scale) / travel) * maxS, 0, maxS)
				UpdateScroll()
			end)
		end)
		local function StopDrag(self) self:SetScript("OnUpdate", nil) end
		thumb:SetScript("OnMouseUp", StopDrag); thumb:SetScript("OnHide", StopDrag)
		wrap:SetScript("OnShow", UpdateScroll)
		return wrap, content
	end

	SelectEditorPage = function(pageId)
		EditorUI.activePage = pageId
		local def = NAV_PAGES[pageId] or NAV_PAGES[1]
		bannerTitle:SetText("|cffffffff" .. L[def.title] .. "|r")
		bannerSub:SetText("|cff8f9bad" .. L[def.subtitle] .. "|r")
		for i = 1, #EditorUI.navButtons do
			local nb, isSel = EditorUI.navButtons[i], (i == pageId)
			nb._isActive = isSel
			nb.txt:SetText(L[NAV_PAGES[i].label])
			if isSel then
				EditorUI.pageWrappers[i]:Show()
				nb:SetBackdropColor(THEME.activeBg[1], THEME.activeBg[2], THEME.activeBg[3], THEME.activeBg[4]); SetFlatBorder(nb, THEME.activeBorder[1], THEME.activeBorder[2], THEME.activeBorder[3], 0.85)
				nb.accent:SetVertexColor(THEME.teal[1], THEME.teal[2], THEME.teal[3], 1)
				nb.accent:Show(); nb.txt:SetTextColor(1, 1, 1, 1)
			else
				EditorUI.pageWrappers[i]:Hide()
				nb:SetBackdropColor(THEME.sideBg[1], THEME.sideBg[2], THEME.sideBg[3], 0.70); SetFlatBorder(nb, THEME.cardBorder[1], THEME.cardBorder[2], THEME.cardBorder[3], 0.40)
				nb.accent:Hide(); nb.txt:SetTextColor(0.70, 0.75, 0.83, 1)
			end
		end
		RefreshEditorControls()
	end

	local curY = -10
	for i = 1, #NAV_PAGES do
		local def = NAV_PAGES[i]
		if def.section then
			if i > 1 then curY = curY - 7 end
			local secLbl = NS.CreateFontText(Sidebar, -3, "LEFT")
			secLbl:SetPoint("TOPLEFT", Sidebar, "TOPLEFT", 14, curY)
			local secKey = def.section
			secLbl:SetText("|cff607086" .. L[secKey] .. "|r")
			EditorUI.refreshables[#EditorUI.refreshables + 1] = function() secLbl:SetText("|cff607086" .. L[secKey] .. "|r") end
			curY = curY - 14
		end
		local btn = CreateFrame("Button", nil, Sidebar)
		btn:SetSize(168, 30); btn:SetPoint("TOPLEFT", Sidebar, "TOPLEFT", 10, curY)
		ApplyCardPanel(btn, { 0.04, 0.05, 0.08, 0.70 }, { 0.12, 0.15, 0.22, 0.50 }); AttachHoverTint(btn)
		btn.accent = btn:CreateTexture(nil, "OVERLAY")
		btn.accent:SetTexture(blank); btn.accent:SetVertexColor(THEME.teal[1], THEME.teal[2], THEME.teal[3], 1); btn.accent:SetWidth(3)
		btn.accent:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1); btn.accent:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 1, 1); btn.accent:Hide()
		btn.icon = btn:CreateTexture(nil, "ARTWORK"); btn.icon:SetSize(14, 14); btn.icon:SetPoint("LEFT", btn, "LEFT", 11, 0); btn.icon:SetTexture(def.icon)
		btn.txt = NS.CreateFontText(btn, -1, "LEFT"); btn.txt:SetPoint("LEFT", btn.icon, "RIGHT", 8, 0); btn.txt:SetText(L[def.label])
		if def.badgeFn then
			btn.badge = NS.CreateFontText(btn, -3, "RIGHT"); btn.badge:SetPoint("RIGHT", btn, "RIGHT", -9, 0)
			local fn = def.badgeFn
			EditorUI.refreshables[#EditorUI.refreshables + 1] = function() btn.badge:SetText(fn()) end
		end
		btn:SetScript("OnClick", function() NS.PlayUISound("UChatScrollButton"); SelectEditorPage(i) end)
		EditorUI.navButtons[i] = btn
		curY = curY - 33
	end
	local sideFoot = CreateFrame("Frame", nil, Sidebar)
	sideFoot:SetPoint("BOTTOMLEFT", Sidebar, "BOTTOMLEFT", 10, 10); sideFoot:SetPoint("BOTTOMRIGHT", Sidebar, "BOTTOMRIGHT", -10, 10); sideFoot:SetHeight(58)
	ApplyCardPanel(sideFoot, { 0.045, 0.058, 0.090, 0.90 }, { 0.15, 0.19, 0.27, 0.70 })
	local footStatus = NS.CreateFontText(sideFoot, -2, "LEFT"); footStatus:SetPoint("TOPLEFT", sideFoot, "TOPLEFT", 9, -9)
	local footHint = NS.CreateFontText(sideFoot, -3, "LEFT"); footHint:SetPoint("BOTTOMLEFT", sideFoot, "BOTTOMLEFT", 9, 8)
	footHint:SetText("|cff708096" .. L["/minui · ESC closes\nRight-click box to focus"] .. "|r")
	EditorUI.refreshables[#EditorUI.refreshables + 1] = function()
		footStatus:SetText(NS.DB.locked and ("|cff44ffaa●|r |cffe2e8f0" .. L["Play Mode (Locked)"] .. "|r") or ("|cffffd100●|r |cffffea89" .. L["Edit Mode Active"] .. "|r"))
		footHint:SetText("|cff708096" .. L["/minui · ESC closes\nRight-click box to focus"] .. "|r")
	end

	local function AddSectionLabel(parent, x, y, text)
		local lbl = NS.CreateFontText(parent, -2, "LEFT")
		lbl:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
		lbl._locKey = text
		local th = NS.GetTheme and NS.GetTheme()
		lbl:SetText(((th and th.hex and th.hex.accent) or "|cff76e8d6") .. (NS.ACTIVE_LANG == "enUS" and upper(L[text]) or L[text]) .. "|r")
		EditorUI.sectionLabels[#EditorUI.sectionLabels + 1] = lbl
		return lbl
	end
	local function AddActionBtn(parent, x, y, w, h, labelOrFn, onClickFn, styleOrFn)
		local btn = CreateFrame("Button", nil, parent)
		btn:SetSize(w, h); btn:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
		ApplyCardPanel(btn); AttachHoverTint(btn)
		btn.txt = NS.CreateFontText(btn, -1, "CENTER"); btn.txt:SetPoint("CENTER", 0, 0)
		local preset = type(styleOrFn) == "string" and BTN_STYLES[styleOrFn] or nil
		if type(labelOrFn) == "string" then btn.txt:SetText(labelOrFn) end
		if preset then
			btn:SetBackdropColor(preset.bg[1], preset.bg[2], preset.bg[3], preset.bg[4])
			SetFlatBorder(btn, preset.bd[1], preset.bd[2], preset.bd[3], preset.bd[4])
		end
		if type(labelOrFn) == "function" or type(styleOrFn) == "function" then
			EditorUI.refreshables[#EditorUI.refreshables + 1] = function()
				if type(labelOrFn) == "function" then btn.txt:SetText(labelOrFn()) end
				if type(styleOrFn) == "function" then styleOrFn(btn) end
			end
		end
		btn:SetScript("OnClick", function() NS.PlayUISound("UChatScrollButton"); onClickFn(); RefreshEditorControls() end)
		return btn
	end
	local function AddToggleRow(parent, x, y, w, label, getFn, setFn)
		local row = CreateFrame("Button", nil, parent)
		row:SetSize(w, 30); row:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
		ApplyCardPanel(row); row._restBorder = { THEME.cardBorder[1], THEME.cardBorder[2], THEME.cardBorder[3], THEME.cardBorder[4] }; AttachHoverTint(row)
		local lbl = NS.CreateFontText(row, -1, "LEFT"); lbl:SetPoint("LEFT", row, "LEFT", 11, 0); lbl:SetPoint("RIGHT", row, "RIGHT", -64, 0)
		lbl:SetText("|cffe8edf5" .. L[label] .. "|r")
		local track = CreateFrame("Frame", nil, row); track:SetSize(46, 17); track:SetPoint("RIGHT", row, "RIGHT", -9, 0); ApplyCardPanel(track)
		local knob = track:CreateTexture(nil, "OVERLAY"); knob:SetSize(13, 13); knob:SetTexture(blank)
		local stateTxt = NS.CreateFontText(track, -3, "CENTER")
		EditorUI.refreshables[#EditorUI.refreshables + 1] = function()
			lbl:SetText("|cffe8edf5" .. L[label] .. "|r")
			local on = getFn() and true or false
			knob:ClearAllPoints(); stateTxt:ClearAllPoints()
			if on then
				track:SetBackdropColor(THEME.activeBg[1], THEME.activeBg[2], THEME.activeBg[3], 0.96); track:SetBackdropBorderColor(THEME.activeBorder[1], THEME.activeBorder[2], THEME.activeBorder[3], 0.95)
				knob:SetPoint("RIGHT", track, "RIGHT", -2, 0); knob:SetVertexColor(0.95, 1, 0.98, 1)
				stateTxt:SetPoint("LEFT", track, "LEFT", 5, 0); stateTxt:SetText("|cffffffffON|r")
			else
				track:SetBackdropColor(0.11, 0.13, 0.18, 0.95); track:SetBackdropBorderColor(0.32, 0.36, 0.46, 0.85)
				knob:SetPoint("LEFT", track, "LEFT", 2, 0); knob:SetVertexColor(0.62, 0.68, 0.78, 1)
				stateTxt:SetPoint("RIGHT", track, "RIGHT", -4, 0); stateTxt:SetText("|cff8892a4OFF|r")
			end
		end
		row:SetScript("OnClick", function()
			local nv = not (getFn() and true or false)
			NS.PlayUISound(nv and "igMainMenuOptionCheckBoxOn" or "igMainMenuOptionCheckBoxOff")
			setFn(nv); RefreshEditorControls()
		end)
		return row
	end
	local function AddDBToggle(parent, x, y, w, label, tblKey, field, defaultTrue, afterFn)
		return AddToggleRow(parent, x, y, w, label,
			function()
				local t = tblKey and NS.DB[tblKey] or NS.DB
				if defaultTrue then return t and t[field] ~= false end
				return t and t[field]
			end,
			function(v)
				local t = NS.DB
				if tblKey then t[tblKey] = t[tblKey] or {}; t = t[tblKey] end
				t[field] = v
				if afterFn then afterFn(v) end
			end)
	end
	local function AddSliderRow(parent, x, y, w, labelOrFn, minV, maxV, step, getValFn, setValFn, formatFn)
		local card = CreateFrame("Frame", nil, parent)
		card:SetSize(w, 50); card:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y); ApplyCardPanel(card)
		local title = NS.CreateFontText(card, -1, "LEFT"); title:SetPoint("TOPLEFT", card, "TOPLEFT", 11, -7)
		if type(labelOrFn) == "string" then title:SetText(labelOrFn) end
		local valBadge = NS.CreateFontText(card, -1, "RIGHT"); valBadge:SetPoint("TOPRIGHT", card, "TOPRIGHT", -11, -7)
		local minusBtn = CreateFrame("Button", nil, card)
		minusBtn:SetSize(22, 18); minusBtn:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 9, 7)
		ApplyCardPanel(minusBtn, { 0.16, 0.08, 0.10, 0.92 }, { 0.55, 0.25, 0.30, 0.85 })
		minusBtn.txt = NS.CreateFontText(minusBtn, 0, "CENTER"); minusBtn.txt:SetPoint("CENTER", 0, 0); minusBtn.txt:SetText("|cffff8888-|r")
		local plusBtn = CreateFrame("Button", nil, card)
		plusBtn:SetSize(22, 18); plusBtn:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -9, 7)
		ApplyCardPanel(plusBtn, { 0.06, 0.18, 0.14, 0.92 }, { 0.18, 0.65, 0.50, 0.85 })
		plusBtn.txt = NS.CreateFontText(plusBtn, 0, "CENTER"); plusBtn.txt:SetPoint("CENTER", 0, 0); plusBtn.txt:SetText("|cff55ffaa+|r")
		local slider = CreateFrame("Slider", nil, card)
		slider:SetOrientation("HORIZONTAL"); slider:SetPoint("LEFT", minusBtn, "RIGHT", 9, 0); slider:SetPoint("RIGHT", plusBtn, "LEFT", -9, 0)
		slider:SetHeight(16); slider:EnableMouse(true); slider:EnableMouseWheel(true)
		local barTex = NS.OwnMedia("bar_minimal")
		local groove = slider:CreateTexture(nil, "BACKGROUND"); groove:SetHeight(6); groove:SetPoint("LEFT", slider, "LEFT"); groove:SetPoint("RIGHT", slider, "RIGHT")
		groove:SetTexture(barTex); groove:SetVertexColor(0.11, 0.14, 0.20, 0.95)
		local fill = slider:CreateTexture(nil, "BORDER"); fill:SetHeight(6); fill:SetPoint("LEFT", groove, "LEFT"); fill:SetWidth(1)
		fill:SetTexture(barTex); fill:SetVertexColor(0.00, 0.88, 0.74, 0.95)
		slider:SetThumbTexture(NS.OwnMedia("pin_diamond"))
		local thumb = slider:GetThumbTexture()
		if thumb then thumb:SetSize(16, 16); thumb:SetVertexColor(1.0, 0.88, 0.35, 1.0) end
		slider:SetMinMaxValues(minV, maxV); slider:SetValueStep(step)
		local function UpdateVisuals(v)
			local frac = (maxV > minV) and Clamp((v - minV) / (maxV - minV), 0, 1) or 0
			local trackW = slider:GetWidth()
			fill:SetWidth(max(1, ((trackW and trackW > 10) and trackW or (w - 80)) * frac))
			if type(labelOrFn) == "function" then title:SetText(labelOrFn()) end
			valBadge:SetText("|cffffea89" .. formatFn(v) .. "|r")
		end
		local function ApplyValue(rawVal)
			local snapped = floor(Clamp(floor((rawVal / step) + 0.5) * step, minV, maxV) * 1000 + 0.5) / 1000
			setValFn(snapped); UpdateVisuals(snapped)
		end
		local function StepBy(delta, refresh)
			local nxt = Clamp((getValFn() or minV) + delta * step, minV, maxV)
			slider._updating = true; slider:SetValue(nxt); slider._updating = false
			ApplyValue(nxt)
			if refresh then RefreshEditorControls() end
		end
		slider:SetScript("OnValueChanged", function(self, value) if not self._updating then ApplyValue(value) end end)
		slider:SetScript("OnMouseWheel", function(_, delta) StepBy(delta, false) end)
		minusBtn:SetScript("OnClick", function() NS.PlayUISound("UChatScrollButton"); StepBy(-1, true) end)
		plusBtn:SetScript("OnClick", function() NS.PlayUISound("UChatScrollButton"); StepBy(1, true) end)
		EditorUI.refreshables[#EditorUI.refreshables + 1] = function()
			local cur = Clamp(getValFn() or minV, minV, maxV)
			slider._updating = true; slider:SetValue(cur); slider._updating = false
			UpdateVisuals(cur)
		end
		return card
	end
	local function AddChoiceRow(parent, x, y, w, label, options, getValFn, setValFn)
		local card = CreateFrame("Frame", nil, parent)
		card:SetSize(w, 32); card:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y); ApplyCardPanel(card)
		local lbl = NS.CreateFontText(card, -1, "LEFT"); lbl:SetPoint("LEFT", card, "LEFT", 11, 0); lbl:SetText("|cffe8edf5" .. L[label] .. "|r")
		local count = #options
		local btnW = floor((min(246, w * 0.56) - (count - 1) * 4) / count)
		local btns = {}
		for i = 1, count do
			local opt = options[i]
			local b = CreateFrame("Button", nil, card)
			b:SetSize(btnW, 22); b:SetPoint("RIGHT", card, "RIGHT", -7 - (count - i) * (btnW + 4), 0)
			ApplyCardPanel(b); AttachHoverTint(b)
			b.txt = NS.CreateFontText(b, -2, "CENTER"); b.txt:SetPoint("CENTER", 0, 0); b.txt:SetText(L[opt.label])
			b:SetScript("OnClick", function() NS.PlayUISound("UChatScrollButton"); setValFn(opt.value); RefreshEditorControls() end)
			btns[i] = { btn = b, value = opt.value, label = opt.label }
		end
		EditorUI.refreshables[#EditorUI.refreshables + 1] = function()
			lbl:SetText("|cffe8edf5" .. L[label] .. "|r")
			local cur = getValFn()
			for i = 1, count do
				local b, isSel = btns[i].btn, (btns[i].value == cur)
				b.txt:SetText(L[btns[i].label])
				b._isActive = isSel
				if isSel then
					b:SetBackdropColor(0.06, 0.24, 0.22, 0.96); SetFlatBorder(b, 0.00, 0.90, 0.76, 1.0); b.txt:SetTextColor(0.95, 1, 0.98, 1)
				else
					b:SetBackdropColor(0.055, 0.068, 0.100, 0.90); SetFlatBorder(b, 0.20, 0.24, 0.34, 0.70); b.txt:SetTextColor(0.68, 0.74, 0.84, 1)
				end
			end
		end
		return card
	end
	local function AddDBChoice(parent, x, y, w, label, options, tblKey, field, defaultVal, afterFn)
		return AddChoiceRow(parent, x, y, w, label, options,
			function() local t = NS.DB[tblKey]; local v = t and t[field]; if v ~= nil then return v end return defaultVal end,
			function(v) NS.DB[tblKey] = NS.DB[tblKey] or {}; NS.DB[tblKey][field] = v; if afterFn then afterFn(v) end end)
	end
	local function AddModuleModeCard(parent, x, y, w, modDef, compact)
		local card = CreateFrame("Frame", nil, parent)
		card:SetSize(w, compact and 34 or 44); card:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y); ApplyCardPanel(card)
		local bar = card:CreateTexture(nil, "OVERLAY")
		bar:SetTexture(blank); bar:SetWidth(3); bar:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1); bar:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 1, 1)
		local title = NS.CreateFontText(card, compact and -1 or 0, "LEFT")
		if compact then
			title:SetPoint("LEFT", card, "LEFT", 12, 0); title:SetText("|cffffffff" .. fmt(L["Mode: %s"], L[modDef.label]) .. "|r")
		else
			title:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -7); title:SetText("|cffffffff" .. L[modDef.label] .. "|r")
			local sub = NS.CreateFontText(card, -3, "LEFT")
			sub:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 12, 7); sub:SetPoint("RIGHT", card, "RIGHT", -228, 0); sub:SetText("|cff8492a6" .. modDef.desc .. "|r")
		end
		local modes, count, btns, rightOff = modDef.modes, #modDef.modes, {}, -8
		for i = count, 1, -1 do
			local mKey = modes[i]
			local meta = MODE_META[mKey]
			local bw = (count == 3) and (mKey == "off" and 72 or 66) or 80
			local b = CreateFrame("Button", nil, card)
			b:SetSize(bw, 22); b:SetPoint("RIGHT", card, "RIGHT", rightOff, 0)
			ApplyCardPanel(b); AttachHoverTint(b)
			b.txt = NS.CreateFontText(b, -2, "CENTER"); b.txt:SetPoint("CENTER", 0, 0)
			local btnLblKey = (count == 2 and mKey == "off") and "Disabled" or meta.label
			b.txt:SetText(L[btnLblKey])
			b:SetScript("OnClick", function()
				NS.PlayUISound(mKey == "off" and "igMainMenuOptionCheckBoxOff" or "igMainMenuOptionCheckBoxOn")
				NS.SetModuleMode(modDef.key, mKey)
			end)
			btns[i] = { btn = b, mode = mKey, meta = meta, lblKey = btnLblKey }
			rightOff = rightOff - (bw + 4)
		end
		EditorUI.refreshables[#EditorUI.refreshables + 1] = function()
			if compact then title:SetText("|cffffffff" .. fmt(L["Mode: %s"], L[modDef.label]) .. "|r")
			else title:SetText("|cffffffff" .. L[modDef.label] .. "|r") end
			local cur = NS.GetModuleMode(modDef.key)
			local cm = MODE_META[cur] or MODE_META.minimal
			bar:SetVertexColor(cm.barCol[1], cm.barCol[2], cm.barCol[3], 0.95)
			for i = 1, count do
				local item = btns[i]
				local b, isSel = item.btn, (item.mode == cur)
				b.txt:SetText(L[item.lblKey])
				b._isActive = isSel
				if isSel then
					local m = item.meta
					b:SetBackdropColor(m.bg[1], m.bg[2], m.bg[3], m.bg[4])
					SetFlatBorder(b, m.br[1], m.br[2], m.br[3], m.br[4])
					b.txt:SetTextColor(m.txt[1], m.txt[2], m.txt[3], 1)
				else
					b:SetBackdropColor(0.05, 0.06, 0.09, 0.88); SetFlatBorder(b, 0.18, 0.22, 0.30, 0.65); b.txt:SetTextColor(0.58, 0.64, 0.74, 1)
				end
			end
		end
		return card
	end
	local function AddInfoCard(parent, y, h, bg, bd, text)
		local c = CreateFrame("Frame", nil, parent)
		c:SetSize(498, h); c:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y); ApplyCardPanel(c, bg, bd)
		local t = NS.CreateFontText(c, -2, "LEFT")
		t:SetPoint("TOPLEFT", c, "TOPLEFT", 12, -10); t:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -12, 8); t:SetText(text)
	end
	local function UpdateHUD() if NS.UpdateMinimalHUD then NS.UpdateMinimalHUD() end end
	local function UpdatePlates() if NS.Modules.Nameplates then NS.Modules.Nameplates.ScanAndUpdate() end end

	do
		local wrap, P = CreateScrollablePage(66 + #NS.MODULE_DEFS * 50 + 12)
		AddActionBtn(P, 0,   0, 162, 30, function() return "|cff00ffcc" .. L["All Minimal"] .. "|r" end,  function() NS.ApplyModulePreset("minimal") end,  "teal")
		AddActionBtn(P, 168, 0, 162, 30, function() return "|cffffcc44" .. L["All Original"] .. "|r" end, function() NS.ApplyModulePreset("original") end, "gold")
		AddActionBtn(P, 336, 0, 162, 30, function() return "|cffff6b6b" .. L["Disable All"] .. "|r" end,  function() NS.ApplyModulePreset("off") end,      "red")
		local legend = NS.CreateFontText(P, -3, "LEFT"); legend:SetPoint("TOPLEFT", P, "TOPLEFT", 2, -38)
		legend:SetText("|cff00ffcc● Minimal|r enables our UI and hides original    |cffffcc44● Original|r restores game UI    |cffff5555● Both OFF|r disables both")
		for i = 1, #NS.MODULE_DEFS do AddModuleModeCard(P, 0, -58 - (i - 1) * 50, 498, NS.MODULE_DEFS[i], false) end
		EditorUI.pageWrappers[1] = wrap
	end

	do
		local wrap, P = CreateScrollablePage(524)
		AddActionBtn(P, 0, 0, 498, 32,
			function()
				return NS.DB.locked
					and "|cff44ffaaUNLOCK PANELS|r  |cffc8d2e0(Drag on screen or pull the ↘ corner to resize)|r"
					or  "|cffffd84dEDIT MODE ACTIVE|r  |cffffffffClick here to Lock and Save|r"
			end,
			function() NS.SetUnlockState(NS.DB.locked) end,
			function(btn)
				if NS.DB.locked then btn:SetBackdropColor(0.05, 0.19, 0.16, 0.94); SetFlatBorder(btn, 0.12, 0.82, 0.65, 0.90)
				else btn:SetBackdropColor(0.30, 0.20, 0.04, 0.96); SetFlatBorder(btn, 1.00, 0.78, 0.20, 1.00) end
			end)
		AddDBToggle(P, 0, -38, 245, "Alignment Grid", nil, "showGrid", false, UpdateAlignGridVisibility)
		AddDBToggle(P, 253, -38, 245, "Snap to Grid (8px)", nil, "snapToGrid", false)
		AddDBToggle(P, 0, -74, 498, "Auto-Fit Panel Sizes (Grow with content)", nil, "autoSize", true, function()
			NS.RefreshAllLayouts(); UpdateHUD()
		end)
		AddSectionLabel(P, 2, -114, "Select Box to Edit")

		local chipButtons = {}
		for c = 0, #BOX_ORDER do
			local col, row = c % 5, floor(c / 5)
			local cb = CreateFrame("Button", nil, P)
			cb:SetSize(95, 24); cb:SetPoint("TOPLEFT", P, "TOPLEFT", col * 100, -132 - row * 28)
			ApplyCardPanel(cb); AttachHoverTint(cb)
			cb.txt = NS.CreateFontText(cb, -2, "CENTER"); cb.txt:SetPoint("CENTER", 0, 0)
			cb.txt:SetText(c == 0 and "All" or BOX_ORDER[c].short)
			local idx = c
			cb:SetScript("OnClick", function()
				NS.PlayUISound("UChatScrollButton"); EditorUI.selectedBoxIdx = idx; RefreshAllOverlays(); RefreshEditorControls()
			end)
			chipButtons[c + 1] = { btn = cb, idx = idx }
		end
		EditorUI.refreshables[#EditorUI.refreshables + 1] = function()
			for i = 1, #chipButtons do
				local it = chipButtons[i]
				local isSel = (EditorUI.selectedBoxIdx == it.idx)
				local isHid = (it.idx > 0) and NS.IsBoxHidden(BOX_ORDER[it.idx].key)
				it.btn._isActive = isSel
				if isSel then it.btn:SetBackdropColor(0.06, 0.24, 0.22, 0.96); SetFlatBorder(it.btn, 0, 0.92, 0.78, 1); it.btn.txt:SetTextColor(0.95, 1, 0.98, 1)
				elseif isHid then it.btn:SetBackdropColor(0.20, 0.06, 0.08, 0.88); SetFlatBorder(it.btn, 0.80, 0.28, 0.32, 0.80); it.btn.txt:SetTextColor(1, 0.56, 0.58, 1)
				else it.btn:SetBackdropColor(THEME.cardBg[1], THEME.cardBg[2], THEME.cardBg[3], THEME.cardBg[4]); SetFlatBorder(it.btn, THEME.cardBorder[1], THEME.cardBorder[2], THEME.cardBorder[3], THEME.cardBorder[4]); it.btn.txt:SetTextColor(0.76, 0.82, 0.90, 1) end
			end
		end

		AddSliderRow(P, 0, -252, 498,
			function() return EditorUI.selectedBoxIdx == 0 and "|cffe2e8f0Global Scale (All Boxes)|r" or ("|cff00ffccScale:|r " .. BOX_ORDER[EditorUI.selectedBoxIdx].label) end,
			0.55, 1.80, 0.05,
			function()
				local k = EditorUI.selectedBoxIdx == 0 and "PlayerHUD" or BOX_ORDER[EditorUI.selectedBoxIdx].key
				return (NS.DB.boxes[k] and NS.DB.boxes[k].scale) or (EditorUI.selectedBoxIdx == 0 and 0.94 or 1.0)
			end,
			function(v)
				if EditorUI.selectedBoxIdx == 0 then for _, cfg in pairs(NS.DB.boxes) do cfg.scale = v end
				else NS.DB.boxes[BOX_ORDER[EditorUI.selectedBoxIdx].key].scale = v end
				NS.RefreshAllLayouts()
			end,
			function(v) return fmt("%.0f%%", v * 100) end)

		AddSliderRow(P, 0, -308, 498,
			function()
				if EditorUI.selectedBoxIdx == 0 then return "|cffe2e8f0Background & Border Opacity (Global)|r" end
				local info = BOX_ORDER[EditorUI.selectedBoxIdx]
				return (NS.BORDERLESS_BOXES[info.key] and "|cff00ffccOpacity:|r " or "|cff00ffccBackground Opacity:|r ") .. info.label
			end,
			0.00, 1.00, 0.05,
			function()
				if EditorUI.selectedBoxIdx == 0 then return NS.DB.bgAlpha or 0.72 end
				local k = BOX_ORDER[EditorUI.selectedBoxIdx].key
				if NS.BORDERLESS_BOXES[k] then return (NS.DB.boxes[k] and NS.DB.boxes[k].frameAlpha) or 1.0 end
				return (NS.DB.boxes[k] and NS.DB.boxes[k].alpha) or NS.DB.bgAlpha or 0.72
			end,
			function(v)
				if EditorUI.selectedBoxIdx == 0 then
					NS.DB.bgAlpha = v
					for k, cfg in pairs(NS.DB.boxes) do
						if not NS.BORDERLESS_BOXES[k] then
							cfg.alpha = (k == "StoredBadge") and ((v <= 0.01) and 0.0 or max(0.30, v)) or v
						end
					end
				else
					local k = BOX_ORDER[EditorUI.selectedBoxIdx].key
					if NS.BORDERLESS_BOXES[k] then NS.DB.boxes[k].frameAlpha = max(0.15, v) else NS.DB.boxes[k].alpha = v end
				end
				NS.RefreshAllLayouts()
			end,
			function(v) return fmt("%.0f%%", v * 100) end)

		local fineCard = CreateFrame("Frame", nil, P)
		fineCard:SetSize(498, 84); fineCard:SetPoint("TOPLEFT", P, "TOPLEFT", 0, -364); ApplyCardPanel(fineCard)
		local fineTitle = NS.CreateFontText(fineCard, -1, "LEFT"); fineTitle:SetPoint("TOPLEFT", fineCard, "TOPLEFT", 11, -8)
		local coordTxt  = NS.CreateFontText(fineCard, -2, "LEFT"); coordTxt:SetPoint("TOPLEFT", fineCard, "TOPLEFT", 11, -27)
		local hintShift = NS.CreateFontText(fineCard, -3, "LEFT"); hintShift:SetPoint("BOTTOMLEFT", fineCard, "BOTTOMLEFT", 11, 8)
		hintShift:SetText("|cff7f8ea3Click: 2px · Shift+Click: 12px|r")

		local dpad = { { "▲", 224, -8, 0, 1 }, { "◄", 194, -31, -1, 0 }, { "►", 254, -31, 1, 0 }, { "▼", 224, -54, 0, -1 } }
		for i = 1, 4 do
			local d = dpad[i]
			local b = CreateFrame("Button", nil, fineCard)
			b:SetSize(26, 21); b:SetPoint("TOPLEFT", fineCard, "TOPLEFT", d[2], d[3])
			ApplyCardPanel(b, { 0.09, 0.11, 0.16, 0.95 }, { 0.28, 0.34, 0.45, 0.85 }); AttachHoverTint(b)
			b.txt = NS.CreateFontText(b, -1, "CENTER"); b.txt:SetPoint("CENTER", 0, 0); b.txt:SetText("|cffffea89" .. d[1] .. "|r")
			b:SetScript("OnClick", function()
				NS.PlayUISound("UChatScrollButton")
				if EditorUI.selectedBoxIdx == 0 then return end
				local key = BOX_ORDER[EditorUI.selectedBoxIdx].key
				local cfg = NS.DB.boxes[key]
				if not cfg then return end
				local mult = IsShiftKeyDown() and 12 or 2
				cfg.x, cfg.y = (cfg.x or 0) + d[4] * mult, (cfg.y or 0) + d[5] * mult
				NS.RestoreBoxLayout(key, NS.MovableFrames[key]); RefreshAllOverlays(); RefreshEditorControls()
			end)
		end

		local visBtn = CreateFrame("Button", nil, fineCard)
		visBtn:SetSize(188, 28); visBtn:SetPoint("TOPRIGHT", fineCard, "TOPRIGHT", -10, -10); ApplyCardPanel(visBtn); AttachHoverTint(visBtn)
		visBtn.txt = NS.CreateFontText(visBtn, -2, "CENTER"); visBtn.txt:SetPoint("CENTER", 0, 0)
		visBtn:SetScript("OnClick", function()
			if EditorUI.selectedBoxIdx == 0 then return end
			local key = BOX_ORDER[EditorUI.selectedBoxIdx].key
			local modKey = NS.BOX_TO_MODULE and NS.BOX_TO_MODULE[key]
			local def = modKey and NS.MODULE_BY_KEY[modKey]
			if def and modKey ~= "DamageFeed" and def.modes and #def.modes > 0 then
				local cur, nxt = NS.GetModuleMode(modKey), def.modes[1]
				for i = 1, #def.modes do if def.modes[i] == cur then nxt = def.modes[(i % #def.modes) + 1]; break end end
				NS.PlayUISound(nxt == "off" and "igMainMenuOptionCheckBoxOff" or "igMainMenuOptionCheckBoxOn")
				NS.SetModuleMode(modKey, nxt)
			else
				NS.DB.hiddenBoxes[key] = not NS.DB.hiddenBoxes[key]
				NS.PlayUISound(NS.DB.hiddenBoxes[key] and "igMainMenuOptionCheckBoxOff" or "igMainMenuOptionCheckBoxOn")
				NS.RefreshAllLayouts(); UpdateHUD(); RefreshEditorControls()
			end
		end)

		local resetOneBtn = CreateFrame("Button", nil, fineCard)
		resetOneBtn:SetSize(188, 24); resetOneBtn:SetPoint("BOTTOMRIGHT", fineCard, "BOTTOMRIGHT", -10, 10)
		ApplyCardPanel(resetOneBtn, { 0.18, 0.14, 0.05, 0.90 }, { 0.72, 0.56, 0.22, 0.80 }); AttachHoverTint(resetOneBtn)
		resetOneBtn.txt = NS.CreateFontText(resetOneBtn, -2, "CENTER"); resetOneBtn.txt:SetPoint("CENTER", 0, 0)
		resetOneBtn:SetScript("OnClick", function()
			NS.PlayUISound("UChatScrollButton")
			if EditorUI.selectedBoxIdx == 0 then NS.DB.boxes = NS.DeepCopy(NS.DEFAULTS.boxes)
			else
				local key = BOX_ORDER[EditorUI.selectedBoxIdx].key
				NS.DB.boxes[key] = NS.DeepCopy(NS.DEFAULTS.boxes[key])
				local modKey = NS.BOX_TO_MODULE and NS.BOX_TO_MODULE[key]
				if modKey then NS.SetModuleMode(modKey, "minimal", true) end
				NS.DB.hiddenBoxes[key] = false
			end
			NS.SuppressNativeAndBlizzardUI(); NS.RefreshAllLayouts(); UpdateHUD(); RefreshEditorControls()
		end)

		EditorUI.refreshables[#EditorUI.refreshables + 1] = function()
			if EditorUI.selectedBoxIdx == 0 then
				fineTitle:SetText("|cffffea89Fine Adjustment (D-Pad)|r")
				coordTxt:SetText("|cff8892a4Select 1 box above\nor click it on screen|r")
				visBtn:SetBackdropColor(0.06, 0.07, 0.10, 0.70); SetFlatBorder(visBtn, 0.22, 0.25, 0.32, 0.55)
				visBtn.txt:SetText("|cff707c90Mode (Pick 1 box)|r"); resetOneBtn.txt:SetText("|cffffcc55Center All|r")
			else
				local info = BOX_ORDER[EditorUI.selectedBoxIdx]
				local cfg, modKey = NS.DB.boxes[info.key], NS.BOX_TO_MODULE and NS.BOX_TO_MODULE[info.key]
				local mode = modKey and NS.GetModuleMode(modKey) or (NS.IsBoxHidden(info.key) and "off" or "minimal")
				fineTitle:SetText("|cff00ffcc" .. info.label .. "|r")
				coordTxt:SetText(fmt("|cffffffffX:|r %d   |cffffffffY:|r %d\n|cff94a3b8Anchor: %s|r", cfg and cfg.x or 0, cfg and cfg.y or 0, cfg and cfg.point or "CENTER"))
				if mode == "minimal" and not NS.IsBoxHidden(info.key) then
					visBtn:SetBackdropColor(0.05, 0.24, 0.21, 0.95); SetFlatBorder(visBtn, 0, 0.90, 0.76, 0.95); visBtn.txt:SetText("|cff00ffccMINIMAL|r  |cffcccccc(Click: Cycle)|r")
				elseif mode == "original" then
					visBtn:SetBackdropColor(0.28, 0.20, 0.04, 0.95); SetFlatBorder(visBtn, 1, 0.80, 0.24, 0.95); visBtn.txt:SetText("|cffffcc44ORIGINAL|r  |cffcccccc(Click: Cycle)|r")
				else
					visBtn:SetBackdropColor(0.26, 0.07, 0.09, 0.95); SetFlatBorder(visBtn, 0.95, 0.32, 0.35, 0.95); visBtn.txt:SetText("|cffff6666BOTH OFF|r  |cffcccccc(Click: Enable)|r")
				end
				resetOneBtn.txt:SetText("|cffffcc55Reset " .. info.short .. "|r")
			end
		end

		AddActionBtn(P, 0, -456, 245, 28, function() return "|cffffcc55" .. L["Reset All Positions"] .. "|r" end, function() NS.DB.boxes = NS.DeepCopy(NS.DEFAULTS.boxes); NS.RefreshAllLayouts() end, "gold")
		AddActionBtn(P, 253, -456, 245, 28, function() return "|cffff6b6b" .. L["Reset Entire UI (Default)"] .. "|r" end, ResetEntireUI, "red")
		local tip = NS.CreateFontText(P, -3, "CENTER"); tip:SetPoint("TOP", P, "TOP", 0, -492)
		tip:SetText("|cff8492a6Tip: While unlocked, pull the |cffffea89↘|r corner or |cffffea89Scroll|r over any box to resize!|r")
		EditorUI.pageWrappers[2] = wrap
	end

	do
		local wrap, P = CreateScrollablePage(470)
		AddSectionLabel(P, 2, 0, "Enemy Health Nameplates")
		AddModuleModeCard(P, 0, -18, 498, NS.MODULE_BY_KEY.Nameplates, true)
		AddDBChoice(P, 0, -58, 498, "Minimal Bar Size",
			{ { label = "Compact", value = 1 }, { label = "Medium", value = 2 }, { label = "Wide", value = 3 } }, "plates", "sizeMode", 2, UpdatePlates)
		AddDBToggle(P, 0, -96, 498, "Category Colors (|cffe6242eNormal|r · |cffad42faElite|r · |cffff801aLair|r · |cffffd166Objective|r)", "plates", "colorRarityNames", false, UpdatePlates)
		AddDBToggle(P, 0, -132, 498, "Show Name on Normal Monsters", "plates", "showNormalNames", false, UpdatePlates)
		AddSectionLabel(P, 2, -176, "Damage Numbers (Side Feed vs Floating)")
		AddModuleModeCard(P, 0, -194, 498, NS.MODULE_BY_KEY.DamageFeed, true)
		AddSectionLabel(P, 2, -240, "Run Objectives, Elites & Lairs (2 Tabs)")
		AddModuleModeCard(P, 0, -258, 498, NS.MODULE_BY_KEY.RunObjectives, true)
		AddChoiceRow(P, 0, -298, 498, "Objectives Tab",
			{ { label = "Bosses", value = 1 }, { label = "Elites & Lairs", value = 2 } },
			function() return (NS.DB and NS.DB.objectivesTab) or 1 end,
			function(v) NS.DB.objectivesTab = v; UpdateHUD() end)
		AddSectionLabel(P, 2, -342, "Event Banner & Boss Horn")
		AddModuleModeCard(P, 0, -360, 498, NS.MODULE_BY_KEY.EventBanner, true)
		AddDBToggle(P, 0, -398, 498, "Play Boss Spawn Horn Audio", "banner", "playHorn", true)
		EditorUI.pageWrappers[3] = wrap
	end

	do
		local wrap, P = CreateScrollablePage(516)
		AddSectionLabel(P, 2, 0, "Damage & Heal Meter (5 Tabs)")
		AddModuleModeCard(P, 0, -18, 498, NS.MODULE_BY_KEY.MeterPanel, true)
		AddChoiceRow(P, 0, -58, 498, "Active Tab",
			{ { label = "DPS", value = 1 }, { label = "Total", value = 2 }, { label = "Party", value = 3 }, { label = "Boss", value = 4 }, { label = "Heal", value = 5 } },
			function() return (NS.DB and NS.DB.meterTab) or 1 end,
			function(v) NS.DB.meterTab = v; UpdateHUD() end)
		AddActionBtn(P, 0, -96, 498, 30, function() return "|cffffcc55" .. L["Sync / Reset Meter"] .. "|r" end,
			function() if NS.Modules.MeterPanel and NS.Modules.MeterPanel.Reset then NS.Modules.MeterPanel.Reset() end; UpdateHUD() end, "gold")
		AddSectionLabel(P, 2, -140, "Center HUD, Target Frame & Actionbar Cooldowns")
		AddModuleModeCard(P, 0, -158, 498, NS.MODULE_BY_KEY.PlayerHUD, true)
		AddDBChoice(P, 0, -198, 498, "Actionbar Cooldown Style",
			{ { label = "Curtain", value = "curtain" }, { label = "Radial", value = "radial" }, { label = "Clean", value = "clean" } },
			"hud", "cdStyle", "curtain", UpdateHUD)
		AddDBToggle(P, 0, -236, 245, "Show Cooldown Numbers", "hud", "showCdNumbers", true, UpdateHUD)
		AddDBToggle(P, 253, -236, 245, "Hide Short GCD (<1.5s)", "hud", "hideShortGCD", false, UpdateHUD)
		AddModuleModeCard(P, 0, -276, 498, NS.MODULE_BY_KEY.TargetFrame, true)
		AddModuleModeCard(P, 0, -316, 498, NS.MODULE_BY_KEY.SummonTracker, true)
		AddModuleModeCard(P, 0, -356, 498, NS.MODULE_BY_KEY.ClassExtra, true)
		AddModuleModeCard(P, 0, -396, 498, NS.MODULE_BY_KEY.HolidayCurrency, true)
		AddInfoCard(P, -438, 60, { 0.045, 0.060, 0.092, 0.90 }, { 0.16, 0.20, 0.30, 0.70 },
			"|cff00ffccAuto-Hiding Modular HUD:|r\n"
			.. "• Target, Summons, Class Extra & Holiday panels auto-hide whenever inactive.")
		EditorUI.pageWrappers[4] = wrap
	end

	do
		local wrap, P = CreateScrollablePage(430)
		AddSectionLabel(P, 2, 0, "Run Loot & Drops Panel (v0.8.10)")
		AddModuleModeCard(P, 0, -18, 498, NS.MODULE_BY_KEY.LootPanel, true)
		AddDBChoice(P, 0, -58, 498, "Minimum Drop Quality",
			{ { label = "All", value = 0 }, { label = "Green+", value = 2 }, { label = "Blue+", value = 3 }, { label = "Epic+", value = 4 } },
			"loot", "minQuality", 0, UpdateHUD)
		AddDBChoice(P, 0, -96, 498, "Drop Filter",
			{ { label = "Armor", value = "armor" }, { label = "Armor+Wpn", value = "gear" }, { label = "Gear+Jewel", value = "equip" }, { label = "All", value = "all" } },
			"loot", "filterMode", "armor", UpdateHUD)
		AddDBToggle(P, 0, -134, 498, "Show Upgrades Only (0.8.10 ▲UP / Ground Sacks)", "loot", "upgradesOnly", false, UpdateHUD)
		AddDBToggle(P, 0, -170, 498, "Auto-hide panel when there is no loot", "loot", "hideWhenEmpty", false, UpdateHUD)
		AddDBToggle(P, 0, -206, 498, "Also keep native Game Loot HUD (AZS) visible", "loot", "keepNativeLoot", false,
			function() if NS.SuppressNativeAndBlizzardUI then NS.SuppressNativeAndBlizzardUI() end; UpdateHUD() end)
		AddActionBtn(P, 0, -250, 498, 32, function() return "|cffffcc55" .. L["Reset Session Drops, Chests & Gold History"] .. "|r" end,
			function() if NS.Modules.LootPanel then NS.Modules.LootPanel.Reset() end; UpdateHUD() end, "gold")
		AddInfoCard(P, -294, 78, { 0.045, 0.060, 0.092, 0.90 }, { 0.16, 0.20, 0.30, 0.70 },
			"|cff00ffcc0.8.10 Loot Mechanics:|r Displays Star tiers (|cffffea89★|r), Set items (|cff33ff66SET|r), Upgrades (|cff55ff88▲UP|r), Greater Affixes, and nearby |cff76e8d6[GROUND]|r loot sacks. Click any |cff76e8d6[GROUND]|r row to pick it up, hover for full affix stats, or |cffffea89Shift+Click|r to link in chat.")
		EditorUI.pageWrappers[5] = wrap
	end

	do
		local wrap, P = CreateScrollablePage(496)
		AddSectionLabel(P, 2, 0, "Minimap (WoW Terrain + Minimal UI Border)")
		AddModuleModeCard(P, 0, -18, 498, NS.MODULE_BY_KEY.Minimap, true)
		AddDBToggle(P, 0, -58, 245, "Show Zone Name Header", "minimap", "showZoneName", true, UpdateHUD)
		AddToggleRow(P, 253, -58, 245, "Rotate Minimap with Player",
			function() return type(_G.GetCVar) == "function" and _G.GetCVar("rotateMinimap") == "1" end,
			function(v) if type(_G.SetCVar) == "function" then pcall(_G.SetCVar, "rotateMinimap", v and "1" or "0") end end)
		AddDBToggle(P, 0, -94, 498, "Show Elite Monster Markers on Minimap (|cffc466ffPurple Diamonds|r)", "minimap", "showElites", true, UpdateHUD)
		AddSectionLabel(P, 2, -140, "360° Compass (Camera-Aligned)")
		AddModuleModeCard(P, 0, -158, 498, NS.MODULE_BY_KEY.Compass, true)
		AddSliderRow(P, 0, -198, 498, function() return "|cffe2e8f0" .. L["360° Compass Radius (Drag to resize)"] .. "|r" end, 80, 260, 4,
			function() return NS.DB.compass.radius or 152 end,
			function(v) NS.DB.compass.radius = v; if NS.MovableFrames.Compass then NS.RestoreBoxLayout("Compass", NS.MovableFrames.Compass) end end,
			function(v) return fmt("%dpx", v) end)
		AddDBChoice(P, 0, -254, 498, "When to Show Arrows",
			{ { label = "Off-Screen Only", value = true }, { label = "All on Map", value = false } }, "compass", "onlyOffscreen", true)
		AddSectionLabel(P, 2, -300, "Compass Tracking Filters")
		AddDBToggle(P, 0, -318, 245, "Chests (Normal & Boss)", "compass", "showChests", false)
		AddDBToggle(P, 253, -318, 245, "Lairs", "compass", "showLairs", false)
		AddDBToggle(P, 0, -354, 245, "Portals, Totems & Pings", "compass", "showPortalsTotems", false)
		AddDBToggle(P, 253, -354, 245, "Downed Allies", "compass", "showDowned", false)
		AddDBToggle(P, 0, -390, 245, "Active Bosses", "compass", "showBosses", false)
		AddToggleRow(P, 253, -390, 245, "3D World Crystals",
			function() return NS.GetModuleMode("WorldPins") == "minimal" end,
			function(v) NS.SetModuleMode("WorldPins", v and "minimal" or "off") end)
		EditorUI.pageWrappers[6] = wrap
	end

	do
		local wrap, P = CreateScrollablePage(638)
		AddSectionLabel(P, 2, 0, "Interface Language / Idioma")
		local langBtns = {}
		local langs = NS.LANGUAGES or { { key = "auto", label = "Auto" }, { key = "enUS", label = "English" }, { key = "ptBR", label = "Português" }, { key = "zhCN", label = "简体中文", font = "Fonts\\ZCOOLKUAILE.TTF" } }
		local lW = floor((498 - (#langs - 1) * 6) / #langs)
		for i = 1, #langs do
			local ld = langs[i]
			local lb = CreateFrame("Button", nil, P)
			lb:SetSize(lW, 30)
			lb:SetPoint("TOPLEFT", P, "TOPLEFT", (i - 1) * (lW + 6), -18)
			ApplyCardPanel(lb); AttachHoverTint(lb)
			lb._langKey = ld.key
			if ld.font then
				lb.txt = lb:CreateFontString(nil, "OVERLAY")
				lb.txt:SetFont(ld.font, 11, "OUTLINE")
				lb.txt:SetPoint("CENTER", lb, "CENTER", 0, 0)
			else
				lb.txt = NS.CreateFontText(lb, -1, "CENTER")
				lb.txt:SetPoint("CENTER", lb, "CENTER", 0, 0)
			end
			lb.txt:SetText(ld.label)
			lb:SetScript("OnClick", function()
				NS.PlayUISound("UChatScrollButton")
				if NS.ApplyLanguage then NS.ApplyLanguage(ld.key) end
				RefreshEditorControls()
			end)
			langBtns[i] = lb
		end
		EditorUI.refreshables[#EditorUI.refreshables + 1] = function()
			local cur = (NS.DB and NS.DB.language) or "auto"
			for i = 1, #langBtns do
				local lb = langBtns[i]
				local isSel = (lb._langKey == cur)
				lb._isActive = isSel
				if isSel then
					lb:SetBackdropColor(THEME.activeBg[1], THEME.activeBg[2], THEME.activeBg[3], THEME.activeBg[4])
					SetFlatBorder(lb, THEME.activeBorder[1], THEME.activeBorder[2], THEME.activeBorder[3], 1.0)
					lb.txt:SetTextColor(0.95, 1, 0.96, 1)
				else
					lb:SetBackdropColor(THEME.cardBg[1], THEME.cardBg[2], THEME.cardBg[3], THEME.cardBg[4])
					SetFlatBorder(lb, THEME.cardBorder[1], THEME.cardBorder[2], THEME.cardBorder[3], THEME.cardBorder[4])
					lb.txt:SetTextColor(0.76, 0.82, 0.90, 1)
				end
			end
		end

		AddSectionLabel(P, 2, -62, "Expansion Color Theme (Click to switch entire UI live)")
		local themeCards = {}
		local order = NS.THEME_ORDER or { "classic", "tbc", "wotlk", "cataclysm" }
		for i = 1, #order do
			local tk = order[i]
			local td = NS.THEMES and NS.THEMES[tk]
			if td then
				local tc = CreateFrame("Button", nil, P)
				tc:SetSize(245, 50)
				tc:SetPoint("TOPLEFT", P, "TOPLEFT", ((i - 1) % 2) * 253, -80 - floor((i - 1) / 2) * 56)
				ApplyCardPanel(tc); AttachHoverTint(tc)
				tc._themeKey = tk
				local sw = td.editor and td.editor.swatches
				for s = 1, 3 do
					local bar = tc:CreateTexture(nil, "ARTWORK")
					bar:SetSize(18, 8)
					bar:SetPoint("TOPRIGHT", tc, "TOPRIGHT", -10 - (3 - s) * 21, -10)
					bar:SetTexture(blank)
					local sc = sw and sw[s] or { 0.8, 0.8, 0.8 }
					bar:SetVertexColor(sc[1], sc[2], sc[3], 1)
				end
				tc.title = NS.CreateFontText(tc, 0, "LEFT")
				tc.title:SetPoint("TOPLEFT", tc, "TOPLEFT", 11, -8)
				tc.title:SetText(((td.hex and td.hex.accent) or "|cffffffff") .. td.name .. "|r")
				tc.sub = NS.CreateFontText(tc, -2, "LEFT")
				tc.sub:SetPoint("BOTTOMLEFT", tc, "BOTTOMLEFT", 11, 9)
				tc.sub:SetPoint("RIGHT", tc, "RIGHT", -10, 0)
				tc.sub:SetText("|cff9aa6b8" .. (td.sub or "") .. "|r")
				tc:SetScript("OnClick", function()
					NS.PlayUISound("UChatScrollButton")
					if NS.ApplyTheme then NS.ApplyTheme(tk) end
				end)
				themeCards[#themeCards + 1] = tc
			end
		end
		EditorUI.refreshables[#EditorUI.refreshables + 1] = function()
			local cur = (NS.DB and NS.DB.theme) or "classic"
			for i = 1, #themeCards do
				local tc = themeCards[i]
				local td = NS.THEMES and NS.THEMES[tc._themeKey]
				local isSel = (tc._themeKey == cur)
				tc._isActive = isSel
				if isSel and td and td.editor then
					local abg, abd = td.editor.activeBg, td.editor.activeBorder
					tc:SetBackdropColor(abg[1], abg[2], abg[3], abg[4])
					SetFlatBorder(tc, abd[1], abd[2], abd[3], 1.0)
				else
					tc:SetBackdropColor(THEME.cardBg[1], THEME.cardBg[2], THEME.cardBg[3], THEME.cardBg[4])
					SetFlatBorder(tc, THEME.cardBorder[1], THEME.cardBorder[2], THEME.cardBorder[3], THEME.cardBorder[4])
				end
			end
		end

		AddSectionLabel(P, 2, -200, "Font Style (Click to switch live)")
		local fontCards = {}
		for i = 1, #FONTS do
			local fc = CreateFrame("Button", nil, P)
			fc:SetSize(245, 34); fc:SetPoint("TOPLEFT", P, "TOPLEFT", ((i - 1) % 2) * 253, -218 - floor((i - 1) / 2) * 40)
			ApplyCardPanel(fc); AttachHoverTint(fc)
			local preview = fc:CreateFontString(nil, "OVERLAY")
			preview:SetFont(FONTS[i].path, 11, "OUTLINE"); preview:SetPoint("CENTER", fc, "CENTER", 0, 0); preview:SetText(FONTS[i].name)
			fc.preview = preview
			local idx = i
			fc:SetScript("OnClick", function() NS.PlayUISound("UChatScrollButton"); NS.DB.fontIndex = idx; NS.RefreshAllFonts(); RefreshEditorControls() end)
			fontCards[i] = fc
		end
		EditorUI.refreshables[#EditorUI.refreshables + 1] = function()
			local cur = NS.DB.fontIndex or 1
			for i = 1, #fontCards do
				local fc, isSel = fontCards[i], (i == cur)
				fc._isActive = isSel
				if isSel then fc:SetBackdropColor(THEME.activeBg[1], THEME.activeBg[2], THEME.activeBg[3], THEME.activeBg[4]); SetFlatBorder(fc, THEME.activeBorder[1], THEME.activeBorder[2], THEME.activeBorder[3], 1); fc.preview:SetTextColor(0.95, 1, 0.96, 1)
				else fc:SetBackdropColor(THEME.cardBg[1], THEME.cardBg[2], THEME.cardBg[3], THEME.cardBg[4]); SetFlatBorder(fc, THEME.cardBorder[1], THEME.cardBorder[2], THEME.cardBorder[3], THEME.cardBorder[4]); fc.preview:SetTextColor(0.76, 0.82, 0.90, 1) end
			end
		end
		local afterFontY = -218 - (floor((#FONTS - 1) / 2) + 1) * 40 - 6
		AddSliderRow(P, 0, afterFontY, 498, function() return "|cffe2e8f0" .. L["Base Font Size (9 / 11 / 13 Tier Scale)"] .. "|r" end, 9, 16, 1,
			function() return NS.DB.fontSize or 11 end, function(v) NS.DB.fontSize = v; NS.RefreshAllFonts() end, function(v) return fmt("%dpx", v) end)
		AddSectionLabel(P, 2, afterFontY - 64, "Gameplay & Chat Preferences")
		AddToggleRow(P, 0, afterFontY - 82, 498, "Store Level-Ups to open with [T]",
			function() return type(_G.AZS_IsStoringLevels) == "function" and _G.AZS_IsStoringLevels() or false end,
			function(v) if type(_G.AZS_SetStoringLevels) == "function" then _G.AZS_SetStoringLevels(v) end end)
		AddModuleModeCard(P, 0, afterFontY - 118, 498, NS.MODULE_BY_KEY.Chat, true)
		AddSectionLabel(P, 2, afterFontY - 166, "Sync & Maintenance")
		AddActionBtn(P, 0, afterFontY - 184, 498, 30, function() return "|cff00ffcc" .. L["Force Server Sync (AZSCMD sync)"] .. "|r" end,
			function() SendAddonMessage("AZSCMD", "sync", "PARTY") end, "cyan")
		AddActionBtn(P, 0, afterFontY - 222, 498, 30, function() return "|cffff6b6b" .. L["Restore All Default Settings"] .. "|r" end, ResetEntireUI, "red")
		EditorUI.pageWrappers[7] = wrap
	end

	-- ============================================================================
	-- Preset Export / Import Modal Popup (Copy-Paste String Sharing)
	-- ============================================================================
	local PresetModal = CreateFrame("Frame", "AZS_MinUI_PresetModal", UIParent)
	PresetModal._azsMinUI = true
	PresetModal:SetSize(514, 336)
	PresetModal:SetPoint("CENTER", UIParent, "CENTER", 0, 24)
	PresetModal:SetFrameStrata("FULLSCREEN_DIALOG")
	PresetModal:SetToplevel(true)
	PresetModal:SetMovable(true)
	PresetModal:SetClampedToScreen(true)
	PresetModal:EnableMouse(true)
	PresetModal:RegisterForDrag("LeftButton")
	PresetModal:SetScript("OnDragStart", PresetModal.StartMoving)
	PresetModal:SetScript("OnDragStop", PresetModal.StopMovingOrSizing)
	ApplyCardPanel(PresetModal, THEME.winBg, THEME.winBorder)
	PresetModal:Hide()
	if type(_G.UISpecialFrames) == "table" then
		local foundModal = false
		for i = 1, #_G.UISpecialFrames do if _G.UISpecialFrames[i] == "AZS_MinUI_PresetModal" then foundModal = true; break end end
		if not foundModal then _G.UISpecialFrames[#_G.UISpecialFrames + 1] = "AZS_MinUI_PresetModal" end
	end

	local pmTopGlow = PresetModal:CreateTexture(nil, "OVERLAY")
	pmTopGlow:SetTexture(blank); pmTopGlow:SetVertexColor(THEME.teal[1], THEME.teal[2], THEME.teal[3], 0.90); pmTopGlow:SetHeight(2)
	pmTopGlow:SetPoint("TOPLEFT", PresetModal, "TOPLEFT", 1, -1); pmTopGlow:SetPoint("TOPRIGHT", PresetModal, "TOPRIGHT", -1, -1)

	local pmTitle = NS.CreateFontText(PresetModal, 1, "LEFT")
	pmTitle:SetPoint("TOPLEFT", PresetModal, "TOPLEFT", 16, -13)
	local pmSub = NS.CreateFontText(PresetModal, -2, "LEFT")
	pmSub:SetPoint("TOPLEFT", PresetModal, "TOPLEFT", 16, -32)
	pmSub:SetPoint("RIGHT", PresetModal, "RIGHT", -48, 0)

	local pmClose = CreateFrame("Button", nil, PresetModal)
	pmClose:SetSize(26, 24); pmClose:SetPoint("TOPRIGHT", PresetModal, "TOPRIGHT", -12, -11)
	ApplyCardPanel(pmClose, { 0.18, 0.06, 0.08, 0.92 }, { 0.75, 0.25, 0.30, 0.85 }); AttachHoverTint(pmClose)
	pmClose.txt = NS.CreateFontText(pmClose, 0, "CENTER"); pmClose.txt:SetPoint("CENTER", 0, 0); pmClose.txt:SetText("|cffff6b6bX|r")
	pmClose:SetScript("OnClick", function() NS.PlayUISound("igMainMenuClose"); PresetModal:Hide() end)

	local pmNameRow = CreateFrame("Frame", nil, PresetModal)
	pmNameRow:SetSize(482, 28); pmNameRow:SetPoint("TOPLEFT", PresetModal, "TOPLEFT", 16, -54)
	local pmNameLbl = NS.CreateFontText(pmNameRow, -1, "LEFT")
	pmNameLbl:SetPoint("LEFT", pmNameRow, "LEFT", 0, 0)
	local pmNameBoxBg = CreateFrame("Frame", nil, pmNameRow)
	pmNameBoxBg:SetSize(372, 26); pmNameBoxBg:SetPoint("RIGHT", pmNameRow, "RIGHT", 0, 0)
	ApplyCardPanel(pmNameBoxBg, { 0.03, 0.04, 0.06, 0.96 }, { 0.25, 0.32, 0.42, 0.90 })
	local pmNameEdit = CreateFrame("EditBox", "AZS_MinUI_PresetImportName", pmNameBoxBg)
	pmNameEdit:SetPoint("TOPLEFT", pmNameBoxBg, "TOPLEFT", 8, -3); pmNameEdit:SetPoint("BOTTOMRIGHT", pmNameBoxBg, "BOTTOMRIGHT", -8, 3)
	pmNameEdit:SetAutoFocus(false); pmNameEdit:SetMaxLetters(28)
	pmNameEdit:SetFontObject(ChatFontNormal)
	pmNameEdit:SetTextColor(0.95, 0.97, 1.0, 1)
	pmNameEdit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	local pmNameUserTyped = false
	pmNameEdit:SetScript("OnTextChanged", function(self, isUser) if isUser then pmNameUserTyped = true end end)

	local pmTextBg = CreateFrame("Frame", nil, PresetModal)
	pmTextBg:SetPoint("TOPLEFT", PresetModal, "TOPLEFT", 16, -88)
	pmTextBg:SetPoint("BOTTOMRIGHT", PresetModal, "BOTTOMRIGHT", -16, 70)
	pmTextBg:EnableMouse(true)
	ApplyCardPanel(pmTextBg, { 0.025, 0.032, 0.048, 0.98 }, { 0.22, 0.28, 0.38, 0.90 })

	local pmScroll = CreateFrame("ScrollFrame", "AZS_MinUI_PresetModalScroll", pmTextBg, "UIPanelScrollFrameTemplate")
	pmScroll:SetPoint("TOPLEFT", pmTextBg, "TOPLEFT", 8, -8)
	pmScroll:SetPoint("BOTTOMRIGHT", pmTextBg, "BOTTOMRIGHT", -28, 8)
	local pmEdit = CreateFrame("EditBox", "AZS_MinUI_PresetModalEdit", pmScroll)
	pmEdit:SetWidth(438); pmEdit:SetHeight(240)
	pmEdit:SetMultiLine(true); pmEdit:SetAutoFocus(false); pmEdit:SetMaxLetters(0)
	pmEdit:SetFont((FONTS and FONTS[1] and FONTS[1].path) or "Fonts\\FRIZQT__.TTF", 11, "")
	pmEdit:SetTextColor(0.90, 0.98, 0.96, 1)
	pmEdit:SetScript("OnEscapePressed", function(self) self:ClearFocus(); PresetModal:Hide() end)
	pmEdit:SetScript("OnMouseUp", function(self)
		if pmMode == "export" then self:HighlightText() end
	end)
	pmScroll:SetScrollChild(pmEdit)
	pmTextBg:SetScript("OnMouseDown", function()
		pmEdit:SetFocus()
		if pmMode == "export" then pmEdit:HighlightText() end
	end)

	local pmStatus = NS.CreateFontText(PresetModal, -2, "LEFT")
	pmStatus:SetPoint("BOTTOMLEFT", PresetModal, "BOTTOMLEFT", 18, 48)
	pmStatus:SetPoint("BOTTOMRIGHT", PresetModal, "BOTTOMRIGHT", -18, 48)

	local pmMode = "export"
	local pmFeedbackFn = nil

	local function DescribeDecodeError(err)
		if err == "empty" then return "|cff94a3b8" .. L["Paste an AZSMIN1:... code from a friend above."] .. "|r" end
		if err == "bad_prefix" then return "|cffff6b6b" .. L["Invalid code: must start with AZSMIN1:"] .. "|r" end
		if err == "bad_checksum" or err == "bad_length" or err == "bad_char" or err == "bad_pad" then
			return "|cffff6b6b" .. L["Incomplete or corrupted preset code (copy the full string)."] .. "|r"
		end
		return "|cffff6b6b" .. L["Could not read preset code."] .. " (" .. tostring(err or "?") .. ")|r"
	end

	local function ValidateImportBox()
		if pmMode ~= "import" then return end
		local txt = pmEdit:GetText() or ""
		local info, err = NS.DecodePresetString(txt)
		if info then
			if not pmNameUserTyped then pmNameEdit:SetText(info.name or "") end
			pmStatus:SetText(fmt("|cff44ffaa" .. L["Valid preset: %s · Theme: %s · %d custom boxes"] .. "|r",
				info.name or "?", info.theme or "classic", info.customBoxes or 0))
		else
			pmStatus:SetText(DescribeDecodeError(err))
		end
	end
	pmEdit:SetScript("OnTextChanged", function()
		if pmMode == "import" then ValidateImportBox() end
	end)

	local pmBtnSelect = CreateFrame("Button", nil, PresetModal)
	pmBtnSelect:SetSize(236, 28); pmBtnSelect:SetPoint("BOTTOMLEFT", PresetModal, "BOTTOMLEFT", 16, 12)
	ApplyCardPanel(pmBtnSelect, BTN_STYLES.cyan.bg, BTN_STYLES.cyan.bd); AttachHoverTint(pmBtnSelect)
	pmBtnSelect.txt = NS.CreateFontText(pmBtnSelect, -1, "CENTER"); pmBtnSelect.txt:SetPoint("CENTER", 0, 0)
	pmBtnSelect:SetScript("OnClick", function()
		NS.PlayUISound("UChatScrollButton")
		pmEdit:SetFocus(); pmEdit:HighlightText()
	end)

	local pmBtnClose2 = CreateFrame("Button", nil, PresetModal)
	pmBtnClose2:SetSize(236, 28); pmBtnClose2:SetPoint("BOTTOMRIGHT", PresetModal, "BOTTOMRIGHT", -16, 12)
	ApplyCardPanel(pmBtnClose2, THEME.cardBg, THEME.cardBorder); AttachHoverTint(pmBtnClose2)
	pmBtnClose2.txt = NS.CreateFontText(pmBtnClose2, -1, "CENTER"); pmBtnClose2.txt:SetPoint("CENTER", 0, 0)
	pmBtnClose2:SetScript("OnClick", function() NS.PlayUISound("igMainMenuClose"); PresetModal:Hide() end)

	local pmBtnSaveApply = CreateFrame("Button", nil, PresetModal)
	pmBtnSaveApply:SetSize(188, 28); pmBtnSaveApply:SetPoint("BOTTOMLEFT", PresetModal, "BOTTOMLEFT", 16, 12)
	ApplyCardPanel(pmBtnSaveApply, BTN_STYLES.teal.bg, BTN_STYLES.teal.bd); AttachHoverTint(pmBtnSaveApply)
	pmBtnSaveApply.txt = NS.CreateFontText(pmBtnSaveApply, -1, "CENTER"); pmBtnSaveApply.txt:SetPoint("CENTER", 0, 0)
	pmBtnSaveApply:SetScript("OnClick", function()
		NS.PlayUISound("UChatScrollButton")
		local ok, res = NS.ImportPresetString(pmEdit:GetText() or "", pmNameEdit:GetText() or "", true)
		if ok then
			PresetModal:Hide()
			if pmFeedbackFn then pmFeedbackFn("|cff44ffaa" .. fmt(L["Imported & saved preset: %s"], res) .. "|r") end
			RefreshEditorControls()
		else
			pmStatus:SetText(DescribeDecodeError(res))
		end
	end)

	local pmBtnApplyOnly = CreateFrame("Button", nil, PresetModal)
	pmBtnApplyOnly:SetSize(172, 28); pmBtnApplyOnly:SetPoint("LEFT", pmBtnSaveApply, "RIGHT", 8, 0)
	ApplyCardPanel(pmBtnApplyOnly, BTN_STYLES.gold.bg, BTN_STYLES.gold.bd); AttachHoverTint(pmBtnApplyOnly)
	pmBtnApplyOnly.txt = NS.CreateFontText(pmBtnApplyOnly, -1, "CENTER"); pmBtnApplyOnly.txt:SetPoint("CENTER", 0, 0)
	pmBtnApplyOnly:SetScript("OnClick", function()
		NS.PlayUISound("UChatScrollButton")
		local ok, res = NS.ImportPresetString(pmEdit:GetText() or "", pmNameEdit:GetText() or "", false)
		if ok then
			PresetModal:Hide()
			if pmFeedbackFn then pmFeedbackFn("|cffffea89" .. fmt(L["Applied imported preset: %s"], res) .. "|r") end
			RefreshEditorControls()
		else
			pmStatus:SetText(DescribeDecodeError(res))
		end
	end)

	local pmBtnClear = CreateFrame("Button", nil, PresetModal)
	pmBtnClear:SetSize(106, 28); pmBtnClear:SetPoint("BOTTOMRIGHT", PresetModal, "BOTTOMRIGHT", -16, 12)
	ApplyCardPanel(pmBtnClear, BTN_STYLES.red.bg, BTN_STYLES.red.bd); AttachHoverTint(pmBtnClear)
	pmBtnClear.txt = NS.CreateFontText(pmBtnClear, -1, "CENTER"); pmBtnClear.txt:SetPoint("CENTER", 0, 0)
	pmBtnClear:SetScript("OnClick", function()
		NS.PlayUISound("UChatScrollButton")
		pmNameUserTyped = false
		pmNameEdit:SetText("")
		pmEdit:SetText("")
		ValidateImportBox()
		pmEdit:SetFocus()
	end)

	local function OpenExportModal(nameOrNil)
		local code, pName = NS.ExportPresetString(nameOrNil)
		if not code then return end
		pmMode = "export"
		ApplyCardPanel(PresetModal, THEME.winBg, THEME.winBorder)
		pmTopGlow:SetVertexColor(THEME.teal[1], THEME.teal[2], THEME.teal[3], 0.90)
		pmTitle:SetText("|cff00ffcc" .. L["Export Preset Code"] .. "|r")
		pmSub:SetText("|cff9aa6b8" .. L["Press Ctrl+C to copy this string and send it to a friend."] .. "|r")
		pmNameRow:Hide()
		pmTextBg:ClearAllPoints()
		pmTextBg:SetPoint("TOPLEFT", PresetModal, "TOPLEFT", 16, -56)
		pmTextBg:SetPoint("BOTTOMRIGHT", PresetModal, "BOTTOMRIGHT", -16, 70)
		pmBtnSelect.txt:SetText("|cff00ffcc" .. L["Select All (Ctrl+C)"] .. "|r")
		pmBtnClose2.txt:SetText("|cffe2e8f0" .. L["Close"] .. "|r")
		pmBtnSelect:Show(); pmBtnClose2:Show()
		pmBtnSaveApply:Hide(); pmBtnApplyOnly:Hide(); pmBtnClear:Hide()
		pmEdit:SetText(code)
		pmEdit:SetCursorPosition(0)
		if pmScroll.UpdateScrollChildRect then pmScroll:UpdateScrollChildRect() end
		pmStatus:SetText(fmt("|cff76e8d6" .. L["Preset: %s · %d chars · Ready to copy"] .. "|r", pName or "?", #code))
		PresetModal:Show()
		pmEdit:SetFocus()
		pmEdit:HighlightText()
	end

	local function OpenImportModal()
		pmMode = "import"
		pmNameUserTyped = false
		ApplyCardPanel(PresetModal, THEME.winBg, THEME.winBorder)
		pmTopGlow:SetVertexColor(THEME.gold[1], THEME.gold[2], THEME.gold[3], 0.90)
		pmTitle:SetText("|cffffea89" .. L["Import Preset from Friend"] .. "|r")
		pmSub:SetText("|cff9aa6b8" .. L["Press Ctrl+V below to paste an AZSMIN1:... code."] .. "|r")
		pmNameLbl:SetText("|cffe2e8f0" .. L["Save as:"] .. "|r")
		pmNameRow:Show()
		pmTextBg:ClearAllPoints()
		pmTextBg:SetPoint("TOPLEFT", PresetModal, "TOPLEFT", 16, -88)
		pmTextBg:SetPoint("BOTTOMRIGHT", PresetModal, "BOTTOMRIGHT", -16, 70)
		pmBtnSaveApply.txt:SetText("|cff44ffaa" .. L["Save & Apply"] .. "|r")
		pmBtnApplyOnly.txt:SetText("|cffffea89" .. L["Apply Only"] .. "|r")
		pmBtnClear.txt:SetText("|cffff6b6b" .. L["Clear"] .. "|r")
		pmBtnSelect:Hide(); pmBtnClose2:Hide()
		pmBtnSaveApply:Show(); pmBtnApplyOnly:Show(); pmBtnClear:Show()
		pmNameEdit:SetText("")
		pmEdit:SetText("")
		ValidateImportBox()
		PresetModal:Show()
		pmEdit:SetFocus()
	end

	EditorUI.OpenExportModal = OpenExportModal
	EditorUI.OpenImportModal = OpenImportModal

	-- ============================================================================
	-- Page 8: Presets & Share (Save, Load, Delete, Export & Import)
	-- ============================================================================
	do
		local wrap, P = CreateScrollablePage(460)
		AddSectionLabel(P, 2, 0, "Save Current Layout as Preset")

		local inputBg = CreateFrame("Frame", nil, P)
		inputBg:SetSize(338, 30); inputBg:SetPoint("TOPLEFT", P, "TOPLEFT", 0, -18)
		ApplyCardPanel(inputBg, { 0.03, 0.04, 0.06, 0.95 }, { 0.24, 0.30, 0.40, 0.90 })
		local nameInput = CreateFrame("EditBox", "AZS_MinUI_PresetNameInput", inputBg)
		nameInput:SetPoint("TOPLEFT", inputBg, "TOPLEFT", 10, -4); nameInput:SetPoint("BOTTOMRIGHT", inputBg, "BOTTOMRIGHT", -10, 4)
		nameInput:SetAutoFocus(false); nameInput:SetMaxLetters(28)
		nameInput:SetFontObject(ChatFontNormal)
		nameInput:SetTextColor(0.95, 0.97, 1.0, 1)
		local placeholder = NS.CreateFontText(inputBg, -2, "LEFT")
		placeholder:SetPoint("LEFT", inputBg, "LEFT", 10, 0)
		placeholder:SetText("|cff64748b" .. L["Preset name (e.g. DK Heroic, Raid)..."] .. "|r")
		nameInput:SetScript("OnTextChanged", function(self)
			if (self:GetText() or "") == "" then placeholder:Show() else placeholder:Hide() end
		end)
		nameInput:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

		local feedbackTxt = NS.CreateFontText(P, -2, "LEFT")
		feedbackTxt:SetPoint("TOPLEFT", P, "TOPLEFT", 2, -54)
		feedbackTxt:SetPoint("RIGHT", P, "RIGHT", -2, 0)
		local lastFeedback = ""
		pmFeedbackFn = function(msg) lastFeedback = msg or ""; feedbackTxt:SetText(lastFeedback) end

		local function DoSaveFromInput()
			local rawName = nameInput:GetText() or ""
			if rawName == "" then
				rawName = (NS.DB and NS.DB.activePreset) or ("Preset " .. tostring(#(NS.ListPresets and NS.ListPresets() or {}) + 1))
			end
			local ok, savedName = NS.SavePreset(rawName)
			if ok then
				nameInput:SetText(""); nameInput:ClearFocus()
				lastFeedback = "|cff44ffaa" .. fmt(L["Saved preset: %s"], savedName) .. "|r"
			else
				lastFeedback = "|cffff6b6b" .. L["Enter a valid preset name."] .. "|r"
			end
			RefreshEditorControls()
		end
		nameInput:SetScript("OnEnterPressed", function() NS.PlayUISound("UChatScrollButton"); DoSaveFromInput() end)

		AddActionBtn(P, 346, -18, 152, 30, function() return "|cff44ffaa" .. L["Save Preset"] .. "|r" end, DoSaveFromInput, "teal")

		AddSectionLabel(P, 2, -78, "Share with a Friend (Export / Import)")
		AddActionBtn(P, 0, -96, 245, 32, function() return "|cff00ffcc" .. L["Export Current UI"] .. "|r" end,
			function() OpenExportModal(nil) end, "cyan")
		AddActionBtn(P, 253, -96, 245, 32, function() return "|cffffea89" .. L["Import from Friend"] .. "|r" end,
			function() OpenImportModal() end, "gold")

		AddSectionLabel(P, 2, -142, "Saved Presets")

		local emptyCard = CreateFrame("Frame", nil, P)
		emptyCard:SetSize(498, 66); emptyCard:SetPoint("TOPLEFT", P, "TOPLEFT", 0, -160)
		ApplyCardPanel(emptyCard, { 0.045, 0.060, 0.092, 0.90 }, { 0.16, 0.20, 0.30, 0.70 })
		local emptyTxt = NS.CreateFontText(emptyCard, -2, "LEFT")
		emptyTxt:SetPoint("TOPLEFT", emptyCard, "TOPLEFT", 12, -10); emptyTxt:SetPoint("BOTTOMRIGHT", emptyCard, "BOTTOMRIGHT", -12, 8)

		local MAX_PRESET_ROWS = 16
		local presetRows = {}
		for r = 1, MAX_PRESET_ROWS do
			local row = CreateFrame("Frame", nil, P)
			row:SetSize(498, 42); row:SetPoint("TOPLEFT", P, "TOPLEFT", 0, -160 - (r - 1) * 48)
			ApplyCardPanel(row)
			row.dot = row:CreateTexture(nil, "ARTWORK")
			row.dot:SetSize(8, 8); row.dot:SetPoint("LEFT", row, "LEFT", 11, 0); row.dot:SetTexture(blank)
			row.title = NS.CreateFontText(row, 0, "LEFT")
			row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 26, -6); row.title:SetWidth(275)
			row.sub = NS.CreateFontText(row, -3, "LEFT")
			row.sub:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 26, 7); row.sub:SetWidth(275)

			row.delBtn = CreateFrame("Button", nil, row)
			row.delBtn:SetSize(28, 24); row.delBtn:SetPoint("RIGHT", row, "RIGHT", -8, 0)
			ApplyCardPanel(row.delBtn, BTN_STYLES.red.bg, BTN_STYLES.red.bd); AttachHoverTint(row.delBtn)
			row.delBtn.txt = NS.CreateFontText(row.delBtn, -2, "CENTER"); row.delBtn.txt:SetPoint("CENTER", 0, 0); row.delBtn.txt:SetText("|cffff6b6bX|r")

			row.expBtn = CreateFrame("Button", nil, row)
			row.expBtn:SetSize(72, 24); row.expBtn:SetPoint("RIGHT", row.delBtn, "LEFT", -6, 0)
			ApplyCardPanel(row.expBtn, BTN_STYLES.cyan.bg, BTN_STYLES.cyan.bd); AttachHoverTint(row.expBtn)
			row.expBtn.txt = NS.CreateFontText(row.expBtn, -2, "CENTER"); row.expBtn.txt:SetPoint("CENTER", 0, 0)

			row.loadBtn = CreateFrame("Button", nil, row)
			row.loadBtn:SetSize(68, 24); row.loadBtn:SetPoint("RIGHT", row.expBtn, "LEFT", -6, 0)
			ApplyCardPanel(row.loadBtn, BTN_STYLES.teal.bg, BTN_STYLES.teal.bd); AttachHoverTint(row.loadBtn)
			row.loadBtn.txt = NS.CreateFontText(row.loadBtn, -2, "CENTER"); row.loadBtn.txt:SetPoint("CENTER", 0, 0)

			row.loadBtn:SetScript("OnClick", function()
				if not row._presetName then return end
				NS.PlayUISound("UChatScrollButton")
				if NS.LoadPreset(row._presetName) then
					lastFeedback = "|cff44ffaa" .. fmt(L["Loaded preset: %s"], row._presetName) .. "|r"
					RefreshEditorControls()
				end
			end)
			row.expBtn:SetScript("OnClick", function()
				if not row._presetName then return end
				NS.PlayUISound("UChatScrollButton")
				OpenExportModal(row._presetName)
			end)
			row.delBtn:SetScript("OnClick", function()
				if not row._presetName then return end
				NS.PlayUISound("igMainMenuOptionCheckBoxOff")
				local delName = row._presetName
				if NS.DeletePreset(delName) then
					lastFeedback = "|cffff8888" .. fmt(L["Deleted preset: %s"], delName) .. "|r"
					RefreshEditorControls()
				end
			end)
			row:Hide()
			presetRows[r] = row
		end

		EditorUI.refreshables[#EditorUI.refreshables + 1] = function()
			placeholder:SetText("|cff64748b" .. L["Preset name (e.g. DK Heroic, Raid)..."] .. "|r")
			local activeName = NS.DB and NS.DB.activePreset
			if lastFeedback ~= "" then
				feedbackTxt:SetText(lastFeedback)
			elseif activeName then
				feedbackTxt:SetText("|cff9aa6b8" .. L["Active preset:"] .. "|r |cffffea89" .. activeName .. "|r")
			else
				feedbackTxt:SetText("|cff7f8ea3" .. L["Save your layout anytime or export a code to share with friends."] .. "|r")
			end
			local names = NS.ListPresets and NS.ListPresets() or {}
			if #names == 0 then
				emptyTxt:SetText("|cff00ffcc" .. L["No saved presets yet"] .. "|r\n|cff9aa6b8" .. L["Type a name above and click Save Preset, or click Import from Friend to load someone's layout."] .. "|r")
				emptyCard:Show()
				for r = 1, MAX_PRESET_ROWS do presetRows[r]:Hide() end
				P:SetHeight(250)
			else
				emptyCard:Hide()
				local shown = min(#names, MAX_PRESET_ROWS)
				for r = 1, MAX_PRESET_ROWS do
					local row = presetRows[r]
					if r <= shown then
						local pName = names[r]
						local rec = NS.DB and NS.DB.presets and NS.DB.presets[pName]
						local isAct = (pName == activeName)
						row._presetName = pName
						if isAct then
							row:SetBackdropColor(THEME.activeBg[1], THEME.activeBg[2], THEME.activeBg[3], THEME.activeBg[4])
							SetFlatBorder(row, THEME.activeBorder[1], THEME.activeBorder[2], THEME.activeBorder[3], 0.95)
							row.dot:SetVertexColor(THEME.teal[1], THEME.teal[2], THEME.teal[3], 1)
							row.title:SetText("|cffffea89" .. pName .. "|r  |cff44ffaa(" .. L["Active"] .. ")|r")
						else
							row:SetBackdropColor(THEME.cardBg[1], THEME.cardBg[2], THEME.cardBg[3], THEME.cardBg[4])
							SetFlatBorder(row, THEME.cardBorder[1], THEME.cardBorder[2], THEME.cardBorder[3], THEME.cardBorder[4])
							row.dot:SetVertexColor(0.45, 0.52, 0.62, 0.75)
							row.title:SetText("|cffffffff" .. pName .. "|r")
						end
						local thName = (rec and rec.data and rec.data.theme) or "classic"
						local stamp = (rec and rec.savedAt and rec.savedAt ~= "") and (" · " .. rec.savedAt) or ""
						row.sub:SetText("|cff8f9bad" .. L["Theme:"] .. " " .. thName .. stamp .. "|r")
						row.loadBtn.txt:SetText("|cff44ffaa" .. L["Load"] .. "|r")
						row.expBtn.txt:SetText("|cff00ffcc" .. L["Export"] .. "|r")
						row:Show()
					else
						row._presetName = nil
						row:Hide()
					end
				end
				P:SetHeight(max(250, 166 + shown * 48))
			end
			if wrap:IsShown() and wrap:GetScript("OnShow") then wrap:GetScript("OnShow")(wrap) end
		end
		EditorUI.pageWrappers[8] = wrap
	end
end

NS.EditorHooks.ApplyTheme = function(th)
	SyncEditorThemeTable(th)
	ApplyCardPanel(EditorFrame, THEME.winBg, THEME.winBorder)
	if not EditorUI.built then return end
	local p = EditorUI.themeParts
	if p.topGlow then p.topGlow:SetVertexColor(THEME.teal[1], THEME.teal[2], THEME.teal[3], 0.85) end
	if p.hdrDiv then p.hdrDiv:SetVertexColor(THEME.divider[1], THEME.divider[2], THEME.divider[3], THEME.divider[4]) end
	if p.sideDiv then p.sideDiv:SetVertexColor(THEME.divider[1], THEME.divider[2], THEME.divider[3], THEME.divider[4]) end
	if p.bannerDiv then p.bannerDiv:SetVertexColor(THEME.divider[1], THEME.divider[2], THEME.divider[3], 0.70) end
	if p.sideBg then p.sideBg:SetVertexColor(THEME.sideBg[1], THEME.sideBg[2], THEME.sideBg[3], THEME.sideBg[4]) end
	if p.bodyBg then p.bodyBg:SetVertexColor(THEME.bodyBg[1], THEME.bodyBg[2], THEME.bodyBg[3], THEME.bodyBg[4]) end
	if p.brandDot then p.brandDot:SetVertexColor(THEME.teal[1], THEME.teal[2], THEME.teal[3], 1.0) end
	if p.verBadge then
		p.verBadge:SetBackdropColor(THEME.activeBg[1], THEME.activeBg[2], THEME.activeBg[3], THEME.activeBg[4])
		p.verBadge:SetBackdropBorderColor(THEME.activeBorder[1], THEME.activeBorder[2], THEME.activeBorder[3], 0.85)
		p.verBadge.txt:SetText(((th and th.hex and th.hex.accent) or "|cff00ffcc") .. "v" .. NS.VERSION .. " MOD|r")
	end
	local accHex = (th and th.hex and th.hex.accent) or "|cff76e8d6"
	for i = 1, #EditorUI.sectionLabels do
		local lbl = EditorUI.sectionLabels[i]
		if lbl and lbl._locKey then
			local txt = L[lbl._locKey]
			lbl:SetText(accHex .. (NS.ACTIVE_LANG == "enUS" and upper(txt) or txt) .. "|r")
		end
	end
	for i = 1, #EditorUI.scrollThumbs do
		EditorUI.scrollThumbs[i]:SetVertexColor(THEME.teal[1], THEME.teal[2], THEME.teal[3], 0.80)
	end
	SelectEditorPage(EditorUI.activePage)
end

NS.EditorHooks.SelectBoxByKey = function(key, openEditor)
	for i = 1, #BOX_ORDER do if BOX_ORDER[i].key == key then EditorUI.selectedBoxIdx = i; break end end
	if openEditor then EnsureEditorBuilt(); SelectEditorPage(2); EditorFrame:Show() end
	RefreshAllOverlays(); RefreshEditorControls()
end
NS.EditorHooks.RefreshOverlays = RefreshAllOverlays
NS.EditorHooks.SyncUI = RefreshEditorControls
NS.EditorHooks.RefreshAll = function()
	NS.RefreshAllLayouts()
	if NS.UpdateMinimalHUD then NS.UpdateMinimalHUD() end
	RefreshEditorControls()
end

function NS.ToggleEditor()
	if not NS.DB then NS.InitializeDB() end
	if EditorFrame:IsShown() then
		NS.PlayUISound("igMainMenuClose"); EditorFrame:Hide()
	else
		NS.PlayUISound("igMainMenuOpen"); EnsureEditorBuilt(); SelectEditorPage(EditorUI.activePage); EditorFrame:Show()
	end
end

function NS.OpenPresetsTab()
	if not NS.DB then NS.InitializeDB() end
	EnsureEditorBuilt()
	SelectEditorPage(8)
	EditorFrame:Show()
end

function NS.OpenPresetExport(nameOrNil)
	if not NS.DB then NS.InitializeDB() end
	EnsureEditorBuilt()
	if EditorUI.OpenExportModal then EditorUI.OpenExportModal(nameOrNil) end
end

function NS.OpenPresetImport()
	if not NS.DB then NS.InitializeDB() end
	EnsureEditorBuilt()
	if EditorUI.OpenImportModal then EditorUI.OpenImportModal() end
end

NS.Modules.Editor = { frame = EditorFrame }
