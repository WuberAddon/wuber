-- Wuber Lab (developer only, never ship): GameFacts7.lua - "Heading check" (MAPPIN, TOMTOM, SPFJOURNEY).
-- Load order: after GameFacts6.lua (WuberLab.toc). New file: close the game fully and start it again once.
-- No frame, event, hook or subscription at load (Wuber's own tests load the Lab on every branch):
-- listeners are wired once when the Game facts panel is first built (G.Open).
-- Never writes any title, quest name, step text or guide name.

local _, L = ...

local G = L.GameFacts
if type(G) ~= "table" or type(G.Put) ~= "function" or type(G.IDS) ~= "table" then return end

local secret = L.IsSecret
local NOCALL = "no such call"

local function gfn(name) return rawget(_G, name) end
local function tfn(tname, name)
	local t = rawget(_G, tname)
	return type(t) == "table" and t[name] or nil
end
local function say(text) if L.Say then L.Say(text) else print(text) end end
local function short(s, n) return tostring(s or ""):sub(1, n or 60) end
local function round1(x) return math.floor((tonumber(x) or 0) * 10 + 0.5) / 10 end
local function round3(x) return math.floor((tonumber(x) or 0) * 1000 + 0.5) / 1000 end
local function pack(...) return { n = select("#", ...), ... } end

local function call(fn, ...)
	if type(fn) ~= "function" then return nil, NOCALL end
	local r = pack(pcall(fn, ...))
	if not r[1] then
		local okS, s = pcall(tostring, r[2])
		return nil, "error: " .. short(okS and s or "?", 100)
	end
	local out = { n = r.n - 1 }
	for i = 2, r.n do out[i - 1] = r[i] end
	return out
end

local function plainv(v)
	if secret(v) then return "secret" end
	if v == nil then return "nil" end
	local t = type(v)
	if t == "number" or t == "boolean" then return v end
	if t == "string" then return short(v, 40) end
	return t
end

local function fmtNum(v)
	if type(v) ~= "number" or v ~= v then return tostring(v) end
	return tostring(round3(v))
end

local function clock()
	local d = gfn("date")
	local r = type(d) == "function" and call(d, "%H:%M:%S")
	return r and type(r[1]) == "string" and r[1] or tostring(round1(L.Now()))
end

local function addonLoaded(name)
	local fn = tfn("C_AddOns", "IsAddOnLoaded") or gfn("IsAddOnLoaded")
	local r, why = call(fn, name)
	if not r then return false, why end
	local v = r[2]
	if v == nil then v = r[1] end
	return plainv(v) == true, nil
end

local function finiteNum(v, lo, hi)
	if secret(v) or type(v) ~= "number" or v ~= v or v < lo or v > hi then return nil end
	return v
end

local function whereFields(mapId, x, y)
	local W = rawget(_G, "Wuber")
	local myMap = "none"
	if type(W) == "table" and type(W.MyPosition) == "function" then
		local mr = call(W.MyPosition)
		if mr and mr[1] ~= nil and not secret(mr[1]) then
			myMap = plainv(mr[1])
		end
	end
	local placeName = "none"
	local fMap = finiteNum(mapId, 1, 1e6)
	local fX = finiteNum(x, 0, 1)
	local fY = finiteNum(y, 0, 1)
	if fMap and fX and fY and type(W) == "table" and type(W.PlaceAt) == "function" then
		local pr = call(W.PlaceAt, fMap, fX, fY)
		local pObj = pr and pr[1]
		if type(pObj) == "table" and not secret(pObj) and type(pObj.name) == "string" then
			placeName = pObj.name
		end
	end
	local saved = "none"
	if placeName ~= "none" and type(W) == "table" and type(W.TravelSaved) == "function" then
		local sr = call(W.TravelSaved, placeName)
		local sv = sr and sr[1]
		if not secret(sv) and type(sv) == "number" and sv == sv then
			saved = math.floor(sv + 0.5)
		end
	end
	local tmap = mapId ~= nil and plainv(mapId) or "none"
	return { place = placeName, mymap = myMap, tmap = tmap, saved = saved }
end

do
	local S = {
		wired = false,
		totalBlocked = 0,
		totalErrors = 0,
		spfErrors = 0,
		pressBlocked = 0,
		mapPinEvents = 0,
		ttPath = "none",
		ttCalls = 0,
		ttNilCalls = 0,
		ttLastWp = nil,
		spfUnsub = nil,
		spfSubCalls = 0,
		spfStarted = 0,
		spfChanged = 0,
		spfEnded = 0,
	}
	G.HeadingState = S

	local function onBlocked()
		S.totalBlocked = S.totalBlocked + 1
		S.pressBlocked = S.pressBlocked + 1
	end

	local function recordTomTomWp(wp)
		S.ttCalls = S.ttCalls + 1
		if wp == nil then
			S.ttNilCalls = S.ttNilCalls + 1
			S.ttLastWp = nil
		else
			S.ttLastWp = wp
		end
	end

	local function wireTomTom()
		if not addonLoaded("TomTom") then return end
		local T = rawget(_G, "TomTom")
		if type(T) ~= "table" or secret(T) or type(T.IsCrazyArrowEmpty) ~= "function" then return end
		if type(T.RegisterCallback) == "function" then
			local owner = {}
			local ok = pcall(T.RegisterCallback, owner, "ArrowTargetChanged", function(a, b, c)
				local wp
				if a == owner then
					wp = (type(b) == "string" and b == "ArrowTargetChanged") and c or b
				elseif type(a) == "string" and a == "ArrowTargetChanged" then
					wp = b
				else
					wp = a
				end
				recordTomTomWp(wp)
			end)
			if ok then S.ttPath = "callback" else S.totalErrors = S.totalErrors + 1 end
		elseif type(T.SetCrazyArrow) == "function" and type(gfn("hooksecurefunc")) == "function" then
			local ok = pcall(gfn("hooksecurefunc"), T, "SetCrazyArrow", function(a, b)
				local wp = (a == T) and b or a
				recordTomTomWp(wp)
			end)
			if ok then S.ttPath = "hook" else S.totalErrors = S.totalErrors + 1 end
		end
	end

	local function wireSpf()
		if not addonLoaded("ShortestPathForever") then return end
		local SPF = rawget(_G, "ShortestPathForever")
		local API = (type(SPF) == "table" and not secret(SPF)) and SPF.API or nil
		if type(API) ~= "table" or secret(API) then return end
		local ver = plainv(API.version)
		if (ver == 1 or ver == 2) and type(API.Subscribe) == "function" then
			local ok, unsub = pcall(API.Subscribe, function(a, b, c)
				S.spfSubCalls = S.spfSubCalls + 1
				if a == "started" or (type(a) == "table" and a.started) or a == true then
					S.spfStarted = S.spfStarted + 1
				end
				if a == "changed" or (type(a) == "table" and a.changed) or b == true then
					S.spfChanged = S.spfChanged + 1
				end
				if a == "ended" or (type(a) == "table" and a.ended) or c == true then
					S.spfEnded = S.spfEnded + 1
				end
			end)
			if ok then S.spfUnsub = unsub else S.spfErrors = S.spfErrors + 1 end
		end
	end

	local function wireOnPanelBuild()
		if S.wired then return end
		S.wired = true
		L.On("ADDON_ACTION_BLOCKED", onBlocked)
		L.On("ADDON_ACTION_FORBIDDEN", onBlocked)
		L.On("USER_WAYPOINT_UPDATED", function() S.mapPinEvents = S.mapPinEvents + 1 end)
		wireTomTom()
		wireSpf()
	end
	G.EnsureHeadingWired = wireOnPanelBuild

	local origOpen = G.Open
	if type(origOpen) == "function" then
		function G.Open(toggle)
			wireOnPanelBuild()
			return origOpen(toggle)
		end
	end

	local function probeMapPin()
		local profFn = gfn("debugprofilestop")
		local getFn = tfn("C_Map", "GetUserWaypoint")
		local hasFn = tfn("C_Map", "HasUserWaypoint")
		local getType = type(getFn)
		local hasType = type(hasFn)

		local blockedBefore = S.pressBlocked
		local errCount = 0
		local t0 = type(profFn) == "function" and profFn() or 0

		local hasPin = nil
		if hasType == "function" then
			local hr = call(hasFn)
			if hr then hasPin = plainv(hr[1]) else errCount = errCount + 1 end
		end

		local wp, werr = nil, nil
		if getType ~= "function" then
			local t1 = type(profFn) == "function" and profFn() or 0
			local ms = round1(math.max(0, t1 - t0))
			local line = string.format("status=NOT RUN reason=no GetUserWaypoint get=%s has=%s events=%d ms=%.1f errors=%d blocked=%d",
				getType, hasType, S.mapPinEvents, ms, errCount, S.pressBlocked - blockedBefore)
			local rec = { at = clock(), inCombat = false, status = "NOT RUN", reason = "no GetUserWaypoint", getType = getType, hasType = hasType, events = S.mapPinEvents, ms = ms, errors = errCount, blocked = S.pressBlocked - blockedBefore }
			G.Put("MAPPIN", line, rec)
			say("MAPPIN: " .. line)
			return
		end

		if hasPin == false then
			local t1 = type(profFn) == "function" and profFn() or 0
			local ms = round1(math.max(0, t1 - t0))
			local line = string.format("status=NOT RUN reason=no pin get=%s has=%s events=%d ms=%.1f errors=%d blocked=%d",
				getType, hasType, S.mapPinEvents, ms, errCount, S.pressBlocked - blockedBefore)
			local rec = { at = clock(), inCombat = false, status = "NOT RUN", reason = "no pin", getType = getType, hasType = hasType, events = S.mapPinEvents, ms = ms, errors = errCount, blocked = S.pressBlocked - blockedBefore }
			G.Put("MAPPIN", line, rec)
			say("MAPPIN: " .. line)
			return
		end

		local wr, why = call(getFn)
		if not wr then
			errCount = errCount + 1
			werr = why
		else
			wp = wr[1]
		end

		local t1 = type(profFn) == "function" and profFn() or 0
		local ms = round1(math.max(0, t1 - t0))
		local blockedDelta = S.pressBlocked - blockedBefore

		if werr then
			local line = string.format("status=REFUSED reason=%s get=%s has=%s events=%d ms=%.1f errors=%d blocked=%d",
				werr, getType, hasType, S.mapPinEvents, ms, errCount, blockedDelta)
			local rec = { at = clock(), inCombat = false, status = "REFUSED", reason = werr, getType = getType, hasType = hasType, events = S.mapPinEvents, ms = ms, errors = errCount, blocked = blockedDelta }
			G.Put("MAPPIN", line, rec)
			say("MAPPIN: " .. line)
			return
		end

		if wp == nil then
			local line = string.format("status=NOT RUN reason=no pin get=%s has=%s events=%d ms=%.1f errors=%d blocked=%d",
				getType, hasType, S.mapPinEvents, ms, errCount, blockedDelta)
			local rec = { at = clock(), inCombat = false, status = "NOT RUN", reason = "no pin", getType = getType, hasType = hasType, events = S.mapPinEvents, ms = ms, errors = errCount, blocked = blockedDelta }
			G.Put("MAPPIN", line, rec)
			say("MAPPIN: " .. line)
			return
		end

		if secret(wp) or type(wp) ~= "table" then
			local reason = secret(wp) and "secret waypoint" or ("wp=" .. type(wp))
			local line = string.format("status=REFUSED reason=%s get=%s has=%s events=%d ms=%.1f errors=%d blocked=%d",
				reason, getType, hasType, S.mapPinEvents, ms, errCount, blockedDelta)
			local rec = { at = clock(), inCombat = false, status = "REFUSED", reason = reason, getType = getType, hasType = hasType, events = S.mapPinEvents, ms = ms, errors = errCount, blocked = blockedDelta }
			G.Put("MAPPIN", line, rec)
			say("MAPPIN: " .. line)
			return
		end

		local uiMapID = wp.uiMapID
		local mapSecret = secret(uiMapID)
		local mapTypeVal = type(uiMapID)
		local mapPlain = plainv(uiMapID)
		local pos = wp.position
		local posType = type(pos)
		local posSecret = secret(pos)

		local fx, fy, gx, gy
		local xType, yType = "nil", "nil"
		local anySecret = mapSecret or posSecret
		local via = "none"

		if not posSecret and posType == "table" then
			if secret(pos.x) or secret(pos.y) then anySecret = true end
			xType = type(pos.x)
			yType = type(pos.y)
			fx = plainv(pos.x)
			fy = plainv(pos.y)
			local fieldsOk = (type(fx) == "number" and type(fy) == "number")
			local getXYOk = false
			if type(pos.GetXY) == "function" then
				local gr = call(pos.GetXY, pos)
				if gr then
					if secret(gr[1]) or secret(gr[2]) then anySecret = true end
					gx = plainv(gr[1])
					gy = plainv(gr[2])
					getXYOk = (type(gx) == "number" and type(gy) == "number")
					if xType == "nil" then xType = type(gr[1]) end
					if yType == "nil" then yType = type(gr[2]) end
				else
					errCount = errCount + 1
				end
			end
			if fieldsOk and getXYOk then via = "both"
			elseif getXYOk then via = "GetXY"; fx, fy = gx, gy
			elseif fieldsOk then via = "fields"
			end
		end

		local mapInfoType = "nil"
		local fMap = finiteNum(uiMapID, 1, 1e6)
		if fMap then
			local infoR = call(tfn("C_Map", "GetMapInfo"), fMap)
			local info = infoR and infoR[1]
			if type(info) == "table" and not secret(info) then
				mapInfoType = plainv(info.mapType)
			end
		end

		local fX = finiteNum(fx, 0, 1)
		local fY = finiteNum(fy, 0, 1)
		local wf = whereFields(fMap or mapPlain, fX, fY)

		local status, reason
		if anySecret then
			status = "REFUSED"; reason = "secret value"
		elseif blockedDelta > 0 then
			status = "REFUSED"; reason = "blocked=" .. tostring(blockedDelta)
		elseif errCount > 0 then
			status = "REFUSED"; reason = "errors=" .. tostring(errCount)
		elseif not (fMap and fX and fY) then
			status = "REFUSED"; reason = "out of range"
		else
			status = "PROVEN"
		end

		local line = string.format(
			"status=%s%s get=%s has=%s pos=%s via=%s map=%s(%s) x=%s(%s) y=%s(%s) mapType=%s events=%d place=%s mymap=%s tmap=%s saved=%s ms=%.1f errors=%d blocked=%d",
			status, reason and (" reason=" .. reason) or "",
			getType, hasType, posType, via,
			tostring(mapPlain), mapTypeVal,
			fmtNum(fx), xType, fmtNum(fy), yType,
			tostring(mapInfoType), S.mapPinEvents,
			wf.place, tostring(wf.mymap), tostring(wf.tmap), tostring(wf.saved),
			ms, errCount, blockedDelta
		)
		local rec = {
			at = clock(), inCombat = false, status = status, reason = reason,
			getType = getType, hasType = hasType, posType = posType, via = via,
			uiMapID = mapPlain, mapType = mapInfoType,
			x = type(fx) == "number" and round3(fx) or fx,
			y = type(fy) == "number" and round3(fy) or fy,
			xType = xType, yType = yType,
			events = S.mapPinEvents,
			place = wf.place, mymap = wf.mymap, tmap = wf.tmap, saved = wf.saved,
			ms = ms, errors = errCount, blocked = blockedDelta,
		}
		G.Put("MAPPIN", line, rec)
		say("MAPPIN: " .. line)
	end

	local function probeTomTom()
		local profFn = gfn("debugprofilestop")
		local t0 = type(profFn) == "function" and profFn() or 0

		if not addonLoaded("TomTom") then
			local t1 = type(profFn) == "function" and profFn() or 0
			local ms = round1(math.max(0, t1 - t0))
			local line = string.format("status=NOT RUN reason=TomTom not loaded ms=%.1f errors=%d blocked=%d", ms, S.totalErrors, S.totalBlocked)
			local rec = { at = clock(), inCombat = false, status = "NOT RUN", reason = "TomTom not loaded", ms = ms, errors = S.totalErrors, blocked = S.totalBlocked }
			G.Put("TOMTOM", line, rec)
			say("TOMTOM: " .. line)
			return
		end

		local T = rawget(_G, "TomTom")
		if type(T) ~= "table" or secret(T) or type(T.IsCrazyArrowEmpty) ~= "function" then
			local by = nil
			local P = rawget(_G, "Polestar")
			if type(P) == "table" and not secret(P) and type(P.Nav) == "table" and P.Nav.tomtomShim == T then
				by = "Polestar"
			end
			local t1 = type(profFn) == "function" and profFn() or 0
			local ms = round1(math.max(0, t1 - t0))
			local line = string.format("status=NOT RUN reason=stand-in%s ms=%.1f errors=%d blocked=%d",
				by and (" by=" .. by) or "", ms, S.totalErrors, S.totalBlocked)
			local rec = { at = clock(), inCombat = false, status = "NOT RUN", reason = "stand-in", by = by, ms = ms, errors = S.totalErrors, blocked = S.totalBlocked }
			G.Put("TOMTOM", line, rec)
			say("TOMTOM: " .. line)
			return
		end

		local verR = call(tfn("C_AddOns", "GetAddOnMetadata"), "TomTom", "Version")
		local ver = verR and plainv(verR[1]) or "nil"
		local regT = type(T.RegisterCallback)
		local setT = type(T.SetCrazyArrow)
		local emptyT = type(T.IsCrazyArrowEmpty)
		local hijackT = type(T.CrazyArrowIsHijacked)
		local validT = type(T.IsValidWaypoint)

		local errCount = 0
		local isEmpty, isHijacked, isValid = "nil", "nil", "nil"
		if emptyT == "function" then
			local r = call(T.IsCrazyArrowEmpty, T)
			if r then isEmpty = plainv(r[1]) else errCount = errCount + 1 end
		end
		if hijackT == "function" then
			local r = call(T.CrazyArrowIsHijacked, T)
			if r then isHijacked = plainv(r[1]) else errCount = errCount + 1 end
		end

		local wp = S.ttLastWp
		if wp == nil then
			local t1 = type(profFn) == "function" and profFn() or 0
			local ms = round1(math.max(0, t1 - t0))
			local totalErr = S.totalErrors + errCount
			local line = string.format(
				"status=NOT RUN reason=no waypoint v=%s path=%s calls=%d nilCalls=%d empty=%s hijacked=%s reg=%s set=%s emptyFn=%s hijackFn=%s validFn=%s ms=%.1f errors=%d blocked=%d",
				tostring(ver), S.ttPath, S.ttCalls, S.ttNilCalls, tostring(isEmpty), tostring(isHijacked),
				regT, setT, emptyT, hijackT, validT, ms, totalErr, S.totalBlocked
			)
			local rec = {
				at = clock(), inCombat = false, status = "NOT RUN", reason = "no waypoint",
				addonVersion = ver, path = S.ttPath, calls = S.ttCalls, nilCalls = S.ttNilCalls,
				isEmpty = isEmpty, isHijacked = isHijacked,
				ms = ms, errors = totalErr, blocked = S.totalBlocked,
			}
			G.Put("TOMTOM", line, rec)
			say("TOMTOM: " .. line)
			return
		end

		if validT == "function" then
			local r = call(T.IsValidWaypoint, T, wp)
			if r then isValid = plainv(r[1]) else errCount = errCount + 1 end
		end

		local wpSecret = secret(wp) or type(wp) ~= "table"
		local mVal, mType, xVal, xType, yVal, yType, fromVal, corpseVal
		if not wpSecret then
			mType = type(wp[1]); mVal = plainv(wp[1])
			xType = type(wp[2]); xVal = plainv(wp[2])
			yType = type(wp[3]); yVal = plainv(wp[3])
			fromVal = plainv(wp.from)
			corpseVal = (wp.corpse ~= nil and not secret(wp.corpse)) and plainv(wp.corpse) or false
		end

		local fMap = finiteNum(mVal, 1, 1e6)
		local fX = finiteNum(xVal, 0, 1)
		local fY = finiteNum(yVal, 0, 1)
		local wf = whereFields(fMap or mVal, fX, fY)

		local t1 = type(profFn) == "function" and profFn() or 0
		local ms = round1(math.max(0, t1 - t0))
		local totalErr = S.totalErrors + errCount

		local status, reason
		if wpSecret then
			status = "REFUSED"; reason = "secret waypoint"
		elseif S.totalBlocked > 0 then
			status = "REFUSED"; reason = "blocked=" .. tostring(S.totalBlocked)
		elseif totalErr > 0 then
			status = "REFUSED"; reason = "errors=" .. tostring(totalErr)
		elseif not (fMap and fX and fY) then
			status = "REFUSED"; reason = "out of range"
		else
			status = "PROVEN"
		end

		local line = string.format(
			"status=%s%s v=%s path=%s calls=%d nilCalls=%d map=%s(%s) x=%s(%s) y=%s(%s) from=%s corpse=%s empty=%s hijacked=%s valid=%s place=%s mymap=%s tmap=%s saved=%s ms=%.1f errors=%d blocked=%d",
			status, reason and (" reason=" .. reason) or "",
			tostring(ver), S.ttPath, S.ttCalls, S.ttNilCalls,
			tostring(mVal), tostring(mType), fmtNum(xVal), tostring(xType), fmtNum(yVal), tostring(yType),
			tostring(fromVal), tostring(corpseVal),
			tostring(isEmpty), tostring(isHijacked), tostring(isValid),
			wf.place, tostring(wf.mymap), tostring(wf.tmap), tostring(wf.saved),
			ms, totalErr, S.totalBlocked
		)
		local rec = {
			at = clock(), inCombat = false, status = status, reason = reason,
			addonVersion = ver, path = S.ttPath, calls = S.ttCalls, nilCalls = S.ttNilCalls,
			map = mVal, mapType = mType,
			x = type(xVal) == "number" and round3(xVal) or xVal, xType = xType,
			y = type(yVal) == "number" and round3(yVal) or yVal, yType = yType,
			from = fromVal, corpse = corpseVal,
			isEmpty = isEmpty, isHijacked = isHijacked, isValid = isValid,
			place = wf.place, mymap = wf.mymap, tmap = wf.tmap, saved = wf.saved,
			ms = ms, errors = totalErr, blocked = S.totalBlocked,
		}
		G.Put("TOMTOM", line, rec)
		say("TOMTOM: " .. line)
	end

	local function probeSpfJourney()
		local profFn = gfn("debugprofilestop")
		local blockedBefore = S.pressBlocked
		local t0 = type(profFn) == "function" and profFn() or 0

		if not addonLoaded("ShortestPathForever") then
			local t1 = type(profFn) == "function" and profFn() or 0
			local ms = round1(math.max(0, t1 - t0))
			local line = string.format("status=NOT RUN reason=ShortestPathForever not loaded ms=%.1f errors=0 blocked=%d", ms, S.pressBlocked - blockedBefore)
			local rec = { at = clock(), inCombat = false, status = "NOT RUN", reason = "ShortestPathForever not loaded", ms = ms, errors = 0, blocked = S.pressBlocked - blockedBefore }
			G.Put("SPFJOURNEY", line, rec)
			say("SPFJOURNEY: " .. line)
			return
		end

		local verR = call(tfn("C_AddOns", "GetAddOnMetadata"), "ShortestPathForever", "Version")
		local addonVer = verR and plainv(verR[1]) or "nil"
		local SPF = rawget(_G, "ShortestPathForever")
		local API = (type(SPF) == "table" and not secret(SPF)) and SPF.API or nil
		local apiType = type(API)
		local apiVer = (apiType == "table" and not secret(API)) and plainv(API.version) or nil
		local apiMinor = (apiType == "table" and not secret(API)) and plainv(API.minor) or nil
		local jFn = (apiType == "table" and not secret(API)) and API.Journey or nil
		local jType = type(jFn)
		local subType = (apiType == "table" and not secret(API)) and type(API.Subscribe) or "nil"

		if apiType ~= "table" or (apiVer ~= 1 and apiVer ~= 2) or jType ~= "function" then
			local reason = apiType ~= "table" and ("API=" .. apiType) or ((apiVer ~= 1 and apiVer ~= 2) and ("version=" .. tostring(apiVer)) or ("Journey=" .. jType))
			local t1 = type(profFn) == "function" and profFn() or 0
			local ms = round1(math.max(0, t1 - t0))
			local line = string.format("status=REFUSED reason=%s v=%s api=%s.%s journey=%s sub=%s ms=%.1f errors=%d blocked=%d",
				reason, tostring(addonVer), tostring(apiVer), tostring(apiMinor), jType, subType, ms, S.spfErrors, S.pressBlocked - blockedBefore)
			local rec = {
				at = clock(), inCombat = false, status = "REFUSED", reason = reason,
				addonVersion = addonVer, apiVersion = apiVer, apiMinor = apiMinor, journeyType = jType, subscribeType = subType,
				ms = ms, errors = S.spfErrors, blocked = S.pressBlocked - blockedBefore,
			}
			G.Put("SPFJOURNEY", line, rec)
			say("SPFJOURNEY: " .. line)
			return
		end

		local errCount = S.spfErrors
		local jr, jwhy = call(jFn)
		local t1 = type(profFn) == "function" and profFn() or 0
		local ms = round1(math.max(0, t1 - t0))
		local blockedDelta = S.pressBlocked - blockedBefore

		if not jr then
			errCount = errCount + 1
			local line = string.format("status=REFUSED reason=%s v=%s api=%s.%s subCalls=%d(%d/%d/%d) ms=%.1f errors=%d blocked=%d",
				jwhy, tostring(addonVer), tostring(apiVer), tostring(apiMinor), S.spfSubCalls, S.spfStarted, S.spfChanged, S.spfEnded, ms, errCount, blockedDelta)
			local rec = {
				at = clock(), inCombat = false, status = "REFUSED", reason = jwhy,
				addonVersion = addonVer, apiVersion = apiVer, apiMinor = apiMinor,
				subCalls = S.spfSubCalls, subStarted = S.spfStarted, subChanged = S.spfChanged, subEnded = S.spfEnded,
				ms = ms, errors = errCount, blocked = blockedDelta,
			}
			G.Put("SPFJOURNEY", line, rec)
			say("SPFJOURNEY: " .. line)
			return
		end

		local j = jr[1]
		if j == nil then
			local rawWhy = plainv(jr[2])
			local reason = (rawWhy == "nil" or rawWhy == "none") and "no journey" or tostring(rawWhy)
			local line = string.format("status=NOT RUN reason=%s v=%s api=%s.%s subCalls=%d(%d/%d/%d) ms=%.1f errors=%d blocked=%d",
				reason, tostring(addonVer), tostring(apiVer), tostring(apiMinor), S.spfSubCalls, S.spfStarted, S.spfChanged, S.spfEnded, ms, errCount, blockedDelta)
			local rec = {
				at = clock(), inCombat = false, status = "NOT RUN", reason = reason,
				addonVersion = addonVer, apiVersion = apiVer, apiMinor = apiMinor,
				subCalls = S.spfSubCalls, subStarted = S.spfStarted, subChanged = S.spfChanged, subEnded = S.spfEnded,
				ms = ms, errors = errCount, blocked = blockedDelta,
			}
			G.Put("SPFJOURNEY", line, rec)
			say("SPFJOURNEY: " .. line)
			return
		end

		if secret(j) or type(j) ~= "table" then
			local reason = secret(j) and "secret journey" or ("journey=" .. type(j))
			local line = string.format("status=REFUSED reason=%s v=%s api=%s.%s ms=%.1f errors=%d blocked=%d",
				reason, tostring(addonVer), tostring(apiVer), tostring(apiMinor), ms, errCount, blockedDelta)
			local rec = { at = clock(), inCombat = false, status = "REFUSED", reason = reason, ms = ms, errors = errCount, blocked = blockedDelta }
			G.Put("SPFJOURNEY", line, rec)
			say("SPFJOURNEY: " .. line)
			return
		end

		local goal = j.goal
		local goalType = type(goal)
		local gMap, gMapT, gX, gXT, gY, gYT
		local goalSecret = secret(goal) or goalType ~= "table"
		if not goalSecret then
			gMapT = type(goal.map); gMap = plainv(goal.map)
			gXT = type(goal.x); gX = plainv(goal.x)
			gYT = type(goal.y); gY = plainv(goal.y)
		end

		local guided = plainv(j.guided)
		local secs = plainv(j.secondsLeft)
		local idx = plainv(j.index)
		local ownerT = type(j.owner)
		local owner = plainv(j.owner)
		local legs = j.legs
		local legCount = 0
		local modes = {}
		if not secret(legs) and type(legs) == "table" then
			legCount = #legs
			for i = 1, math.min(legCount, 50) do
				local leg = legs[i]
				if type(leg) == "table" and not secret(leg) then
					modes[#modes + 1] = tostring(plainv(leg.mode))
				end
			end
		end
		local legModes = #modes > 0 and table.concat(modes, ",") or "none"

		local fMap = finiteNum(gMap, 1, 1e6)
		local fX = finiteNum(gX, 0, 1)
		local fY = finiteNum(gY, 0, 1)
		local wf = whereFields(fMap or gMap, fX, fY)

		local status, reason
		if goalSecret then
			status = "REFUSED"; reason = "bad goal"
		elseif blockedDelta > 0 then
			status = "REFUSED"; reason = "blocked=" .. tostring(blockedDelta)
		elseif errCount > 0 then
			status = "REFUSED"; reason = "errors=" .. tostring(errCount)
		elseif not (fMap and fX and fY) then
			status = "REFUSED"; reason = "out of range"
		else
			status = "PROVEN"
		end

		local line = string.format(
			"status=%s%s v=%s api=%s.%s goal=%s map=%s(%s) x=%s(%s) y=%s(%s) guided=%s left=%s legs=%d idx=%s modes=%s owner=%s(%s) subCalls=%d(%d/%d/%d) place=%s mymap=%s tmap=%s saved=%s ms=%.1f errors=%d blocked=%d",
			status, reason and (" reason=" .. reason) or "",
			tostring(addonVer), tostring(apiVer), tostring(apiMinor),
			goalType, tostring(gMap), tostring(gMapT), fmtNum(gX), tostring(gXT), fmtNum(gY), tostring(gYT),
			tostring(guided), tostring(secs), legCount, tostring(idx), legModes, tostring(owner), ownerT,
			S.spfSubCalls, S.spfStarted, S.spfChanged, S.spfEnded,
			wf.place, tostring(wf.mymap), tostring(wf.tmap), tostring(wf.saved),
			ms, errCount, blockedDelta
		)
		local rec = {
			at = clock(), inCombat = false, status = status, reason = reason,
			addonVersion = addonVer, apiVersion = apiVer, apiMinor = apiMinor,
			goalType = goalType, map = gMap, mapType = gMapT,
			x = type(gX) == "number" and round3(gX) or gX, xType = gXT,
			y = type(gY) == "number" and round3(gY) or gY, yType = gYT,
			guided = guided, secondsLeft = secs, legCount = legCount, index = idx,
			legModes = legModes, owner = owner, ownerType = ownerT,
			subCalls = S.spfSubCalls, subStarted = S.spfStarted, subChanged = S.spfChanged, subEnded = S.spfEnded,
			place = wf.place, mymap = wf.mymap, tmap = wf.tmap, saved = wf.saved,
			ms = ms, errors = errCount, blocked = blockedDelta,
		}
		G.Put("SPFJOURNEY", line, rec)
		say("SPFJOURNEY: " .. line)
	end

	function G.HeadingPress()
		wireOnPanelBuild()
		if L.InCombat() then
			local rec = { at = clock(), inCombat = true, status = "skipped, in combat" }
			G.Put("MAPPIN", "skipped, in combat", rec)
			G.Put("TOMTOM", "skipped, in combat", { at = clock(), inCombat = true, status = "skipped, in combat" })
			G.Put("SPFJOURNEY", "skipped, in combat", { at = clock(), inCombat = true, status = "skipped, in combat" })
			say("Heading check: skipped, in combat")
			return rec
		end
		probeMapPin()
		probeTomTom()
		probeSpfJourney()
	end
end

if type(G.PANEL) == "table" then
	local row = {
		"Heading check",
		"Out of combat (and once in combat for TomTom). Reads map pin, TomTom arrow listener, and Shortest Path Forever journey. Never sets pins or navigates.",
		function() G.HeadingPress() end,
	}
	local at = #G.PANEL + 1
	for i, r in ipairs(G.PANEL) do if r[1] == "Show the answers" then at = i break end end
	table.insert(G.PANEL, at, row)
end

do
	local S = G.HeadingState
	local MAX_TAGS = 40
	local MAX_LOG_QUESTS = 25
	local FLY_TAGS = { fly = true, zone = true, zoneskip = true, hs = true, deathskip = true }

	local function addonVer(name)
		local verR = call(tfn("C_AddOns", "GetAddOnMetadata"), name, "Version")
		return verR and plainv(verR[1]) or "nil"
	end

	local function collectStepTags(step, keyField, doneFields, flyMatch)
		if type(step) ~= "table" or secret(step) then return "none", false end
		local elems = step.elements
		if type(elems) ~= "table" or secret(elems) then return "none", false end
		local list = {}
		local hasFly = false
		for i = 1, math.min(#elems, MAX_TAGS) do
			local e = elems[i]
			if type(e) == "table" and not secret(e) then
				local kv = plainv(e[keyField])
				if type(kv) == "string" and kv ~= "" then
					local isDone = false
					for _, df in ipairs(doneFields) do
						if plainv(e[df]) == true then isDone = true; break end
					end
					list[#list + 1] = isDone and (kv .. "*") or kv
					if not isDone and flyMatch[kv] then hasFly = true end
				end
			end
		end
		return #list > 0 and table.concat(list, ",") or "none", hasFly
	end

	local function probeRxpArrow()
		local profFn = gfn("debugprofilestop")
		local blockedBefore = S.pressBlocked
		local t0 = type(profFn) == "function" and profFn() or 0

		if not addonLoaded("RXPGuides") then
			local t1 = type(profFn) == "function" and profFn() or 0
			local ms = round1(math.max(0, t1 - t0))
			local line = string.format("status=NOT RUN reason=RXPGuides not loaded ms=%.1f errors=0 blocked=%d", ms, S.pressBlocked - blockedBefore)
			local rec = { at = clock(), inCombat = false, status = "NOT RUN", reason = "RXPGuides not loaded", ms = ms, errors = 0, blocked = S.pressBlocked - blockedBefore }
			G.Put("RXPARROW", line, rec)
			say("RXPARROW: " .. line)
			return
		end

		local ver = addonVer("RXPGuides")
		local frame = rawget(_G, "RXPG_ARROW")
		local frameType = type(frame)
		local errCount = 0
		local anySecret = secret(frame)

		if anySecret or frameType ~= "table" then
			local t1 = type(profFn) == "function" and profFn() or 0
			local ms = round1(math.max(0, t1 - t0))
			local blockedDelta = S.pressBlocked - blockedBefore
			local status = anySecret and "REFUSED" or "NOT RUN"
			local reason = anySecret and "secret frame" or "no arrow"
			local line = string.format("status=%s reason=%s v=%s frame=%s ms=%.1f errors=%d blocked=%d",
				status, reason, tostring(ver), frameType, ms, errCount, blockedDelta)
			local rec = { at = clock(), inCombat = false, status = status, reason = reason, addonVersion = ver, frameType = frameType, ms = ms, errors = errCount, blocked = blockedDelta }
			G.Put("RXPARROW", line, rec)
			say("RXPARROW: " .. line)
			return
		end

		local shownVal, shownType, isShownBool = "nil", "nil", false
		if type(frame.IsShown) == "function" then
			local sr = call(frame.IsShown, frame)
			if sr then
				shownType = type(sr[1])
				shownVal = plainv(sr[1])
				if shownVal == "secret" then anySecret = true else isShownBool = (shownVal == true) end
			else
				errCount = errCount + 1
			end
		end

		local wcRaw = frame.wrongContinent
		local wcType = type(wcRaw)
		local wcVal = plainv(wcRaw)
		if wcVal == "secret" then anySecret = true end

		local elem = frame.element
		local elemType = type(elem)
		local elemSecret = secret(elem)
		if elemSecret then anySecret = true end

		local zoneVal, zoneType, xVal, xType, yVal, yType = "nil", "nil", "nil", "nil", "nil", "nil"
		local tagVal, arrowVal, genVal, skipVal, hiddenVal, compVal = "nil", "nil", "nil", false, false, false
		local stepType, stepActive, parentType, parentComp, parentSkip = "nil", "nil", "nil", false, false
		local tagsStr, hasFlyTag = "none", false
		local fZone, fX, fY
		local wf = { place = "none", mymap = "none", tmap = "none", saved = "none" }
		local elemOk = false

		if not elemSecret and elemType == "table" then
			local rz, rx, ry = elem.zone, elem.x, elem.y
			zoneType = type(rz); zoneVal = plainv(rz)
			xType = type(rx); xVal = plainv(rx)
			yType = type(ry); yVal = plainv(ry)
			if zoneVal == "secret" or xVal == "secret" or yVal == "secret" then anySecret = true end

			tagVal = plainv(elem.tag)
			arrowVal = plainv(elem.arrow)
			genVal = plainv(elem.generated)
			skipVal = plainv(elem.skip) == true
			hiddenVal = plainv(elem.hidden) == true
			compVal = plainv(elem.completed) == true
			if tagVal == "secret" or arrowVal == "secret" or genVal == "secret" then anySecret = true end

			local step = elem.step
			stepType = type(step)
			if not secret(step) and stepType == "table" then
				stepActive = plainv(step.active)
				if stepActive == "secret" then anySecret = true end
				tagsStr, hasFlyTag = collectStepTags(step, "tag", { "completed", "skip" }, FLY_TAGS)
			elseif secret(step) then
				anySecret = true
			end

			local parent = elem.parent
			parentType = type(parent)
			if not secret(parent) and parentType == "table" then
				parentComp = plainv(parent.completed) == true
				parentSkip = plainv(parent.skip) == true
			elseif secret(parent) then
				anySecret = true
			end

			fZone = finiteNum(rz, 1, 1e6)
			fX = finiteNum(rx, 0, 100)
			fY = finiteNum(ry, 0, 100)
			wf = whereFields(fZone or zoneVal, fX and (fX / 100) or nil, fY and (fY / 100) or nil)

			elemOk = (arrowVal ~= "nil" and arrowVal ~= false)
				and (genVal == "nil" or genVal == 0)
				and (not skipVal) and (not hiddenVal) and (not compVal)
				and (stepActive == true)
				and (not parentComp) and (not parentSkip)
				and (fZone ~= nil and fX ~= nil and fY ~= nil)
		end

		local dest = (isShownBool and elemOk and wf.place ~= "none" and wf.tmap ~= wf.mymap) and "yes" or "no"
		local flykey = hasFlyTag and "yes" or "no"
		local otherContinent = nil
		if wcVal == true then
			if elemOk then
				otherContinent = isShownBool and "shown-true-element-ok" or "shown-false-element-ok"
			else
				otherContinent = "element-bad"
			end
		end

		local t1 = type(profFn) == "function" and profFn() or 0
		local ms = round1(math.max(0, t1 - t0))
		local blockedDelta = S.pressBlocked - blockedBefore

		local status, reason
		if anySecret then
			status = "REFUSED"; reason = "secret value"
		elseif blockedDelta > 0 then
			status = "REFUSED"; reason = "blocked=" .. tostring(blockedDelta)
		elseif errCount > 0 then
			status = "REFUSED"; reason = "errors=" .. tostring(errCount)
		elseif not isShownBool then
			status = "NOT RUN"; reason = "arrow hidden"
		elseif elemType ~= "table" then
			status = "NOT RUN"; reason = "no element"
		elseif not (fZone and fX and fY) then
			status = "REFUSED"; reason = "bad coords"
		else
			status = "PROVEN"
		end

		local line = string.format(
			"status=%s%s v=%s shown=%s(%s) wc=%s(%s) dest=%s flykey=%s%s place=%s mymap=%s tmap=%s saved=%s tags=%s zone=%s(%s) x=%s(%s) y=%s(%s) tag=%s ms=%.1f errors=%d blocked=%d frame=%s elem=%s arrow=%s gen=%s skip=%s hidden=%s comp=%s step=%s active=%s parent=%s pcomp=%s pskip=%s",
			status, reason and (" reason=" .. reason) or "",
			tostring(ver), tostring(shownVal), shownType,
			tostring(wcVal), wcType,
			dest, flykey, otherContinent and (" othercontinent=" .. otherContinent) or "",
			wf.place, tostring(wf.mymap), tostring(wf.tmap), tostring(wf.saved), tagsStr,
			tostring(zoneVal), zoneType, fmtNum(xVal), xType, fmtNum(yVal), yType,
			tostring(tagVal), ms, errCount, blockedDelta,
			frameType, elemType, tostring(arrowVal), tostring(genVal),
			tostring(skipVal), tostring(hiddenVal), tostring(compVal),
			stepType, tostring(stepActive), parentType, tostring(parentComp), tostring(parentSkip)
		)
		local rec = {
			at = clock(), inCombat = false, status = status, reason = reason,
			addonVersion = ver, frameType = frameType, shown = shownVal, wrongContinent = wcVal,
			elemType = elemType, zone = zoneVal,
			x = type(xVal) == "number" and round3(xVal) or xVal,
			y = type(yVal) == "number" and round3(yVal) or yVal,
			tag = tagVal, tags = tagsStr,
			place = wf.place, mymap = wf.mymap, tmap = wf.tmap, saved = wf.saved,
			dest = dest, flykey = flykey, othercontinent = otherContinent,
			ms = ms, errors = errCount, blocked = blockedDelta,
		}
		G.Put("RXPARROW", line, rec)
		say("RXPARROW: " .. line)
	end

	local function probeGuidelime()
		local profFn = gfn("debugprofilestop")
		local blockedBefore = S.pressBlocked
		local t0 = type(profFn) == "function" and profFn() or 0

		if not addonLoaded("Guidelime") then
			local t1 = type(profFn) == "function" and profFn() or 0
			local ms = round1(math.max(0, t1 - t0))
			local line = string.format("status=NOT RUN reason=Guidelime not loaded ms=%.1f errors=0 blocked=%d", ms, S.pressBlocked - blockedBefore)
			local rec = { at = clock(), inCombat = false, status = "NOT RUN", reason = "Guidelime not loaded", ms = ms, errors = 0, blocked = S.pressBlocked - blockedBefore }
			G.Put("GUIDELIME", line, rec)
			say("GUIDELIME: " .. line)
			return
		end

		local ver = addonVer("Guidelime")
		local frame = rawget(_G, "GuidelimeArrow")
		local frameType = type(frame)
		local errCount = 0
		local anySecret = secret(frame)

		if anySecret or frameType ~= "table" then
			local t1 = type(profFn) == "function" and profFn() or 0
			local ms = round1(math.max(0, t1 - t0))
			local blockedDelta = S.pressBlocked - blockedBefore
			local status = anySecret and "REFUSED" or "NOT RUN"
			local reason = anySecret and "secret frame" or "no arrow"
			local line = string.format("status=%s reason=%s v=%s frame=%s ms=%.1f errors=%d blocked=%d",
				status, reason, tostring(ver), frameType, ms, errCount, blockedDelta)
			local rec = { at = clock(), inCombat = false, status = status, reason = reason, addonVersion = ver, frameType = frameType, ms = ms, errors = errCount, blocked = blockedDelta }
			G.Put("GUIDELIME", line, rec)
			say("GUIDELIME: " .. line)
			return
		end

		local shownVal, shownType, isShownBool = "nil", "nil", false
		if type(frame.IsShown) == "function" then
			local sr = call(frame.IsShown, frame)
			if sr then
				shownType = type(sr[1])
				shownVal = plainv(sr[1])
				if shownVal == "secret" then anySecret = true else isShownBool = (shownVal == true) end
			else
				errCount = errCount + 1
			end
		end

		local elem = frame.element
		local elemType = type(elem)
		local elemSecret = secret(elem)
		if elemSecret then anySecret = true end

		local tVal, mapVal, mapType, xVal, xType, yVal, yType = "nil", "nil", "nil", "nil", "nil", "nil", "nil"
		local compVal, genVal, specType, specVal, attType, attT = false, false, "nil", "nil", "nil", "nil"
		local tsStr, hasFlyTs = "none", false
		local fMap, fX, fY
		local wf = { place = "none", mymap = "none", tmap = "none", saved = "none" }

		if not elemSecret and elemType == "table" then
			tVal = plainv(elem.t)
			local rm, rx, ry = elem.mapID, elem.x, elem.y
			mapType = type(rm); mapVal = plainv(rm)
			xType = type(rx); xVal = plainv(rx)
			yType = type(ry); yVal = plainv(ry)
			if tVal == "secret" or mapVal == "secret" or xVal == "secret" or yVal == "secret" then anySecret = true end

			compVal = plainv(elem.completed) == true
			genVal = plainv(elem.generated) == true

			local sp = elem.specialLocation
			specType = type(sp); specVal = plainv(sp)
			if specVal == "secret" then anySecret = true end

			local att = elem.attached
			attType = type(att)
			if not secret(att) and attType == "table" then
				attT = plainv(att.t)
				if attT == "secret" then anySecret = true end
			elseif secret(att) then
				anySecret = true
			end

			tsStr, hasFlyTs = collectStepTags(elem.step, "t", { "completed" }, { FLY = true })

			fMap = finiteNum(rm, 1, 1e6)
			fX = finiteNum(rx, 0, 100)
			fY = finiteNum(ry, 0, 100)
			wf = whereFields(fMap or mapVal, fX and (fX / 100) or nil, fY and (fY / 100) or nil)
		end

		local dest = (isShownBool and tVal == "GOTO" and (not compVal) and specVal == "nil" and wf.place ~= "none" and wf.tmap ~= wf.mymap) and "yes" or "no"
		local flykey = (specVal ~= "nil" or attT == "FLY" or hasFlyTs) and "yes" or "no"

		local t1 = type(profFn) == "function" and profFn() or 0
		local ms = round1(math.max(0, t1 - t0))
		local blockedDelta = S.pressBlocked - blockedBefore

		local status, reason
		if anySecret then
			status = "REFUSED"; reason = "secret value"
		elseif blockedDelta > 0 then
			status = "REFUSED"; reason = "blocked=" .. tostring(blockedDelta)
		elseif errCount > 0 then
			status = "REFUSED"; reason = "errors=" .. tostring(errCount)
		elseif not isShownBool then
			status = "NOT RUN"; reason = "arrow hidden"
		elseif elemType ~= "table" then
			status = "NOT RUN"; reason = "no element"
		elseif not (fMap and fX and fY) then
			status = "REFUSED"; reason = "bad coords"
		else
			status = "PROVEN"
		end

		local line = string.format(
			"status=%s%s v=%s shown=%s(%s) dest=%s flykey=%s place=%s mymap=%s tmap=%s saved=%s ts=%s t=%s map=%s(%s) x=%s(%s) y=%s(%s) spec=%s(%s) att=%s(%s) ms=%.1f errors=%d blocked=%d frame=%s elem=%s comp=%s gen=%s",
			status, reason and (" reason=" .. reason) or "",
			tostring(ver), tostring(shownVal), shownType,
			dest, flykey,
			wf.place, tostring(wf.mymap), tostring(wf.tmap), tostring(wf.saved), tsStr,
			tostring(tVal), tostring(mapVal), mapType, fmtNum(xVal), xType, fmtNum(yVal), yType,
			tostring(specVal), specType, tostring(attT), attType,
			ms, errCount, blockedDelta,
			frameType, elemType, tostring(compVal), tostring(genVal)
		)
		local rec = {
			at = clock(), inCombat = false, status = status, reason = reason,
			addonVersion = ver, frameType = frameType, shown = shownVal, elemType = elemType,
			t = tVal, mapID = mapVal,
			x = type(xVal) == "number" and round3(xVal) or xVal,
			y = type(yVal) == "number" and round3(yVal) or yVal,
			specialLocation = specVal, attachedT = attT, ts = tsStr,
			place = wf.place, mymap = wf.mymap, tmap = wf.tmap, saved = wf.saved,
			dest = dest, flykey = flykey, ms = ms, errors = errCount, blocked = blockedDelta,
		}
		G.Put("GUIDELIME", line, rec)
		say("GUIDELIME: " .. line)
	end

	local function readQuestList()
		local out = {}
		local nfn = tfn("C_QuestLog", "GetNumQuestLogEntries")
		local ifn = tfn("C_QuestLog", "GetInfo")
		if type(nfn) == "function" and type(ifn) == "function" then
			local nr = call(nfn)
			local entries = nr and plainv(nr[1])
			if type(entries) == "number" then
				for i = 1, math.min(entries, 200) do
					if #out >= MAX_LOG_QUESTS then break end
					local ir = call(ifn, i)
					local info = ir and ir[1]
					if not secret(info) and type(info) == "table" and plainv(info.isHeader) ~= true then
						local qid = plainv(info.questID)
						if type(qid) == "number" then
							local comp = plainv(info.isComplete)
							out[#out + 1] = { id = qid, wuberReady = (comp == true or comp == 1) }
						end
					end
				end
				return out
			end
		end
		local cn = gfn("GetNumQuestLogEntries")
		local cq = gfn("GetQuestLogTitle")
		if type(cn) == "function" and type(cq) == "function" then
			local nr = call(cn)
			local entries = nr and plainv(nr[1])
			if type(entries) == "number" then
				for i = 1, math.min(entries, 200) do
					if #out >= MAX_LOG_QUESTS then break end
					local qr = call(cq, i)
					if qr and plainv(qr[4]) ~= true then
						local qid = plainv(qr[8])
						if type(qid) == "number" then
							local comp = plainv(qr[6])
							out[#out + 1] = { id = qid, wuberReady = (comp == true or comp == 1) }
						end
					end
				end
			end
		end
		return out
	end

	local function probeQuestWay()
		local profFn = gfn("debugprofilestop")
		local blockedBefore = S.pressBlocked
		local errCount = 0
		local anySecret = false
		local t0 = type(profFn) == "function" and profFn() or 0

		local trackedId = "none"
		local superFn = tfn("C_SuperTrack", "GetSuperTrackedQuestID")
		if type(superFn) == "function" then
			local sr = call(superFn)
			if sr then
				if secret(sr[1]) then anySecret = true else trackedId = plainv(sr[1]) end
			else
				errCount = errCount + 1
			end
		end

		local readyFn = tfn("C_QuestLog", "ReadyForTurnIn")
		local compFn = tfn("C_QuestLog", "IsComplete")
		local wpFn = tfn("C_QuestLog", "GetNextWaypoint")
		local wpTextFn = tfn("C_QuestLog", "GetNextWaypointText")

		local qlist = readQuestList()
		local finishedCount = 0
		local answeredCount = 0
		local bestSpot = nil
		local rows = {}

		for _, q in ipairs(qlist) do
			local rVal, cVal = "nil", "nil"
			if type(readyFn) == "function" then
				local rr = call(readyFn, q.id)
				if rr then
					if secret(rr[1]) then anySecret = true else rVal = plainv(rr[1]) end
				else
					errCount = errCount + 1
				end
			end
			if type(compFn) == "function" then
				local cr = call(compFn, q.id)
				if cr then
					if secret(cr[1]) then anySecret = true else cVal = plainv(cr[1]) end
				else
					errCount = errCount + 1
				end
			end

			local isFinished = (rVal == true) or (cVal == true) or q.wuberReady
			if isFinished then finishedCount = finishedCount + 1 end

			local wpN, wpTypes, wpMap = 0, "none", "none"
			local fMap, fX, fY
			if type(wpFn) == "function" then
				local wr = call(wpFn, q.id)
				if wr then
					wpN = wr.n
					if wpN > 0 then
						local tparts = {}
						for k = 1, math.min(wpN, 4) do
							if secret(wr[k]) then anySecret = true end
							tparts[#tparts + 1] = type(wr[k])
						end
						wpTypes = table.concat(tparts, ",")
						wpMap = plainv(wr[1])
						fMap = finiteNum(wr[1], 1, 1e6)
						fX = finiteNum(wr[2], 0, 1)
						fY = finiteNum(wr[3], 0, 1)
						if isFinished and fMap and fX and fY then
							answeredCount = answeredCount + 1
							if not bestSpot or q.id == trackedId then
								bestSpot = { map = fMap, x = fX, y = fY }
							end
						end
					end
				else
					errCount = errCount + 1
				end
			end

			local wtType = "nil"
			if type(wpTextFn) == "function" then
				local tr = call(wpTextFn, q.id)
				if tr then
					if secret(tr[1]) then anySecret = true end
					wtType = type(tr[1])
				else
					errCount = errCount + 1
				end
			end

			local qwf = (fMap and fX and fY) and whereFields(fMap, fX, fY) or nil
			local tag = (q.id == trackedId) and " tracked" or ""
			rows[#rows + 1] = string.format("%d:r=%s/c=%s/n=%d(%s)/m=%s/p=%s/wt=%s%s",
				q.id, tostring(rVal), tostring(cVal), wpN, wpTypes, tostring(wpMap),
				qwf and qwf.place or "none", wtType, tag)
		end

		local wf = bestSpot and whereFields(bestSpot.map, bestSpot.x, bestSpot.y)
			or { place = "none", mymap = "none", tmap = "none", saved = "none" }

		local t1 = type(profFn) == "function" and profFn() or 0
		local ms = round1(math.max(0, t1 - t0))
		local blockedDelta = S.pressBlocked - blockedBefore

		local status, reason
		if anySecret then
			status = "REFUSED"; reason = "secret value"
		elseif blockedDelta > 0 then
			status = "REFUSED"; reason = "blocked=" .. tostring(blockedDelta)
		elseif errCount > 0 then
			status = "REFUSED"; reason = "errors=" .. tostring(errCount)
		elseif finishedCount == 0 then
			status = "NOT RUN"; reason = "no finished quest"
		elseif type(wpFn) ~= "function" then
			status = "NOT RUN"; reason = "no GetNextWaypoint"
		elseif answeredCount == 0 then
			status = "REFUSED"; reason = "no waypoint"
		else
			status = "PROVEN"
		end

		local line = string.format(
			"status=%s%s quests=%d finished=%d answered=%d tracked=%s place=%s mymap=%s tmap=%s saved=%s entries=[%s] ms=%.1f errors=%d blocked=%d",
			status, reason and (" reason=" .. reason) or "",
			#qlist, finishedCount, answeredCount, tostring(trackedId),
			wf.place, tostring(wf.mymap), tostring(wf.tmap), tostring(wf.saved),
			table.concat(rows, ";"), ms, errCount, blockedDelta
		)
		local rec = {
			at = clock(), inCombat = false, status = status, reason = reason,
			quests = #qlist, finished = finishedCount, answered = answeredCount, tracked = trackedId,
			place = wf.place, mymap = wf.mymap, tmap = wf.tmap, saved = wf.saved,
			ms = ms, errors = errCount, blocked = blockedDelta,
		}
		G.Put("QUESTWAY", line, rec)
		say("QUESTWAY: " .. line)
	end

	function G.GuidePress()
		if type(G.EnsureHeadingWired) == "function" then G.EnsureHeadingWired() end
		if L.InCombat() then
			local rec = { at = clock(), inCombat = true, status = "skipped, in combat" }
			G.Put("RXPARROW", "skipped, in combat", rec)
			G.Put("GUIDELIME", "skipped, in combat", { at = clock(), inCombat = true, status = "skipped, in combat" })
			G.Put("QUESTWAY", "skipped, in combat", { at = clock(), inCombat = true, status = "skipped, in combat" })
			say("Guide check: skipped, in combat")
			return rec
		end
		probeRxpArrow()
		probeGuidelime()
		probeQuestWay()
	end
end

if type(G.PANEL) == "table" then
	local row = {
		"Guide check",
		"Out of combat. Reads RestedXP arrow, Guidelime arrow, and game quest waypoints. Never changes what is tracked or navigates.",
		function() G.GuidePress() end,
	}
	local at = #G.PANEL + 1
	for i, r in ipairs(G.PANEL) do if r[1] == "Show the answers" then at = i break end end
	table.insert(G.PANEL, at, row)
end
