local _, NS = ...
if type(NS) ~= "table" then NS = _G.AZS_MinimalUI_NS end
local abs, floor, pcall, tonumber, type, tostring = math.abs, math.floor, pcall, tonumber, type, tostring
local COLORS, SetText, Wipe, L = NS.COLORS, NS.SetText, NS.Wipe, NS.L

local SQUARE_MASK = "Interface\\BUTTONS\\WHITE8X8"
local ROUND_MASK  = "Textures\\MinimapMask"
local TEX_DIAMOND = NS.OwnMedia("pin_diamond")
local MAX_ELITE_PINS = 24

local BLIZZ_CLUTTER = {
	"MinimapBackdrop", "MinimapBorder", "MinimapBorderTop",
	"MinimapZoomIn", "MinimapZoomOut", "MinimapNorthTag",
	"MiniMapWorldMapButton", "MinimapZoneTextButton", "MinimapToggleButton",
	"MiniMapTracking", "GameTimeFrame", "TimeManagerClockButton",
	"MinimapCompassTexture", "MiniMapMailFrame", "MiniMapBattlefieldFrame",
	"MiniMapLFGFrame", "MiniMapInstanceDifficulty",
}

local MapBox = CreateFrame("Frame", "AZS_MinUI_Minimap", UIParent)
NS.RegisterMovableBox("Minimap", "Minimap", MapBox)
MapBox:EnableMouse(false)

local ZoneBar = CreateFrame("Frame", nil, MapBox)
ZoneBar:SetHeight(16)
ZoneBar:SetPoint("TOPLEFT", MapBox, "TOPLEFT", 2, -2)
ZoneBar:SetPoint("TOPRIGHT", MapBox, "TOPRIGHT", -2, -2)
ZoneBar:EnableMouse(false)
ZoneBar.txt = NS.CreateFontText(ZoneBar, -2, "CENTER")
ZoneBar.txt:SetPoint("LEFT", ZoneBar, "LEFT", 4, 0)
ZoneBar.txt:SetPoint("RIGHT", ZoneBar, "RIGHT", -4, 0)
NS.SetNoWrap(ZoneBar.txt, 14)

local origState, wheelHooked, appliedMode
local lastInnerW, lastInnerH = 0, 0
local ElitePins, LairNames = {}, {}

local function OnElitePinEnter(self)
	if GameTooltip and self._name then
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(self._name, 0.80, 0.50, 1.00)
		GameTooltip:AddLine(L["Elite"], 0.72, 0.78, 0.88)
		GameTooltip:Show()
	end
end
local function OnElitePinLeave() if GameTooltip then GameTooltip:Hide() end end

local function GetElitePin(idx)
	local p = ElitePins[idx]
	if p then return p end
	local mm = _G.Minimap
	if not mm then return nil end
	p = CreateFrame("Frame", nil, mm)
	p:SetSize(12, 12)
	p:SetFrameLevel(mm:GetFrameLevel() + 5)
	p:EnableMouse(true)
	p:SetScript("OnEnter", OnElitePinEnter)
	p:SetScript("OnLeave", OnElitePinLeave)
	p.bg = p:CreateTexture(nil, "BACKGROUND")
	p.bg:SetSize(12, 12)
	p.bg:SetPoint("CENTER", p, "CENTER", 0, 0)
	p.bg:SetTexture(TEX_DIAMOND)
	p.bg:SetVertexColor(0.04, 0.02, 0.08, 0.92)
	p.dot = p:CreateTexture(nil, "ARTWORK")
	p.dot:SetSize(8, 8)
	p.dot:SetPoint("CENTER", p, "CENTER", 0, 0)
	p.dot:SetTexture(TEX_DIAMOND)
	p.dot:SetVertexColor(0.78, 0.36, 1.00, 1.0)
	p:Hide()
	ElitePins[idx] = p
	return p
end

local function HideElitePins(fromIdx)
	for i = fromIdx or 1, #ElitePins do
		if ElitePins[i]:IsShown() then ElitePins[i]:Hide() end
	end
end

