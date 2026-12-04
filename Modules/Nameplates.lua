local _, NS = ...
if type(NS) ~= "table" then NS = _G.AZS_MinimalUI_NS end
local floor, max, tonumber, tostring, type, pairs, next, pcall = math.floor, math.max, tonumber, tostring, type, pairs, next, pcall
local lower, find, sub = string.lower, string.find, string.sub
local GetTime, WorldFrame, UnitGUID = GetTime, WorldFrame, UnitGUID
local COLORS, Wipe, SetText, FormatNumber, ResolveIcon = NS.COLORS, NS.Wipe, NS.SetText, NS.FormatNumber, NS.ResolveIcon
local TOMB_FALLBACK_ICON = "Interface\\Icons\\Spell_Frost_ChillingBlast"

local PlateUnits = {}
local PlateUnitDriver = CreateFrame("Frame")
PlateUnitDriver._azsMinUI = true
pcall(PlateUnitDriver.RegisterEvent, PlateUnitDriver, "NAME_PLATE_UNIT_ADDED")
pcall(PlateUnitDriver.RegisterEvent, PlateUnitDriver, "NAME_PLATE_UNIT_REMOVED")
PlateUnitDriver:SetScript("OnEvent", function(_, event, unit)
	if not unit or type(_G.C_NamePlate) ~= "table" or type(_G.C_NamePlate.GetNamePlateForUnit) ~= "function" then return end
	local ok, p = pcall(_G.C_NamePlate.GetNamePlateForUnit, unit)
	if not (ok and p) then return end
	if event == "NAME_PLATE_UNIT_ADDED" then
		PlateUnits[p] = unit
	elseif event == "NAME_PLATE_UNIT_REMOVED" then
		PlateUnits[p] = nil
	end
end)

local function GetPlateTombRow(plate, tombs)
	if not (tombs and type(tombs.rows) == "table" and next(tombs.rows)) then return nil end
	local unit = PlateUnits[plate] or plate.namePlateUnitToken or plate.unit
	local guid = unit and UnitGUID(unit)
	if not guid or #guid < 6 then return nil end
	local id = tonumber(sub(guid, -6), 16)
	if not id then return nil end
	return tombs.rows[id] or tombs.rows[tostring(id)]
end

local TEX_BAR        = NS.OwnMedia("hp_sym_bar")
local TEX_BAR_OBJ    = NS.OwnMedia("hp_sym_bar_obj")
local TEX_BAR_HL     = NS.OwnMedia("hp_sym_bar_highlight")
local TEX_CASE       = NS.OwnMedia("hp_sym_case")
local TEX_CASE_GLOW  = NS.OwnMedia("hp_sym_case_glow")
local BORDER_TEXTURE = "Interface\\Tooltips\\Nameplate-Border"

local CASE_SCALE_W = 208 / 112
local CASE_SCALE_H = 71 / 14

local CAT_NORMAL_COL = { 0.90, 0.14, 0.18 }
local CAT_ELITE_COL  = { 0.68, 0.26, 0.98 }
local CAT_LAIR_COL   = { 1.00, 0.50, 0.10 }
local CAT_OBJ_COL    = { 1.00, 1.00, 1.00 }

local NAME_ELITE_COL = { 0.80, 0.50, 1.00 }
local NAME_LAIR_COL  = { 1.00, 0.60, 0.18 }
local NAME_OBJ_COL   = { 1.00, 0.86, 0.44 }
local GLOW_LAIR_COL  = { 1.00, 0.48, 0.10, 0.42 }
local GLOW_OBJ_COL   = { 1.00, 0.34, 0.52, 0.58 }

