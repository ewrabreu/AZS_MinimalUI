local _, NS = ...
if type(NS) ~= "table" then NS = _G.AZS_MinimalUI_NS end
local floor, max, min, tonumber, tostring, type, pcall = math.floor, math.max, math.min, tonumber, tostring, type, pcall
local fmt, lower, sub = string.format, string.lower, string.sub
local UnitExists, UnitName, UnitLevel, UnitHealth, UnitHealthMax = UnitExists, UnitName, UnitLevel, UnitHealth, UnitHealthMax
local UnitClassification, UnitCreatureType, UnitIsPlayer, UnitIsFriend, UnitClass, UnitGUID =
	UnitClassification, UnitCreatureType, UnitIsPlayer, UnitIsFriend, UnitClass, UnitGUID
local UnitDebuff, UnitCastingInfo, UnitChannelInfo = UnitDebuff, UnitCastingInfo, UnitChannelInfo
local COLORS, SetText, FormatNumber, FormatShortTime, GetClassRGB, ResolveIcon, L =
	NS.COLORS, NS.SetText, NS.FormatNumber, NS.FormatShortTime, NS.GetClassRGB, NS.ResolveIcon, NS.L

local TEX_BAR     = NS.OwnMedia("hp_sym_bar")
local TEX_BAR_OBJ = NS.OwnMedia("hp_sym_bar_obj")
local TEX_BAR_HL  = NS.OwnMedia("hp_sym_bar_highlight")
local TEX_CASE    = NS.OwnMedia("hp_sym_case")
local TEX_GLOW    = NS.OwnMedia("hp_sym_case_glow")

local BAR_W, BAR_H = 216, 18
local CASE_W, CASE_H = floor(BAR_W * (208 / 112) + 0.5), floor(BAR_H * (71 / 14) + 0.5)

local TargetBox = CreateFrame("Button", "AZS_MinUI_TargetFrame", UIParent)
NS.RegisterMovableBox("TargetFrame", "Target Frame", TargetBox)
TargetBox:EnableMouse(true)
TargetBox:RegisterForClicks("LeftButtonUp", "RightButtonUp")

local Header = CreateFrame("Frame", nil, TargetBox)
Header:SetSize(BAR_W, 14)
Header:SetPoint("TOP", TargetBox, "TOP", 0, -2)

local NameText = NS.CreateFontText(Header, 0, "LEFT")
NameText:SetPoint("LEFT", Header, "LEFT", 2, 0)
local InfoText = NS.CreateFontText(Header, -2, "RIGHT")
InfoText:SetPoint("RIGHT", Header, "RIGHT", -2, 0)
NameText:SetPoint("RIGHT", InfoText, "LEFT", -6, 0)
NS.SetNoWrap(NameText, 14)

local BarHolder = CreateFrame("Frame", nil, TargetBox)
BarHolder:SetSize(BAR_W, BAR_H)
BarHolder:SetPoint("TOP", Header, "BOTTOM", 0, -4)

local Glow = BarHolder:CreateTexture(nil, "BACKGROUND")
Glow:SetSize(CASE_W, CASE_H)
Glow:SetPoint("CENTER", BarHolder, "CENTER", 0, -1)
Glow:SetTexture(TEX_GLOW)
Glow:Hide()

local Case = BarHolder:CreateTexture(nil, "ARTWORK")
Case:SetSize(CASE_W, CASE_H)
Case:SetPoint("CENTER", BarHolder, "CENTER", 0, -1)
Case:SetTexture(TEX_CASE)
Case:SetVertexColor(COLORS.ui[1], COLORS.ui[2], COLORS.ui[3], 1)

local HPBar = CreateFrame("StatusBar", nil, BarHolder)
HPBar:SetAllPoints(BarHolder)
HPBar:SetFrameLevel(BarHolder:GetFrameLevel() + 1)
HPBar:SetStatusBarTexture(TEX_BAR)
HPBar:SetStatusBarColor(0.90, 0.14, 0.18, 1)
HPBar:SetMinMaxValues(0, 100)
HPBar:SetValue(100)

local BarHL = HPBar:CreateTexture(nil, "OVERLAY")
BarHL:SetAllPoints(HPBar)
BarHL:SetTexture(TEX_BAR_HL)
BarHL:SetVertexColor(1, 1, 1, 0.20)

local TxtLayer = CreateFrame("Frame", nil, HPBar)
TxtLayer:SetAllPoints(HPBar)
TxtLayer:SetFrameLevel(HPBar:GetFrameLevel() + 2)

