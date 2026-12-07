local _, NS = ...
if type(NS) ~= "table" then NS = _G.AZS_MinimalUI_NS end

local type, pairs, ipairs, tonumber, tostring = type, pairs, ipairs, tonumber, tostring
local floor, max, min, fmt = math.floor, math.max, math.min, string.format
local byte, char, sub, gsub, find, match, lower = string.byte, string.char, string.sub, string.gsub, string.find, string.match, string.lower
local concat, sort = table.concat, table.sort

local PREFIX = "AZSMIN1:"
local SCHEMA_VER = 1

local PRESET_SCALARS = {
	"theme", "language", "fontIndex", "fontSize", "bgAlpha", "borderAlpha",
	"xpBarSpacing", "meterTab", "objectivesTab", "showGrid", "snapToGrid", "autoSize",
}
local PRESET_TABLES = {
	"moduleModes", "hiddenBoxes", "banner", "hud",
	"loot", "minimap", "plates", "compass", "boxes",
}
local VALID_POINTS = {
	TOP = true, BOTTOM = true, LEFT = true, RIGHT = true, CENTER = true,
	TOPLEFT = true, TOPRIGHT = true, BOTTOMLEFT = true, BOTTOMRIGHT = true,
}

local function Trim(s)
	if type(s) ~= "string" then return "" end
	return (gsub(s, "^%s*(.-)%s*$", "%1"))
end

local function Round2(n)
	if type(n) ~= "number" or n ~= n or n == math.huge or n == -math.huge then return 0 end
	return floor(n * 100 + (n >= 0 and 0.5 or -0.5)) / 100
end

local function CleanPresetName(name)
	local s = Trim(tostring(name or ""))
	s = gsub(s, "[%c|]", "")
	if #s > 28 then s = sub(s, 1, 28) end
	return Trim(s)
end

-- ============================================================================
-- Pure Lua 5.1 Base64 + 16-bit Adler/Fletcher Checksum (No external libs)
-- ============================================================================
local B64_ALPHA = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64_ENC, B64_DEC = {}, {}
for i = 1, 64 do
	local c = sub(B64_ALPHA, i, i)
	B64_ENC[i - 1] = c
	B64_DEC[byte(c)] = i - 1
end

local function Base64Encode(data)
	local out, n, len = {}, 0, #data
	local i = 1
	while i <= len do
		local a = byte(data, i) or 0
		local b = byte(data, i + 1)
		local c = byte(data, i + 2)
		local bv, cv = b or 0, c or 0
		local triple = a * 65536 + bv * 256 + cv
		local c1 = floor(triple / 262144) % 64
		local c2 = floor(triple / 4096) % 64
		local c3 = floor(triple / 64) % 64
		local c4 = triple % 64
		n = n + 1; out[n] = B64_ENC[c1]
		n = n + 1; out[n] = B64_ENC[c2]
		n = n + 1; out[n] = b and B64_ENC[c3] or "="
		n = n + 1; out[n] = c and B64_ENC[c4] or "="
		i = i + 3
	end
	return concat(out)
end

local function Base64Decode(str)
	local clean = gsub(str, "%s+", "")
	local len = #clean
	if len == 0 or (len % 4) ~= 0 then return nil, "bad_length" end
	local out, n = {}, 0
	local i = 1
	while i <= len do
		local b1, b2, b3, b4 = byte(clean, i, i + 3)
		local v1, v2 = B64_DEC[b1], B64_DEC[b2]
		if not v1 or not v2 then return nil, "bad_char" end
		local pad3 = (b3 == 61)
		local pad4 = (b4 == 61)
		local v3 = pad3 and 0 or B64_DEC[b3]
		local v4 = pad4 and 0 or B64_DEC[b4]
		if not v3 or not v4 then return nil, "bad_char" end
		if pad3 and not pad4 then return nil, "bad_pad" end
		local triple = v1 * 262144 + v2 * 4096 + v3 * 64 + v4
		local o1 = floor(triple / 65536) % 256
		local o2 = floor(triple / 256) % 256
		local o3 = triple % 256
		n = n + 1; out[n] = char(o1)
		if not pad3 then n = n + 1; out[n] = char(o2) end
		if not pad4 then n = n + 1; out[n] = char(o3) end
		i = i + 4
	end
	return concat(out)
end

local function Checksum16(str)
	local s1, s2 = 1, 0
	for i = 1, #str do
		s1 = (s1 + byte(str, i)) % 251
		s2 = (s2 + s1) % 251
	end
	return fmt("%04X", s2 * 256 + s1)
