-- Single-process crew-rule bug-hunt sweep runner for tests/hunt-b20.
-- Runs every crew20.* promise (plus all always-promises on every final state), writes outputs into
-- tests/out/hunt-b20/ (untracked), groups failures by promise + blanked line, shrinks each unique
-- failure with Hunt.shrink, and compares against tests/hunt/repro + tests/hunt/known-elsewhere.tsv.
--
-- Usage (from repo root, Lua 5.1):
--   lua5.1 tests/hunt-b20/run_sweep.lua [--seed N] [--max-per-promise N] [--total-seconds S]
--       [--deadline-seconds W] [--promise prefix] [--out dir] [--no-shrink] [--verbose]
-- Not named *_test.lua so tests/run.lua never runs it.

local SRC = (debug.getinfo(1, "S").source or "tests/hunt-b20/run_sweep.lua"):gsub("^@", ""):gsub("\\", "/")
local HERE = SRC:match("^(.*)/[^/]*$") or "tests/hunt-b20"
local Hunt = dofile(HERE .. "/init.lua")
local T0 = os.time()

local o = {
	seed = 1,
	maxPerPromise = 12,
	totalSeconds = 240,
	deadlineSeconds = 420,
	promise = "crew20.",
	shrink = true,
	shrinkRuns = 45,
	out = Hunt.ROOT .. "/tests/out/hunt-b20",
}

do
	local argv, i = arg or {}, 1
	local function val() i = i + 1 return argv[i] end
	while argv[i] do
		local a = argv[i]
		local k, v = a:match("^%-%-([%w%-]+)=(.*)$")
		if k then a = "--" .. k end
		local function get() if v ~= nil then return v end return val() end
		if a == "--seed" then o.seed = tonumber(get()) or 1
		elseif a == "--max-per-promise" then o.maxPerPromise = tonumber(get()) or 12
		elseif a == "--total-seconds" then o.totalSeconds = tonumber(get()) or 240
		elseif a == "--deadline-seconds" then o.deadlineSeconds = tonumber(get()) or 420
		elseif a == "--promise" then o.promise = get()
		elseif a == "--out" then o.out = Hunt.norm(get())
		elseif a == "--no-shrink" then o.shrink = false
		elseif a == "--shrink-runs" then o.shrinkRuns = tonumber(get()) or 45
		elseif a == "--verbose" then o.verbose = true
		elseif a == "--list" then o.list = true
		else io.stderr:write("unknown option: " .. tostring(argv[i]) .. "\n") os.exit(2) end
		i = i + 1
	end
end

local function say(...) print(...) io.stdout:flush() end
local function tsvField(s) return (tostring(s == nil and "" or s):gsub("[\t\r\n]+", " ")) end

if #Hunt.loadErrors > 0 then
	for _, e in ipairs(Hunt.loadErrors) do
		io.stderr:write("LOAD ERROR " .. tostring(e.file) .. ": " .. tostring(e.err) .. "\n")
	end
	os.exit(2)
end

