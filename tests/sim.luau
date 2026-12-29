-- Fake game for immersive_shop_hours.luau. Built into one file by tests/build.py.
local OK, BAD = 0, 0
local NOW, STEP = 0, 0
local function check(c, what) if c then OK += 1 else BAD += 1 print("BAD  " .. what) end end
local G, LOG, TICK, UNLOAD, HOT, KEEP
local function door(id, x, y, z, o)
	local d = { id = id, x = x, y = y, z = z, flags = 0x01036000, ratio = 0, loaded = true, sticky = false, nolock = false }
	for k, v in o or {} do d[k] = v end
	G.doors[id] = d
	table.insert(G.order, id)
	return d
end
local function game() G = { doors = {}, order = {}, h = 12, m = 0, x = 0, y = 0, z = 0, room = 0, stars = 0, mission = false, calls = 0, walks = 0, asks = 0, hides = {}, vols = {}, blocks = {}, peds = {}, snaps = 0, gone = {}, next = 1 } REPLY = nil near_ids = {} LOG = {} HOT = nil end
local function locked(d) return bit32.band(d.flags, 1) == 1 end
local NAT = {
	["OBJECT::_REQUEST_SET_DOOR_FLAGS"] = function(id, on, mask, value) G.asks += 1 local d = G.doors[id] assert(on == true and mask == 1)
		if d.nolock or (d.farstuck and not d.loaded) then return end d.flags = bit32.band(d.flags, 0xFFFFFFFE) + value end,
	["OBJECT::_SET_DOOR_OPEN_RATIO"] = function(id, r) local d = G.doors[id] if not locked(d) and not d.sticky then d.ratio = r end end,
	["PLAYER::PLAYER_PED_ID"] = function() return "me" end,
	["ENTITY::GET_ENTITY_COORDS"] = function(h) if h ~= "me" then local p = G.peds[h] return p.x, p.y, p.z end return G.x, G.y, G.z end,
	["CLOCK::GET_CLOCK_HOURS"] = function() return G.h end,
	["CLOCK::GET_CLOCK_MINUTES"] = function() return G.m end,
	["VISE::_IS_MISSION_ACTIVE"] = function() return G.mission end,
	["PLAYER::GET_PLAYER_WANTED_LEVEL"] = function() return G.stars end,
	["INTERIOR::GET_INTERIOR_FROM_ENTITY"] = function(h) if h == "me" then return G.room end return G.peds[h].room end,
	["ENTITY::CREATE_MODEL_HIDE"] = function(x, y, z, r, m, a, b) assert(a == true and b == false and r > 0) local k = ("%s %.2f %.2f %.2f %.2f"):format(m, x, y, z, r) assert(not G.hides[k], "hidden twice") G.hides[k] = { x = x, y = y, z = z, r = r } end,
	["ENTITY::REMOVE_MODEL_HIDE"] = function(x, y, z, r, m, a) assert(a == false) local k = ("%s %.2f %.2f %.2f %.2f"):format(m, x, y, z, r) assert(G.hides[k], "not hidden") G.hides[k] = nil end,
	["VOLUME::_CREATE_VOLUME_BY_HASH"] = function(h, x, y, z, _, _, _, a, b, c) assert(h == 3862564209 and a > 0 and c > 0) G.next += 1 G.vols[G.next] = { x = x, y = y, r = a / 2 } return G.next end,
	["VOLUME::DELETE_VOLUME"] = function(v) assert(G.vols[v]) for _, b in G.blocks do assert(b ~= v, "volume deleted before its block") end G.vols[v] = nil end,
	["PED::_CLEAR_GENERATED_SCENARIOS_IN_VOLUME"] = function(v) assert(G.vols[v]) G.next += 1 G.blocks[G.next] = v return G.next end,
	["PED::REMOVE_SCENARIO_BLOCKING_AREA"] = function(b) assert(G.blocks[b]) G.blocks[b] = nil end,
	["VISE::_POOL_SNAPSHOT"] = function() G.snaps += 1 G.list = { "me" } for h in G.peds do table.insert(G.list, h) end return #G.list end,
	["VISE::_POOL_SNAPSHOT_AT"] = function(_, i) return G.list[i + 1] end,
	["PED::IS_PED_HUMAN"] = function(h) return G.peds[h].human end, ["PED::IS_PED_A_PLAYER"] = function(h) return G.peds[h].player end,
	["PED::IS_PED_DEAD_OR_DYING"] = function(h) return G.peds[h].dead end, ["PED::IS_PED_IN_GROUP"] = function(h) return G.peds[h].group end,
	["ENTITY::IS_ENTITY_ON_SCREEN"] = function(h) return G.peds[h].screen end, ["ENTITY::IS_ENTITY_OCCLUDED"] = function(h) return G.peds[h].behind end,
	["ENTITY::IS_ENTITY_A_MISSION_ENTITY"] = function(h) return G.peds[h].script end, ["ENTITY::GET_ENTITY_POPULATION_TYPE"] = function() return 6 end,
	["ENTITY::SET_ENTITY_VISIBLE"] = function(h, v) G.peds[h].seen = v end, ["AUDIO::STOP_PED_SPEAKING"] = function(h, v) G.peds[h].quiet = v end,
	["ENTITY::SET_ENTITY_AS_MISSION_ENTITY"] = function(h) G.peds[h].taken = true end,
	["PED::DELETE_PED"] = function(b) local h = buffer.readstring(b, 0, 16) assert(G.peds[h].taken) G.peds[h] = nil G.gone[h] = true end,
}

