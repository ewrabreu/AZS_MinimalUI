local _, NS = ...
if type(NS) ~= "table" then NS = _G.AZS_MinimalUI_NS end
local floor, ceil, max, min, abs, sin = math.floor, math.ceil, math.max, math.min, math.abs, math.sin
local tonumber, tostring, type, match, gmatch, fmt = tonumber, tostring, type, string.match, string.gmatch, string.format
local COLORS, Clamp, SetText, FormatTime, L = NS.COLORS, NS.Clamp, NS.SetText, NS.FormatTime, NS.L

local AFFIX_META = {
	Bolstering = { icon = "Interface\\Icons\\Spell_Nature_Strength",     desc = "A slain enemy empowers nearby enemies." },
	Sanguine   = { icon = "Interface\\Icons\\Spell_Shadow_LifeDrain",    desc = "A slain elite leaves a pool that heals enemies." },
	Explosive  = { icon = "Interface\\Icons\\Spell_Fire_SelfDestruct",   desc = "Explosive orbs appear; destroy them before they burst." },
}
local HEX_META = {
	frenzy  = { name = "Frenzy",    icon = "Interface\\Icons\\Spell_Shadow_UnholyFrenzy",  desc = "Cursed Chest Hex: enemies move %d%% faster." },
	surge   = { name = "Surge",     icon = "Interface\\Icons\\Spell_Shadow_AuraOfDarkness", desc = "Cursed Chest Hex: the horde spawns faster and thicker." },
	frailty = { name = "Frailty",   icon = "Interface\\Icons\\Spell_Shadow_FingerOfDeath",  desc = "Cursed Chest Hex: you take %d%% more damage." },
	wither  = { name = "Withering", icon = "Interface\\Icons\\Ability_Warrior_SavageBlow",  desc = "Cursed Chest Hex: your healing is reduced by %d%%." },
}
local TEX_KEY_HELD = "Interface\\Icons\\INV_Misc_Key_14"
local TEX_KEY_BOSS = "Interface\\Icons\\INV_Misc_Key_13"
local TEX_DIAMOND  = NS.OwnMedia("pin_diamond")
local TEX_ELITE    = "Interface\\Icons\\Ability_Warrior_Rampage"
local TEX_LAIR     = "Interface\\Icons\\Spell_Shadow_Skull"
local TEX_AWAKE    = "Interface\\Icons\\Ability_DualWield"

local Panel = CreateFrame("Frame", "AZS_MinUI_RunObjectives", UIParent)
NS.RegisterMovableBox("RunObjectives", "Objectives & Elites", Panel)

Panel.header = NS.CreateFontText(Panel, 0, "LEFT")
Panel.header:SetPoint("TOPLEFT", Panel, "TOPLEFT", 12, -10)
Panel.header:SetText("|cffffea89" .. L["OBJECTIVES"] .. "|r")
Panel.sub = NS.CreateFontText(Panel, -2, "RIGHT")
Panel.sub:SetPoint("TOPRIGHT", Panel, "TOPRIGHT", -12, -11)

local TAB_DEFS = {
	{ id = 1, label = "Bosses",         barCol = COLORS.title },
	{ id = 2, label = "Elites & Lairs", barCol = COLORS.eliteBlue },
}
local TabButtons = {}
local activeTab = 1
local lastSyncedTab = -1

local ObjView = CreateFrame("Frame", nil, Panel)
ObjView:SetPoint("TOPLEFT", Panel, "TOPLEFT", 0, -48)
ObjView:SetPoint("BOTTOMRIGHT", Panel, "BOTTOMRIGHT", 0, 0)

local EliteView = CreateFrame("Frame", nil, Panel)
EliteView:SetPoint("TOPLEFT", Panel, "TOPLEFT", 0, -48)
EliteView:SetPoint("BOTTOMRIGHT", Panel, "BOTTOMRIGHT", 0, 0)
EliteView:Hide()