local PLATE_SIZES = {
	[1] = {
		[0] = { w = 66,  h = 10, hpFont = 8,  nameFont = 9  },
		[1] = { w = 84,  h = 12, hpFont = 9,  nameFont = 10 },
		[2] = { w = 96,  h = 13, hpFont = 9,  nameFont = 11 },
		[3] = { w = 112, h = 15, hpFont = 10, nameFont = 12 },
	},
	[2] = {
		[0] = { w = 76,  h = 11, hpFont = 9,  nameFont = 9  },
		[1] = { w = 96,  h = 13, hpFont = 9,  nameFont = 11 },
		[2] = { w = 110, h = 14, hpFont = 10, nameFont = 11 },
		[3] = { w = 126, h = 16, hpFont = 10, nameFont = 12 },
	},
	[3] = {
		[0] = { w = 88,  h = 12, hpFont = 9,  nameFont = 10 },
		[1] = { w = 110, h = 14, hpFont = 10, nameFont = 11 },
		[2] = { w = 124, h = 16, hpFont = 10, nameFont = 12 },
		[3] = { w = 142, h = 18, hpFont = 11, nameFont = 13 },
	},
}

local SkinnedPlates, KnownUnitTierByName = {}, {}
local NamedNonPlates = setmetatable({}, { __mode = "k" })
local lastWorldChildrenCount, lastFullScanTime, lastAppliedMode = -1, 0, nil

local function SetTier(name, tier)
	if type(name) == "string" and name ~= "" and tier > (KnownUnitTierByName[name] or 0) then
		KnownUnitTierByName[name] = tier
	end
end

local function RefreshKnownUnitRanks()
	Wipe(KnownUnitTierByName)
	if type(_G.AZS_WorldUnits) == "function" then
		local ok, units = pcall(_G.AZS_WorldUnits, 1)
		if ok and type(units) == "table" then
			for i = 1, #units do
				local u = units[i]
				if u and u.alive and not u.player and u.name then
					local r = tonumber(u.rank) or 0
					if r >= 3 then SetTier(u.name, 3)
					elseif r >= 1 then SetTier(u.name, 1) end
				end
			end
		end
	end
	if type(_G.AZS_LAIRS) == "table" then
		local lairs = _G.AZS_LAIRS
		for i = 1, #lairs do
			local l = lairs[i]
			if l and l.state ~= "empty" and l.name then
				SetTier(l.name, 2)
			end
		end
	end
	if type(_G.AZS_SCHEDULE) == "table" then
		local sched = _G.AZS_SCHEDULE
		for i = 1, #sched do
			local b = sched[i]
			if b and b.name then SetTier(b.name, 3) end
		end
	end
	if type(_G.AZS_UNITS) == "table" then
		local bosses = _G.AZS_UNITS
		for i = 1, #bosses do
			local b = bosses[i]
			if b and b.name then SetTier(b.name, 3) end
		end
	end
end

local function IsBlizzardNameplate(frame)
	if not frame or frame._azsMinUI_Own or frame._azsMinUI then return false end
	if not (frame.GetRegions and frame.GetChildren) then return false end
	local name = frame.GetName and frame:GetName()
	if name and not find(lower(name), "nameplate", 1, true) then return false end
	local firstChild = frame:GetChildren()
	local hasStatusBar = firstChild and firstChild.IsObjectType and firstChild:IsObjectType("StatusBar")
	local firstReg = frame:GetRegions()
	if hasStatusBar and firstReg and firstReg.GetTexture then
		local t = firstReg:GetTexture()
		if t == BORDER_TEXTURE or (type(t) == "string" and find(lower(t), "nameplate", 1, true)) then
			return true
		end
	end
	local children = { frame:GetChildren() }
	local statusBars = 0
	for i = 1, #children do
		local c = children[i]
		if c and c.IsObjectType and c:IsObjectType("StatusBar") then statusBars = statusBars + 1 end
	end
	if statusBars >= 2 then return true end
	if statusBars == 0 then return false end
	local regions = { frame:GetRegions() }
	local hasFont, texCount = false, 0
	for i = 1, #regions do
		local r = regions[i]
		if r and r.GetObjectType then
			local otype = r:GetObjectType()
			if otype == "Texture" then
				texCount = texCount + 1
				local tex = r:GetTexture()
				if type(tex) == "string" then
					local low = lower(tex)
					if find(low, "nameplate", 1, true) or find(low, "targetingframe-flash", 1, true) or find(low, "targetingframe-skull", 1, true) then
						return true
					end
				end
			elseif otype == "FontString" then
				hasFont = true
			end
		end
	end
	return (hasFont and texCount >= 2)
