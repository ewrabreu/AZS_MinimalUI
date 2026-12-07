local _, NS = ...
if type(NS) ~= "table" then NS = _G.AZS_MinimalUI_NS end
local max, tonumber, type, pcall = math.max, tonumber, type, pcall
local fmt, lower = string.format, string.lower
local COLORS, Clamp, SetText, ResolveIcon, L = NS.COLORS, NS.Clamp, NS.SetText, NS.ResolveIcon, NS.L

local DISPEL_COLORS = {
	magic   = { 0.20, 0.62, 1.00, 1.00 },
	curse   = { 0.74, 0.24, 1.00, 1.00 },
	disease = { 0.78, 0.52, 0.16, 1.00 },
	poison  = { 0.18, 0.86, 0.30, 1.00 },
	enrage  = { 1.00, 0.24, 0.24, 1.00 },
}
local DISPEL_DEFAULT = { 0.24, 0.22, 0.18, 0.85 }

local BossContainer = CreateFrame("Frame", "AZS_MinUI_BossBar", UIParent)
NS.RegisterMovableBox("BossBar", "Boss Bars", BossContainer)
NS.BossBarFrame = BossContainer
NS.BossBarActiveHeight = 0

local SMALL_BAR_W, SMALL_BAR_H, SMALL_CASE_W, SMALL_CASE_H, SMALL_STEP = 234, 17, 306, 84, 34
local BIG_BAR_W,   BIG_BAR_H,   BIG_CASE_W,   BIG_CASE_H,   BIG_STEP   = 304, 24, 398, 118, 46

local TEX_BAR_NORM   = NS.Media("hp_boss_bar")
local TEX_BAR_OBJ    = NS.OwnMedia("hp_sym_bar_obj")
local TEX_BAR_HL     = NS.OwnMedia("hp_sym_bar_highlight")
local TEX_BAR_GRAD   = NS.OwnMedia("bar_minimal")
local TEX_BADGE_BOSS = NS.Media("icon_badges_boss")
local TEX_BADGE_RARE = NS.Media("icon_classification_rare")

-- Phase Boss 3-stop gradient: Slate Gray -> Dark Navy -> Muted Dusk Purple
local PHASE_C0 = { 0.24, 0.28, 0.35 }
local PHASE_C1 = { 0.08, 0.14, 0.28 }
local PHASE_C2 = { 0.24, 0.16, 0.38 }

local function Lerp(a, b, t) return a + (b - a) * t end

local function UpdatePhaseGradient(row, pct)
	local f = Clamp((pct or 0) / 100, 0, 1)
	local totalW = row._isBig and BIG_BAR_W or SMALL_BAR_W
	if f <= 0.002 then
		row.gradL:Hide()
		row.gradR:Hide()
		return
	end
	if f <= 0.5 then
		local t = f / 0.5
		local mr = Lerp(PHASE_C0[1], PHASE_C1[1], t)
		local mg = Lerp(PHASE_C0[2], PHASE_C1[2], t)
		local mb = Lerp(PHASE_C0[3], PHASE_C1[3], t)
		row.gradL:SetWidth(max(1, totalW * f))
		row.gradL:SetGradientAlpha("HORIZONTAL", PHASE_C0[1], PHASE_C0[2], PHASE_C0[3], 1, mr, mg, mb, 1)
		row.gradL:Show()
		row.gradR:Hide()
	else
		local t = (f - 0.5) / 0.5
		local rr = Lerp(PHASE_C1[1], PHASE_C2[1], t)
		local rg = Lerp(PHASE_C1[2], PHASE_C2[2], t)
		local rb = Lerp(PHASE_C1[3], PHASE_C2[3], t)
		row.gradL:SetWidth(totalW * 0.5)
		row.gradL:SetGradientAlpha("HORIZONTAL", PHASE_C0[1], PHASE_C0[2], PHASE_C0[3], 1, PHASE_C1[1], PHASE_C1[2], PHASE_C1[3], 1)
		row.gradL:Show()
		row.gradR:SetWidth(max(1, totalW * (f - 0.5)))
		row.gradR:SetGradientAlpha("HORIZONTAL", PHASE_C1[1], PHASE_C1[2], PHASE_C1[3], 1, rr, rg, rb, 1)
		row.gradR:Show()
	end
end

local function HidePhaseGradient(row)
	if row.gradBg then row.gradBg:Hide() end
	if row.gradL then row.gradL:Hide() end
	if row.gradR then row.gradR:Hide() end
end

local BossRows = {}