local function PaintTabs()
	for i = 1, #TabButtons do
		local b = TabButtons[i]
		local sel = (i == activeTab)
		if sel then
			local c = TAB_DEFS[i].barCol
			b.line:SetVertexColor(c[1], c[2], c[3], 0.95)
			b.line:Show()
			b.txt:SetTextColor(1, 1, 1, 1)
		else
			b.line:Hide()
			b.txt:SetTextColor(0.58, 0.64, 0.74, 1)
		end
	end
	if activeTab == 1 then
		ObjView:Show()
		EliteView:Hide()
	else
		ObjView:Hide()
		EliteView:Show()
	end
end

local TAB_W, TAB_GAP = 104, 6
for i = 1, #TAB_DEFS do
	local def = TAB_DEFS[i]
	local b = CreateFrame("Button", nil, Panel)
	b:SetSize(TAB_W, 17)
	b:SetPoint("TOPLEFT", Panel, "TOPLEFT", 12 + (i - 1) * (TAB_W + TAB_GAP), -28)
	b.line = b:CreateTexture(nil, "OVERLAY")
	b.line:SetTexture(NS.OwnMedia("blank"))
	b.line:SetHeight(2)
	b.line:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 3, 0)
	b.line:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 0)
	b.line:Hide()
	b.txt = NS.CreateFontText(b, -2, "CENTER")
	b.txt:SetPoint("CENTER", 0, 1)
	b.txt:SetText(L[def.label])
	local idx = i
	b:SetScript("OnClick", function()
		NS.PlayUISound("UChatScrollButton")
		activeTab = idx
		if NS.DB then NS.DB.objectivesTab = idx end
		PaintTabs()
		if NS.UpdateMinimalHUD then NS.UpdateMinimalHUD() end
	end)
	TabButtons[i] = b
end
PaintTabs()

local function OnBadgeEnter(self)
	if not (GameTooltip and self._tipTitle) then return end
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:SetText(self._tipTitle, self._tr or 1, self._tg or 0.9, self._tb or 0.4)
	if self._tipDesc and self._tipDesc ~= "" then GameTooltip:AddLine(self._tipDesc, 0.85, 0.90, 0.96, true) end
	GameTooltip:Show()
end
local function OnBadgeLeave() if GameTooltip then GameTooltip:Hide() end end

local MAX_BADGES, BADGE_SZ, BADGE_GAP = 7, 24, 5
local Badges = {}
for i = 1, MAX_BADGES do
	local b = CreateFrame("Frame", nil, ObjView)
	b:SetSize(BADGE_SZ, BADGE_SZ)
	b:SetPoint("TOPLEFT", ObjView, "TOPLEFT", 12 + (i - 1) * (BADGE_SZ + BADGE_GAP), -4)
	b:EnableMouse(true)
	b:SetScript("OnEnter", OnBadgeEnter)
	b:SetScript("OnLeave", OnBadgeLeave)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints(b)
	b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.txt = NS.CreateFontText(b, -2, "CENTER")
	b.txt:SetPoint("CENTER", b, "CENTER", 0, 0)
	b:Hide()
	Badges[i] = b
end

local MAX_BOSS_ROWS = 5
local BossRows = {}
for i = 1, MAX_BOSS_ROWS do
	local row = CreateFrame("Frame", nil, ObjView)
	row:SetHeight(16)
	row:SetPoint("TOPLEFT", ObjView, "TOPLEFT", 12, -34 - (i - 1) * 17)
	row:SetPoint("TOPRIGHT", ObjView, "TOPRIGHT", -12, -34 - (i - 1) * 17)
	row.dot = row:CreateTexture(nil, "ARTWORK")
	row.dot:SetSize(8, 8)
	row.dot:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.dot:SetTexture(TEX_DIAMOND)
	row.stateTxt = NS.CreateFontText(row, -2, "RIGHT")
	row.stateTxt:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	row.name = NS.CreateFontText(row, 0, "LEFT")
	row.name:SetPoint("LEFT", row.dot, "RIGHT", 6, 0)
	row.name:SetPoint("RIGHT", row.stateTxt, "LEFT", -6, 0)
	NS.SetNoWrap(row.name, 14)
	row:Hide()
	BossRows[i] = row
end

local ObjEmpty = NS.CreateFontText(ObjView, -2, "CENTER")
ObjEmpty:SetPoint("CENTER", ObjView, "CENTER", 0, 4)
ObjEmpty:Hide()