local HPLeft = NS.CreateFontText(TxtLayer, 0, "LEFT")
HPLeft:SetPoint("LEFT", TxtLayer, "LEFT", 8, 1)
local HPRight = NS.CreateFontText(TxtLayer, 0, "RIGHT")
HPRight:SetPoint("RIGHT", TxtLayer, "RIGHT", -8, 1)

local MAX_DEBUFFS = 8
local DebuffRow = CreateFrame("Frame", nil, TargetBox)
DebuffRow:SetSize(BAR_W, 18)
DebuffRow:SetPoint("TOP", BarHolder, "BOTTOM", 0, -5)

local function OnDebuffEnter(self)
	if not GameTooltip then return end
	GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
	if self._auraIdx and UnitExists("target") then
		GameTooltip:SetUnitDebuff("target", self._auraIdx)
	elseif self._name then
		GameTooltip:SetText(self._name, 1, 0.88, 0.40)
		if self._rem and self._rem > 0 then
			GameTooltip:AddLine(fmt(L["Remaining: %s"], FormatShortTime(self._rem, true)), 0.85, 0.90, 0.95)
		end
	end
	GameTooltip:Show()
end
local function HideTip() if GameTooltip then GameTooltip:Hide() end end

local Debuffs = {}
for i = 1, MAX_DEBUFFS do
	local df = CreateFrame("Frame", nil, DebuffRow)
	df:SetSize(18, 18)
	df:SetPoint("LEFT", DebuffRow, "LEFT", (i - 1) * 21, 0)
	df:EnableMouse(true)
	df:SetScript("OnEnter", OnDebuffEnter)
	df:SetScript("OnLeave", HideTip)
	NS.ApplyFlatBackdrop(df, { 0.04, 0.05, 0.08, 0.90 }, { 0.65, 0.22, 0.24, 0.90 })
	df.icon = df:CreateTexture(nil, "ARTWORK")
	df.icon:SetPoint("TOPLEFT", df, "TOPLEFT", 1, -1)
	df.icon:SetPoint("BOTTOMRIGHT", df, "BOTTOMRIGHT", -1, 1)
	df.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	df.txt = NS.CreateFontText(df, -2, "CENTER")
	df.txt:SetPoint("CENTER", df, "CENTER", 0, 0)
	df.cnt = NS.CreateFontText(df, -2, "RIGHT")
	df.cnt:SetPoint("BOTTOMRIGHT", df, "BOTTOMRIGHT", -1, 1)
	df:Hide()
	Debuffs[i] = df
end

local CastBar = CreateFrame("StatusBar", nil, TargetBox)
CastBar:SetSize(BAR_W, 9)
CastBar:SetPoint("TOP", DebuffRow, "BOTTOM", 0, -3)
CastBar:SetStatusBarTexture(NS.OwnMedia("bar_minimal"))
CastBar:SetStatusBarColor(1.0, 0.68, 0.16, 0.95)
CastBar:SetMinMaxValues(0, 1)
CastBar:SetValue(0)
CastBar.bg = CastBar:CreateTexture(nil, "BACKGROUND")
CastBar.bg:SetAllPoints(CastBar)
CastBar.bg:SetTexture(NS.OwnMedia("blank"))
CastBar.bg:SetVertexColor(0.06, 0.07, 0.10, 0.88)
CastBar.txt = NS.CreateFontText(CastBar, -2, "CENTER")
CastBar.txt:SetPoint("CENTER", CastBar, "CENTER", 0, 0)
CastBar:Hide()

TargetBox:SetScript("OnEnter", function(self)
	if GameTooltip and UnitExists("target") then
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetUnit("target")
		if UnitIsPlayer("target") and UnitIsFriend("player", "target") then
			GameTooltip:AddLine(L["Left-Click: Inspect"], 0.35, 0.95, 0.78)
		end
		GameTooltip:Show()
	end
end)
TargetBox:SetScript("OnLeave", HideTip)
TargetBox:SetScript("OnClick", function(_, btn)
	if btn == "LeftButton" and UnitExists("target") and UnitIsPlayer("target") and UnitIsFriend("player", "target") then
		if type(_G.AZS_InspectUnit) == "function" then pcall(_G.AZS_InspectUnit, "target") end
	end
end)

local lastBarTex = TEX_BAR
local function SetBarLook(isObj, r, g, b, glowR, glowG, glowB, glowA)
	local wantTex = isObj and TEX_BAR_OBJ or TEX_BAR
	if lastBarTex ~= wantTex then
		lastBarTex = wantTex
		HPBar:SetStatusBarTexture(wantTex)
	end
	HPBar:SetStatusBarColor(r, g, b, 1)
	if glowA and glowA > 0 then
		Glow:SetVertexColor(glowR, glowG, glowB, glowA)
		Glow:Show()
	else
		Glow:Hide()
	end
