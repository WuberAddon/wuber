-- tools/quick-plan.lua: splits the whole test parts tools/quick-check.sh picked into chunks that each finish well inside the
-- per-chunk time limit (they were dealt round robin by name, and a change to the network files put more than 600 s into one).
--
--   lua5.1 tools/quick-plan.lua --list=<file> --parts=<a,b,...> --out=<dir> --target=<s> --jobs=<n> [--times=<test-times.txt>]
--
-- --list holds the lines "PART<tab><part><tab><test name>" of tests/run.lua run with WUBER_LIST_PARTS=1. Times come from
-- --times ("seconds<tab>name"); a test with no time there counts as slow (SLOW seconds), so does a part with no listed test.
-- Every part given by --parts is planned; every listed test lands in exactly one chunk. Whole parts are packed together; a
-- part that alone is over --target is split by test into chunks of its own (names in <dir>/pnames-<i>.txt, for --names=).
-- WUBER_QUICK_PART=<k>/<n> (the hosted quick-changed job of a release pull request, .github/workflows/ci.yml): the same plan in
-- smaller chunks, dealt onto n runners, and only runner k's chunks are printed. Every runner makes the same plan from the same
-- tree, so each test is in exactly one share. Unset or 1/1: one runner, the whole plan. A share with no chunk prints nothing,
-- and quick-check.sh then runs every part there (too much, never too little). The share's size goes to stderr, into the log.
-- Prints one line a chunk, longest first: "pchunk<tab>i<tab>estimate<tab>tests<tab>parts<tab>names file or -".
local SLOW = 20 -- s: about the 99th percentile of the recorded times

local opt = {}
for _, a in ipairs(arg or {}) do
	local k, v = a:match("^%-%-(%a+)=(.*)$")
	if k then opt[k] = v end
end
local target, jobs = tonumber(opt.target) or 300, tonumber(opt.jobs) or 2
assert(opt.parts and opt.out, "quick-plan: --parts= and --out= are needed")

local share, shares = 1, 1
local qp = os.getenv("WUBER_QUICK_PART") or ""
if qp ~= "" then
	share, shares = qp:match("^(%d+)/(%d+)$")
	share, shares = tonumber(share), tonumber(shares)
	assert(share and share >= 1 and share <= shares, "quick-plan: WUBER_QUICK_PART must be k/n with k from 1 to n: " .. qp)
end

local function lines(path)
	local f = path and io.open(path, "rb")
	if not f then return function() end end
	local text = f:read("*a")
	f:close()
	return text:gmatch("[^\r\n]+")
end
local times = {}
for line in lines(opt.times) do
	local t, n = line:match("^([%d%.]+)\t(.*)$")
	if t then times[n] = tonumber(t) end
end

local parts, order = {}, {}
for p in opt.parts:gmatch("[^,]+") do
	if not parts[p] then
		parts[p] = { name = p, tests = {}, seen = {}, t = 0 }
		order[#order + 1] = parts[p]
	end
end
for line in lines(opt.list) do
	local p, n = line:match("^PART\t([^\t]*)\t(.*)$")
	local part = p and parts[p]
	if part and not part.seen[n] then
		part.seen[n] = true
		part.tests[#part.tests + 1] = { n = n, t = times[n] or SLOW }
		part.t = part.t + (times[n] or SLOW)
	end
end

local function longest(a, b) if a.t ~= b.t then return a.t > b.t end return a.name < b.name end

-- items (longest first) dealt onto the lightest of k bins
local function deal(items, k)
	local bins = {}
	for i = 1, k do bins[i] = { t = 0, items = {} } end
	for _, it in ipairs(items) do
		local best = bins[1]
		for i = 2, k do if bins[i].t < best.t then best = bins[i] end end
		best.t = best.t + it.t
		best.items[#best.items + 1] = it
	end
	return bins
end
-- at least min bins (when there are enough items) and as many more as it takes for none with two or more items to pass target
local function pack(items, min)
	if #items == 0 then return {} end
	local total = 0
	for _, it in ipairs(items) do total = total + it.t end
	table.sort(items, longest)
	local k = math.min(#items, math.max(min, math.ceil(total / target), 1))
	while true do
		local bins, over = deal(items, k), false
		for _, b in ipairs(bins) do if b.t > target and #b.items > 1 then over = true end end
		if not over or k >= #items then return bins end
		k = k + 1
	end
end

for _, part in ipairs(order) do if #part.tests == 0 then part.t = SLOW end end
if shares > 1 then
	-- about three chunks a process slot of all the runners together, so the shares come out even and no slot waits for one long chunk
	local total = 0
	for _, part in ipairs(order) do total = total + part.t end
	target = math.min(target, math.max(20, total / (shares * jobs * 3)))
end
local chunks, whole = {}, {}
for _, part in ipairs(order) do
	if part.t > target and #part.tests > 1 then
		local tests = {}
		for i, x in ipairs(part.tests) do tests[i] = { name = x.n, t = x.t } end
		for _, b in ipairs(pack(tests, 1)) do
			local names = {}
			for i, x in ipairs(b.items) do names[i] = x.name end
			chunks[#chunks + 1] = { t = b.t, n = #names, parts = part.name, names = names }
		end
	else whole[#whole + 1] = part end
end
for _, b in ipairs(pack(whole, jobs)) do
	local names, n = {}, 0
	for i, p in ipairs(b.items) do names[i] = p.name n = n + #p.tests end
	chunks[#chunks + 1] = { t = b.t, n = n, parts = table.concat(names, ",") }
end
table.sort(chunks, function(a, b) if a.t ~= b.t then return a.t > b.t end return a.parts < b.parts end)
if shares > 1 then
	local all, n, mine, t = #chunks, 0, 0, 0
	for _, c in ipairs(chunks) do n = n + c.n end
	for i, c in ipairs(chunks) do c.name = ("%06d"):format(i) end
	chunks = deal(chunks, shares)[share].items
	for _, c in ipairs(chunks) do mine, t = mine + c.n, t + c.t end
	io.stderr:write(("quick-plan: part %d of %d: %d of %d chunks, %d of %d tests, about %d s of recorded time\n"):format(
		share, shares, #chunks, all, mine, n, math.ceil(t)))
end
for i, c in ipairs(chunks) do
	local nf = "-"
	if c.names then
		nf = opt.out .. "/pnames-" .. i .. ".txt"
		local f = assert(io.open(nf, "wb"))
		f:write(table.concat(c.names, "\n"), "\n")
		f:close()
	end
	io.write(("pchunk\t%d\t%d\t%d\t%s\t%s\n"):format(i, math.ceil(c.t), c.n, c.parts, nf))
end