for i = 1, 3 do
	local holder = CreateFrame("Frame", nil, BossContainer)
	holder:SetSize(SMALL_CASE_W, 32)
	holder:SetPoint("TOP", BossContainer, "TOP", 0, -(i - 1) * SMALL_STEP)
	local caseFrame = CreateFrame("Frame", nil, holder)
	caseFrame:SetAllPoints(holder)
	local bar = CreateFrame("StatusBar", nil, holder)
	bar:SetSize(SMALL_BAR_W, SMALL_BAR_H)
	bar:SetPoint("CENTER", holder, "CENTER", 0, 0)
	bar:SetFrameLevel(caseFrame:GetFrameLevel() + 1)
	bar:SetStatusBarTexture(TEX_BAR_NORM)
	bar:SetStatusBarColor(COLORS.bossOrange[1], COLORS.bossOrange[2], COLORS.bossOrange[3], 1)
	bar:SetMinMaxValues(0, 100)
	bar:SetValue(100)
	local gradBg = bar:CreateTexture(nil, "BACKGROUND")
	gradBg:SetAllPoints(bar)
	gradBg:SetTexture(TEX_BAR_GRAD)
	gradBg:SetVertexColor(0.04, 0.05, 0.10, 0.90)
	gradBg:Hide()
	local gradL = bar:CreateTexture(nil, "ARTWORK")
	gradL:SetTexture(TEX_BAR_GRAD)
	gradL:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
	gradL:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
	gradL:SetWidth(1)
	gradL:Hide()
	local gradR = bar:CreateTexture(nil, "ARTWORK")
	gradR:SetTexture(TEX_BAR_GRAD)
	gradR:SetPoint("TOPLEFT", gradL, "TOPRIGHT", 0, 0)
	gradR:SetPoint("BOTTOMLEFT", gradL, "BOTTOMRIGHT", 0, 0)
	gradR:SetWidth(1)
	gradR:Hide()
	local hl = bar:CreateTexture(nil, "OVERLAY")
	hl:SetAllPoints(bar)
	hl:SetTexture(TEX_BAR_HL)
	hl:SetVertexColor(1, 1, 1, 0.16)
	local case = caseFrame:CreateTexture(nil, "ARTWORK")
	case:SetSize(SMALL_CASE_W, SMALL_CASE_H)
	case:SetPoint("CENTER", bar, "CENTER", 0, 0)
	case:SetTexture(NS.Media("hp_boss_case"))
	case:SetVertexColor(COLORS.ui[1], COLORS.ui[2], COLORS.ui[3], 1)
	local glow = caseFrame:CreateTexture(nil, "BACKGROUND")
	glow:SetSize(SMALL_CASE_W, SMALL_CASE_H)
	glow:SetPoint("CENTER", bar, "CENTER", 0, 0)
	glow:SetTexture(NS.Media("hp_boss_case_glow"))
	glow:SetVertexColor(1.0, 0.2, 0.2, 0.9)
	glow:Hide()
	local overlay = CreateFrame("Frame", nil, bar)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(bar:GetFrameLevel() + 2)
	local badge = overlay:CreateTexture(nil, "OVERLAY")
	badge:SetSize(24, 24)
	badge:SetPoint("RIGHT", bar, "LEFT", -3, 0)
	badge:SetTexture(TEX_BADGE_BOSS)
	local hpText = NS.CreateFontText(overlay, 2, "RIGHT")
	hpText:SetPoint("RIGHT", bar, "RIGHT", -8, 1)
	local nameText = NS.CreateFontText(overlay, 2, "LEFT")
	nameText:SetPoint("LEFT", bar, "LEFT", 8, 1)
	nameText:SetPoint("RIGHT", hpText, "LEFT", -6, 0)
	NS.SetNoWrap(nameText, 18)
	local debuffs = {}
	for d = 1, 5 do
		local df = CreateFrame("Frame", nil, overlay)
		df:SetSize(18, 18)
		df:SetPoint("LEFT", bar, "RIGHT", 8 + (d - 1) * 20, 0)
		NS.ApplyFlatBackdrop(df, { 0.04, 0.04, 0.05, 0.90 }, DISPEL_DEFAULT)
		df.tex = df:CreateTexture(nil, "ARTWORK")
		df.tex:SetPoint("TOPLEFT", df, "TOPLEFT", 1, -1)
		df.tex:SetPoint("BOTTOMRIGHT", df, "BOTTOMRIGHT", -1, 1)
		df.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		df:Hide()
		debuffs[d] = df
	end
	holder.bar, holder.case, holder.glow, holder.badge = bar, case, glow, badge
	holder.gradBg, holder.gradL, holder.gradR = gradBg, gradL, gradR
	holder.nameText, holder.hpText, holder.debuffs = nameText, hpText, debuffs
	holder._isBig = false
	holder._barTex = TEX_BAR_NORM
	holder:Hide()
	BossRows[i] = holder