end

local function LowGuid24(guid)
	if type(guid) ~= "string" or #guid < 6 then return nil end
	return tonumber(sub(guid, -6), 16)
end

local function ClassifyTarget(name, guid)
	local lowId = LowGuid24(guid)
	if type(_G.AZS_UNITS) == "table" then
		for i = 1, #_G.AZS_UNITS do
			local u = _G.AZS_UNITS[i]
			if u and ((lowId and tonumber(u.id) == lowId) or (name and u.name == name)) then return 3, "Boss" end
		end
	end
	if type(_G.AZS_SCHEDULE) == "table" and name then
		for i = 1, #_G.AZS_SCHEDULE do
			local b = _G.AZS_SCHEDULE[i]
			if b and b.name == name then return 3, "Boss" end
		end
	end
	if type(_G.AZS_LAIRS) == "table" then
		for i = 1, #_G.AZS_LAIRS do
			local l = _G.AZS_LAIRS[i]
			if l and l.state ~= "empty" and ((lowId and tonumber(l.id) == lowId) or (name and l.name == name)) then
				return 2, "Lair Guardian"
			end
		end
	end
	local cls = UnitClassification("target") or "normal"
	if cls == "worldboss" then return 3, "Boss"
	elseif cls == "rareelite" then return 1, "Rare Elite"
	elseif cls == "elite" then return 1, "Elite"
	elseif cls == "rare" then return 1, "Rare" end
	return 0, nil
end

local Mod = { frame = TargetBox }
local lastDockedH = -1

local function SyncTargetDocking(isEditing)
	local bossH = (not isEditing and NS.BossBarFrame and NS.BossBarActiveHeight) or 0
	if bossH > 0 then
		if lastDockedH ~= bossH then
			lastDockedH = bossH
			TargetBox:ClearAllPoints()
			TargetBox:SetPoint("TOP", NS.BossBarFrame, "TOP", 0, -(bossH + 10))
		end
	elseif lastDockedH ~= 0 then
		lastDockedH = 0
		if NS.RestoreBoxLayout then NS.RestoreBoxLayout("TargetFrame", TargetBox) end
	end
end

function Mod.ApplyTheme()
	Case:SetVertexColor(COLORS.ui[1], COLORS.ui[2], COLORS.ui[3], 1)
end

