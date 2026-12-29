--!strict
-- Immersive Shop Hours 0.4.1: shops lock their doors, switch off their open signs and are empty outside opening hours.
--
-- Settings: scripts\lib\immersive_shop_hours_settings.luau (or the phone's Mod Settings).
-- Places:   scripts\lib\immersive_shop_hours_places.luau
--
-- Each shop has its own hours: those of its type (who it is for), moved by where it is (the beach
-- strip, the city, a suburb, a small town, the countryside), and up to half an hour of its own. Bars never close before 1.
--
-- How it works: when you come near a closed shop, or have moved on a bit, the helper
-- (plugins\immersive_shop_hours.asi) goes through the game's door list once and names the doors
-- around you. The mod remembers them, and locks the unlocked ones that belong to a closed shop with
-- the same lock request the game's own scripts use. With no closed shop near, nothing is looked at.
-- At opening time it unlocks those doors again, and only those. It never touches:
--   * a door that was already locked, is broken, or was opened by someone after we locked it,
--   * a door that could also belong to a neighbour that is open, a gas station or a home,
--   * anything during a mission (its own locks are taken off when one starts),
--   * the shop you are inside: it locks after you have left. New locks also wait while you are wanted.
-- A closed shop near you is emptied too, and everything is put back when it opens:
--   * its neon OPEN signs are hidden, the way the game's own scripts hide things on the map,
--   * the game is asked to put no new guests there, and guests who are there are taken away,
--   * people a game script put there (vendors) are only made invisible and silent.
--   A place without a door of its own (an open front, a stand) can't close, so it is left as it is.
--   Nobody goes while you can see them from close by, and nobody goes while you are in there.
-- It measures what it takes, logs that once a minute, and stops itself when it costs frames.
-- No game hooks, no memory writes, no keys, nothing saved.

local SETTINGS = require("immersive_shop_hours_settings") :: any
local PLACES = require("immersive_shop_hours_places") :: { { any } }

local TAG = "immersive_shop_hours: "
local CHECK_S = 1.0 -- how often shops and doors are checked
local MOVED_M = 40 -- the door list is gone through again after you have moved this far,
local AGAIN_S = 10 -- or after this long: doors near you may have loaded since
local ANSWER_S = 5 -- no answer from the helper for this long: it is missing
local COST_S = 60 -- how often the time this mod takes is logged
local TOO_SLOW_S = 0.05 -- more work than this in a second, twice in a row: the mod stops itself
local NEAR_M = 120 -- only shops this near to you are handled
local FAR_M = 160 -- a locked door further than this is unlocked again
local FLOOR_M = 4.5 -- a door further above or below the shop's spot is another floor
local SIGN_M = 8 -- a shop listed higher than its doors, at its sign: how far down and out they are looked for
local RETRY_S = 60 -- a door that would not shut or lock is tried again after this long
local TIE_M = 5 -- a shop this much further from the door may be the owner too
local INSIDE_M = 35 -- inside a building, shops this near count as the one you are in
local DOORWAY_M = 2.5 -- don't lock a door you are standing in
local SHUT = 0.03 -- a door open less than this is shut
local TRIES = 4 -- checks before a door that won't shut or lock is left alone

local SIGN_REACH_M = 10 -- open signs this near to a shop's spot are its own (less with another shop near)
local DOOR_REACH_M = 5 -- and this near to one of its doors
local SAME_M = 4 -- shops listed this close together share one room: only closed when all are
local EMPTY_M = 130 -- closed shops this near to you are emptied, nearest first,
local MOST = 16 -- this many at a time
local PEOPLE_M = 70 -- people are looked for when a closed shop is this near,
local PEOPLE_S = 2 -- this often
local REMOVED = 3 -- guests taken away per shop; if the game keeps sending more, they are hidden instead
local SEEN_M = 25 -- someone in view this near stays until you look away
local BOX = -432403087 % 2 ^ 32 -- the game's name for a box-shaped volume
local SIGNS = { "prop_am_sign_neon_open_01a", "prop_am_sign_neon_open_02a", "prop_am_sign_neon_open_03a", "prop_am_sign_neon_open_04a" }

local BARS = { bar = true, hotelbar = true, club = true }

type Shop = { kind: string, x: number, y: number, z: number, name: string, area: string, early: number, late: number, till: number? }
-- asked: lock requests so far. locked: seen locked. away: not loaded at the last check.
-- forced: how far it stood open before we shut it (nil: it was shut).
type Lock = { shop: string, asked: number, locked: boolean, away: boolean, forced: number? }

type Spot = { x: number, y: number, z: number, r: number }
-- A closed shop that was emptied. people: those we made invisible. gone: how many were taken away.
type Emptied = { name: string, x: number, y: number, z: number, spots: { [string]: Spot }, volume: number?, block: number?, people: { [string]: boolean }, gone: number }

-- A shop's own habit, always the same for the same name: -0.5 to 0.5 hours in quarters.
local function habit(name: string, salt: number): number
	local h = salt
	for i = 1, #name do
		h = (h * 31 + string.byte(name, i)) % 1000003
	end
	return (h % 5 - 2) / 4
end

local shops: { Shop } = {}
for _, p in PLACES do
	table.insert(shops, { kind = p[1], x = p[2], y = p[3], z = p[4], name = p[5], area = p[6] or "city", early = habit(p[5], 7), late = habit(p[5], 101), till = p[7] })
end

-- Kept across a saved edit, so doors locked by the old version are still ours.
local kept = vise.hot.take() :: any
local locks: { [string]: Lock } = if kept ~= nil then kept.locks else {}
local releasing: { [string]: Lock } = if kept ~= nil then kept.releasing else {} -- ours, until seen unlocked
local emptied: { [string]: Emptied } = if kept ~= nil and kept.emptied ~= nil then kept.emptied else {}
vise.hot.keep(function()
	return { locks = locks, releasing = releasing, emptied = emptied }
end)

type Info = { flags: number, open_ratio: number, locked: boolean, broken: boolean, permanently_locked: boolean, loaded: boolean }
local doors: { [string]: Info } = {} -- the helper's last answer: doors near you and doors that are ours
local pos: { [string]: { x: number, y: number, z: number } } = {} -- door id -> where it is (doors don't move)
local door_count = 0
local walk_x, walk_y, since_walk = math.huge, math.huge, math.huge
local asked: number? = nil -- how long ago the helper was asked, until it answers
local left_alone: { [string]: number } = {} -- doors to leave alone: until when (huge: until the shop opens again)
local low: { [Shop]: boolean } = {} -- shops with no door at their own height: their doors are looked for below
local has_door: { [Shop]: boolean } = {} -- shops a door was found for
local none_yet: { [Shop]: number } = {} -- checks close to a shop without a door at its own height
local lived = 0 -- seconds since the start
local waiting: { [string]: number } = {} -- doors that stand open at closing time: checks so far
local since_check = CHECK_S
local any_closed = false
local told: { [Shop]: number } = {} -- closed shops you are close to: checks so far, for the log
local ready: boolean? = nil
local paused = false
local lost = false -- there was no player (loading): what we hid may be back
local since_people = PEOPLE_S
local told_missing, told_unread = false, false
local clock = vise.time.clock
local cost = { second = 0, work = 0, slow = 0, since = 0, ticks = 0, total = 0, most = 0 }

local function log(text: string)
	vise.log(TAG .. text)
end

local function call(name: string, sig: string, ...: any): (boolean, any, any, any)
	return pcall(vise.native.call, name, sig, ...)
end

local function number_of(key: string, default: number): number
	local v = SETTINGS[key]
	return if type(v) == "number" and v == v then math.clamp(v, 0, 24) else default
end

-- When a shop opens (0 to 24) and for how many hours; 24 = it never closes.
local function hours_of(s: Shop): (number, number)
	if s.kind == "gas" or s.kind == "keep" then
		return 0, 24
	end
	local from = number_of(s.kind .. "_open", 0)
	local length = (number_of(s.kind .. "_close", 0) - from) % 24
	if length == 0 then
		return 0, 24
	end
	local later = number_of(s.area .. "_open_later", 0)
	local longer = number_of(s.area .. "_close_later", 0) - number_of(s.area .. "_close_earlier", 0) - later
	local habits = SETTINGS.own_habits == true
	local till = if SETTINGS.late_bars ~= false then s.till else nil
	if till ~= nil then -- a late bar: never closes, or closes at an hour of its own in the morning
		if till >= 24 then
			return 0, 24
		end
		local opens = (from + later + (if habits then s.early else 0)) % 24
		return opens, math.max((till - opens) % 24, length)
	end
	if BARS[s.kind] then
		later += if habits then s.early else 0
		longer -= if habits then s.early else 0
		-- Not before the earliest hour for bars (unless the type itself closes before it), then up to an hour more.
		local earliest = number_of("bars_earliest_close", 1)
		local least = if length >= (earliest - from) % 24 then (earliest - from - later) % 24 else length
		return (from + later) % 24, math.clamp(math.max(length + longer, least) + (if habits then s.late + 0.5 else 0), 0, 23)
	end
	if habits then
		later += s.early
		longer += s.late - s.early
	end
	-- Never less than 4 hours a day (or what the type has), never round the clock.
	return (from + later) % 24, math.clamp(length + longer, math.min(length, 4), 23)
end

-- `at` is the clock as hours, 21.5 = half past nine in the evening.
local function is_open(s: Shop, at: number): boolean
	if SETTINGS.enabled ~= true then
		return true
	end
	local from, length = hours_of(s)
	return length >= 24 or (at - from) % 24 < length
end

local function clock_text(at: number): string
	return ("%02d:%02d"):format(at % 24 // 1, at % 1 * 60)
end

local function set_locked(id: string, locked: boolean)
	call("OBJECT::_REQUEST_SET_DOOR_FLAGS", "u64,b,i32,i32,i32->", id, true, 1, if locked then 1 else 0, 0)
end

local function set_open_ratio(id: string, ratio: number)
	call("OBJECT::_SET_DOOR_OPEN_RATIO", "u64,f32,b,i32->", id, ratio, false, 2)
end

local function door_name(id: string, shop: string): string
	return id .. " (" .. shop .. ")"
end

local function note(text: string)
	if SETTINGS.log_doors == true then
		log(text)
	end
end

-- The same for a door with no shop at its own height: a shop without doors that is listed above it.
-- Anything else around that is open, or never closes, keeps the door open.
local function owner_above(p: any, near: { Shop }, at: number): (Shop?, boolean)
	local best: Shop? = nil
	local best_d = SIGN_M
	local closed = true
	for _, s in near do
		local d = math.sqrt((p.x - s.x) ^ 2 + (p.y - s.y) ^ 2)
		if d <= SIGN_M + TIE_M and math.abs(s.z - p.z) <= SIGN_M then
			closed = closed and not is_open(s, at)
			if low[s] and s.z > p.z and d <= best_d then
				best, best_d = s, d
			end
		end
	end
	return best, best ~= nil and closed
end

-- The shop a door belongs to, and whether everyone it could belong to is closed.
local function owner_of(p: any, near: { Shop }, at: number): (Shop?, boolean)
	local range = if type(SETTINGS.door_range_m) == "number" then math.clamp(SETTINGS.door_range_m, 1, 40) else 18
	local best: Shop? = nil
	local best_d = math.huge
	local found: { { any } } = {}
	for _, s in near do
		if math.abs(p.z - s.z) <= FLOOR_M then
			local d = math.sqrt((p.x - s.x) ^ 2 + (p.y - s.y) ^ 2)
			if d <= range + TIE_M then
				table.insert(found, { s, d })
				if d < best_d then
					best, best_d = s, d
				end
			end
		end
	end
	if best == nil or best_d > range then
		return owner_above(p, near, at)
	end
	for _, f in found do
		if f[2] <= best_d + TIE_M and is_open(f[1], at) then
			return best, false
		end
	end
	return best, true
end

-- Takes our lock off. The door stays ours until it is seen unlocked, so none is left behind.
local function release(id: string)
	local lock = releasing[id]
	local info = doors[id]
	if info == nil then
		return -- the game has no such door now, or it isn't told yet; look again later
	end
	if info.locked and not info.permanently_locked then
		set_locked(id, false)
		return
	end
	releasing[id] = nil
	if lock.forced ~= nil and not info.locked and not info.broken then
		set_open_ratio(id, lock.forced)
	end
end

local function let_go(id: string, why: string)
	local lock = locks[id]
	locks[id] = nil
	releasing[id] = lock
	if lock.locked then
		note("unlocking " .. door_name(id, lock.shop) .. ": " .. why)
	end
	release(id)
end

local function keys_of(t: { [string]: any }): { string }
	local all = {}
	for id in t do
		table.insert(all, id)
	end
	return all
end

local function hide_signs(e: Emptied, id: string, spot: Spot)
	e.spots[id] = spot
	for _, model in SIGNS do
		call("ENTITY::CREATE_MODEL_HIDE", "v3,f32,u64,b,b->", spot.x, spot.y, spot.z, spot.r, vise.mm3_64(model), true, false)
	end
end

local function show_signs(e: Emptied, id: string)
	local spot = e.spots[id]
	e.spots[id] = nil
	for _, model in SIGNS do
		call("ENTITY::REMOVE_MODEL_HIDE", "v3,f32,u64,b->", spot.x, spot.y, spot.z, spot.r, vise.mm3_64(model), false)
	end
end

local function show_person(e: Emptied, ped: string)
	e.people[ped] = nil
	if vise.native.handle_valid(ped) then
		call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", ped, true)
		call("AUDIO::STOP_PED_SPEAKING", "h,b->", ped, false)
	end
end

-- Puts everything back as it was, apart from guests: the game sends new ones.
local function refill(key: string, why: string)
	local e = emptied[key]
	emptied[key] = nil
	for _, id in keys_of(e.spots) do
		show_signs(e, id)
	end
	for _, ped in keys_of(e.people) do
		show_person(e, ped)
	end
	if e.block ~= nil then
		call("PED::REMOVE_SCENARIO_BLOCKING_AREA", "i32,b->", e.block, false)
	end
	if e.volume ~= nil then
		call("VOLUME::DELETE_VOLUME", "i32->", e.volume)
	end
	note(("%s is as it was: %s"):format(e.name, why))
end

local function let_all_go(why: string)
	for _, key in keys_of(emptied) do
		refill(key, why)
	end
	for _, id in keys_of(locks) do
		let_go(id, why)
	end
end

local function leave_alone(id: string, seconds: number)
	locks[id] = nil
	left_alone[id] = lived + seconds
end

local function key_of(s: Shop): string
	return ("%s %.0f %.0f"):format(s.name, s.x, s.y)
end

local function far(a: any, x: number, y: number): number
	return math.sqrt((a.x - x) ^ 2 + (a.y - y) ^ 2)
end

-- Closed, and so is everyone in the same room.
local function all_closed(s: Shop, near: { Shop }, at: number): boolean
	for _, o in near do
		if (o == s or (far(o, s.x, s.y) <= SAME_M and math.abs(o.z - s.z) <= FLOOR_M)) and is_open(o, at) then
			return false
		end
	end
	return true
end

-- How far from this place things are still this shop's: never past halfway to another shop.
local function reach(s: Shop, x: number, y: number, most: number, near: { Shop }): number
	for _, o in near do
		if o.kind ~= "keep" and far(o, s.x, s.y) > SAME_M then
			most = math.min(most, far(o, x, y) / 2)
		end
	end
	return most
end

local function empty(s: Shop, near: { Shop })
	local r = reach(s, s.x, s.y, SIGN_REACH_M, near)
	local wide = reach(s, s.x, s.y, 18, near)
	local e: Emptied = { name = s.name, x = s.x, y = s.y, z = s.z, spots = {}, people = {}, gone = 0 }
	emptied[key_of(s)] = e
	hide_signs(e, "", { x = s.x, y = s.y, z = s.z, r = r })
	local ok_v, volume = call("VOLUME::_CREATE_VOLUME_BY_HASH", "u32,v3,v3,v3->i32", BOX, s.x, s.y, s.z, 0, 0, 0, wide * 2, wide * 2, FLOOR_M * 2)
	if ok_v and type(volume) == "number" and volume ~= 0 then
		e.volume = volume
		local ok_b, block = call("PED::_CLEAR_GENERATED_SCENARIOS_IN_VOLUME", "i32,b,i32->i32", volume, false, 71)
		e.block = if ok_b and type(block) == "number" and block ~= 0 then block else nil
	end
	note(("%s is emptied: signs hidden within %.0f m, no new guests: %s"):format(s.name, r, if e.block ~= nil then "yes" else "refused"))
end

-- Empties the closed shops around you, one a check, and puts back those that open or are far away.
local function empty_shops(px: number, py: number, near: { Shop }, at: number, inside: boolean, wanted: boolean)
	local here: { [string]: Shop } = {}
	local best: Shop? = nil
	local best_d = EMPTY_M
	for _, s in near do
		local key = key_of(s)
		local d = far(s, px, py)
		here[key] = s
		if emptied[key] == nil and has_door[s] and d < best_d and not is_open(s, at) and all_closed(s, near, at) and not (inside and d <= INSIDE_M) then
			best, best_d = s, d
		end
	end
	local count, last, last_d = 0, nil :: string?, 0
	for _, key in keys_of(emptied) do
		local s = here[key]
		local d = far(emptied[key], px, py)
		if s == nil or d > FAR_M then
			refill(key, "you are far away")
		elseif not all_closed(s, near, at) then
			refill(key, "open")
		else
			count += 1
			if d > last_d then
				last, last_d = key, d
			end
		end
	end
	if best == nil or wanted then
		return
	end
	if count >= MOST then
		if last == nil or last_d < best_d + 20 then
			return
		end
		refill(last, "nearer shops go first")
	end
	empty(best, near)
end

-- Who is in a closed shop: guests are taken away, people of a game script are hidden.
local function empty_people(me: string, px: number, py: number, pz: number, near: { Shop }, at: number, inside: boolean)
	local close = false
	for _, e in emptied do
		close = close or far(e, px, py) <= PEOPLE_M
	end
	if not close then
		return
	end
	local ok_n, n = call("VISE::_POOL_SNAPSHOT", "i32->i32", 0)
	if not ok_n or type(n) ~= "number" then
		return
	end
	local function is(name: string, sig: string, ...: any): boolean?
		local ok, v = call(name, sig, ...)
		return if ok and type(v) == "boolean" then v else nil
	end
	local all: { string } = {}
	for i = 0, n - 1 do
		local ok, ped = call("VISE::_POOL_SNAPSHOT_AT", "i32,i32->h", 0, i)
		if ok and ped ~= nil and ped ~= me then
			table.insert(all, ped)
		end
	end
	for _, ped in all do
		local ok_i, room = call("INTERIOR::GET_INTERIOR_FROM_ENTITY", "h->i32", ped)
		local ok_c, x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
		if not ok_i or not ok_c or type(room) ~= "number" or type(x) ~= "number" then
			continue
		end
		local d = math.sqrt((x - px) ^ 2 + (y - py) ^ 2 + (z - pz) ^ 2)
		local shop: Shop?, closed = nil, false
		if room > 0 and d <= PEOPLE_M + SIGN_REACH_M then
			shop, closed = owner_of({ x = x, y = y, z = z }, near, at)
		end
		local e = if shop ~= nil and closed then emptied[key_of(shop)] else nil
		for _, other in emptied do
			if other ~= e and other.people[ped] then
				show_person(other, ped) -- walked out
			end
		end
		if e == nil or shop == nil or e.people[ped] or (inside and d <= INSIDE_M) then
			continue
		end
		-- A hotel bar is part of a lobby that stays open: only the bar itself.
		if shop.kind == "hotelbar" and far(shop, x, y) > SIGN_REACH_M then
			continue
		end
		if is("PED::IS_PED_HUMAN", "h->b", ped) ~= true or is("PED::IS_PED_A_PLAYER", "h->b", ped) ~= false
			or is("PED::IS_PED_DEAD_OR_DYING", "h,b->b", ped, true) ~= false or is("PED::IS_PED_IN_GROUP", "h,b->b", ped, false) ~= false then
			continue
		end
		if d <= SEEN_M and is("ENTITY::IS_ENTITY_ON_SCREEN", "h->b", ped) ~= false and is("ENTITY::IS_ENTITY_OCCLUDED", "h->b", ped) ~= true then
			continue
		end
		local scripted = is("ENTITY::IS_ENTITY_A_MISSION_ENTITY", "h->b", ped)
		local _, population = call("ENTITY::GET_ENTITY_POPULATION_TYPE", "h->u32", ped)
		local remove = scripted == false and e.gone < REMOVED
		e.gone += 1
		if remove then
			call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", ped, true, true)
			local at_ped = buffer.create(16)
			buffer.writestring(at_ped, 0, ped, 16)
			call("PED::DELETE_PED", "buf->", at_ped)
		else
			e.people[ped] = true
			call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", ped, false)
			call("AUDIO::STOP_PED_SPEAKING", "h,b->", ped, true)
		end
		if e.gone <= 12 then
			note(("%s: %s, kind %s, %.0f m from you"):format(e.name, if remove then "a guest was taken away" elseif scripted == false then "one more guest was hidden" else "someone placed by a game script was hidden", tostring(population), d))
		end
	end
end

-- One check of a door that is ours. Its shop is closed.
local function watch(id: string)
	local lock = locks[id]
	local info = doors[id]
	if info == nil or not info.loaded then
		lock.away = true
		return
	end
	if info.locked then
		if not lock.locked then
			note(("locked %s, flags 0x%08X"):format(door_name(id, lock.shop), info.flags))
		end
		lock.locked, lock.away = true, false
	elseif info.broken or (lock.locked and not lock.away) then
		-- Kicked in, or opened by the game or another mod: theirs now.
		note("left alone " .. door_name(id, lock.shop) .. ": opened by someone else")
		leave_alone(id, math.huge)
	elseif lock.asked >= TRIES then
		log(("could not lock %s, flags 0x%08X, open %.2f"):format(door_name(id, lock.shop), info.flags, info.open_ratio))
		local ours = lock
		leave_alone(id, RETRY_S)
		releasing[id] = ours -- a late lock or a forced shut is undone
		release(id)
	else
		lock.asked += 1
		lock.away = false
		if math.abs(info.open_ratio) <= SHUT then
			set_locked(id, true)
		end
	end
end

local function try_lock(id: string, shop: Shop)
	local info = doors[id]
	if info == nil or info.locked or info.broken or not info.loaded then
		return
	end
	if math.abs(info.open_ratio) <= SHUT then
		waiting[id] = nil
		locks[id] = { shop = shop.name, asked = 1, locked = false, away = false }
		set_locked(id, true)
		return
	end
	-- Someone may be walking through: give it time to fall shut by itself.
	local n = (waiting[id] or 0) + 1
	waiting[id] = n
	if n > TRIES then
		waiting[id] = nil
		note(("shutting %s, it stands open at %.2f, flags 0x%08X"):format(door_name(id, shop.name), info.open_ratio, info.flags))
		locks[id] = { shop = shop.name, asked = -TRIES, locked = false, away = false, forced = info.open_ratio }
		set_open_ratio(id, 0)
	end
end

-- Asks the helper for the doors around this place. It answers with an event, in this frame or the next.
local function ask(px: number, py: number)
	local walk = since_walk >= AGAIN_S or math.abs(px - walk_x) > MOVED_M or math.abs(py - walk_y) > MOVED_M
	if walk then
		walk_x, walk_y, since_walk = px, py, 0
	end
	local text = { ("%d %.1f %.1f 0 %d"):format(if walk then 1 else 0, px, py, FAR_M) }
	for _, t in { locks, releasing } do
		for id in t do
			if #text < 150 then
				table.insert(text, id)
			end
		end
	end
	asked = asked or 0
	vise.events.emit("immersive_shop_hours.look", table.concat(text, " "))
end

-- Without `answered`: looks where you are and asks for the doors if any shop here is closed.
-- With it: does the work on the doors.
local function check(answered: boolean)
	local ok_p, me = call("PLAYER::PLAYER_PED_ID", "->h")
	if not ok_p or me == nil or not vise.native.handle_valid(me) then
		lost = true
		return
	end
	local ok_c, px, py, pz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", me, true)
	local ok_h, hour = call("CLOCK::GET_CLOCK_HOURS", "->i32")
	local ok_m, minute = call("CLOCK::GET_CLOCK_MINUTES", "->i32")
	if not (ok_c and ok_h and ok_m) or type(px) ~= "number" or type(hour) ~= "number" or type(minute) ~= "number" then
		return
	end
	local at = hour + minute / 60

	if answered then
		for _, id in keys_of(releasing) do
			release(id)
		end
	end

	if lost then
		lost = false
		for _, key in keys_of(emptied) do
			refill(key, "the game was loading")
		end
	end

	local ok_mission, mission = call("VISE::_IS_MISSION_ACTIVE", "->b")
	local pause = not ok_mission or mission == true
	if pause ~= paused then
		paused = pause
		log(if pause then "a mission is on: shops are left alone" else "no mission: opening hours apply")
	end
	if pause then
		let_all_go("a mission is on")
		any_closed = false
		if not answered and next(releasing) ~= nil then
			ask(px, py)
		end
		return
	end

	local near: { Shop } = {}
	any_closed = false
	for _, s in shops do
		if math.abs(s.x - px) <= FAR_M + 40 and math.abs(s.y - py) <= FAR_M + 40 then
			table.insert(near, s)
			any_closed = any_closed or not is_open(s, at)
		end
	end

	local wanted, inside = false, false
	if any_closed or next(emptied) ~= nil then
		local ok_w, stars = call("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", me)
		wanted = ok_w and type(stars) == "number" and stars > 0
		local ok_i, room = call("INTERIOR::GET_INTERIOR_FROM_ENTITY", "h->i32", me)
		inside = ok_i and type(room) == "number" and room > 0
	end

	if not answered then
		empty_shops(px, py, near, at, inside, wanted)
		since_people += CHECK_S
		if since_people >= PEOPLE_S and next(emptied) ~= nil and not wanted then
			since_people = 0
			empty_people(me, px, py, pz, near, at, inside)
		end
		if any_closed or next(locks) ~= nil or next(releasing) ~= nil then
			ask(px, py)
		else
			walk_x, since_walk = math.huge, math.huge -- a fresh look at the next closed shop
			table.clear(doors)
			if #near > 0 then -- all open: a new night for the doors that were left alone
				table.clear(left_alone)
				table.clear(waiting)
			end
		end
		return
	end

	local nearby: { string } = {}
	for _, id in keys_of(locks) do
		if pos[id] == nil then
			let_go(id, "its place is not known")
		end
	end
	for id, p in pos do
		if locks[id] ~= nil or (doors[id] ~= nil and releasing[id] == nil and math.abs(p.x - px) <= NEAR_M and math.abs(p.y - py) <= NEAR_M) then
			table.insert(nearby, id)
		end
	end
	local shop_doors: { [Shop]: number } = {}
	local level: { [Shop]: boolean } = {} -- has a door at its own height
	for _, id in nearby do
		local p = pos[id]
		if math.abs(p.x - px) > FAR_M or math.abs(p.y - py) > FAR_M then
			let_go(id, "you are far away")
			continue
		end
		local d = math.sqrt((p.x - px) ^ 2 + (p.y - py) ^ 2 + (p.z - pz) ^ 2)
		local shop, closed = owner_of(p, near, at)
		if shop ~= nil then
			shop_doors[shop] = (shop_doors[shop] or 0) + 1
			has_door[shop] = true
			level[shop] = level[shop] or math.abs(p.z - shop.z) <= FLOOR_M
			local e = emptied[key_of(shop)]
			if e ~= nil and closed and e.spots[id] == nil then
				hide_signs(e, id, { x = p.x, y = p.y, z = p.z, r = reach(shop, p.x, p.y, DOOR_REACH_M, near) })
			elseif e ~= nil and not closed and e.spots[id] ~= nil then
				show_signs(e, id)
			end
		end
		if shop == nil then
			if locks[id] ~= nil then
				let_go(id, "no shop here any more")
			end
		elseif not closed then
			left_alone[id] = nil
			waiting[id] = nil
			if locks[id] ~= nil then
				let_go(id, "open")
			end
		elseif inside and d <= INSIDE_M then
			if locks[id] ~= nil then
				let_go(id, "you are inside")
			end
		elseif locks[id] ~= nil then
			watch(id)
		elseif (left_alone[id] or 0) <= lived and not wanted and d > DOORWAY_M then
			try_lock(id, shop)
		end
	end

	for _, s in near do
		if level[s] then
			low[s], none_yet[s] = nil, nil
		elseif not low[s] and s.kind ~= "hotelbar" and s.kind ~= "gas" and s.kind ~= "keep" and math.abs(s.x - px) <= 40 and math.abs(s.y - py) <= 40 then
			none_yet[s] = (none_yet[s] or 0) + 1
			low[s] = if none_yet[s] >= 5 then true else nil
		end
	end

	-- For the log: a closed shop you have been close to for a while, and how many doors were found.
	for _, s in near do
		if is_open(s, at) or math.abs(s.x - px) > 40 or math.abs(s.y - py) > 40 then
			told[s] = nil
			continue
		end
		told[s] = (told[s] or 0) + 1
		if told[s] == 15 then
			local from, length = hours_of(s)
			note(("%s is closed at %s (%s, %s, open %s to %s), doors found: %d"):format(
				s.name, clock_text(at), s.kind, s.area, clock_text(from), clock_text(from + length), shop_doors[s] or 0))
			if shop_doors[s] == nil then
				local best, up = math.huge, 0
				for id, p in pos do
					local d = math.sqrt((p.x - s.x) ^ 2 + (p.y - s.y) ^ 2)
					if d < best then
						best, up = d, p.z - s.z
					end
				end
				note(("%s: the nearest door seen is %.0f m away, %+.1f m in height"):format(s.name, best, up))
			end
		end
	end
end

-- Stops the mod when it takes too long, and logs what it takes.
local function count_cost(dt: number, took: number)
	cost.second += dt
	cost.work += took
	cost.since += dt
	cost.ticks += 1
	cost.total += took
	cost.most = math.max(cost.most, took)
	local function text(): string
		return ("%.2f ms a frame, most %.1f ms, %d doors in the game, %d near closed shops so far"):format(cost.total / cost.ticks * 1000, cost.most * 1000, door_count, #keys_of(pos))
	end
	if cost.second >= 1 then
		cost.slow = if cost.work > TOO_SLOW_S * cost.second then cost.slow + 1 else 0
		cost.second, cost.work = 0, 0
		if cost.slow >= 2 then
			log("stopped, looking up doors is too slow: " .. text())
			ready = false
			let_all_go("the mod stopped")
			return
		end
	end
	if cost.since >= COST_S then
		if any_closed then
			note("takes " .. text())
		end
		cost.since, cost.ticks, cost.total, cost.most = 0, 0, 0, 0
	end
end

-- The helper's answer waits for the next frame: game functions may only be called there.
local answer: any = nil
vise.events.on("immersive_shop_hours.doors", function(a: any)
	if type(a) == "table" and type(a.d) == "table" then
		answer = a
	end
end)

local function take(a: any)
	asked = nil
	if not a.ok and not told_unread then
		told_unread = true
		log("the game's door list can't be read right now")
	end
	door_count = if type(a.n) == "number" then a.n else 0
	table.clear(doors)
	for _, text in a.d do
		local f = string.split(text, " ")
		local id, flags = f[1], tonumber(f[2]) or 0
		doors[id] = {
			flags = flags,
			open_ratio = tonumber(f[3]) or 0,
			locked = bit32.band(flags, 1) ~= 0,
			broken = bit32.band(flags, 0x280000) == 0x80000,
			permanently_locked = flags == 0x01000001,
			loaded = f[4] == "1",
		}
		if f[4] == "1" and pos[id] == nil then
			pos[id] = { x = tonumber(f[5]) or 0, y = tonumber(f[6]) or 0, z = tonumber(f[7]) or 0 }
		end
	end
	check(true)
end

vise.on_tick(function(dt: number)
	if not vise.native.available() or ready == false then
		return
	end
	if ready == nil then
		ready = true
		log(("0.4.1 ready, %d places"):format(#shops))
	end
	lived += dt
	local began = clock()
	local helper_s = 0
	if answer ~= nil then
		local a = answer
		answer = nil
		helper_s = (if type(a.us) == "number" then a.us else 0) / 1e6
		take(a)
	end
	since_check += dt
	since_walk += dt
	if asked ~= nil then
		asked += dt
		if asked > ANSWER_S and not told_missing then
			told_missing = true
			log("plugins\\immersive_shop_hours.asi doesn't answer (is it installed?): nothing is closed")
		end
	end
	if since_check >= CHECK_S then
		since_check = 0
		check(false)
	end
	count_cost(dt, clock() - began + helper_s)
end)

vise.on_unload(function(reason: string)
	if reason ~= "reload" then
		let_all_go("the mod is going away")
	end
end)