end

local function HideIfVisible(obj)
	if obj and obj.GetAlpha and obj:GetAlpha() > 0 then obj:SetAlpha(0) end
end

local function NukeBlizzardVisuals(d)
	if d.origHpBar then
		HideIfVisible(d.origHpBar)
		local st = d.origHpBar:GetStatusBarTexture()
		HideIfVisible(st)
		for i = 1, #d.hpRegs do HideIfVisible(d.hpRegs[i]) end
	end
	if d.origCastBar then
		HideIfVisible(d.origCastBar)
		if d.origCastBar:IsShown() then d.origCastBar:Hide() end
	end
	if d.origName then
		HideIfVisible(d.origName)
		if not d.isNuked then d.origName:SetHeight(0.001) end
	end
	if d.origLevel then
		HideIfVisible(d.origLevel)
		if not d.isNuked then d.origLevel:SetHeight(0.001) end
	end
	if d.bossIcon then
		HideIfVisible(d.bossIcon)
		if not d.isNuked then d.bossIcon:SetSize(0.001, 0.001) end
	end
	if d.stateIcon then
		HideIfVisible(d.stateIcon)
		if not d.isNuked then d.stateIcon:SetSize(0.001, 0.001) end
	end
	for i = 1, #d.nukedTextures do
		local tex = d.nukedTextures[i].tex
		HideIfVisible(tex)
		if tex:IsShown() then tex:Hide() end
	end
	d.isRestored, d.isNuked = false, true
end

local function RestoreBlizzardVisuals(d)
	if d.holder then d.holder:Hide() end
	if d.isRestored then return end
	if d.origHpBar then
		d.origHpBar:SetAlpha(1)
		local st = d.origHpBar:GetStatusBarTexture()
		if st then st:SetAlpha(1) end
		for i = 1, #d.hpRegs do d.hpRegs[i]:SetAlpha(1) end
	end
	if d.origCastBar then d.origCastBar:SetAlpha(1) end
	if d.origName then d.origName:SetAlpha(1); d.origName:SetHeight(d.origNameH or 14) end
	if d.origLevel then d.origLevel:SetAlpha(1); d.origLevel:SetHeight(d.origLevelH or 12) end
	if d.bossIcon then d.bossIcon:SetAlpha(1); d.bossIcon:SetSize(d.bossW or 16, d.bossH or 16) end
	if d.stateIcon then d.stateIcon:SetAlpha(1); d.stateIcon:SetSize(d.stateW or 16, d.stateH or 16) end
	for i = 1, #d.nukedTextures do
		local item = d.nukedTextures[i]
		if item.path then item.tex:SetTexture(item.path) end
		if item.w and item.h and item.w > 0.1 and item.h > 0.1 then item.tex:SetSize(item.w, item.h) end
		item.tex:SetAlpha(1); item.tex:Show()
	end
	d.isRestored, d.isNuked = true, false
end

local function SyncBarValues(d)
	if not (d and d.origHpBar and d.bar) then return end
	local minV, maxV = d.origHpBar:GetMinMaxValues()
	local cur = d.origHpBar:GetValue() or 0
	minV, maxV = minV or 0, maxV or 100
	d.bar:SetMinMaxValues(minV, maxV)
	d.bar:SetValue(cur)
	if d.hpText then
		local rounded = floor(cur + 0.5)
		if d.lastHpVal ~= rounded then
			d.lastHpVal = rounded
			SetText(d.hpText, FormatNumber(rounded))
		end
	end
