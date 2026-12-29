--!strict
-- Immersive Shop Hours settings. Change them here or on the phone (Mod Settings).
-- Save this file and VISE reloads immersive_shop_hours.luau at once.
-- Hours are whole hours on the game's clock, 0 to 24. A closing hour smaller than the opening
-- hour is after midnight (13 to 3 = open until 3 at night). The same number twice = never closes.
-- Gas stations and their shops (24/7, Xero, LTD, RON, Globe Oil) and Pay 'n' Sprays never close.

return {
	-- false: every shop stays open, as in the plain game.
	enabled = true,

	-- PLACE. The hours further down are for inner Vice City; these move them, in hours.

	-- Ocean Beach, Washington Beach and the islands: tourists and nightlife
	party_open_later = 1, -- 0 to 6
	party_close_later = 2, -- 0 to 6
	-- The outer parts of Vice City
	suburb_close_earlier = 1, -- 0 to 6
	-- Small towns: Port Gellhorn, Capri, Hamlet, Ambrosia, Key Lento and so on
	town_close_earlier = 2, -- 0 to 6
	-- The countryside
	country_open_later = 1, -- 0 to 6
	country_close_earlier = 3, -- 0 to 6
	-- No bar or club closes before this hour of the night, wherever it is.
	bars_earliest_close = 1, -- 0 to 6
	-- true: a few bars and clubs stay open all night, and some close between 7 and 9 in the morning.
	late_bars = true,
	-- true: every shop also opens and closes up to half an hour earlier or later than the rest,
	-- and every bar closes up to an hour later than the others of its kind.
	own_habits = true,

	-- TYPE. When each type of shop opens and closes.

	-- Clothing stores
	clothes_open = 10, -- 0 to 24
	clothes_close = 21, -- 0 to 24
	-- Streetwear and sneakers, for a young crowd
	streetwear_open = 11, -- 0 to 24
	streetwear_close = 22, -- 0 to 24
	-- Boutiques and designer clothes
	boutique_open = 11, -- 0 to 24
	boutique_close = 20, -- 0 to 24
	-- Swimwear, surf and sunglasses
	beachwear_open = 9, -- 0 to 24
	beachwear_close = 20, -- 0 to 24
	-- Thrift stores, outfitters and yard sales
	thrift_open = 9, -- 0 to 24
	thrift_close = 18, -- 0 to 24
	-- Barbers and hair salons
	hair_open = 9, -- 0 to 24
	hair_close = 20, -- 0 to 24
	-- Tattoo parlors
	tattoo_open = 12, -- 0 to 24
	tattoo_close = 23, -- 0 to 24
	-- Gun stores and shooting ranges
	guns_open = 9, -- 0 to 24
	guns_close = 20, -- 0 to 24
	-- Pawn shops
	pawn_open = 9, -- 0 to 24
	pawn_close = 20, -- 0 to 24
	-- Jewelers
	jeweler_open = 10, -- 0 to 24
	jeweler_close = 19, -- 0 to 24
	-- Electronics, sports and other shops
	retail_open = 9, -- 0 to 24
	retail_close = 21, -- 0 to 24
	-- Souvenirs and gifts, for tourists
	souvenirs_open = 9, -- 0 to 24
	souvenirs_close = 22, -- 0 to 24
	-- Supermarkets and corner shops (not the ones at gas stations)
	grocery_open = 7, -- 0 to 24
	grocery_close = 23, -- 0 to 24
	-- Liquor stores
	liquor_open = 10, -- 0 to 24
	liquor_close = 1, -- 0 to 24
	-- Cafes, bakeries and delis
	cafe_open = 6, -- 0 to 24
	cafe_close = 19, -- 0 to 24
	-- Restaurants
	food_open = 11, -- 0 to 24
	food_close = 23, -- 0 to 24
	-- Burgers, tacos, pizza and other fast food
	fastfood_open = 8, -- 0 to 24
	fastfood_close = 2, -- 0 to 24
	-- Diners and waffle houses (never close)
	diner_open = 0, -- 0 to 24
	diner_close = 0, -- 0 to 24
	-- Ice cream, juice and snack stands
	stand_open = 10, -- 0 to 24
	stand_close = 21, -- 0 to 24
	-- Bars
	bar_open = 13, -- 0 to 24
	bar_close = 2, -- 0 to 24
	-- Hotel, pool and rooftop bars
	hotelbar_open = 11, -- 0 to 24
	hotelbar_close = 1, -- 0 to 24
	-- Nightclubs and strip clubs
	club_open = 18, -- 0 to 24
	club_close = 3, -- 0 to 24

	-- How far from a shop's spot on the map its doors are looked for, in metres.
	door_range_m = 18, -- 5 to 30
	-- true: write closed shops and every door that is locked or unlocked to vise.log.
	log_doors = true,
}