local selected = {}
for _, p in ipairs(Hunt.promiseOrder) do
	if p.id:sub(1, #o.promise) == o.promise and not Hunt.isSkipped(p.id) then
		selected[#selected + 1] = p
	end
end

if o.list then
	say(("Wuber: %s"):format(Hunt.addonInfo()))
	say(("%d selected promises (%s)"):format(#selected, o.promise))
	for _, p in ipairs(selected) do
		say(("  %-44s [%s] %s"):format(p.id, p.kind, Hunt.oneLine(p.text, 140)))
	end
	os.exit(0)
end

Hunt.mkdir(o.out)
local DEADLINE = T0 + o.deadlineSeconds
Hunt.hardStop = DEADLINE + 20

-- Build streams for each selected promise.
-- We include a clean base situation first (projected default with each crew_flow value if applicable)
-- followed by Hunt.Sit.forPromiseStream(p, "pairs", seed) so every core flow value is hit early.
local streams = {}
for _, p in ipairs(selected) do
	local st = {
		p = p,
		cpu = 0,
		ran = 0,
		done = false,
		seen = {},
		preQueue = {},
		preIdx = 0,
		stream = Hunt.Sit.forPromiseStream(p, "pairs", o.seed),
	}
	-- Seed the preQueue with one clean minimal situation for each allowed crew_flow / crew_event / crew_setup value
	local dom = Hunt.domains(p)
	if dom then
		local flows = dom.crew_flow or { "none" }
		local events = dom.crew_event or { "none" }
		local setups = dom.crew_setup or { "off" }
		for fi, fl in ipairs(flows) do
			local ev = events[((fi - 1) % #events) + 1]
			local cs = setups[((fi - 1) % #setups) + 1]
			local proj = Hunt.project(p, { crew_setup = cs, crew_flow = fl, crew_event = ev })
			if proj then
				local sk = Hunt.sitString(proj)
				if not st.seen[sk] then
					st.seen[sk] = true
					st.preQueue[#st.preQueue + 1] = proj
				end
			end
		end
	end
	streams[#streams + 1] = st
end

local function nextSit(st)
	if st.preIdx < #st.preQueue then
		st.preIdx = st.preIdx + 1
		return st.preQueue[st.preIdx]
	end
	if not st.stream then return nil end
	while true do
		local s = st.stream()
		if not s then st.stream = nil return nil end
		local sk = Hunt.sitString(s)
		if not st.seen[sk] then
			st.seen[sk] = true
			return s
		end
	end
end

local resultsLines = {}
local cannotLines = { "promise\tsituation\tseed\tdetail" }
local brokenLines = { "promise\tsituation\tseed\tdetail" }
local rawFails = {}
local counts = { total = 0, pass = 0, fail = 0, na = 0, cannot = 0, broken = 0, alwaysFail = 0 }
local totalCpu = 0

local function recordFail(pid, sit, seed, seen, detail, afterId)
	local fk = Hunt.findingKey(pid, seen or detail or "?")
	local g = rawFails[fk]
	if not g then
		g = {
			key = fk,
			promise = pid,
			seen = seen or detail or "?",
			detail = detail,
			count = 0,
			sample = { promise = pid, sit = Hunt.copy(sit), seed = seed, after = afterId },
		}
		rawFails[fk] = g
	end
	g.count = g.count + 1
	-- Prefer a sample with fewer non-default dials as the starting point for shrink
	local curN, newN = 0, 0
	for _ in pairs(Hunt.nonDefault(g.sample.sit)) do curN = curN + 1 end
	for _ in pairs(Hunt.nonDefault(sit)) do newN = newN + 1 end
	if newN < curN then
		g.sample = { promise = pid, sit = Hunt.copy(sit), seed = seed, after = afterId }
		g.seen = seen or detail or "?"
		g.detail = detail
	end
end

say(("b20 crew sweep: %d promises, max %d sits/promise, seed %d, budget %ds CPU / %ds wall"):format(
	#streams, o.maxPerPromise, o.seed, o.totalSeconds, o.deadlineSeconds))

while totalCpu < o.totalSeconds and os.time() < DEADLINE do
	local pick
	for _, st in ipairs(streams) do
		if not st.done and st.ran < o.maxPerPromise then
			if not pick or st.cpu < pick.cpu then pick = st end
		end
	end
	if not pick then break end
	local sit = nextSit(pick)
	if not sit then
		pick.done = true
	else
		local p = pick.p
		local sitStr = Hunt.sitString(sit)
		local seed = Hunt.caseSeed(o.seed, p.id, sitStr)
		local res = Hunt.runCase({ promise = p.id, sit = sit, seed = seed }, { always = true })
		local secs = res.secs or 0
		pick.cpu = pick.cpu + secs
		totalCpu = totalCpu + secs
		pick.ran = pick.ran + 1
		counts.total = counts.total + 1

		resultsLines[#resultsLines + 1] = ("%s\t%s\t%s\t%d\t%.3f\t%s"):format(
			res.status, p.id, sitStr, seed, secs, tsvField(res.seen or res.detail or ""))

		if res.status == "pass" then
			counts.pass = counts.pass + 1
		elseif res.status == "na" then
			counts.na = counts.na + 1
		elseif res.status == "cannot-build" then
			counts.cannot = counts.cannot + 1
			cannotLines[#cannotLines + 1] = ("%s\t%s\t%d\t%s"):format(p.id, sitStr, seed, tsvField(res.detail))
		elseif res.status == "broken-check" then
			counts.broken = counts.broken + 1
			brokenLines[#brokenLines + 1] = ("%s\t%s\t%d\t%s"):format(p.id, sitStr, seed, tsvField(res.detail))
		elseif res.status == "fail" then
			counts.fail = counts.fail + 1
			recordFail(p.id, sit, seed, res.seen, res.detail, nil)
		end

		for _, a in ipairs(res.always or {}) do
			if a.status == "fail" then
				counts.alwaysFail = counts.alwaysFail + 1
				recordFail(a.promise, sit, seed, a.seen, a.detail, p.kind == "scenario" and p.id or nil)
			elseif a.status == "broken-check" then
				counts.broken = counts.broken + 1
				brokenLines[#brokenLines + 1] = ("%s (after %s)\t%s\t%d\t%s"):format(a.promise, p.id, sitStr, seed, tsvField(a.detail))
			end
		end

		if o.verbose or res.status == "fail" or res.status == "broken-check" then
			say(("[%3d] %-12s %-42s %s%s"):format(
				counts.total, res.status, p.id, Hunt.oneLine(sitStr, 90),
				(res.seen or res.detail) and (" | " .. Hunt.oneLine(res.seen or res.detail, 140)) or ""))
		end
	end
end

-- Group, check known, and shrink unique failures
local knownMap = Hunt.knownMap(Hunt.ROOT .. "/tests/hunt/repro")
local elsewhere = Hunt.knownElsewhere()

local groups = {}
for _, g in pairs(rawFails) do groups[#groups + 1] = g end
table.sort(groups, function(a, b)
	if a.promise ~= b.promise then return a.promise < b.promise end
	return a.seen < b.seen
end)

local failureRows = { "status\tknown\tcount\tpromise\tsituation\tafter\tseed\tseen" }
local md = {
	"# Crew-rule bug-hunt sweep failures (b20)",
	"",
	("Seed: %d | Cases: %d (pass=%d, fail=%d, always_fail=%d, na=%d, cannot=%d, broken=%d) | Unique failure groups: %d | Wall: %ds"):format(
		o.seed, counts.total, counts.pass, counts.fail, counts.alwaysFail, counts.na, counts.cannot, counts.broken, #groups, os.time() - T0),
	"",
}

for idx, g in ipairs(groups) do
	local kn, how = Hunt.knownFind(knownMap, g.promise, g.seen, elsewhere)
	local knownTag = kn and ((kn.hunt or kn.id) .. " (" .. tostring(how) .. ")") or "NEW"
	local shrunkCase, shrunkRes, sRuns = g.sample, nil, 0
	if o.shrink and os.time() < DEADLINE then
		local sc, sr, nr = Hunt.shrink(g.sample, { maxRuns = o.shrinkRuns, wallDeadline = DEADLINE })
		sRuns = nr or 0
		if sc and sr then
			shrunkCase, shrunkRes = sc, sr
		end
	end
	local finalSit = Hunt.sitString(shrunkCase.sit)
	local finalSeen = (shrunkRes and shrunkRes.seen) or g.seen
	failureRows[#failureRows + 1] = ("%s\t%s\t%d\t%s\t%s\t%s\t%d\t%s"):format(
		"fail", tsvField(knownTag), g.count, g.promise, tsvField(finalSit),
		tsvField(shrunkCase.after or ""), shrunkCase.seed, tsvField(finalSeen))

	md[#md + 1] = ("## %d. `%s` [%s] (%d hit%s)"):format(idx, g.promise, knownTag, g.count, g.count == 1 and "" or "s")
	md[#md + 1] = ""
	md[#md + 1] = "- **Seen:** " .. Hunt.oneLine(finalSeen, 400)
	md[#md + 1] = "- **Shrunk situation:** `" .. finalSit .. "`" .. (shrunkCase.after and (" (after `" .. shrunkCase.after .. "`)") or "") .. ", seed `" .. tostring(shrunkCase.seed) .. "` (shrink runs: " .. tostring(sRuns) .. ")"
	md[#md + 1] = "- **Non-default table:** `" .. Hunt.serLine(Hunt.nonDefault(shrunkCase.sit)) .. "`"
	if g.detail then md[#md + 1] = "- **Detail:** " .. Hunt.oneLine(g.detail, 400) end
	md[#md + 1] = ""
end

if #groups == 0 then
	md[#md + 1] = "(no failures)"
	md[#md + 1] = ""
end

local summary = ("b20 crew sweep: cases=%d pass=%d fail=%d always_fail=%d na=%d cannot=%d broken=%d unique_groups=%d cpu=%.1fs wall=%ds"):format(
	counts.total, counts.pass, counts.fail, counts.alwaysFail, counts.na, counts.cannot, counts.broken, #groups, totalCpu, os.time() - T0)

Hunt.writeFile(o.out .. "/results.txt", table.concat(resultsLines, "\n") .. "\n")
Hunt.writeFile(o.out .. "/cannot.tsv", table.concat(cannotLines, "\n") .. "\n")
Hunt.writeFile(o.out .. "/broken.tsv", table.concat(brokenLines, "\n") .. "\n")
Hunt.writeFile(o.out .. "/failures.tsv", table.concat(failureRows, "\n") .. "\n")
Hunt.writeFile(o.out .. "/FAILURES.md", table.concat(md, "\n") .. "\n")
Hunt.writeFile(o.out .. "/summary.txt", summary .. "\n")

say(summary)
for _, g in ipairs(groups) do
	local kn = Hunt.knownFind(knownMap, g.promise, g.seen, elsewhere)
	say(("  GROUP [%s] %s (%dx): %s"):format(kn and (kn.hunt or kn.id) or "NEW", g.promise, g.count, Hunt.oneLine(g.seen, 180)))
end
os.exit(0)