end

local function ResolveTier(d, rawName)
	local tier = KnownUnitTierByName[rawName] or 0
	if tier < 3 then
		if d.bossIcon and d.bossIcon:IsShown() then
			tier = 3
		elseif d.origHpBar and d.origHpBar.GetStatusBarColor then
			local r, g, b = d.origHpBar:GetStatusBarColor()
			if r and g and b and r > 0.45 and b > 0.65 and g < 0.45 then
				tier = 3
			end
		end
	end
	if tier == 0 and rawName ~= "" then
		local low = lower(rawName)
		if find(low, "goblin", 1, true) then tier = 3 end
	end
	if tier == 0 and d.stateIcon and d.stateIcon:IsShown() then
		tier = 1
	end
	return tier
end

local function UpdateSkinnedPlate(plate)
	local d = SkinnedPlates[plate]
	if not d then return end
	local mode = NS.GetModuleMode("Nameplates")
	if mode == "original" then RestoreBlizzardVisuals(d); return
	elseif mode == "off" then NukeBlizzardVisuals(d); d.holder:Hide(); return end

	NukeBlizzardVisuals(d)
	if not plate:IsShown() then d.holder:Hide(); return end
	SyncBarValues(d)
	local DB = NS.DB
	local cfg = (DB and DB.plates) or NS.DEFAULTS.plates
	d.holder:Show()

	local rawName = (d.origName and d.origName:GetText()) or ""
	local tier = ResolveTier(d, rawName)
	local sizeTable = PLATE_SIZES[cfg.sizeMode or 2] or PLATE_SIZES[2]
	local spec = sizeTable[tier] or sizeTable[0]
	local w, h = spec.w, spec.h

	if d.lastW ~= w or d.lastH ~= h then
		d.lastW, d.lastH = w, h
		d.holder:SetSize(w, h)
		local cw, ch = w * CASE_SCALE_W, h * CASE_SCALE_H
		d.case:SetSize(cw, ch)
		d.glow:SetSize(cw, ch)
	end

	local useCatCol = (cfg.colorRarityNames ~= false)
	local wantTex = (tier >= 3 and useCatCol) and TEX_BAR_OBJ or TEX_BAR
	if d.lastTex ~= wantTex then
		d.lastTex = wantTex
		d.bar:SetStatusBarTexture(wantTex)
		d.lastBarCol = nil
	end

	local barCol, nameCol, glowCol = CAT_NORMAL_COL, nil, nil
	if useCatCol then
		if tier >= 3 then
			barCol, nameCol, glowCol = CAT_OBJ_COL, NAME_OBJ_COL, GLOW_OBJ_COL
		elseif tier == 2 then
			barCol, nameCol, glowCol = CAT_LAIR_COL, NAME_LAIR_COL, GLOW_LAIR_COL
		elseif tier == 1 then
			barCol, nameCol = CAT_ELITE_COL, NAME_ELITE_COL
		end
	end

	if d.lastBarCol ~= barCol then
		d.lastBarCol = barCol
		d.bar:SetStatusBarColor(barCol[1], barCol[2], barCol[3], 1)
	end

	if d.lastGlowCol ~= glowCol then
		d.lastGlowCol = glowCol
		if glowCol then
			d.glow:SetVertexColor(glowCol[1], glowCol[2], glowCol[3], glowCol[4])
			d.glow:Show()
		else
			d.glow:Hide()
		end
	end

	if d.lastCaseUi ~= COLORS.ui then
		d.lastCaseUi = COLORS.ui
		d.case:SetVertexColor(COLORS.ui[1], COLORS.ui[2], COLORS.ui[3], 1)
	end

	local fontPath = NS.GetFontPath()
	local hpFontSize = spec.hpFont
	if d.lastHpFontPath ~= fontPath or d.lastHpFontSize ~= hpFontSize then
		d.hpText:SetFont(fontPath, hpFontSize, "OUTLINE")
		d.lastHpFontPath, d.lastHpFontSize = fontPath, hpFontSize
	end

	local showName = (tier >= 1) or (cfg.showNormalNames == true)
	if showName and rawName ~= "" then
		local nameFontSize = spec.nameFont
		if d.lastFontPath ~= fontPath or d.lastFontSize ~= nameFontSize then
			d.nameLabel:SetFont(fontPath, nameFontSize, "OUTLINE")
			d.lastFontPath, d.lastFontSize = fontPath, nameFontSize
		end
		if d.lastNameCol ~= nameCol then
			d.lastNameCol = nameCol
			if nameCol then d.nameLabel:SetTextColor(nameCol[1], nameCol[2], nameCol[3], 1)
			else d.nameLabel:SetTextColor(0.92, 0.92, 0.92, 1) end
		end
		SetText(d.nameLabel, rawName)
		d.nameLabel:Show()
	else
		d.nameLabel:Hide()
	end

	-- 0.8.10: DK Frost Tomb stacks badge (AZS_TOMBS)
	local tombs = _G.AZS_TOMBS
	local tombRow = d.tombMark and GetPlateTombRow(plate, tombs)
	if tombRow then
		local stacks = tonumber(tombRow.stacks) or 1
		local iconPath = (tombs.icon and tombs.icon ~= "") and ResolveIcon(tombs.icon) or TOMB_FALLBACK_ICON
		if d.tombMark._tex ~= iconPath then d.tombMark._tex = iconPath; d.tombMark.tex:SetTexture(iconPath) end
		SetText(d.tombMark.cnt, tostring(stacks))
		local isFull = (tonumber(tombs.most) or 0) > 0 and stacks >= (tonumber(tombs.most) or 0)
		if d.tombMark._full ~= isFull then
			d.tombMark._full = isFull
			if isFull then d.tombMark:SetBackdropBorderColor(1.00, 0.82, 0.00, 1.00)
			else d.tombMark:SetBackdropBorderColor(0.35, 0.85, 1.00, 0.95) end
		end
		d.tombMark:Show()
	elseif d.tombMark and d.tombMark:IsShown() then
		d.tombMark:Hide()
	end