local function UpdateEliteMarkers(ctx, isSquare)
	local cfg = (NS.DB and NS.DB.minimap) or NS.DEFAULTS.minimap
	local mm = _G.Minimap
	if not (mm and mm:IsShown() and cfg and cfg.showElites ~= false and not ctx.inHub) then
		HideElitePins(1)
		return
	end
	if type(_G.AZS_MinimapView) ~= "function" or type(_G.AZS_UnitWorldPosition) ~= "function" or type(_G.AZS_WorldUnits) ~= "function" then
		HideElitePins(1)
		return
	end
	local okV, view = pcall(_G.AZS_MinimapView)
	if not (okV and type(view) == "table" and view.perYard and view.radius) then
		HideElitePins(1)
		return
	end
	local okP, px, py = pcall(_G.AZS_UnitWorldPosition, "player")
	if not (okP and px and py) then
		HideElitePins(1)
		return
	end
	local okU, units = pcall(_G.AZS_WorldUnits, 1)
	if not (okU and type(units) == "table") then
		HideElitePins(1)
		return
	end

	Wipe(LairNames)
	if type(_G.AZS_LAIRS) == "table" then
		for i = 1, #_G.AZS_LAIRS do
			local l = _G.AZS_LAIRS[i]
			if l and l.state ~= "empty" and l.name then LairNames[l.name] = true end
		end
	end

	local shown = 0
	local limit = view.radius - 7
	local limit2 = limit * limit
	local perYard, vCos, vSin = view.perYard, view.cos or 1, view.sin or 0
	for i = 1, #units do
		if shown >= MAX_ELITE_PINS then break end
		local u = units[i]
		if u and u.alive and not u.player and u.x and u.y then
			local r = tonumber(u.rank) or 0
			if r >= 1 and r < 3 and (not u.name or not LairNames[u.name]) then
				local rx = -(u.y - py) * perYard
				local ry = (u.x - px) * perYard
				local sx = rx * vCos - ry * vSin
				local sy = rx * vSin + ry * vCos
				local inside = isSquare and (abs(sx) <= limit and abs(sy) <= limit) or ((sx * sx + sy * sy) <= limit2)
				if inside then
					shown = shown + 1
					local pin = GetElitePin(shown)
					if pin then
						pin._name = u.name or "Elite"
						pin:ClearAllPoints()
						pin:SetPoint("CENTER", mm, "CENTER", sx, sy)
						pin:Show()
					end
				end
			end
		end
	end
	HideElitePins(shown + 1)
end

local function CaptureOriginalMinimap()
	local mm = _G.Minimap
	if origState or not mm then return end
	local p, rel, rp, x, y = mm:GetPoint(1)
	origState = {
		parent = mm:GetParent() or _G.MinimapCluster or UIParent,
		point = p or "CENTER",
		rel = rel or _G.MinimapCluster or UIParent,
		relPoint = rp or "CENTER",
		x = x or 0,
		y = y or 0,
		w = mm:GetWidth() or 140,
		h = mm:GetHeight() or 140,
		scale = mm:GetScale() or 1,
	}
end

local function SetClutterVisible(show)
	for i = 1, #BLIZZ_CLUTTER do
		local f = _G[BLIZZ_CLUTTER[i]]
		if f then
			if show then
				if f._azsMinUIHid then
					f._azsMinUIHid = nil
					if f.Show then pcall(f.Show, f) end
				end
			else
				if f.IsShown and f:IsShown() then f._azsMinUIHid = true end
				if f.Hide then pcall(f.Hide, f) end
			end
		end
	end
end

local function OnMinimapWheel(self, delta)
	if NS.GetModuleMode("Minimap") ~= "minimal" then return end
	local zoom = self:GetZoom() or 0
	local maxZ = (self.GetZoomLevels and (self:GetZoomLevels() - 1)) or 5
	if delta > 0 and zoom < maxZ then
		self:SetZoom(zoom + 1)
	elseif delta < 0 and zoom > 0 then
		self:SetZoom(zoom - 1)
	end
end

local function SyncMinimapSize()
	local mm = _G.Minimap
	if not mm then return end
	local w = floor((MapBox:GetWidth() or 176) + 0.5)
	local h = floor((MapBox:GetHeight() or 176) + 0.5)
	if w < 48 then w = 48 end
	if h < 48 then h = 48 end
	if w ~= lastInnerW or h ~= lastInnerH then
		lastInnerW, lastInnerH = w, h
		mm:SetSize(w, h)
	end
	ZoneBar:SetFrameLevel(mm:GetFrameLevel() + 8)
end