function Mod.Update(ctx)
	local isEditing = ctx.isEditing
	if NS.IsBoxHidden("TargetFrame") and not isEditing then
		if TargetBox:IsShown() then TargetBox:Hide() end
		return
	end

	local hasTarget = UnitExists("target")
	if not hasTarget then
		if not isEditing then
			if TargetBox:IsShown() then TargetBox:Hide() end
			return
		end
		SyncTargetDocking(true)
		TargetBox:Show()
		SetBarLook(false, 0.68, 0.26, 0.98, 0, 0, 0, 0)
		HPBar:SetMinMaxValues(0, 24400)
		HPBar:SetValue(23400)
		SetText(NameText, "|cffcc88ffCore Hound|r")
		SetText(InfoText, "|cffb8c2d0Lv 8 Elite · Beast|r")
		SetText(HPLeft, "23.4k / 24.4k")
		SetText(HPRight, "96%")
		for i = 1, MAX_DEBUFFS do Debuffs[i]:Hide() end
		CastBar:Hide()
		return
	end

	SyncTargetDocking(isEditing)
	TargetBox:Show()
	local name = UnitName("target") or "Target"
	local lvl = UnitLevel("target") or 0
	local lvlStr = (lvl and lvl > 0) and ("Lv " .. lvl) or "Lv ??"
	local hp = UnitHealth("target") or 0
	local hpm = max(1, UnitHealthMax("target") or 1)
	local pct = (hp / hpm) * 100
	local isPlayer = UnitIsPlayer("target")
	local isFriend = UnitIsFriend("player", "target")
	local guid = UnitGUID("target")

	if isPlayer and isFriend then
		local _, clsToken = UnitClass("target")
		local r, g, b = GetClassRGB(clsToken)
		SetBarLook(false, r, g, b, 0, 0, 0, 0)
		SetText(NameText, fmt("|cff%s%s|r", NS.RGBToHex(r, g, b), name))
		SetText(InfoText, fmt("|cff88d4ff%s · %s|r", lvlStr, L["Ally"]))
	else
		local tier, tag = ClassifyTarget(name, guid)
		local cType = UnitCreatureType("target")
		if tier >= 3 then
			SetBarLook(true, 1, 1, 1, 1.0, 0.34, 0.52, 0.55)
			SetText(NameText, "|cffffdc70" .. name .. "|r")
		elseif tier == 2 then
			SetBarLook(false, 1.00, 0.50, 0.10, 1.0, 0.48, 0.10, 0.42)
			SetText(NameText, "|cffff9a2e" .. name .. "|r")
		elseif tier == 1 then
			SetBarLook(false, 0.68, 0.26, 0.98, 0, 0, 0, 0)
			SetText(NameText, "|cffcc88ff" .. name .. "|r")
		else
			SetBarLook(false, 0.90, 0.14, 0.18, 0, 0, 0, 0)
			SetText(NameText, "|cffffd2d2" .. name .. "|r")
		end
		local meta = lvlStr
		if tag then meta = meta .. " " .. L[tag] end
		if cType and cType ~= "" then meta = meta .. " · " .. cType end
		SetText(InfoText, "|cffb8c2d0" .. meta .. "|r")
	end

	HPBar:SetMinMaxValues(0, hpm)
	HPBar:SetValue(hp)
	SetText(HPLeft, fmt("%s / %s", FormatNumber(hp), FormatNumber(hpm)))
	SetText(HPRight, fmt("%.0f%%", pct))

	local shownD = 0
	local now = ctx.now
	for i = 1, 24 do
		if shownD >= MAX_DEBUFFS then break end
		local dName, _, icon, count, _, duration, expTime = UnitDebuff("target", i)
		if not dName then break end
		shownD = shownD + 1
		local df = Debuffs[shownD]
		df._auraIdx, df._name = i, dName
		local rem = (duration and duration > 0 and expTime and expTime > now) and (expTime - now) or 0
		df._rem = rem
		if df._tex ~= icon then df._tex = icon; df.icon:SetTexture(icon or NS.QUESTION_ICON) end
		SetText(df.txt, rem > 0.05 and ("|cffffffff" .. FormatShortTime(rem, true) .. "|r") or "")
		SetText(df.cnt, (count and count > 1) and ("|cffffea89" .. count .. "|r") or "")
		df:Show()
	end

	local lowId = LowGuid24(guid)
	if lowId and shownD < MAX_DEBUFFS and type(_G.AZS_DEBUFFS) == "table" then
		local dt = max(0, now - (tonumber(_G.AZS_DEBUFFS_AT) or now))
		for i = 1, #_G.AZS_DEBUFFS do
			if shownD >= MAX_DEBUFFS then break end
			local db = _G.AZS_DEBUFFS[i]
			if db and tonumber(db.id) == lowId then
				local rem = max(0, (tonumber(db.secs) or 0) - dt)
				if rem > 0.05 or tonumber(db.permanent) == 1 then
					shownD = shownD + 1
					local df = Debuffs[shownD]
					local icon = ResolveIcon(db.icon, db.spell)
					df._auraIdx, df._name, df._rem = nil, db.name or "Debuff", rem
					if df._tex ~= icon then df._tex = icon; df.icon:SetTexture(icon) end
					SetText(df.txt, rem > 0.05 and ("|cffffffff" .. FormatShortTime(rem, true) .. "|r") or "")
					local st = tonumber(db.stacks) or 0
					SetText(df.cnt, st > 1 and ("|cffffea89" .. st .. "|r") or "")
					df:Show()
				end
			end
		end
	end
	for i = shownD + 1, MAX_DEBUFFS do
		Debuffs[i]._auraIdx, Debuffs[i]._name = nil, nil
		if Debuffs[i]:IsShown() then Debuffs[i]:Hide() end
	end

	local cName, _, _, _, startMs, endMs = UnitCastingInfo("target")
	local isChan = false
	if not cName then
		cName, _, _, _, startMs, endMs = UnitChannelInfo("target")
		isChan = (cName ~= nil)
	end
	if cName and startMs and endMs and endMs > startMs then
		local dur = (endMs - startMs) / 1000
		local cur = now - (startMs / 1000)
		local val = isChan and max(0, dur - cur) or min(dur, max(0, cur))
		CastBar:SetMinMaxValues(0, dur)
		CastBar:SetValue(val)
		SetText(CastBar.txt, fmt("%s (%.1fs)", cName, max(0, (endMs / 1000) - now)))
		CastBar:ClearAllPoints()
		CastBar:SetPoint("TOP", shownD > 0 and DebuffRow or BarHolder, "BOTTOM", 0, -4)
		CastBar:Show()
	elseif CastBar:IsShown() then
		CastBar:Hide()
	end
end

NS.Modules.TargetFrame = Mod