end

-- ============================================================================
-- Safe Tagged Serializer / Recursive-Descent Parser (ZERO loadstring!)
-- Types: T (true), F (false), N<num>;, S<len>:<raw>, { <k><v>... }
-- ============================================================================
local function EncodeValue(v, out)
	local tv = type(v)
	if tv == "boolean" then
		out[#out + 1] = v and "T" or "F"
	elseif tv == "number" then
		local r = Round2(v)
		out[#out + 1] = "N" .. tostring(r) .. ";"
	elseif tv == "string" then
		out[#out + 1] = "S" .. tostring(#v) .. ":" .. v
	elseif tv == "table" then
		out[#out + 1] = "{"
		local keys = {}
		for k in pairs(v) do
			if type(k) == "string" or type(k) == "number" then
				keys[#keys + 1] = k
			end
		end
		sort(keys, function(a, b) return tostring(a) < tostring(b) end)
		for i = 1, #keys do
			local k = keys[i]
			local val = v[k]
			local tval = type(val)
			if tval == "boolean" or tval == "number" or tval == "string" or tval == "table" then
				EncodeValue(k, out)
				EncodeValue(val, out)
			end
		end
		out[#out + 1] = "}"
	end
end

local function DecodeValue(str, pos, depth)
	if depth > 8 then return nil, pos, "max_depth" end
	local tag = sub(str, pos, pos)
	if tag == "" then return nil, pos, "eof" end
	if tag == "T" then
		return true, pos + 1
	elseif tag == "F" then
		return false, pos + 1
	elseif tag == "N" then
		local semi = find(str, ";", pos + 1, true)
		if not semi then return nil, pos, "bad_num" end
		local num = tonumber(sub(str, pos + 1, semi - 1))
		if not num then return nil, pos, "bad_num" end
		return num, semi + 1
	elseif tag == "S" then
		local colon = find(str, ":", pos + 1, true)
		if not colon then return nil, pos, "bad_str" end
		local slen = tonumber(sub(str, pos + 1, colon - 1))
		if not slen or slen < 0 or slen > 4096 then return nil, pos, "bad_str_len" end
		local sEnd = colon + slen
		if sEnd > #str then return nil, pos, "trunc_str" end
		return sub(str, colon + 1, sEnd), sEnd + 1
	elseif tag == "{" then
		local tbl, cur, count = {}, pos + 1, 0
		while cur <= #str do
			if sub(str, cur, cur) == "}" then
				return tbl, cur + 1
			end
			count = count + 1
			if count > 400 then return nil, cur, "too_many_keys" end
			local k, nextPos, kErr = DecodeValue(str, cur, depth + 1)
			if kErr then return nil, nextPos, kErr end
			if type(k) ~= "string" and type(k) ~= "number" then return nil, nextPos, "bad_key" end
			local val, afterVal, vErr = DecodeValue(str, nextPos, depth + 1)
			if vErr then return nil, afterVal, vErr end
			tbl[k] = val
			cur = afterVal
		end
		return nil, cur, "unclosed_tbl"
	end
	return nil, pos, "bad_tag"
end

-- ============================================================================
-- Snapshot, Delta Compression & Schema Sanitization
-- ============================================================================
local function EqualVal(a, b)
	if type(a) == "number" and type(b) == "number" then
		return Round2(a) == Round2(b)
	end
	return a == b
end

local function BuildDiffTable(src, def)
	if type(src) ~= "table" then return nil end
	local diff, hasAny = {}, false
	for k, v in pairs(src) do
		local dv = type(def) == "table" and def[k] or nil
		if type(v) == "table" then
			local subDiff = BuildDiffTable(v, dv)
			if subDiff then diff[k] = subDiff; hasAny = true end
		elseif type(v) == "boolean" or type(v) == "number" or type(v) == "string" then
			if not EqualVal(v, dv) then
				if not (k == "frameAlpha" and dv == nil and EqualVal(v, 1)) then
					diff[k] = (type(v) == "number") and Round2(v) or v
					hasAny = true
				end
			end
		end
	end
	return hasAny and diff or nil
end

function NS.CaptureCurrentPresetData()
	if not NS.DB then NS.InitializeDB() end
	local DB, snap = NS.DB, {}
	for i = 1, #PRESET_SCALARS do
		local k = PRESET_SCALARS[i]
		if DB[k] ~= nil then
			snap[k] = (type(DB[k]) == "number") and Round2(DB[k]) or DB[k]
		end
	end
	for i = 1, #PRESET_TABLES do
		local k = PRESET_TABLES[i]
		if type(DB[k]) == "table" then
			snap[k] = NS.DeepCopy(DB[k])
		end
	end
	if type(snap.boxes) == "table" then
		for _, cfg in pairs(snap.boxes) do
			if type(cfg) == "table" then
				if type(cfg.x) == "number" then cfg.x = Round2(cfg.x) end
				if type(cfg.y) == "number" then cfg.y = Round2(cfg.y) end
				if type(cfg.scale) == "number" then cfg.scale = Round2(cfg.scale) end
				if type(cfg.width) == "number" then cfg.width = Round2(cfg.width) end
				if type(cfg.height) == "number" then cfg.height = Round2(cfg.height) end
				if type(cfg.alpha) == "number" then cfg.alpha = Round2(cfg.alpha) end
				if type(cfg.frameAlpha) == "number" then cfg.frameAlpha = Round2(cfg.frameAlpha) end
			end
		end
	end
	return snap
end

local function SanitizePresetData(raw)
	if type(raw) ~= "table" then return nil end
	local clean = NS.CopyDefaults(NS.DEFAULTS, {})
	clean.presets = nil
	clean.activePreset = nil
	clean.locked = true
	clean.layoutVersion = NS.LAYOUT_VERSION

	-- Validate scalars
	if type(raw.theme) == "string" and NS.THEMES and NS.THEMES[raw.theme] then clean.theme = raw.theme end
	if type(raw.language) == "string" and (raw.language == "auto" or raw.language == "enUS" or raw.language == "ptBR" or raw.language == "zhCN") then
		clean.language = raw.language
	elseif NS.DB and type(NS.DB.language) == "string" then
		clean.language = NS.DB.language
	end
	if type(raw.fontIndex) == "number" then clean.fontIndex = floor(NS.Clamp(raw.fontIndex, 1, #(NS.FONTS or { 1 }))) end
	if type(raw.fontSize) == "number" then clean.fontSize = floor(NS.Clamp(raw.fontSize, 8, 20)) end
	if type(raw.bgAlpha) == "number" then clean.bgAlpha = Round2(NS.Clamp(raw.bgAlpha, 0, 1)) end
	if type(raw.borderAlpha) == "number" then clean.borderAlpha = Round2(NS.Clamp(raw.borderAlpha, 0, 1)) end
	if type(raw.xpBarSpacing) == "number" then clean.xpBarSpacing = floor(NS.Clamp(raw.xpBarSpacing, 0, 40)) end
	if type(raw.meterTab) == "number" then clean.meterTab = floor(NS.Clamp(raw.meterTab, 1, 5)) end
	if type(raw.objectivesTab) == "number" then clean.objectivesTab = floor(NS.Clamp(raw.objectivesTab, 1, 2)) end
	if type(raw.showGrid) == "boolean" then clean.showGrid = raw.showGrid end
	if type(raw.snapToGrid) == "boolean" then clean.snapToGrid = raw.snapToGrid end
	if type(raw.autoSize) == "boolean" then clean.autoSize = raw.autoSize end

	-- Module modes (only known modules & allowed modes)
	if type(raw.moduleModes) == "table" then
		for k, mode in pairs(raw.moduleModes) do
			local def = NS.MODULE_BY_KEY and NS.MODULE_BY_KEY[k]
			if def and def.modes and type(mode) == "string" then
				for j = 1, #def.modes do
					if def.modes[j] == mode then clean.moduleModes[k] = mode; break end
				end
			end
		end
	end

	-- Hidden boxes (only known boxes)
	if type(raw.hiddenBoxes) == "table" then
		for k, v in pairs(raw.hiddenBoxes) do
			if NS.DEFAULTS.boxes[k] and type(v) == "boolean" then clean.hiddenBoxes[k] = v end
		end
	end

	-- Sub-option tables (only keys matching DEFAULTS type)
	local subTables = { "banner", "hud", "loot", "minimap", "plates", "compass" }
	for i = 1, #subTables do
		local tk = subTables[i]
		local defT, rawT = NS.DEFAULTS[tk], raw[tk]
		if type(defT) == "table" and type(rawT) == "table" then
			for k, dv in pairs(defT) do
				local rv = rawT[k]
				if rv ~= nil and type(rv) == type(dv) then
					clean[tk][k] = rv
				end
			end
		end
	end
	if clean.compass and type(clean.compass.radius) == "number" then
		clean.compass.radius = floor(NS.Clamp(clean.compass.radius, 80, 260))
	end

	-- Boxes (only known boxes, clamped values)
	if type(raw.boxes) == "table" then
		for bKey, defBox in pairs(NS.DEFAULTS.boxes) do
			local rb = raw.boxes[bKey]
			if type(rb) == "table" then
				local dst = clean.boxes[bKey]
				if type(rb.point) == "string" and VALID_POINTS[rb.point] then dst.point = rb.point end
				if type(rb.relPoint) == "string" and VALID_POINTS[rb.relPoint] then dst.relPoint = rb.relPoint else dst.relPoint = dst.point end
				if type(rb.x) == "number" then dst.x = Round2(NS.Clamp(rb.x, -3000, 3000)) end
				if type(rb.y) == "number" then dst.y = Round2(NS.Clamp(rb.y, -2000, 2000)) end
				if type(rb.scale) == "number" then dst.scale = Round2(NS.Clamp(rb.scale, 0.40, 2.50)) end
				if type(rb.width) == "number" then dst.width = Round2(NS.Clamp(rb.width, 24, 2400)) end
				if type(rb.height) == "number" then dst.height = Round2(NS.Clamp(rb.height, 16, 1600)) end
				if type(rb.alpha) == "number" then dst.alpha = Round2(NS.Clamp(rb.alpha, 0, 1)) end
				if type(rb.frameAlpha) == "number" then dst.frameAlpha = Round2(NS.Clamp(rb.frameAlpha, 0.15, 1)) end
			end
		end
	end

	return clean
end

-- ============================================================================
-- Public Preset API: Save, Load, Delete, List, Export, Decode, Import
-- ============================================================================
local function EnsurePresetsTable()
	if not NS.DB then NS.InitializeDB() end
	if type(NS.DB.presets) ~= "table" then NS.DB.presets = {} end
	return NS.DB.presets
end

function NS.ListPresets()
	local tbl = EnsurePresetsTable()
	local names = {}
	for k, v in pairs(tbl) do
		if type(k) == "string" and type(v) == "table" and type(v.data) == "table" then
			names[#names + 1] = k
		end
	end
	sort(names, function(a, b) return lower(a) < lower(b) end)
	return names
end

function NS.SavePreset(name, dataOverride)
	local cleanName = CleanPresetName(name)
	if cleanName == "" then return false, "empty_name" end
	local tbl = EnsurePresetsTable()
	local snap = dataOverride and SanitizePresetData(dataOverride) or NS.CaptureCurrentPresetData()
	if not snap then return false, "invalid_data" end
	local stamp = (type(_G.date) == "function") and _G.date("%Y-%m-%d %H:%M") or ""
	tbl[cleanName] = { name = cleanName, savedAt = stamp, version = NS.VERSION, data = snap }
	NS.DB.activePreset = cleanName
	return true, cleanName
end

function NS.DeletePreset(name)
	local tbl = EnsurePresetsTable()
	if not tbl[name] then return false end
	tbl[name] = nil
	if NS.DB.activePreset == name then NS.DB.activePreset = nil end
	return true
end

function NS.ApplyPresetData(rawData, presetName)
	if not NS.DB then NS.InitializeDB() end
	local clean = SanitizePresetData(rawData)
	if not clean then return false, "invalid_data" end
	local savedPresets = EnsurePresetsTable()

	for i = 1, #PRESET_SCALARS do
		local k = PRESET_SCALARS[i]
		NS.DB[k] = clean[k]
	end
	for i = 1, #PRESET_TABLES do
		local k = PRESET_TABLES[i]
		NS.DB[k] = NS.DeepCopy(clean[k])
	end
	NS.DB.presets = savedPresets
	NS.DB.activePreset = presetName or nil
	NS.DB.layoutVersion = NS.LAYOUT_VERSION
	NS.DB.locked = true

	NS.SyncLegacyFlagsFromModules()
	if NS.ApplyLanguage then NS.ApplyLanguage(NS.DB.language, true) end
	if NS.ApplyTheme then NS.ApplyTheme(NS.DB.theme, true) end
	if NS.RefreshAllFonts then NS.RefreshAllFonts() end
	if NS.RefreshAllLayouts then NS.RefreshAllLayouts() end
	if NS.SuppressNativeAndBlizzardUI then NS.SuppressNativeAndBlizzardUI() end
	if NS.Modules.Nameplates then NS.Modules.Nameplates.ScanAndUpdate() end
	if NS.Modules.WorldPins then NS.Modules.WorldPins.UpdateWorldProjection() end
	if NS.UpdateMinimalHUD then NS.UpdateMinimalHUD() end
	if NS.EditorHooks.SyncUI then NS.EditorHooks.SyncUI() end
	return true
end

function NS.LoadPreset(name)
	local tbl = EnsurePresetsTable()
	local rec = tbl[name]
	if not (rec and type(rec.data) == "table") then return false, "not_found" end
	return NS.ApplyPresetData(rec.data, name)
end

function NS.ExportPresetString(nameOrNil)
	local presetName, snap
	if type(nameOrNil) == "string" and nameOrNil ~= "" then
		local tbl = EnsurePresetsTable()
		local rec = tbl[nameOrNil]
		if not (rec and type(rec.data) == "table") then return nil, "not_found" end
		presetName = rec.name or nameOrNil
		snap = rec.data
	else
		presetName = (NS.DB and NS.DB.activePreset) or "My Layout"
		snap = NS.CaptureCurrentPresetData()
	end

	-- Delta-compress against DEFAULTS so the export string stays short and clean
	local diff = {}
	for i = 1, #PRESET_SCALARS do
		local k = PRESET_SCALARS[i]
		if snap[k] ~= nil and not EqualVal(snap[k], NS.DEFAULTS[k]) then
			diff[k] = snap[k]
		end
	end
	for i = 1, #PRESET_TABLES do
		local k = PRESET_TABLES[i]
		if type(snap[k]) == "table" then
			local subDiff = BuildDiffTable(snap[k], NS.DEFAULTS[k])
			if subDiff then diff[k] = subDiff end
		end
	end

	local envelope = {
		v = SCHEMA_VER,
		n = CleanPresetName(presetName) ~= "" and CleanPresetName(presetName) or "Preset",
		a = NS.VERSION,
		d = diff,
	}
	local buf = {}
	EncodeValue(envelope, buf)
	local raw = concat(buf)
	local chk = Checksum16(raw)
	return PREFIX .. Base64Encode(chk .. "|" .. raw), envelope.n
end

function NS.DecodePresetString(encodedStr)
	if type(encodedStr) ~= "string" then return nil, "empty" end
	local s = gsub(encodedStr, "%s+", "")
	if s == "" then return nil, "empty" end
	if sub(s, 1, #PREFIX) ~= PREFIX then return nil, "bad_prefix" end
	local b64 = sub(s, #PREFIX + 1)
	local decoded, bErr = Base64Decode(b64)
	if not decoded then return nil, bErr or "bad_base64" end
	local sep = find(decoded, "|", 1, true)
	if not sep or sep ~= 5 then return nil, "bad_header" end
	local chk, raw = sub(decoded, 1, 4), sub(decoded, 6)
	if Checksum16(raw) ~= chk then return nil, "bad_checksum" end
	local env, endPos, pErr = DecodeValue(raw, 1, 0)
	if pErr or type(env) ~= "table" or endPos <= #raw then return nil, pErr or "bad_payload" end
	if env.v ~= SCHEMA_VER or type(env.d) ~= "table" then return nil, "bad_version" end

	local cleanData = SanitizePresetData(env.d)
	if not cleanData then return nil, "invalid_data" end

	local customBoxes = 0
	if type(env.d.boxes) == "table" then
		for _ in pairs(env.d.boxes) do customBoxes = customBoxes + 1 end
	end
	return {
		name = CleanPresetName(env.n) ~= "" and CleanPresetName(env.n) or "Imported Preset",
		addonVersion = tostring(env.a or "?"),
		theme = cleanData.theme or "classic",
		customBoxes = customBoxes,
		data = cleanData,
	}
end

function NS.ImportPresetString(encodedStr, saveAsName, doSave)
	local info, err = NS.DecodePresetString(encodedStr)
	if not info then return false, err end
	local finalName = CleanPresetName(saveAsName)
	if finalName == "" then finalName = info.name end
	if doSave then
		NS.SavePreset(finalName, info.data)
	end
	local ok, applyErr = NS.ApplyPresetData(info.data, doSave and finalName or nil)
	if not ok then return false, applyErr end
	return true, finalName, info
end