local function CreateMeterStyleRow(parent, yOff, defaultIcon, barCol)
	local row = CreateFrame("Frame", nil, parent)
	row:SetHeight(25)
	row:SetPoint("TOPLEFT",  parent, "TOPLEFT",   12, yOff)
	row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -12, yOff)
	row.iconHolder = CreateFrame("Frame", nil, row)
	row.iconHolder:SetSize(18, 18)
	row.iconHolder:SetPoint("LEFT", row, "LEFT", 0, 0)
	row.icon = row.iconHolder:CreateTexture(nil, "ARTWORK")
	row.icon:SetAllPoints()
	row.icon:SetTexture(defaultIcon)
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	if row.icon.SetMask then row.icon:SetMask(NS.Media("actionbutton-mask-square")) end
	row._icon = defaultIcon
	row.val = NS.CreateFontText(row, 0, "RIGHT")
	row.val:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)
	row.name = NS.CreateFontText(row, 0, "LEFT")
	row.name:SetPoint("TOPLEFT", row.iconHolder, "TOPRIGHT", 7, 0)
	row.name:SetPoint("RIGHT", row.val, "LEFT", -6, 0)
	NS.SetNoWrap(row.name, 14)
	row.barFrame, row.bar, row.barBg = NS.CreateThinBar(row, 4, barCol)
	row.barFrame:SetPoint("BOTTOMLEFT",  row.iconHolder, "BOTTOMRIGHT", 7, 1)
	row.barFrame:SetPoint("BOTTOMRIGHT", row,            "BOTTOMRIGHT", 0, 1)
	return row
end

local MainEliteRow = CreateMeterStyleRow(EliteView, -4, TEX_ELITE, COLORS.eliteBlue)
local MAX_LAIR_ROWS = 3
local LairRows = {}
for i = 1, MAX_LAIR_ROWS do
	local row = CreateMeterStyleRow(EliteView, -31 - (i - 1) * 27, TEX_LAIR, COLORS.rarePurple)
	row:Hide()
	LairRows[i] = row
end

local DEFAULT_INTERVAL = 45
local lastRunClock, lastTotalElites, lastSpawnAt, spawnInterval, spawnSamples = 0, -1, 0, DEFAULT_INTERVAL, 0
local LairMaxByIdx = {}

local function ResetEliteTracker()
	lastTotalElites, lastSpawnAt, spawnInterval, spawnSamples = -1, 0, DEFAULT_INTERVAL, 0
	NS.Wipe(LairMaxByIdx)
end

local function SetBadge(idx, tex, text, title, desc, tr, tg, tb, alpha)
	if idx > MAX_BADGES then return end
	local b = Badges[idx]
	if b._tex ~= tex then b._tex = tex; b.icon:SetTexture(tex) end
	SetText(b.txt, text or "")
	b._tipTitle, b._tipDesc, b._tr, b._tg, b._tb = title, desc, tr, tg, tb
	b:SetAlpha(alpha or 1.0)
	b:Show()
end

local lastRowOffsetY = -34
local function SetBossRowTop(topY)
	if lastRowOffsetY == topY then return end
	lastRowOffsetY = topY
	for i = 1, MAX_BOSS_ROWS do
		local row = BossRows[i]
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", ObjView, "TOPLEFT", 12, topY - (i - 1) * 17)
		row:SetPoint("TOPRIGHT", ObjView, "TOPRIGHT", -12, topY - (i - 1) * 17)
	end
end

local function TrackEliteSpawns(ctx)
	local run, runClock = ctx.run, ctx.runClock or 0
	if ctx.inHub or (lastRunClock > 5 and runClock < 3) then
		ResetEliteTracker()
	end
	lastRunClock = runClock
	local alive = (run and tonumber(run.el)) or 0
	local slain = (run and tonumber(run.ek)) or 0
	local totalSeen = alive + slain
	if not ctx.inHub and runClock > 0 then
		if lastTotalElites < 0 then
			lastTotalElites = totalSeen
			lastSpawnAt = (totalSeen > 0) and runClock or 0
		elseif totalSeen > lastTotalElites then
			local delta = runClock - lastSpawnAt
			if lastSpawnAt > 0 and delta >= 15 and delta <= 120 then
				if spawnSamples == 0 then spawnInterval = delta
				else spawnInterval = spawnInterval * 0.65 + delta * 0.35 end
				spawnSamples = spawnSamples + 1
			elseif lastSpawnAt == 0 and runClock >= 15 and runClock <= 90 then
				spawnInterval = runClock
			end
			lastSpawnAt = runClock
			lastTotalElites = totalSeen
		end
	end
	return alive, slain