end

local function SkinBlizzardNameplate(plate)
	if SkinnedPlates[plate] then return end
	local origHpBar, origCastBar
	local children = { plate:GetChildren() }
	for i = 1, #children do
		local c = children[i]
		if c and c.IsObjectType and c:IsObjectType("StatusBar") then
			if not origHpBar then origHpBar = c elseif not origCastBar then origCastBar = c end
		end
	end
	if not origHpBar then return end
	local hpRegs, rawHpRegs = {}, { origHpBar:GetRegions() }
	for i = 1, #rawHpRegs do
		if rawHpRegs[i] and rawHpRegs[i].SetAlpha then hpRegs[#hpRegs + 1] = rawHpRegs[i] end
	end
	local regions = { plate:GetRegions() }
	local origName, origLevel, bossIcon, stateIcon, origNameH, origLevelH, bossW, bossH, stateW, stateH
	local nukedTextures = {}
	for i = 1, #regions do
		local reg = regions[i]
		if reg and reg.GetObjectType then
			local otype = reg:GetObjectType()
			if otype == "Texture" then
				local rawTex = reg:GetTexture()
				local low = lower(tostring(rawTex or ""))
				local rw, rh = reg:GetSize()
				if find(low, "skull", 1, true) then
					bossIcon, bossW, bossH = reg, rw, rh
				elseif find(low, "elite", 1, true) or find(low, "rare", 1, true) or find(low, "dragon", 1, true) then
					stateIcon, stateW, stateH = reg, rw, rh
				elseif not find(low, "raidtargeting", 1, true) then
					nukedTextures[#nukedTextures + 1] = { tex = reg, path = rawTex, w = rw, h = rh }
				end
			elseif otype == "FontString" then
				if not origName then origName, origNameH = reg, reg:GetHeight()
				elseif not origLevel then origLevel, origLevelH = reg, reg:GetHeight() end
			end
		end
	end
	if origCastBar and origCastBar.HookScript then
		origCastBar:HookScript("OnShow", function(self)
			if NS.GetModuleMode("Nameplates") ~= "original" then self:SetAlpha(0); self:Hide() end
		end)
	end

	local holder = CreateFrame("Frame", nil, plate)
	holder._azsMinUI_Own = true
	holder:EnableMouse(false)
	holder:SetFrameLevel(max(plate:GetFrameLevel(), origHpBar:GetFrameLevel()) + 2)
	holder:SetPoint("CENTER", origHpBar, "CENTER", 0, 0)
	holder:SetSize(76, 11)

	local glow = holder:CreateTexture(nil, "BACKGROUND")
	glow:SetSize(76 * CASE_SCALE_W, 11 * CASE_SCALE_H)
	glow:SetPoint("CENTER", holder, "CENTER", 0, -1)
	glow:SetTexture(TEX_CASE_GLOW)
	glow:Hide()

	local case = holder:CreateTexture(nil, "ARTWORK")
	case:SetSize(76 * CASE_SCALE_W, 11 * CASE_SCALE_H)
	case:SetPoint("CENTER", holder, "CENTER", 0, -1)
	case:SetTexture(TEX_CASE)
	case:SetVertexColor(COLORS.ui[1], COLORS.ui[2], COLORS.ui[3], 1)

	local bar = CreateFrame("StatusBar", nil, holder)
	bar._azsMinUI_Own = true
	bar:SetAllPoints(holder)
	bar:SetFrameLevel(holder:GetFrameLevel() + 1)
	bar:SetStatusBarTexture(TEX_BAR)
	bar:SetStatusBarColor(CAT_NORMAL_COL[1], CAT_NORMAL_COL[2], CAT_NORMAL_COL[3], 1)

	local hl = bar:CreateTexture(nil, "OVERLAY")
	hl:SetAllPoints(bar)
	hl:SetTexture(TEX_BAR_HL)
	hl:SetVertexColor(1, 1, 1, 0.20)

	local txtLayer = CreateFrame("Frame", nil, bar)
	txtLayer:SetAllPoints(bar)
	txtLayer:SetFrameLevel(bar:GetFrameLevel() + 2)

	local hpText = txtLayer:CreateFontString(nil, "OVERLAY")
	hpText:SetPoint("CENTER", txtLayer, "CENTER", 0, 1)
	hpText:SetJustifyH("CENTER")
	hpText:SetTextColor(1, 1, 1, 1)
	hpText:SetShadowColor(0, 0, 0, 1)
	hpText:SetShadowOffset(1, -1)
	hpText:SetFont(NS.GetFontPath(), 9, "OUTLINE")

	local nameLabel = txtLayer:CreateFontString(nil, "OVERLAY")
	nameLabel:SetPoint("BOTTOM", holder, "TOP", 0, 4)
	nameLabel:SetJustifyH("CENTER")
	nameLabel:SetShadowColor(0, 0, 0, 0.98)
	nameLabel:SetShadowOffset(1, -1)
	nameLabel:SetFont(NS.GetFontPath(), 11, "OUTLINE")
	nameLabel:Hide()

	local tombMark = CreateFrame("Frame", nil, holder)
	tombMark:SetSize(16, 16)
	tombMark:SetPoint("RIGHT", holder, "LEFT", -4, 0)
	tombMark:SetFrameLevel(txtLayer:GetFrameLevel() + 1)
	NS.ApplyFlatBackdrop(tombMark, { 0.03, 0.06, 0.12, 0.92 }, { 0.35, 0.85, 1.00, 0.95 })
	tombMark.tex = tombMark:CreateTexture(nil, "ARTWORK")
	tombMark.tex:SetPoint("TOPLEFT", tombMark, "TOPLEFT", 1, -1)
	tombMark.tex:SetPoint("BOTTOMRIGHT", tombMark, "BOTTOMRIGHT", -1, 1)
	tombMark.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	tombMark.cnt = tombMark:CreateFontString(nil, "OVERLAY")
	tombMark.cnt:SetPoint("BOTTOMRIGHT", tombMark, "BOTTOMRIGHT", -1, 1)
	tombMark.cnt:SetFont(NS.GetFontPath(), 9, "OUTLINE")
	tombMark.cnt:SetTextColor(1, 1, 1, 1)
	tombMark:Hide()

	local data = {
		origHpBar = origHpBar, hpRegs = hpRegs, origCastBar = origCastBar,
		origName = origName, origNameH = origNameH, origLevel = origLevel, origLevelH = origLevelH,
		bossIcon = bossIcon, bossW = bossW, bossH = bossH, stateIcon = stateIcon, stateW = stateW, stateH = stateH,
		nukedTextures = nukedTextures, holder = holder, glow = glow, case = case, bar = bar, hpText = hpText,
		nameLabel = nameLabel, tombMark = tombMark, lastTex = TEX_BAR, isRestored = false, isNuked = false,
	}
	SkinnedPlates[plate] = data
	if origHpBar.HookScript then
		origHpBar:HookScript("OnValueChanged", function() SyncBarValues(data) end)
		origHpBar:HookScript("OnMinMaxChanged", function() SyncBarValues(data) end)
	end
	if plate.HookScript then
		plate:HookScript("OnShow", function(self) data.isNuked = false; SyncBarValues(data); UpdateSkinnedPlate(self) end)
		plate:HookScript("OnHide", function() holder:Hide() end)
	end
	SyncBarValues(data)
	UpdateSkinnedPlate(plate)
end

local function ScanWorldChildren()
	local children = { WorldFrame:GetChildren() }
	for i = 1, #children do
		local child = children[i]
		if child and not SkinnedPlates[child] and not NamedNonPlates[child] then
			if IsBlizzardNameplate(child) then
				SkinBlizzardNameplate(child)
			elseif child.GetName and child:GetName() then
				NamedNonPlates[child] = true
			end
		end
	end
end

local Mod = {}
function Mod.ScanAndUpdate()
	local mode = NS.GetModuleMode("Nameplates")
	if mode == "original" then
		if lastAppliedMode ~= "original" then
			lastAppliedMode = "original"
			for _, d in pairs(SkinnedPlates) do RestoreBlizzardVisuals(d) end
		end
		return
	elseif mode == "off" then
		if lastAppliedMode ~= "off" then
			lastAppliedMode = "off"
			for _, d in pairs(SkinnedPlates) do NukeBlizzardVisuals(d); if d.holder then d.holder:Hide() end end
		end
		return
	end
	lastAppliedMode = "minimal"
	local now = GetTime()
	local numChildren = WorldFrame:GetNumChildren()
	if numChildren ~= lastWorldChildrenCount or (now - lastFullScanTime) >= 1.0 then
		lastWorldChildrenCount, lastFullScanTime = numChildren, now
		if numChildren > 0 then ScanWorldChildren() end
	end
	for plate in pairs(SkinnedPlates) do
		if plate:IsShown() then UpdateSkinnedPlate(plate) end
	end
end

function Mod.Update()
	if NS.GetModuleMode("Nameplates") == "minimal" then RefreshKnownUnitRanks() end
end

function Mod.ApplyTheme()
	for _, d in pairs(SkinnedPlates) do
		d.lastCaseUi, d.lastBarCol, d.lastNameCol = nil, nil, nil
	end
end

NS.Modules.Nameplates = Mod
