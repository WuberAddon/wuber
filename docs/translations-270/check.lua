-- docs/translations-270/check.lua
-- Validates all 9 Wuber 2.7.0 translation files in Lua 5.1:
--   1. Clean load via dofile() returning a table
--   2. Exact English key coverage (WORDS-270.md + STOWAWAYS-WORLD-270.md sec 1)
--   3. Exact placeholder order (%s, %d, %%, |cXXXXXXXX, |r, |T...|t)
--   4. Flags translations > 1.4x English UTF-8 character length

local LOCALES = { "deDE", "frFR", "esES", "esMX", "ruRU", "koKR", "zhCN", "zhTW", "ptBR" }

local EXPECTED_KEYS = {
  { key = "FLIGHT MAP", src = "WORDS-270 #1" },
  { key = "EXPLORE", src = "WORDS-270 #2" },
  { key = "%d of %d flight paths", src = "WORDS-270 #3" },
  { key = "%d to go · %d with a driver open now", src = "WORDS-270 #4" },
  { key = "%s: %d of %d. %s: open a flight map there to count it.", src = "WORDS-270 #5" },
  { key = "Fill my flight map", src = "WORDS-270 #6" },
  { key = "All %d flight paths. Nice one!", src = "WORDS-270 #7" },
  { key = "Flight map %d of %d · %d Stowaways out today", src = "WORDS-270 #8" },
  { key = "Open any flight map and Wuber starts counting", src = "WORDS-270 #9" },
  { key = "Explore", src = "WORDS-270 #10" },
  { key = "Flight map", src = "WORDS-270 #11" },
  { key = "%s: counted", src = "WORDS-270 #12" },
  { key = "%s: not counted yet", src = "WORDS-270 #13" },
  { key = "Driver open now", src = "WORDS-270 #14" },
  { key = "No driver right now", src = "WORDS-270 #15" },
  { key = "%s, %d yards away", src = "WORDS-270 #16" },
  { key = "From %s, your nearest flight path: a ride of at least %d min", src = "WORDS-270 #17" },
  { key = "Nobody summons there right now", src = "WORDS-270 #18" },
  { key = "Get me there", src = "WORDS-270 #19" },
  { key = "Pin a bounty", src = "WORDS-270 #20" },
  { key = "Wuber counts your flight paths when you open a flight map. Nothing is sent.", src = "WORDS-270 #21" },
  { key = "Got one of these already? Open the flight map there and it's ticked off.", src = "WORDS-270 #22" },
  { key = "%s: a flight path and %s, %s. One trip, two wins.", src = "WORDS-270 #23" },
  { key = "On your own", src = "WORDS-270 #24" },
  { key = "Fly to %s: about %s", src = "WORDS-270 #25" },
  { key = "Then ride: at least %s", src = "WORDS-270 #26" },
  { key = "In all: at least %s", src = "WORDS-270 #27" },
  { key = "By summon", src = "WORDS-270 #28" },
  { key = "Usually about %s once your driver is ready", src = "WORDS-270 #29" },
  { key = "Saves at least %s", src = "WORDS-270 #30" },
  { key = "Worth at least %s of your time", src = "WORDS-270 #31" },
  { key = "At most %s for each minute saved", src = "WORDS-270 #32" },
  { key = "Worth it at your rate", src = "WORDS-270 #33" },
  { key = "Costs more than the time it saves, at your rate", src = "WORDS-270 #34" },
  { key = "Your time: %s an hour. Change it in Settings.", src = "WORDS-270 #35" },
  { key = "Your time: %s an hour to start with. Set \"My time is worth\" in Settings.", src = "WORDS-270 #36" },
  { key = "Next time, fly here: about %s from %s.", src = "WORDS-270 #37" },
  { key = "\"About\" times are worked out from the flight paths, not timed. Rides are a straight line at mount speed: the real road is longer.", src = "WORDS-270 #38" },
  { key = "On your own: fly to %s, about %s, then ride at least %s.", src = "WORDS-270 #39" },
  { key = "By summon: %s, usually about %s.", src = "WORDS-270 #40" },
  { key = "My time is worth", src = "WORDS-270 #41" },
  { key = "What an hour of your time is worth, in gold. Wuber uses it to tell you if a fare is worth it, before you book. It's your number: set it how you like.", src = "WORDS-270 #42" },
  { key = "Flight map card", src = "WORDS-270 #43" },
  { key = "Shows the flight paths you're missing and who can summon you there. Nothing is sent.", src = "WORDS-270 #44" },
  { key = "Stowaways", src = "WORDS-270 #45" },
  { key = "Little portal creatures to pick up around the world, in new spots every day. Nothing is sent.", src = "WORDS-270 #46" },
  { key = "Easy pickups", src = "WORDS-270 #47" },
  { key = "Easier games, every time. You can still pick up every Stowaway.", src = "WORDS-270 #48" },
  { key = "STOWAWAYS", src = "WORDS-270 #49" },
  { key = "%d Stowaways out today", src = "WORDS-270 #50" },
  { key = "Rare: %s, %s to %s", src = "WORDS-270 #51" },
  { key = "A Stowaway is here!", src = "WORDS-270 #53" },
  { key = "Pick it up", src = "WORDS-270 #54" },
  { key = "Signal: %d of 5", src = "WORDS-270 #55" },
  { key = "Anywhere in %s", src = "WORDS-270 #56" },
  { key = "Picked up here today", src = "WORDS-270 #57" },
  { key = "Step outside to look", src = "WORDS-270 #58" },
  { key = "Land first", src = "WORDS-270 #59" },
  { key = "On another continent", src = "WORDS-270 #60" },
  { key = "Finding you...", src = "WORDS-270 #61" },
  { key = "Not in combat.", src = "WORDS-270 #62" },
  { key = "Back on your feet first", src = "WORDS-270 #63" },
  { key = "Common", src = "WORDS-270 #64" },
  { key = "Uncommon", src = "WORDS-270 #65" },
  { key = "Rare", src = "WORDS-270 #66" },
  { key = "Wait. There's another one!", src = "WORDS-270 #67" },
  { key = "Give it a lift", src = "WORDS-270 #68" },
  { key = "Hold the mouse button to lift the pad. Keep it under %s.", src = "WORDS-270 #69" },
  { key = "Repeat the address", src = "WORDS-270 #70" },
  { key = "Watch the runes, then click them in the same order.", src = "WORDS-270 #71" },
  { key = "Nice one!", src = "WORDS-270 #72" },
  { key = "Perfect!", src = "WORDS-270 #73" },
  { key = "Not quite", src = "WORDS-270 #74" },
  { key = "It giggles. Let's make it easier.", src = "WORDS-270 #75" },
  { key = "Paused: you're in combat", src = "WORDS-270 #76" },
  { key = "Click to carry on", src = "WORDS-270 #77" },
  { key = "Picked up!", src = "WORDS-270 #78" },
  { key = "Clean pickup", src = "WORDS-270 #79" },
  { key = "Best time: %s", src = "WORDS-270 #80" },
  { key = "%s joined your Passenger list", src = "WORDS-270 #81" },
  { key = "Passenger list", src = "WORDS-270 #82" },
  { key = "%d of %d picked up", src = "WORDS-270 #83" },
  { key = "x%d", src = "WORDS-270 #84" },
  { key = "First picked up: %s, %s", src = "WORDS-270 #85" },
  { key = "Still out there", src = "WORDS-270 #86" },
  { key = "Likes thunderstorms. Out all day.", src = "WORDS-270 #87" },
  { key = "Waits where the roads meet.", src = "WORDS-270 #88" },
  { key = "Knows a quicker way. Always.", src = "WORDS-270 #89" },
  { key = "Has a map. Has opinions.", src = "WORDS-270 #90" },
  { key = "Goes round and round the hills.", src = "WORDS-270 #91" },
  { key = "Never takes the straight road.", src = "WORDS-270 #92" },
  { key = "Naps wherever it lands.", src = "WORDS-270 #93" },
  { key = "Only out when it should be asleep.", src = "WORDS-270 #94" },
  { key = "\"Did someone order a spark?\"", src = "WORDS-270 #95" },
  { key = "\"Going my way?\"", src = "WORDS-270 #96" },
  { key = "\"Trust me, it's faster.\"", src = "WORDS-270 #97" },
  { key = "\"You missed the turn.\"", src = "WORDS-270 #98" },
  { key = "\"Wheee! Again!\"", src = "WORDS-270 #99" },
  { key = "\"Scenic route it is.\"", src = "WORDS-270 #100" },
  { key = "\"Five more minutes.\"", src = "WORDS-270 #101" },
  { key = "\"What day is it?\"", src = "WORDS-270 #102" },
  { key = "Know where you're going? Type /wuber tanaris or /ride booty bay.", src = "WORDS-270 #103" },
  { key = "What's new in Wuber 2.7", src = "WORDS-270 #105" },
  { key = "Explore: see the flight paths you're missing, who can summon you there, and whether the fare is worth your time.", src = "WORDS-270 #106" },
  { key = "Stowaways: little portal creatures turn up around the world each day. Find one, win its game, add it to your Passenger list.", src = "WORDS-270 #107" },
  { key = "Exit the game completely and start it again once: this update adds new files.", src = "WORDS-270 #108" },
  { key = "Fly to %s: %s", src = "WORDS-270 #25 timed twin" },
  { key = "Flight map %d of %d · 1 Stowaway out today", src = "WORDS-270 #8 singular" },
  { key = "1 Stowaway out today", src = "WORDS-270 #50 singular" },
  { key = "Find a summon", src = "WORDS-270 #19 approved-14Dec" },
  { key = "Daily creatures to pick up at places around the world. Nothing is sent to anyone.", src = "WORDS-270 #46 approved-14Dec" },
  { key = "Easier games, always. You can still earn every creature.", src = "WORDS-270 #48 approved-14Dec" },
  { key = "Already picked up here today", src = "WORDS-270 #57 approved-14Dec" },
  { key = "Other continent", src = "WORDS-270 #60 approved-14Dec" },
  { key = "Not in a fight", src = "WORDS-270 #62 approved-14Dec" },
  { key = "Wait. There is another one.", src = "WORDS-270 #67 approved-14Dec" },
  { key = "Hold the mouse button to raise the pad. Keep it under %s.", src = "WORDS-270 #69 approved-14Dec" },
  { key = "Hit!", src = "WORDS-270 #72 approved-14Dec" },
  { key = "Missed", src = "WORDS-270 #74 approved-14Dec" },
  { key = "Paused: you are in a fight", src = "WORDS-270 #76 approved-14Dec" },
  { key = "Not picked up yet", src = "WORDS-270 #86 approved-14Dec" },
  { key = "\"Wheee. Again!\"", src = "WORDS-270 #99 approved-14Dec" },
  { key = "Fell out of a summon in a thunderstorm and kept the spark.", src = "STOWAWAYS-WORLD-270 Fizzle bio" },
  { key = "\"Zap! Going up!\"", src = "STOWAWAYS-WORLD-270 Fizzle picked up #1" },
  { key = "\"Ooh, do that again!\"", src = "STOWAWAYS-WORLD-270 Fizzle picked up #2" },
  { key = "\"Too quick for you!\"", src = "STOWAWAYS-WORLD-270 Fizzle miss #1" },
  { key = "\"Whoops. Static.\"", src = "STOWAWAYS-WORLD-270 Fizzle miss #2" },
  { key = "Has had its thumb out since the very first summon. Not fussy where to.", src = "STOWAWAYS-WORLD-270 Hitch bio" },
  { key = "\"A lift! Knew you'd stop.\"", src = "STOWAWAYS-WORLD-270 Hitch picked up #1" },
  { key = "\"Thumbs up! Let's go.\"", src = "STOWAWAYS-WORLD-270 Hitch picked up #2" },
  { key = "\"No rush. I can wait.\"", src = "STOWAWAYS-WORLD-270 Hitch miss #1" },
  { key = "\"Next one, maybe.\"", src = "STOWAWAYS-WORLD-270 Hitch miss #2" },
  { key = "Knows a quicker way to everywhere. Has never once timed it.", src = "STOWAWAYS-WORLD-270 Shortcut bio" },
  { key = "\"Correct. I'm impressed.\"", src = "STOWAWAYS-WORLD-270 Shortcut picked up #1" },
  { key = "\"See? Quicker than walking.\"", src = "STOWAWAYS-WORLD-270 Shortcut picked up #2" },
  { key = "\"Not that one. Think.\"", src = "STOWAWAYS-WORLD-270 Shortcut miss #1" },
  { key = "\"Wrong turn. I'd know.\"", src = "STOWAWAYS-WORLD-270 Shortcut miss #2" },
  { key = "Holds the map upside down and still tells you where to turn.", src = "STOWAWAYS-WORLD-270 Backseat bio" },
  { key = "\"Finally, someone who listens!\"", src = "STOWAWAYS-WORLD-270 Backseat picked up #1" },
  { key = "\"Left, left, right. Perfect.\"", src = "STOWAWAYS-WORLD-270 Backseat picked up #2" },
  { key = "\"No, no. The OTHER one.\"", src = "STOWAWAYS-WORLD-270 Backseat miss #1" },
  { key = "\"I did say second rune.\"", src = "STOWAWAYS-WORLD-270 Backseat miss #2" },
  { key = "Took a roundabout once and never looked for the way off.", src = "STOWAWAYS-WORLD-270 Roundabout bio" },
  { key = "\"Wheee! Up we go!\"", src = "STOWAWAYS-WORLD-270 Roundabout picked up #1" },
  { key = "\"Round and up! Again?\"", src = "STOWAWAYS-WORLD-270 Roundabout picked up #2" },
  { key = "\"Whoops! Round again!\"", src = "STOWAWAYS-WORLD-270 Roundabout miss #1" },
  { key = "\"Dizzy? Me too!\"", src = "STOWAWAYS-WORLD-270 Roundabout miss #2" },
  { key = "Wears a cone so it can close any road it likes. Usually the short one.", src = "STOWAWAYS-WORLD-270 Detour bio" },
  { key = "\"Oh! The long way worked.\"", src = "STOWAWAYS-WORLD-270 Detour picked up #1" },
  { key = "\"Lovely route. Shall we?\"", src = "STOWAWAYS-WORLD-270 Detour picked up #2" },
  { key = "\"Hmm. Road closed. Again?\"", src = "STOWAWAYS-WORLD-270 Detour miss #1" },
  { key = "\"Wrong turning. Nice view, though.\"", src = "STOWAWAYS-WORLD-270 Detour miss #2" },
  { key = "Missed its connection long ago and got comfy instead.", src = "STOWAWAYS-WORLD-270 Layover bio" },
  { key = "\"Mmm. Carry me.\"", src = "STOWAWAYS-WORLD-270 Layover picked up #1" },
  { key = "\"Wake me when we land.\"", src = "STOWAWAYS-WORLD-270 Layover picked up #2" },
  { key = "\"Zzz... huh? Again?\"", src = "STOWAWAYS-WORLD-270 Layover miss #1" },
  { key = "\"Too bumpy. Gently...\"", src = "STOWAWAYS-WORLD-270 Layover miss #2" },
  { key = "Came from somewhere it was already tomorrow. Hasn't slept since.", src = "STOWAWAYS-WORLD-270 Jetlag bio" },
  { key = "\"Is it morning? Let's go!\"", src = "STOWAWAYS-WORLD-270 Jetlag picked up #1" },
  { key = "\"At last. I was wide awake.\"", src = "STOWAWAYS-WORLD-270 Jetlag picked up #2" },
  { key = "\"No... or was that yesterday?\"", src = "STOWAWAYS-WORLD-270 Jetlag miss #1" },
  { key = "\"Too early. Or too late.\"", src = "STOWAWAYS-WORLD-270 Jetlag miss #2" },
}