end

local function UpdateEliteTab(ctx, alive, slain)
	local run, runClock = ctx.run, ctx.runClock or 0
	if ctx.inHub and ctx.isEditing then
		SetText(Panel.sub, "|cff3b9eff2|r · |cff94a3b811|r")
		MainEliteRow.bar:SetValue(68)
		MainEliteRow.bar:SetStatusBarColor(COLORS.eliteBlue[1], COLORS.eliteBlue[2], COLORS.eliteBlue[3], 0.95)
		SetText(MainEliteRow.name, "|cffe2e8f0" .. L["Next Elite Wave"] .. "|r")
		SetText(MainEliteRow.val, "|cffffea890:14|r")
		local lr = LairRows[1]
		if lr._icon ~= TEX_LAIR then lr._icon = TEX_LAIR; lr.icon:SetTexture(TEX_LAIR) end
		lr.bar:SetValue(54)
		lr.bar:SetStatusBarColor(COLORS.rarePurple[1], COLORS.rarePurple[2], COLORS.rarePurple[3], 0.95)
		SetText(lr.name, "|cffc4b5fdGuardian Lair #1|r")
		SetText(lr.val, "|cffffd1000:28|r")
		lr:Show()
		for i = 2, MAX_LAIR_ROWS do LairRows[i]:Hide() end
		return
	end

	local hunted, goal = run and run.hunt and match(tostring(run.hunt), "^(%d+),(%d+)$")
	if hunted and tonumber(goal) and tonumber(goal) > 0 then
		SetText(Panel.sub, fmt("|cff3b9eff%d|r · |cff66ff99%s/%s|r", alive, hunted, goal))
	else
		SetText(Panel.sub, fmt("|cff3b9eff%d|r · |cff94a3b8%d|r", alive, slain))
	end

	if ctx.inHub then
		MainEliteRow.bar:SetValue(0)
		MainEliteRow.bar:SetStatusBarColor(COLORS.eliteBlue[1], COLORS.eliteBlue[2], COLORS.eliteBlue[3], 0.95)
		SetText(MainEliteRow.name, "|cff8492a6" .. L["Waiting for run..."] .. "|r")
		SetText(MainEliteRow.val, "|cff6e7c91--|r")
	else
		local elapsed = max(0, runClock - lastSpawnAt)
		local rem = spawnInterval - elapsed
		if rem <= 0 then
			local cycles = floor(elapsed / max(15, spawnInterval))
			rem = max(0, (cycles + 1) * spawnInterval - elapsed)
		end
		local pct = Clamp(((spawnInterval - rem) / max(1, spawnInterval)) * 100, 2, 100)
		MainEliteRow.bar:SetValue(pct)
		if rem <= 5 then
			local pulse = 0.65 + 0.35 * sin(ctx.now * 8.0)
			MainEliteRow.bar:SetStatusBarColor(COLORS.bossOrange[1], COLORS.bossOrange[2], COLORS.bossOrange[3], pulse)
			SetText(MainEliteRow.name, "|cffffd100" .. L["Elite Incoming!"] .. "|r")
			SetText(MainEliteRow.val, fmt("|cffff5555%.1fs|r", rem))
		else
			MainEliteRow.bar:SetStatusBarColor(COLORS.eliteBlue[1], COLORS.eliteBlue[2], COLORS.eliteBlue[3], 0.95)
			SetText(MainEliteRow.name, spawnSamples > 0 and ("|cffe2e8f0" .. L["Next Elite Wave"] .. "|r") or ("|cffcbd5e1" .. L["Next Elite"] .. "|r"))
			SetText(MainEliteRow.val, "|cffffea89" .. FormatTime(rem) .. "|r")
		end
	end

	local shown = 0
	local lairs = NS.GetLairs()
	if type(lairs) == "table" and not ctx.inHub then
		for i = 1, #lairs do
			if shown >= MAX_LAIR_ROWS then break end
			local l = lairs[i]
			local left = l and tonumber(l.left) or 0
			local lKey = l and (l.index or i) or i
			if l and l.state == "empty" and left > 0 then
				shown = shown + 1
				local row = LairRows[shown]
				if not LairMaxByIdx[lKey] or left > LairMaxByIdx[lKey] then LairMaxByIdx[lKey] = left end
				local maxLeft = max(1, LairMaxByIdx[lKey] or left)
				local pct = Clamp(((maxLeft - left) / maxLeft) * 100, 4, 100)
				if row._icon ~= TEX_LAIR then row._icon = TEX_LAIR; row.icon:SetTexture(TEX_LAIR) end
				row.bar:SetValue(pct)
				row.bar:SetStatusBarColor(COLORS.rarePurple[1], COLORS.rarePurple[2], COLORS.rarePurple[3], 0.95)
				SetText(row.name, "|cffc4b5fd" .. (l.name and l.name ~= "" and l.name or ("Lair #" .. tostring(l.index or shown))) .. "|r")
				SetText(row.val, "|cffffd100" .. FormatTime(left) .. "|r")
				row:Show()
			elseif l and l.state == "awake" then
				shown = shown + 1
				local row = LairRows[shown]
				LairMaxByIdx[lKey] = nil
				if row._icon ~= TEX_AWAKE then row._icon = TEX_AWAKE; row.icon:SetTexture(TEX_AWAKE) end
				row.bar:SetValue(100)
				row.bar:SetStatusBarColor(COLORS.mobRed[1], COLORS.mobRed[2], COLORS.mobRed[3], 0.95)
				SetText(row.name, "|cffff9999" .. (l.name and l.name ~= "" and l.name or "Guardian") .. "|r")
				SetText(row.val, "|cffff4444" .. L["AWAKE"] .. "|r")
				row:Show()
			end
		end
	end
	for i = shown + 1, MAX_LAIR_ROWS do
		if LairRows[i]:IsShown() then LairRows[i]:Hide() end
	end
	if NS.SetBoxAutoSize then
		local fitH = (shown > 0) and (48 + 31 + (shown - 1) * 27 + 25 + 10) or (48 + 4 + 25 + 10)
		NS.SetBoxAutoSize("RunObjectives", nil, fitH)
	end