local HELPER, LISTEN, REPLY = true, nil, nil
local near_ids = {}
local function helper(text)
	if not HELPER then return end
	local f = string.split(text, " ") local x, y, r = tonumber(f[2]), tonumber(f[3]), tonumber(f[5]) local out = {}
	G.calls += 1 if f[1] == "1" then G.walks += 1 near_ids = {} for _, i in G.order do local d = G.doors[i] if d.loaded and math.sqrt((d.x - x) ^ 2 + (d.y - y) ^ 2) <= r then table.insert(near_ids, i) end end end
	local function tell(i) local d = G.doors[i] if d then table.insert(out, ("%s %d %.3f %d %.2f %.2f %.2f"):format(i, d.flags, d.ratio, if d.loaded then 1 else 0, if d.loaded then d.x else 0, if d.loaded then d.y else 0, if d.loaded then d.z else 0)) end end
	for k = 6, #f do tell(f[k]) end for _, i in near_ids do tell(i) end
	REPLY = { ok = true, walk = tonumber(f[1]), n = #G.order, us = STEP * 1e6, d = out }
end
local function person(name, x, y, z, o) local h = name .. string.rep("_", 16 - #name) local p = { x = x, y = y, z = z, room = 5, human = true, player = false, dead = false, group = false, screen = false, behind = false, script = false, seen = true, quiet = false } for k, v in o or {} do p[k] = v end G.peds[h] = p return h end
local function lit(x, y, z) for _, h in G.hides do if math.sqrt((h.x - x) ^ 2 + (h.y - y) ^ 2 + (h.z - z) ^ 2) <= h.r then return false end end return true end
local NOBODY = false
local vise = { mm3_64 = function(n) return n end, events = { on = function(n, f) assert(n == "immersive_shop_hours.doors") LISTEN = f end, emit = function(n, t) assert(n == "immersive_shop_hours.look" and #t < 4096) helper(t) end }, time = { clock = function() return NOW end }, log = function(t) table.insert(LOG, t) end,
	hot = { take = function() local h = HOT HOT = nil return h end, keep = function(f) KEEP = f end },
	on_tick = function(f) TICK = f end, on_unload = function(f) UNLOAD = f end,
	native = { available = function() return true end, handle_valid = function(h) return (h == "me" and not NOBODY) or G.peds[h] ~= nil end,
		resolve = function(n) return NAT[n] and n or nil end,
		call = function(n, sig, ...) return (NAT[n] or error("unknown native " .. n))(...) end } }
local PLACES = { { "clothes", 0, 0, 0, "Dress" }, { "gas", 200, 0, 0, "Pump" }, { "food", 212, 0, 0, "Pump Cafe" }, { "clothes", 400, 0, 0, "Tee" },
	{ "bar", 408, 0, 0, "Pub" }, { "keep", 600, 0, 0, "Home" }, { "clothes", 606, 0, 0, "Under Home" }, { "clothes", 5000, 0, 0, "Far" } }
local SET, HABITS, TWEAK
local function load_mod() SET = SETTINGS_SRC() SET.own_habits = HABITS == true if TWEAK then TWEAK(SET) end LOAD(vise, function(n) return n == "immersive_shop_hours_places" and PLACES or SET end) end
local function wait(s) for _ = 1, math.floor(s * 30) do if REPLY then local r = REPLY REPLY = nil LISTEN(r) end TICK(1 / 30) end end
local function said(t) for _, l in LOG do if string.find(l, t, 1, true) then return true end end return false end
local function clock(h, m) G.h, G.m = h, m or 0 end
local D = "0x%016X"
local function id(n) return D:format(n) end

-- 1 closing, opening, only ours
game() local a = door(id(1), 5, 3, 0) local was = door(id(2), 4, 0, 0, { flags = 0x01001FC3 }) local hard = door(id(3), 3, 0, 0, { flags = 0x01000001 })
local up = door(id(4), 2, 0, 6) local away = door(id(5), 30, 0, 0) G.x = 50
load_mod() wait(5) check(not locked(a), "open by day") check(G.calls == 0, "the helper is not asked while all is open")
clock(20, 59) wait(5) check(not locked(a), "open at 20:59")
clock(21) wait(5) check(locked(a), "locked at 21:00") check(not locked(up), "other floor left") check(not locked(away), "door out of range left")
clock(3) wait(3) check(locked(a), "still locked at 3") clock(9, 59) wait(3) check(locked(a), "still locked 9:59")
clock(10) wait(3) check(not locked(a), "unlocked at 10") check(was.flags == 0x01001FC3 and hard.flags == 0x01000001, "locked doors keep their flags")
check(a.flags == 0x01036000, "flags as before")
-- 2 mission
clock(23) wait(5) check(locked(a), "locked again") G.mission = true wait(2) check(not locked(a), "mission unlocks") wait(5) check(not locked(a), "stays in mission")
G.mission = false wait(3) check(locked(a), "locks after the mission")
-- 3 inside at closing
clock(12) wait(3) G.x, G.room = 1, 77 clock(22) wait(10) check(not locked(a), "not locked while inside") G.room, G.x = 0, 6 G.y = 3 wait(3) check(not locked(a), "not while in the doorway")
G.x = 20 wait(3) check(locked(a), "locks after she left") G.x, G.room = 1, 77 wait(2) check(not locked(a), "unlocks if she is inside anyhow")
G.room, G.x = 0, 50 wait(3) check(locked(a), "locks again")
-- 4 kicked in
a.flags = 0x01036000 wait(5) check(not locked(a), "kicked in: left") check(said("opened by someone else"), "logged")
clock(12) wait(3) clock(22) wait(3) check(locked(a), "locks the next night")
-- 5 wanted
clock(12) wait(3) G.stars = 2 clock(22) wait(5) check(not locked(a), "no new locks while wanted") G.stars = 0 wait(3) check(locked(a), "locks after")
G.stars = 3 wait(3) check(locked(a), "old locks stay while wanted") G.stars = 0
-- 6 reload keeps ours, removal lets go
HOT = KEEP() local old = UNLOAD load_mod() old("reload") wait(3) check(locked(a), "locked over a reload") clock(12) wait(3) check(not locked(a), "and opened by the new version")
clock(22) wait(3) check(locked(a), "locked") UNLOAD("removed") check(not locked(a), "removal unlocks")
-- 7 driving off; the far unlock isn't taken until loaded again
game() a = door(id(1), 5, 3, 0, { farstuck = true }) G.x = 50 clock(22) load_mod() wait(4) check(locked(a), "locked")
G.x = 5000 a.loaded = false wait(3) check(locked(a), "game ignores the far unlock") clock(12) G.x = 50 a.loaded = true wait(4) check(not locked(a), "unlocked when back")
clock(22) wait(4) check(locked(a), "7 locked") a.loaded = false a.flags = 0x01036000 wait(2) a.loaded = true wait(3) check(locked(a), "locked again after it was unloaded")
G.x = 140 wait(3) check(locked(a), "kept at 135 m") G.x = 170 wait(3) check(not locked(a), "let go past 160 m")
-- 8 neighbours
game() local pump = door(id(1), 206, 3, 0) local cafe = door(id(2), 224, 0, 0) local mid = door(id(3), 402, 4, 0) local tee = door(id(4), 390, 0, 0) local home = door(id(5), 603, 3, 0)
G.x = 215 clock(1, 30) load_mod() wait(5) check(not locked(pump), "gas station side open") check(locked(cafe), "cafe side locked")
G.x = 403 G.y = 30 wait(5) check(not locked(mid), "shared door open for the bar") check(locked(tee), "clothes door locked") check(not locked(cafe), "cafe let go")
clock(4) wait(4) check(locked(mid), "both closed at 5") G.x = 620 wait(5) check(not locked(home), "home door never")
-- 9 door standing open
game() a = door(id(1), 5, 3, 0, { ratio = 1, flags = 0x00074000 }) local st = door(id(2), 6, 3, 0, { ratio = 1, sticky = true }) local walk = door(id(3), 7, 3, 0, { ratio = 0.5 })
G.x = 50 clock(22) load_mod() wait(2) walk.ratio = 0 wait(2) check(locked(walk), "locked once shut") check(not locked(a), "open door waits") wait(8) check(locked(a) and a.ratio == 0, "shut, then locked")
wait(15) check(not locked(st), "stuck door left") check(said("could not lock"), "stuck door logged") clock(12) wait(4) check(not locked(a) and a.ratio == 1, "stands open again by day")
-- 10 refused lock is not hammered
game() a = door(id(1), 5, 3, 0, { nolock = true }) G.x = 50 clock(22) load_mod() wait(60) check(G.asks <= 10, "asks " .. G.asks) check(said("could not lock"), "refusal logged")
-- 10b a door that would not shut is tried again a minute later
game() a = door(id(1), 5, 3, 0, { ratio = 1, sticky = true }) G.x = 50 clock(22) load_mod() wait(30) check(not locked(a) and said("could not lock"), "stuck at first") a.sticky = false wait(20) check(not locked(a), "not yet") wait(60) check(locked(a), "shut and locked at the next try")
-- 10c listed at its sign, above the door
PLACES = { { "souvenirs", 0, 0, 7.7, "Sign", "city" }, { "souvenirs", 300, 0, 7.7, "Sign by a home", "city" }, { "keep", 306, 0, 1.2, "Home" }, { "cafe", 600, 0, 8, "Upstairs", "city" }, { "hotelbar", 604, 0, 8, "Rooftop", "city" } }
game() a = door(id(1), 4, 3, 1.2) local far = door(id(2), 16, 0, 1.2) local hd = door(id(3), 308, 0, 1.2) local up = door(id(4), 601, 0, 8) local lobby = door(id(5), 600, 5, 0) G.x = 30 clock(3, 30) load_mod() wait(15)
check(locked(a), "door below the sign locked") check(not locked(far), "door further off left") G.x = 330 wait(15) check(not locked(hd), "a home beside it keeps its door") G.x = 620 clock(4) wait(15) check(locked(up), "own floor locked") check(not locked(lobby), "a shop with its own doors takes none below")
PLACES = { { "souvenirs", 0, 0, 7.7, "Sign", "city" }, { "gas", 6, 0, 7.7, "Pumps", "city" } }
game() a = door(id(1), 3, 0, 1.2) G.x = 30 clock(3, 30) load_mod() wait(15) check(not locked(a), "a door below an open shop too stays open")
PLACES = { { "clothes", 0, 0, 0, "Dress" } }
-- 11 settings
game() a = door(id(1), 5, 3, 0) G.x = 50 clock(22) load_mod() SET.enabled = false wait(5) check(not locked(a), "off") SET.enabled = true SET.clothes_close = 10 wait(5) check(not locked(a), "same hours: always open")
SET.clothes_close = 24 wait(3) check(not locked(a), "24 = midnight, open at 22") clock(0) wait(4) check(locked(a), "closed at 0") SET.enabled = false wait(3) check(not locked(a), "switching off unlocks")
-- 12 1,250 doors: the list is gone through once per place, not all the time
game() for i = 1, 1250 do door(id(i), 9000, i, 0, { loaded = false }) end a = door(id(2000), 5, 3, 0) G.x = 50 clock(22) load_mod() wait(3) check(locked(a), "locked within 3 s") check(G.walks == 1, "one walk: " .. G.walks)
wait(60) check(G.walks <= 7, "standing still, a walk every 10 s: " .. G.walks) check(G.calls <= 64, "asked once a second: " .. G.calls) check(said("takes 0.00 ms a frame"), "cost logged")
local w = G.walks G.x = 95 wait(2) check(G.walks == w + 1, "a walk after moving on") G.x = 3000 wait(3) local c = G.calls wait(30) check(G.calls == c, "nothing asked with no shop near")
local late = door(id(2001), 6, 3, 0, { loaded = false }) G.x = 50 wait(4) check(not locked(late), "not loaded yet") late.loaded = true wait(12) check(locked(late), "found after it loads")
-- 12b a slow helper: stops itself and lets go
game() a = door(id(1), 5, 3, 0) G.x = 50 clock(22) load_mod() wait(5) check(locked(a), "locked") STEP = 0.2 wait(5) check(said("too slow") and not locked(a), "stops and unlocks") c = G.calls wait(30) check(G.calls == c, "no work after stopping") STEP = 0
-- 12c no helper
game() a = door(id(1), 5, 3, 0) G.x = 50 clock(22) HELPER = false load_mod() wait(20) check(said("doesn't answer") and not locked(a), "missing helper is logged") HELPER = true
-- 13 real settings: every kind has hours; bars late, gas never
local kinds = {} for _, p in REAL_PLACES() do kinds[p[1]] = true end
local S = SETTINGS_SRC() for k in kinds do if k ~= "gas" and k ~= "keep" then check(type(S[k .. "_open"]) == "number" and type(S[k .. "_close"]) == "number", "hours for " .. k) end end
-- 14 hours by type, place and habit. Opens/closes = first/last minute a door in front of the shop is free
local function hours(row, habits, tweak)
	PLACES = { row } HABITS, TWEAK = habits, tweak game() local d = door(id(1), row[2] + 3, row[3], 0) G.x = row[2] + 50 clock(12) load_mod() wait(2)
	local opens, closes = nil, nil local was = nil
	for q = 0, 24 * 4 do clock((q // 4) % 24, q % 4 * 15) wait(2.1) if q == 0 then wait(12) end local l = locked(d) if was == true and not l then opens = q / 4 elseif was == false and l then closes = q / 4 end was = l end
	HABITS, TWEAK = nil, nil return opens, closes
end
local function is(row, o, c, what) local a, b = hours(row) check(a == o and b == c, what .. ": " .. tostring(a) .. " to " .. tostring(b)) end
is({ "clothes", 0, 0, 0, "A", "city" }, 10, 21, "clothes, city") is({ "clothes", 0, 0, 0, "A", "country" }, 11, 18, "clothes, country") is({ "clothes", 0, 0, 0, "A", "party" }, 11, 23, "clothes, strip")
is({ "clothes", 0, 0, 0, "A", "suburb" }, 10, 20, "clothes, suburb") is({ "clothes", 0, 0, 0, "A", "town" }, 10, 19, "clothes, town")
is({ "food", 0, 0, 0, "A", "city" }, 11, 23, "restaurant, city") is({ "food", 0, 0, 0, "A", "country" }, 12, 20, "restaurant, country") is({ "food", 0, 0, 0, "A", "party" }, 12, 1, "restaurant past midnight on the strip")
is({ "bar", 0, 0, 0, "A", "country" }, 14, 1, "bar, country") is({ "bar", 0, 0, 0, "A", "town" }, 13, 1, "bar, town") is({ "bar", 0, 0, 0, "A", "city" }, 13, 2, "bar, city") is({ "bar", 0, 0, 0, "A", "party" }, 14, 4, "bar, strip")
is({ "hotelbar", 0, 0, 0, "A", "country" }, 12, 1, "hotel bar, country") is({ "club", 0, 0, 0, "A", "city" }, 18, 3, "club, city") is({ "club", 0, 0, 0, "A", "party" }, 19, 5, "club, strip")
do local kinds = {} for _, n in { "Aa", "Bb", "Cc", "Dd", "Ee", "Ff", "Gg", "Hh" } do for _, x in { "city", "party", "suburb", "town", "country" } do for _, k in { "bar", "hotelbar", "club" } do
	local _, c = hours({ k, 0, 0, 0, n, x }, true) check(c and c >= 1 and c <= 6, k .. " " .. x .. " closes at " .. tostring(c)) kinds[k .. x .. tostring(c)] = true end end end local m = 0 for _ in kinds do m += 1 end check(m > 30, "bars close at different times: " .. m) end
is({ "bar", 0, 0, 0, "A", "city", 24 }, nil, nil, "all night bar never closes") is({ "club", 0, 0, 0, "A", "party", 8.5 }, 19, 8.5, "morning club, strip") is({ "bar", 0, 0, 0, "A", "city", 7 }, 13, 7, "morning bar")
do local o, c = hours({ "bar", 0, 0, 0, "A", "city", 24 }, false, function(s) s.late_bars = false end) check(o == 13 and c == 2, "late bars off: usual hours") o, c = hours({ "club", 0, 0, 0, "A", "city", 9 }, false, function(s) s.late_bars = nil end) check(o == 18 and c == 9, "older settings file: late bars on")
	local o, c = hours({ "club", 0, 0, 0, "A", "party", 9 }, true) check(o and math.abs(o - 19) <= 0.5 and c == 9, "own habit moves only the opening") end
do local all, morning, rest = 0, 0, 0 for _, p in REAL_PLACES() do if p[1] == "bar" or p[1] == "hotelbar" or p[1] == "club" then if p[7] == 24 then all += 1 elseif p[7] then morning += 1 check(p[7] >= 7 and p[7] <= 9, "morning hour " .. p[5]) else rest += 1 end else check(p[7] == nil, "only bars are late: " .. p[5]) end end check(all > 3 and morning > 8 and rest > 70, "late bars " .. all .. " " .. morning .. " " .. rest) end
do local _, c = hours({ "bar", 0, 0, 0, "A", "city" }, false, function(s) s.bar_close = 23 end) check(c == 23, "a bar hour set before 1 is kept: " .. tostring(c)) end is({ "liquor", 0, 0, 0, "A", "town" }, 10, 23, "liquor, town: from after to before midnight") is({ "diner", 0, 0, 0, "A", "country" }, nil, nil, "diner never closes")
is({ "cafe", 0, 0, 0, "A", "city" }, 6, 19, "cafe early") is({ "streetwear", 0, 0, 0, "A", "city" }, 11, 22, "streetwear late")
local o1, c1 = hours({ "clothes", 0, 0, 0, "Slinger - Downtown", "city" }, true) local o2, c2 = hours({ "clothes", 0, 0, 0, "Slinger - Downtown", "city" }, true) check(o1 == o2 and c1 == c2, "habit is stable")
local seen = {} for _, n in { "Aa", "Bb", "Cc", "Dd", "Ee", "Ff" } do local o, c = hours({ "clothes", 0, 0, 0, n, "city" }, true) check(o and c and math.abs(o - 10) <= 0.5 and math.abs(c - 21) <= 0.5, "habit within half an hour: " .. n) seen[o .. "/" .. c] = true end
local n = 0 for _ in seen do n += 1 end check(n >= 3, "habits differ: " .. n)
local o, c = hours({ "clothes", 0, 0, 0, "A", "country" }, false, function(s) s.country_close_earlier = 24 end) check(o == 11 and c == 15, "at least 4 hours a day: " .. tostring(o) .. " " .. tostring(c))
o, c = hours({ "bar", 0, 0, 0, "A", "party" }, false, function(s) s.party_close_later = 24 end) check(o == 14 and c == 13, "never tips over into closed or 24 h: " .. tostring(o) .. " " .. tostring(c))
-- 15 neighbours with different hours; log line
PLACES = { { "cafe", 0, 0, 0, "Cup", "city" }, { "streetwear", 4, 0, 0, "Kicks", "city" } } game() a = door(id(1), 2, 3, 0) G.x = 30 clock(20) load_mod() wait(20)
check(not locked(a), "shared door waits for the later shop") check(said("Cup is closed at 20:00 (cafe, city, open 06:00 to 19:00), doors found: "), "closed shop logged") clock(22) wait(4) check(locked(a), "then locks") clock(6) wait(4) check(not locked(a), "earlier shop opens it")
-- 16 the real list, with real settings
do local s for _, p in REAL_PLACES() do if p[5] == "Little Cuba Souvenir Store" then s = p end end PLACES = { s } game() a = door(id(1), s[2] + 4, s[3], 1.3) G.x, G.y = s[2] + 20, s[3] clock(3, 30) load_mod() wait(4) check(locked(a), "Little Cuba Souvenir Store at 3:30")
	for _, x in { "city", "party" } do local _, c = hours({ "souvenirs", 0, 0, 0, "A", x }) check(c == (if x == "city" then 22 else 24), "souvenirs close by midnight: " .. x) end end
local N, AREAS = { city = 0, party = 0, suburb = 0, town = 0, country = 0 }, 0
for _, p in REAL_PLACES() do check(N[p[6]] ~= nil, "area of " .. p[5]) N[p[6]] += 1 end for k, v in N do check(v > 50, k .. " has " .. v) end
-- 17 a closed shop is emptied
local function none() return next(G.hides) == nil and next(G.vols) == nil and next(G.blocks) == nil end
local function night() PLACES = { { "cafe", 0, 0, 0, "Mamma", "city" }, { "cafe", 30, 0, 0, "Next", "city" }, { "gas", 14, 0, 0, "Pump", "city" } } game() G.x = 60 clock(1, 23) door(id(90), -5, -3, 0) door(id(91), 33, 0, 0) end
night() a = door(id(1), -6, 3, 0) local guest = person("guest", 3, 2, 0) local vendor = person("vendor", -4, 0, 0, { script = true }) local pump = person("pump", 13, 1, 0) local street = person("street", 2, 2, 0, { room = 0 }) local up = person("upstairs", 1, 1, 8)
local pal = person("friend", 1, 0, 0, { group = true }) local body = person("body", 1, 2, 0, { dead = true }) local cat = person("cat", 1, 3, 0, { human = false }) local other = person("player", 2, 3, 0, { player = true })
load_mod() wait(6)
check(not lit(-3, 1, 1), "Mamma's sign off") check(not lit(31, 1, 1), "Next's sign off") check(lit(9, 0, 1), "the gas station's sign stays") check(locked(a), "17 locked")
check(G.gone[guest], "guest gone") check(G.peds[vendor] and not G.peds[vendor].seen and G.peds[vendor].quiet, "vendor hidden and silent")
for _, h in { pump, street, up, pal, body, cat, other } do check(G.peds[h] and G.peds[h].seen, h .. " left alone") end
check(said("Mamma: a guest was taken away, kind 6") and said("Mamma: someone placed by a game script was hidden"), "people logged") check(next(G.blocks) ~= nil, "no new guests")
clock(6, 0) wait(5) check(none(), "all back when open") check(G.peds[vendor].seen and not G.peds[vendor].quiet, "vendor back") clock(12) wait(20) check(none(), "nothing by day")
clock(1) wait(6) check(not lit(0, 0, 0) and not G.peds[vendor].seen, "closed again") G.mission = true wait(2) check(none() and G.peds[vendor].seen, "mission: all back") G.mission = false wait(6) check(not lit(0, 0, 0), "off after it")
SET.enabled = false wait(3) check(none() and G.peds[vendor].seen, "switched off: all back") SET.enabled = true wait(6) check(not none(), "on again")
HOT = KEEP() old = UNLOAD load_mod() old("reload") wait(6) check(not none() and not G.peds[vendor].seen, "over a reload, nothing hidden twice") G.x = 400 wait(4) check(none() and G.peds[vendor].seen, "far away: all back")
G.x = 60 wait(6) check(not none(), "back again") UNLOAD("removed") check(none() and G.peds[vendor].seen, "removal: all back")
-- 17b in view, inside, wanted, loading, walking out
night() G.x = 14 guest = person("guest", 3, 2, 0, { screen = true }) load_mod() wait(10) check(G.peds[guest], "stays while seen from close by") G.peds[guest].behind = true wait(3) check(G.gone[guest], "goes when out of view")
night() G.x, G.room = 1, 5 guest = person("guest", 3, 2, 0) load_mod() wait(10) check(G.peds[guest] and lit(0, 0, 0), "not while she is in there") G.x, G.room = 50, 0 wait(6) check(G.gone[guest] and not lit(0, 0, 0), "after she left") G.x, G.room = 1, 5 wait(1) guest = person("guest", 3, 2, 0) wait(6) check(G.peds[guest], "someone in there with her stays")
night() G.stars = 2 guest = person("guest", 3, 2, 0) load_mod() wait(6) check(none() and G.peds[guest], "not while wanted")
night() vendor = person("vendor", 3, 2, 0, { script = true }) load_mod() wait(6) check(not G.peds[vendor].seen, "hidden") G.peds[vendor].x = -60 G.peds[vendor].room = 0 wait(3) check(G.peds[vendor].seen, "shown when walked out")
NOBODY = true wait(3) NOBODY = false wait(1.5) check(said("the game was loading"), "redone after loading") wait(5) check(not lit(0, 0, 0), "off again after loading")
-- 17c one room, two shops; a sign at the door; few at a time
PLACES = { { "cafe", 0, 0, 0, "Cup", "city" }, { "bar", 2, 0, 0, "Pub", "city" } } game() door(id(1), -3, 0, 0) G.x = 40 clock(22) guest = person("guest", 1, 1, 0) load_mod() wait(6) check(none() and G.peds[guest], "one room with an open bar") clock(3) wait(6) check(not none() and G.gone[guest], "both closed")
PLACES = { { "clothes", 0, 0, 0, "Dress", "city" } } game() G.x = 60 clock(2) door(id(1), 15, 0, 0) load_mod() wait(6) check(not lit(17, 0, 0), "sign at a door further off") clock(12) wait(4) check(none(), "that one back too")
PLACES = {} for i = 1, 40 do table.insert(PLACES, { "clothes", i * 6, 0, 0, "S" .. i, "city" }) end game() for i = 1, 40 do door(id(i), i * 6, 1, 0) end G.x = 0 clock(2) load_mod() wait(40) local many = 0 for _ in G.vols do many += 1 end check(many == 16, "16 at a time: " .. many)
G.x = 240 wait(40) many = 0 for _ in G.vols do many += 1 end check(many == 16 and not lit(240, 0, 0) and lit(6, 0, 0), "moves along: " .. many)
-- 17d an open front can't close; guests who keep coming; the 24/7 cafe
PLACES = { { "cafe", 0, 0, 0, "Front", "city" } } game() G.x = 30 clock(2) guest = person("guest", 1, 1, 0) load_mod() wait(30) check(none() and G.peds[guest], "no door: left as it is") door(id(1), 4, 0, 0) wait(20) check(G.gone[guest] and not none(), "emptied once a door is seen")
wait(2) for i = 1, 6 do guest = person("more" .. i, 1, 1, 0) wait(3) check((G.gone[guest] == true) == (i <= 2) and (i <= 2 or not G.peds[guest].seen), "guest " .. i) end check(said("one more guest was hidden"), "logged") clock(12) wait(4) check(G.peds[guest].seen, "shown by day")
do local n = 0 for _, p in REAL_PLACES() do if string.find(p[5], "Down Time Caf", 1, true) then n += 1 PLACES = { p } game() door(id(1), p[2] + 3, p[3], p[4]) G.x, G.y = p[2] + 30, p[3] clock(2, 46) guest = person("vendor", p[2] + 1, p[3], p[4]) load_mod() wait(30) check(none() and G.peds[guest] and G.peds[guest].seen, "Down Time is never closed") end end check(n == 1, "Down Time in the list") end
-- 18 bars in hotels never lock the hotel (the Y Hotel, chapter 4), with the whole real list around them
do local n, bad = 0, {} for _, p in REAL_PLACES() do if string.find(p[5], "Hotel", 1, true) and string.find(p[5], "Bar", 1, true) then n += 1 PLACES = REAL_PLACES() game() a = door(id(1), p[2] + 3, p[3], p[4]) G.x, G.y, G.z = p[2] + 40, p[3], p[4]
	guest = person("guest", p[2], p[3] + 1, p[4]) clock(3, 30) load_mod() for _, h in { 3, 5, 8, 10, 13, 23 } do clock(h, 26) wait(6) if locked(a) or not G.peds[guest] or not G.peds[guest].seen then bad[p[5]] = true end end end end
	local names = {} for k in bad do table.insert(names, k) end check(n >= 21 and #names == 0, "hotel stays open: " .. n .. " / " .. table.concat(names, ", ")) end
print(OK .. " ok, " .. BAD .. " bad")
if BAD > 0 then error("failed") end