local RU_EXTRA_KEYS = {
  { key = "plural few: Flight map %d of %d · %d Stowaways out today", src = "WORDS-270 #8 ruRU 2-4" },
  { key = "plural few: %d Stowaways out today", src = "WORDS-270 #50 ruRU 2-4" },
}

local function utf8_len(s)
  local n = 0
  for i = 1, #s do
    local b = string.byte(s, i)
    if b < 128 or b >= 192 then
      n = n + 1
    end
  end
  return n
end

local function extract_tokens(s)
  local tokens = {}
  local i = 1
  local len = #s
  while i <= len do
    local ch = string.sub(s, i, i)
    if ch == "%" then
      local nxt = string.sub(s, i + 1, i + 1)
      if nxt == "s" or nxt == "d" or nxt == "%" then
        tokens[#tokens + 1] = "%" .. nxt
        i = i + 2
      else
        i = i + 1
      end
    elseif ch == "|" then
      local nxt = string.sub(s, i + 1, i + 1)
      if nxt == "c" then
        tokens[#tokens + 1] = string.sub(s, i, i + 9)
        i = i + 10
      elseif nxt == "r" then
        tokens[#tokens + 1] = "|r"
        i = i + 2
      elseif nxt == "T" then
        local e = string.find(s, "|t", i + 2, true)
        if e then
          tokens[#tokens + 1] = string.sub(s, i, e + 1)
          i = e + 2
        else
          tokens[#tokens + 1] = "|T"
          i = i + 2
        end
      else
        i = i + 1
      end
    else
      i = i + 1
    end
  end
  return tokens
end

local function tokens_equal(a, b)
  if #a ~= #b then return false end
  for i = 1, #a do
    if a[i] ~= b[i] then return false end
  end
  return true
end

local function script_dir()
  local info = debug.getinfo(1, "S")
  local src = info and info.source or ""
  if string.sub(src, 1, 1) == "@" then
    src = string.sub(src, 2)
  end
  local dir = string.match(src, "^(.*)[/\\][^/\\]+$")
  return dir or "."
end

local base_dir = script_dir()
local errors = 0
local total_checked = 0
local total_long = 0
local long_by_locale = {}

for _, loc in ipairs(LOCALES) do
  local path = base_dir .. "/" .. loc .. ".lua"
  local ok, tbl = pcall(dofile, path)
  if not ok or type(tbl) ~= "table" then
    print(string.format("FAIL [%s]: could not load %s (%s)", loc, path, tostring(tbl)))
    errors = errors + 1
  else
    local expected_map = {}
    local list = {}
    for _, item in ipairs(EXPECTED_KEYS) do
      list[#list + 1] = item
      expected_map[item.key] = true
    end
    if loc == "ruRU" then
      for _, item in ipairs(RU_EXTRA_KEYS) do
        list[#list + 1] = item
        expected_map[item.key] = true
      end
    end

    local loc_errors = 0
    local loc_long = {}

    for _, item in ipairs(list) do
      local k = item.key
      local v = tbl[k]
      if type(v) ~= "string" or #v == 0 then
        print(string.format("FAIL [%s]: missing or empty key (%s): %q", loc, item.src, k))
        loc_errors = loc_errors + 1
      else
        total_checked = total_checked + 1
        local en_tok = extract_tokens(k)
        local tr_tok = extract_tokens(v)
        if not tokens_equal(en_tok, tr_tok) then
          print(string.format(
            "FAIL [%s]: placeholder mismatch (%s): %q -> %q (expected [%s], got [%s])",
            loc, item.src, k, v, table.concat(en_tok, ","), table.concat(tr_tok, ",")
          ))
          loc_errors = loc_errors + 1
        end
        local en_base = k
        if string.sub(en_base, 1, 12) == "plural few: " then
          en_base = string.sub(en_base, 13)
        end
        local en_len = utf8_len(en_base)
        local tr_len = utf8_len(v)
        local ratio = tr_len / en_len
        if ratio > 1.4 then
          total_long = total_long + 1
          loc_long[#loc_long + 1] = {
            src = item.src,
            key = k,
            val = v,
            en_len = en_len,
            tr_len = tr_len,
            ratio = ratio,
          }
        end
      end
    end

    -- Check for unexpected extra keys
    for k, _ in pairs(tbl) do
      if not expected_map[k] then
        print(string.format("FAIL [%s]: unexpected extra key: %q", loc, tostring(k)))
        loc_errors = loc_errors + 1
      end
    end

    -- Verify every >1.4x entry has a -- LEN>1.4x comment in the file
    if #loc_long > 0 then
      local fh = io.open(path, "r")
      local raw = fh and fh:read("*a") or ""
      if fh then fh:close() end
      local tagged = {}
      for line in string.gmatch(raw, "[^\r\n]+") do
        if string.find(line, "LEN>1.4x", 1, true) then
          local lk = string.match(line, '^%s*%["(.-)"%]%s*=')
          if lk then
            lk = string.gsub(lk, '\\"', '"')
            lk = string.gsub(lk, "\\\\", "\\")
            tagged[lk] = true
          end
        end
      end
      for _, entry in ipairs(loc_long) do
        if not tagged[entry.key] then
          print(string.format("FAIL [%s]: >1.4x translation missing '-- LEN>1.4x' comment: %q (%.2fx)", loc, entry.key, entry.ratio))
          loc_errors = loc_errors + 1
        end
      end
    end

    long_by_locale[loc] = loc_long
    errors = errors + loc_errors
    print(string.format("OK   [%s]: %d keys verified, %d errors, %d entries >1.4x",
      loc, #list, loc_errors, #loc_long))
  end
end

print("")
print(string.format("SUMMARY: %d locales, %d total entries checked, %d errors, %d entries >1.4x",
  #LOCALES, total_checked, errors, total_long))

if total_long > 0 then
  print("")
  print("ENTRIES >1.4x (UTF-8 char length vs English):")
  for _, loc in ipairs(LOCALES) do
    local list = long_by_locale[loc] or {}
    if #list > 0 then
      print(string.format("  [%s] (%d):", loc, #list))
      for _, e in ipairs(list) do
        print(string.format("    - %.2fx (%d/%d) [%s] %q => %q", e.ratio, e.tr_len, e.en_len, e.src, e.key, e.val))
      end
    end
  end
end

if errors > 0 then
  os.exit(1)
end