local function ApplyMinimalMinimap()
	local mm = _G.Minimap
	if not mm then return end
	CaptureOriginalMinimap()
	if _G.MinimapCluster then _G.MinimapCluster:Hide() end
	SetClutterVisible(false)
	mm:SetParent(MapBox)
	mm:ClearAllPoints()
	mm:SetPoint("CENTER", MapBox, "CENTER", 0, 0)
	mm:SetScale(1)
	mm:SetAlpha(1)
	if mm.SetMaskTexture then pcall(mm.SetMaskTexture, mm, SQUARE_MASK) end
	if mm.SetBlipTexture then pcall(mm.SetBlipTexture, mm, "Interface\\Minimap\\ObjectIcons") end
	mm:EnableMouseWheel(true)
	if not wheelHooked then
		wheelHooked = true
		mm:HookScript("OnMouseWheel", OnMinimapWheel)
	end
	lastInnerW, lastInnerH = 0, 0
	SyncMinimapSize()
	mm:Show()
	MapBox:Show()
end

local function RestoreOriginalMinimap()
	local mm = _G.Minimap
	MapBox:Hide()
	if mm and origState then
		mm:SetParent(origState.parent)
		mm:ClearAllPoints()
		mm:SetPoint(origState.point, origState.rel, origState.relPoint, origState.x, origState.y)
		mm:SetSize(origState.w, origState.h)
		mm:SetScale(origState.scale)
		if mm.SetMaskTexture then pcall(mm.SetMaskTexture, mm, ROUND_MASK) end
		mm:Show()
	end
	SetClutterVisible(true)
	if _G.MinimapCluster then _G.MinimapCluster:Show() end
end

local function HideAllMinimap()
	local mm = _G.Minimap
	MapBox:Hide()
	if mm then mm:Hide() end
	if _G.MinimapCluster then _G.MinimapCluster:Hide() end
end

local Mod = { frame = MapBox }

function Mod.ApplyMode()
	local mode = NS.GetModuleMode("Minimap")
	local hidden = (mode == "minimal" and NS.IsBoxHidden("Minimap") and NS.DB and NS.DB.locked)
	if mode == "minimal" and not hidden then
		appliedMode = "minimal"
		ApplyMinimalMinimap()
	elseif mode == "original" then
		appliedMode = "original"
		RestoreOriginalMinimap()
	else
		appliedMode = "off"
		HideAllMinimap()
	end
end

function Mod.Update(ctx)
	local mode = NS.GetModuleMode("Minimap")
	local wantMinimal = (mode == "minimal") and ((not NS.IsBoxHidden("Minimap")) or ctx.isEditing)
	if wantMinimal then
		local mm = _G.Minimap
		if appliedMode ~= "minimal" or (mm and mm:GetParent() ~= MapBox) then
			appliedMode = "minimal"
			ApplyMinimalMinimap()
		else
			if not MapBox:IsShown() then MapBox:Show() end
			if mm and not mm:IsShown() then mm:Show() end
			if _G.MinimapCluster and _G.MinimapCluster:IsShown() then _G.MinimapCluster:Hide() end
			SyncMinimapSize()
		end
		local cfg = (NS.DB and NS.DB.minimap) or NS.DEFAULTS.minimap
		if cfg and cfg.showZoneName ~= false then
			local zone = ctx.zone
			local zName = (zone and (zone.zname or zone.zone))
				or (type(_G.GetMinimapZoneText) == "function" and _G.GetMinimapZoneText())
				or (type(_G.GetZoneText) == "function" and _G.GetZoneText())
				or ""
			if zName ~= "" then
				SetText(ZoneBar.txt, "|cffe6eef8" .. tostring(zName) .. "|r")
				if not ZoneBar:IsShown() then ZoneBar:Show() end
			elseif ZoneBar:IsShown() then
				ZoneBar:Hide()
			end
		elseif ZoneBar:IsShown() then
			ZoneBar:Hide()
		end
		UpdateEliteMarkers(ctx, true)
	elseif mode == "original" then
		if appliedMode ~= "original" then
			appliedMode = "original"
			RestoreOriginalMinimap()
		end
		UpdateEliteMarkers(ctx, false)
	else
		if appliedMode ~= "off" then
			appliedMode = "off"
			HideAllMinimap()
		end
		HideElitePins(1)
	end
end

NS.Modules.Minimap = Mod