end

local function UpdateObjectivesTab(ctx)
	local badgeCount = 0
	local runClock = ctx.runClock or 0
	local zone = ctx.zone

	if not ctx.inHub and zone and type(zone.affixes) == "string" and zone.affixes ~= "" then
		for af in gmatch(zone.affixes, "[^,]+") do
			if badgeCount < MAX_BADGES then
				badgeCount = badgeCount + 1
				local meta = AFFIX_META[af]
				SetBadge(badgeCount, (meta and meta.icon) or NS.QUESTION_ICON, "",
					af, (meta and meta.desc) or "Weekly Heroic Affix", 1.0, 0.78, 0.30, 1.0)
			end
		end
	end

	if not ctx.inHub and type(_G.AZS_HEXES) == "table" then
		local hexes = _G.AZS_HEXES
		for i = 1, #hexes do
			local hx = hexes[i]
			local left = hx and ((tonumber(hx["until"]) or 0) - runClock) or 0
			if left > 0 and badgeCount < MAX_BADGES then
				local meta = HEX_META[hx.key]
				if meta then
					badgeCount = badgeCount + 1
					local pct = tonumber(hx.pct) or 0
					local desc = (pct > 0 and (hx.key ~= "surge")) and fmt(meta.desc, pct) or meta.desc
					local alpha = left < 5 and (0.55 + 0.45 * abs(sin(ctx.now * 6.0))) or 1.0
					SetBadge(badgeCount, meta.icon, fmt("|cffff99ff%d|r", ceil(left)),
						meta.name, fmt("%s\nRemaining: %ds", desc, ceil(left)), 0.82, 0.48, 1.0, alpha)
				end
			end
		end
	end

	if not ctx.inHub and type(_G.AZS_KEYS) == "table" then
		local keys = _G.AZS_KEYS
		for i = 1, #keys do
			local k = keys[i]
			if k and badgeCount < MAX_BADGES then
				local isBoss = (k.kind == "boss")
				local left = (tonumber(k["until"]) or 0) - runClock
				if not isBoss or left > 0 then
					badgeCount = badgeCount + 1
					if isBoss then
						SetBadge(badgeCount, TEX_KEY_BOSS, "|cffffcc55" .. FormatTime(left) .. "|r",
							"Key Boss Active", "Slay the key guardian before the timer expires!", 1.0, 0.60, 0.20, 1.0)
					else
						SetBadge(badgeCount, TEX_KEY_HELD, "|cff55ff88OK|r",
							"Dungeon Key Held", "Opens a locked door in this arena.", 1.0, 0.88, 0.35, 1.0)
					end
				end
			end
		end
	end

	local sched = (not ctx.inHub and type(_G.AZS_SCHEDULE) == "table") and _G.AZS_SCHEDULE or nil
	local bossCount = sched and min(MAX_BOSS_ROWS, #sched) or 0

	if badgeCount == 0 and bossCount == 0 then
		if ctx.isEditing then
			ObjEmpty:Hide()
			SetText(Panel.sub, "|cff8892a4Preview|r")
			SetBadge(1, AFFIX_META.Bolstering.icon, "", "Bolstering", AFFIX_META.Bolstering.desc, 1, 0.78, 0.3, 1)
			SetBadge(2, HEX_META.frenzy.icon, "|cffff99ff18|r", "Frenzy", "Cursed Chest Hex preview", 0.82, 0.48, 1, 1)
			SetBadge(3, TEX_KEY_HELD, "|cff55ff88OK|r", "Dungeon Key", "Key preview", 1, 0.88, 0.35, 1)
			for i = 4, MAX_BADGES do Badges[i]:Hide() end
			SetBossRowTop(-34)
			local sample = { { "Hogger", "dead" }, { "Lord Godfrey", "up" }, { "Final Boss", "due" } }
			for i = 1, MAX_BOSS_ROWS do
				local r = BossRows[i]
				local s = sample[i]
				if s then
					if s[2] == "dead" then
						r.dot:SetVertexColor(0.35, 0.92, 0.45, 1); SetText(r.name, "|cff70b878" .. s[1] .. "|r"); SetText(r.stateTxt, "|cff55ff88DONE|r")
					elseif s[2] == "up" then
						r.dot:SetVertexColor(1.0, 0.55, 0.14, 1); SetText(r.name, "|cffff9933" .. s[1] .. "|r"); SetText(r.stateTxt, "|cffff6633UP|r")
					else
						r.dot:SetVertexColor(0.38, 0.44, 0.54, 0.9); SetText(r.name, "|cff94a3b8" .. s[1] .. "|r"); SetText(r.stateTxt, "|cff6e7c91DUE|r")
					end
					r:Show()
				else
					r:Hide()
				end
			end
			if NS.SetBoxAutoSize then NS.SetBoxAutoSize("RunObjectives", nil, 48 + 34 + (#sample - 1) * 17 + 16 + 10) end
			return
		end
		for i = 1, MAX_BADGES do if Badges[i]:IsShown() then Badges[i]:Hide() end end
		for i = 1, MAX_BOSS_ROWS do if BossRows[i]:IsShown() then BossRows[i]:Hide() end end
		SetText(Panel.sub, "")
		SetText(ObjEmpty, "|cff6e7c91" .. L["Waiting for run..."] .. "|r")
		ObjEmpty:Show()
		if NS.SetBoxAutoSize then NS.SetBoxAutoSize("RunObjectives", nil, 86) end
		return
	end

	ObjEmpty:Hide()
	for i = badgeCount + 1, MAX_BADGES do if Badges[i]:IsShown() then Badges[i]:Hide() end end
	SetBossRowTop(badgeCount > 0 and -34 or -4)

	local doneCnt = 0
	for i = 1, bossCount do
		if sched[i] and sched[i].state == "dead" then doneCnt = doneCnt + 1 end
	end
	SetText(Panel.sub, bossCount > 0 and fmt("|cff94a3b8%d/%d|r", doneCnt, bossCount) or "")

	for i = 1, MAX_BOSS_ROWS do
		local r = BossRows[i]
		local b = (i <= bossCount) and sched[i] or nil
		if b then
			local bName = (b.name and b.name ~= "") and b.name or ("Boss #" .. i)
			if b.state == "dead" then
				r.dot:SetVertexColor(0.35, 0.92, 0.45, 1)
				SetText(r.name, "|cff70b878" .. bName .. "|r")
				SetText(r.stateTxt, "|cff55ff88DONE|r")
			elseif b.state == "up" then
				r.dot:SetVertexColor(1.0, 0.55, 0.14, 1)
				SetText(r.name, "|cffff9933" .. bName .. "|r")
				SetText(r.stateTxt, "|cffff5533ACTIVE|r")
			else
				local isFinal = (b.final == "1" or b.final == true)
				r.dot:SetVertexColor(isFinal and 0.95 or 0.38, isFinal and 0.78 or 0.44, isFinal and 0.25 or 0.54, 0.9)
				SetText(r.name, (isFinal and "|cffffea89" or "|cff94a3b8") .. bName .. "|r")
				local atSec = tonumber(b.at)
				SetText(r.stateTxt, (atSec and atSec > runClock) and ("|cff6e7c91" .. FormatTime(atSec - runClock) .. "|r") or "|cff6e7c91DUE|r")
			end
			r:Show()
		elseif r:IsShown() then
			r:Hide()
		end
	end
	if NS.SetBoxAutoSize then
		local topOff = badgeCount > 0 and 34 or 4
		local fitH = (bossCount > 0) and (48 + topOff + (bossCount - 1) * 17 + 16 + 10) or (48 + 4 + 24 + 10)
		NS.SetBoxAutoSize("RunObjectives", nil, fitH)
	end
end

local Mod = { frame = Panel }

function Mod.Update(ctx)
	local alive, slain = TrackEliteSpawns(ctx)
	if NS.GetModuleMode("RunObjectives") ~= "minimal" or NS.IsBoxHidden("RunObjectives") then
		if not ctx.isEditing and Panel:IsShown() then Panel:Hide() end
		if NS.GetModuleMode("RunObjectives") ~= "minimal" or not ctx.isEditing then return end
	end

	local savedTab = (NS.DB and tonumber(NS.DB.objectivesTab)) or 1
	if savedTab >= 1 and savedTab <= #TAB_DEFS and savedTab ~= activeTab then
		activeTab = savedTab
	end
	if lastSyncedTab ~= activeTab then
		lastSyncedTab = activeTab
		PaintTabs()
	end

	if (ctx.inHub or NS.KartState) and not ctx.isEditing then
		if Panel:IsShown() then Panel:Hide() end
		return
	end
	Panel:Show()

	if activeTab == 1 then
		UpdateObjectivesTab(ctx)
	else
		UpdateEliteTab(ctx, alive, slain)
	end
end

function Mod.ApplyLocale()
	for i = 1, #TabButtons do
		if TabButtons[i] and TabButtons[i].txt and TAB_DEFS[i] then
			TabButtons[i].txt:SetText(L[TAB_DEFS[i].label])
		end
	end
end

function Mod.ApplyTheme(th)
	Panel.header:SetText(((th and th.hex and th.hex.title) or "|cffffea89") .. L["OBJECTIVES"] .. "|r")
	local trk = COLORS.barTrack
	if trk then
		MainEliteRow.barBg:SetVertexColor(trk[1], trk[2], trk[3], trk[4] or 0.85)
		for i = 1, MAX_LAIR_ROWS do
			LairRows[i].barBg:SetVertexColor(trk[1], trk[2], trk[3], trk[4] or 0.85)
		end
	end
	Mod.ApplyLocale()
	PaintTabs()
end

NS.Modules.RunObjectives = Mod