end

local function ApplyRowSize(row, idx, isBig)
	if row._isBig == isBig and row._idx == idx then return end
	row._isBig, row._idx = isBig, idx
	local bw = isBig and BIG_BAR_W or SMALL_BAR_W
	local bh = isBig and BIG_BAR_H or SMALL_BAR_H
	local cw = isBig and BIG_CASE_W or SMALL_CASE_W
	local ch = isBig and BIG_CASE_H or SMALL_CASE_H
	local step = isBig and BIG_STEP or SMALL_STEP
	row:SetSize(cw, isBig and 42 or 32)
	row:ClearAllPoints()
	row:SetPoint("TOP", BossContainer, "TOP", 0, -(idx - 1) * step)
	row.bar:SetSize(bw, bh)
	row.case:SetSize(cw, ch)
	row.glow:SetSize(cw, ch)
	row.badge:SetSize(isBig and 30 or 24, isBig and 30 or 24)
end

local FinalList, PhaseList, GuardList = {}, {}, {}
local BossData, BossIsGuard, BossIsBig, BossIsFinal = {}, {}, {}, {}
local Mod = { frame = BossContainer }

function Mod.Update(ctx)
	local isEditing = ctx.isEditing
	if NS.IsBoxHidden("BossBar") and not isEditing then
		NS.BossBarActiveHeight = 0
		if BossContainer:IsShown() then BossContainer:Hide() end
		return
	end

	local nFinal, nPhase, nGuard = 0, 0, 0
	if type(_G.AZS_GetBosses) == "function" then
		local ok, b = pcall(_G.AZS_GetBosses)
		if ok and type(b) == "table" then
			for i = 1, #b do
				local entry = b[i]
				if entry then
					if entry.final then
						nFinal = nFinal + 1; FinalList[nFinal] = entry
					else
						nPhase = nPhase + 1; PhaseList[nPhase] = entry
					end
				end
			end
		end
	elseif type(_G.AZS_UNITS) == "table" then
		local u = _G.AZS_UNITS
		for i = 1, #u do
			local entry = u[i]
			if entry then
				if entry.kind == "final" then
					nFinal = nFinal + 1; FinalList[nFinal] = entry
				elseif entry.kind == "boss" or entry.kind == "rift" then
					nPhase = nPhase + 1; PhaseList[nPhase] = entry
				end
			end
		end
	end

	if nFinal == 0 and nPhase == 0 and type(_G.AZS_GetGuardians) == "function" then
		local ok, g = pcall(_G.AZS_GetGuardians)
		if ok and type(g) == "table" then
			for i = 1, #g do
				if g[i] and g[i].awake then
					nGuard = nGuard + 1; GuardList[nGuard] = g[i]
				end
			end
		end
	end

	local count = 0
	local useBig = false
	if nFinal > 0 then
		useBig = true
		for i = 1, nFinal do
			if count >= 3 then break end
			count = count + 1
			BossData[count], BossIsGuard[count], BossIsBig[count], BossIsFinal[count] = FinalList[i], false, true, true
		end
	elseif nPhase > 0 then
		useBig = true
		for i = 1, nPhase do
			if count >= 3 then break end
			count = count + 1
			BossData[count], BossIsGuard[count], BossIsBig[count], BossIsFinal[count] = PhaseList[i], false, true, false
		end
	elseif nGuard > 0 then
		for i = 1, nGuard do
			if count >= 3 then break end
			count = count + 1
			BossData[count], BossIsGuard[count], BossIsBig[count], BossIsFinal[count] = GuardList[i], true, false, false
		end
	end

	if count == 0 and not isEditing then
		NS.BossBarActiveHeight = 0
		if BossContainer:IsShown() then BossContainer:Hide() end
		return
	end
	BossContainer:Show()
	if count > 0 then
		NS.BossBarActiveHeight = useBig and (count * BIG_STEP) or (count * SMALL_STEP)
	else
		NS.BossBarActiveHeight = BIG_STEP
	end
	if NS.SetBoxAutoSize then NS.SetBoxAutoSize("BossBar", nil, NS.BossBarActiveHeight + 4) end

	for i = 1, 3 do
		local row = BossRows[i]
		local b = (i <= count) and BossData[i] or nil
		if b then
			local isGuard = BossIsGuard[i]
			local isBig = BossIsBig[i]
			local isFinal = BossIsFinal[i]
			ApplyRowSize(row, i, isBig)

			local hp = tonumber(b.rawHp) or tonumber(b.hp) or 0
			local hpm = max(1, tonumber(b.rawHpm) or tonumber(b.hpm) or 1)
			local pct = Clamp((hp / hpm) * 100, 0, 100)
			row.bar:SetMinMaxValues(0, 100)
			row.bar:SetValue(pct)

			local enraged = (b.enraged == true) or (tonumber(b.state) == 1)
			local state = enraged and 4 or (isFinal and 5 or (isBig and 3 or (isGuard and 2 or 1)))
			local wantTex = (state == 5) and TEX_BAR_OBJ or TEX_BAR_NORM
			if row._barTex ~= wantTex then
				row._barTex = wantTex
				row.bar:SetStatusBarTexture(wantTex)
				row._state = nil
			end
			if row._state ~= state then
				row._state = state
				if state == 4 then
					HidePhaseGradient(row)
					row.bar:SetStatusBarColor(0.95, 0.12, 0.18, 1)
					row.glow:SetVertexColor(1.0, 0.16, 0.16, 0.92)
					row.glow:Show()
				elseif state == 5 then
					HidePhaseGradient(row)
					row.bar:SetStatusBarColor(1, 1, 1, 1)
					row.glow:SetVertexColor(1.0, 0.36, 0.56, 0.58)
					row.glow:Show()
				elseif state == 3 then
					row.bar:SetStatusBarColor(0, 0, 0, 0)
					row.gradBg:Show()
					row.glow:SetVertexColor(0.20, 0.25, 0.42, 0.48)
					row.glow:Show()
				elseif state == 2 then
					HidePhaseGradient(row)
					row.bar:SetStatusBarColor(1.00, 0.50, 0.10, 1)
					row.glow:Hide()
				else
					HidePhaseGradient(row)
					row.bar:SetStatusBarColor(COLORS.bossOrange[1], COLORS.bossOrange[2], COLORS.bossOrange[3], 1)
					row.glow:Hide()
				end
			end
			if state == 3 then
				UpdatePhaseGradient(row, pct)
			end

			local badgeTex = isGuard and TEX_BADGE_RARE or TEX_BADGE_BOSS
			if row._badgeTex ~= badgeTex then row._badgeTex = badgeTex; row.badge:SetTexture(badgeTex) end
			local nameCol = isBig and "|cffffdc70" or (isGuard and "|cffff9a2e" or "|cffff8c1a")
			SetText(row.nameText, (enraged and ("|cffff3333" .. L["[ENRAGE] "] .. "|r") or "") .. nameCol .. (b.name or L["Boss"]) .. "|r")
			SetText(row.hpText, fmt("%s (%.0f%%)", NS.FormatNumber(hp), pct))

			local dbs = b.debuffs
			if not dbs and b.id and type(_G.AZS_GetDebuffs) == "function" then
				local ok, res = pcall(_G.AZS_GetDebuffs, b.id)
				if ok then dbs = res end
			end
			for d = 1, 5 do
				local df = row.debuffs[d]
				local di = dbs and dbs[d]
				if di then
					local tex = ResolveIcon(di.icon, di.spell)
					if df._tex ~= tex then df._tex = tex; df.tex:SetTexture(tex) end
					local dispKey = (type(di.dispel) == "string" and di.dispel ~= "") and lower(di.dispel) or ""
					if df._dispel ~= dispKey then
						df._dispel = dispKey
						local dc = DISPEL_COLORS[dispKey] or DISPEL_DEFAULT
						df:SetBackdropBorderColor(dc[1], dc[2], dc[3], dc[4])
					end
					df:Show()
				else
					df:Hide()
				end
			end
			row:Show()
		elseif isEditing and i == 1 then
			ApplyRowSize(row, 1, true)
			row.bar:SetMinMaxValues(0, 100)
			row.bar:SetValue(72)
			if row._barTex ~= TEX_BAR_NORM then
				row._barTex = TEX_BAR_NORM
				row.bar:SetStatusBarTexture(TEX_BAR_NORM)
				row._state = nil
			end
			if row._state ~= 3 then
				row._state = 3
				row.bar:SetStatusBarColor(0, 0, 0, 0)
				row.gradBg:Show()
				row.glow:SetVertexColor(0.20, 0.25, 0.42, 0.48)
				row.glow:Show()
			end
			UpdatePhaseGradient(row, 72)
			SetText(row.nameText, "|cffffdc70" .. L["Phase Boss (Edit Mode)"] .. "|r")
			SetText(row.hpText, "720K (72%)")
			for d = 1, 5 do row.debuffs[d]:Hide() end
			row:Show()
		else
			row:Hide()
		end
	end
end

function Mod.ApplyTheme()
	for i = 1, 3 do
		local row = BossRows[i]
		row._state = nil
		row.case:SetVertexColor(COLORS.ui[1], COLORS.ui[2], COLORS.ui[3], 1)
	end
end

NS.Modules.BossBar = Mod
