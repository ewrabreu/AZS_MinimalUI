local _, NS = ...
if type(NS) ~= "table" then NS = _G.AZS_MinimalUI_NS end
local floor, max, tonumber, tostring, fmt = math.floor, math.max, tonumber, tostring, string.format
local COLORS, SetText, FormatTime, FormatNumber, L = NS.COLORS, NS.SetText, NS.FormatTime, NS.FormatNumber, NS.L

local TEX_EYE_GREEN  = NS.Media("group-finder-eye-green")
local TEX_EYE_ORANGE = NS.Media("group-finder-eye-orange")
local TEX_EYE_RED    = NS.Media("group-finder-eye-red")
local TEX_EYE_PURPLE = NS.Media("group-finder-eye-purple")
local TEX_BADGE_BOSS = NS.Media("icon_badges_boss")
local TEX_CLS_BOSS   = NS.Media("icon_classification_boss")
local TEX_CLS_GEN    = NS.Media("icon_classification_generic")
local TEX_SKULL      = NS.Media("icon_skull")

local TopBar = CreateFrame("Frame", "AZS_MinUI_TopBar", UIParent)
NS.RegisterMovableBox("TopBar", "Top Bar", TopBar)

TopBar.eyeIcon = TopBar:CreateTexture(nil, "ARTWORK")
TopBar.eyeIcon:SetSize(22, 22)
TopBar.eyeIcon:SetPoint("LEFT", TopBar, "LEFT", 12, 0)
TopBar.eyeIcon:SetTexture(TEX_EYE_GREEN)
TopBar.leftText = NS.CreateFontText(TopBar, 0, "LEFT")
TopBar.leftText:SetPoint("LEFT", TopBar.eyeIcon, "RIGHT", 6, 0)
TopBar.centerText = NS.CreateFontText(TopBar, 2, "CENTER")
TopBar.centerText:SetPoint("CENTER", TopBar, "CENTER", -45, 0)
TopBar.centerIcon = TopBar:CreateTexture(nil, "ARTWORK")
TopBar.centerIcon:SetSize(18, 18)
TopBar.centerIcon:SetPoint("RIGHT", TopBar.centerText, "LEFT", -5, 0)
TopBar.centerIcon:SetTexture(TEX_CLS_BOSS)

local ConfigBtn = CreateFrame("Button", "AZS_MinUI_ConfigBtn", TopBar)
ConfigBtn:SetSize(24, 24)
ConfigBtn:SetPoint("RIGHT", TopBar, "RIGHT", -10, 0)
ConfigBtn.tex = ConfigBtn:CreateTexture(nil, "ARTWORK")
ConfigBtn.tex:SetAllPoints()
ConfigBtn.tex:SetTexture(NS.Media("config_button"))
ConfigBtn.tex:SetVertexColor(COLORS.ui[1], COLORS.ui[2], COLORS.ui[3], 1)
ConfigBtn:SetHighlightTexture(NS.Media("config_button_bright"), "ADD")
ConfigBtn:SetScript("OnClick", function() if NS.ToggleEditor then NS.ToggleEditor() end end)

TopBar.rightText = NS.CreateFontText(TopBar, 0, "RIGHT")
TopBar.rightText:SetPoint("RIGHT", ConfigBtn, "LEFT", -8, 0)

local lastEyeTex, lastCenterTex
local function SetTex(texObj, path, isEye)
	if isEye then
		if lastEyeTex ~= path then lastEyeTex = path; texObj:SetTexture(path) end
	elseif lastCenterTex ~= path then
		lastCenterTex = path; texObj:SetTexture(path)
	end
end

local parkourState, parkourHooked = nil, false
local function EnsureParkourHook()
	if parkourHooked then return end
	if type(_G.AZS) == "table" and type(_G.AZS.On) == "function" then
		parkourHooked = true
		_G.AZS.On("AZSPARKOUR", function(msg)
			if type(_G.AZS_Fields) ~= "function" then return end
			local f = _G.AZS_Fields(msg or "")
			local h, b = tonumber(f and f.height), tonumber(f and f.best)
			if h and b then
				parkourState = { height = h, best = b, at = GetTime() }
			end
		end)
		_G.AZS.On("AZSZONE", function() parkourState = nil end)
	end
end

local Mod = { frame = TopBar, configBtn = ConfigBtn }
function Mod.ApplyTheme()
	ConfigBtn.tex:SetVertexColor(COLORS.ui[1], COLORS.ui[2], COLORS.ui[3], 1)
end
function Mod.Update(ctx)
	EnsureParkourHook()
	if NS.IsBoxHidden("TopBar") and not ctx.isEditing then return end
	local th = NS.ACTIVE_THEME
	local titleHex = (th and th.hex and th.hex.title) or "|cffffea89"
	local accHex   = (th and th.hex and th.hex.accent) or "|cffffd100"
	local bossHex  = (th and th.hex and th.hex.boss) or "|cffff8c1a"
	local rareHex  = (th and th.hex and th.hex.rare) or "|cffcc66ff"
	local zone, run = ctx.zone, ctx.run
	if parkourState and (ctx.now - (parkourState.at or 0)) < 15 then
		local pb = max(parkourState.best, tonumber(_G.AZS_SETTINGS and _G.AZS_SETTINGS.parkourBest) or 0)
		SetTex(TopBar.eyeIcon, TEX_EYE_GREEN, true)
		SetTex(TopBar.centerIcon, TEX_CLS_GEN, false)
		SetText(TopBar.leftText, fmt("%s%s|r", titleHex, L["Parkour"]))
		SetText(TopBar.centerText, fmt("%s |cffffffff%.1f yd|r", L["Height:"], parkourState.height))
		SetText(TopBar.rightText, fmt("%s |cffffea89%.1f yd|r  ·  %s |cff66ff99%.1f yd|r", L["Best:"], parkourState.best, L["PB:"], pb))
		return
	end
	if not ctx.inHub and zone and run then
		local zname = zone.zname or zone.zone or "Azeroth"
		local diff = zone.diff or ("T" .. tostring(zone.dt or 0))
		local heroic = (tonumber(zone.heroic) or 0) > 0 and (" |cffff5555H" .. zone.heroic .. "|r") or ""
		local stateTag = ""
		if run.ph == "paused" then stateTag = "  |cffffd100" .. L["PAUSED"] .. "|r"
		elseif run.ph == "ready" then stateTag = "  |cff66ff88" .. L["READY"] .. "|r" end
		SetText(TopBar.leftText, fmt("%s%s|r |cffbbbbbb[%s%s]|r  |cffffffff%s|r%s", titleHex, zname, diff, heroic, FormatTime(ctx.runClock), stateTag))

		local nbs, nbc, nb = run.nbs, tonumber(run.nbc) or 0, tonumber(run.nb) or -1
		if nb < 0 then
			local wait = tonumber(run.nbin)
			local at = tonumber(run.nbat) or (wait and wait >= 0 and ((tonumber(run.t) or 0) + wait))
			if at and at > 0 then nb = max(0, at - (ctx.runClock or 0)) end
		end
		local bossStatus, cTex
		if nbs == "up" then
			cTex, bossStatus = TEX_BADGE_BOSS, fmt("%s" .. L["BOSS #%d ACTIVE"] .. "|r", bossHex, nbc)
		elseif nbs == "known" then
			cTex = TEX_CLS_BOSS
			local bname = (run.nbn and run.nbn ~= "") and run.nbn or (L["Boss"] .. " #" .. nbc)
			if run.nbm == "rift" and run.rift ~= nil then
				bossStatus = fmt("%s" .. L["Rift %d%%"] .. "|r · %s%s|r%s", rareHex, tonumber(run.rift) or 0, titleHex, bname, nb >= 0 and (" (" .. FormatTime(nb) .. ")") or "")
			elseif nb >= 0 then
				bossStatus = fmt(L["%s in %s"], titleHex .. bname .. "|r", "|cffffffff" .. FormatTime(nb) .. "|r")
			else
				bossStatus = titleHex .. bname .. "|r"
			end
		elseif nbs == "unknown" then
			cTex = TEX_SKULL
			local endTag = fmt("%s" .. L["Endless #%d"] .. "|r", bossHex, nbc)
			bossStatus = nb >= 0 and fmt(L["%s in %s"], endTag, "|cffffffff" .. FormatTime(nb) .. "|r") or endTag
		else
			cTex = TEX_CLS_GEN
			local left = tonumber(run.left) or -1
			bossStatus = left >= 0 and (L["Final:"] .. " |cffffffff" .. FormatTime(left) .. "|r") or (accHex .. tostring(run.ph or "In Run") .. "|r")
		end
		SetTex(TopBar.centerIcon, cTex, false)
		SetText(TopBar.centerText, bossStatus)

		local swarmPct = floor(((tonumber(run.en) or 0) / max(1, tonumber(run.enm) or 100)) * 100)
		local swarmColor, eyeTex = "|cff66ff88", TEX_EYE_GREEN
		if swarmPct >= 80 then swarmColor, eyeTex = "|cffff3333", TEX_EYE_RED
		elseif swarmPct >= 50 then swarmColor, eyeTex = "|cffffcc00", TEX_EYE_ORANGE end
		SetTex(TopBar.eyeIcon, eyeTex, true)
		SetText(TopBar.rightText, fmt("%s %s%d%%|r  %s |cffffffff%s|r %s(E:%d)|r  %s |cffffd700%s|r |cffaaaaaa(%s%s)|r",
			L["Horde:"], swarmColor, swarmPct, L["Kills:"], FormatNumber(run.kills), accHex, tonumber(run.ek) or 0,
			L["Gold:"], FormatNumber(run.gold), L["Cache:"], FormatNumber(run.cache)))
	else
		SetTex(TopBar.eyeIcon, TEX_EYE_PURPLE, true)
		SetTex(TopBar.centerIcon, TEX_BADGE_BOSS, false)
		local thName = (th and th.name) or "Classic"
		SetText(TopBar.leftText, fmt("%sAZS Minimal UI|r |cffaaaaaa(%s · v%s)|r", titleHex, thName, NS.VERSION))
		SetText(TopBar.centerText, "|cffdddddd" .. L["90% Free Screen · 360° Compass · ARPG HUD"] .. "|r")
		SetText(TopBar.rightText, accHex .. "/minui|r |cffaaaaaa" .. L["to edit"] .. "|r")
	end
end

NS.Modules.TopBar = Mod
