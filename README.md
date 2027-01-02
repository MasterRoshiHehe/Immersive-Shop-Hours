# Immersive Shop Hours

Shops in the story mode of **Leonida** close at night. Doors lock at closing time and open again in the morning, and each of the about 900
places on the list has its own hours.

> **This is vibecoded.** All of the code was written by Claude (Anthropic's AI). MasterRoshiHehe decided what it should do
> and tried it in the game. No human has reviewed it line by line.

> **Not affiliated with the rightful copyright owners.** Unofficial, free fan project. The names and content of Leonida belong
> to their owners, who reserve all rights to them. No game files are included. Offline story mode only.

## What it does

- **By type:** clothing stores close around 21:00, cafes around 19:00, barbers around 20:00, supermarkets around 23:00.
- **By place:** the beach strip opens and closes later, small towns and the countryside close earlier.
- **By habit:** no two shops open and close at exactly the same minute.
- **Bars and clubs** never close before 1:00. Some stay open until 7:00 to 9:00, and a few all night.
- **Never closed:** gas stations and their shops, 24/7, diners and waffle houses, Pay 'n' Sprays, gyms, banks, garages, homes, motels and bars inside hotels.
- A closed shop near you is emptied: the neon OPEN sign goes off and guests and staff are gone until it opens. Nobody disappears while you can see them from close by.
- **A tip** at a locked door says that the shop is closed, and its hours.
- **Break in**: kick, lockpick or force a locked door. That can set off the shop's alarm.
- It never locks you in, leaves everything alone during missions, and only takes off locks it put on itself.

## You need

| What | Version |
|---|---|
| Leonida, Xbox Series version, running on PC through a runtime | **1.0.2.1** |
| [VISE](https://github.com/letilav0/VISE) | made for **1.2.6** (earlier versions played on 1.2.1) |

## Install

1. Close the game.
2. Download the zip from this page's **Releases** and copy its `plugins` and `scripts` folders into your VISE folder (the folder with `vise_core.dll` in it).

To remove it, delete `plugins\immersive_shop_hours.asi`, `scripts\immersive_shop_hours.luau` and the two `immersive_shop_hours_` files in
`scripts\lib`. It saves nothing.

## Settings

All hours are in `scripts\lib\immersive_shop_hours_settings.luau`, with an explanation at each line. Save the file and the mod reloads at once.
`enabled = false` switches it off.

## Good to know

- 0.6.2 is not confirmed in play.
- **State:** locking and unlocking works in game. The emptying of closed shops was changed in 0.4.1 and is not confirmed yet. New in 0.4.2 and
  not played yet: hotels stay open.
- A place without a door of its own, such as an open front or a stand, stays open.
- Lights inside stay on, and so do signs that only one shop has.
- Type and district come from the shop's name and place, so a shop can be sorted wrong. Please open an issue with its name.
- It takes about 0.05 ms a frame, and stops itself if it ever costs too much. `vise.log` has lines with `immersive_shop_hours:`.

## Build and tests

- `src/build.sh` builds the small helper plugin with clang-cl and VISE's `sdk/include`. It only reads the game's list of doors.
- `python3 tests/build.py all.luau && luau all.luau` runs the script against a stand-in for the game.
- `tools/gen_shops.py` makes the list of places from VISE's catalogue.

## Settings for mods by others

The version is the one it is played with. Others may work too. Close the game before you change an `.ini`.

| Mod | What happens | Settings |
|---|---|---|
| [Leonida Outfitters](https://github.com/SirReborn/leonida-outfitters) (2.3.3, version Immersive) | That version sells its clothes in the game's own stores, so you can only buy them while the store is open. | To shop at any hour, change the hours or set `enabled = false` in `scripts\lib\immersive_shop_hours_settings.luau` |

## Works together with

It works on its own. None of the mods below need it, and it needs none of them.

## My other Leonida mods

- [Immersive Bodies](https://github.com/MasterRoshiHehe/Immersive-Bodies): CBBE bodies with physics, soft breasts, muscles that grow and body presets
- [Immersive Clothing](https://github.com/MasterRoshiHehe/Immersive-Clothing): keeps clothes out of her body and out of each other
- [Open RaceMenu Port](https://github.com/MasterRoshiHehe/Open-RaceMenu-Port): a character editor and outfit menu
- [More Outfit Slots](https://github.com/MasterRoshiHehe/More-Outfit-Slots): more places to save outfits, on the phone
- [Immersive Keep Outfit](https://github.com/MasterRoshiHehe/Immersive-Keep-Outfit): she keeps her outfit after loading and after missions
- [Immersive Hair Growth](https://github.com/MasterRoshiHehe/Immersive-Hair-Growth): hair that grows with time
- [Immersive Gym Training](https://github.com/MasterRoshiHehe/Immersive-Gym-Training): each exercise trains its own muscles
- [Immersive Needs](https://github.com/MasterRoshiHehe/Immersive-Needs): hunger and thirst
- [Immersive Showers](https://github.com/MasterRoshiHehe/Immersive-Showers): a free camera in the shower, her own spoken lines, and a towel afterwards
- [Immersive Undress](https://github.com/MasterRoshiHehe/Immersive-Undress): clothes off and on in layers from the wheel, with animations
- [Immersive Mod Wheel](https://github.com/MasterRoshiHehe/Immersive-Mod-Wheel): a MODS tab in the game's own wheel
- [Immersive Skate](https://github.com/MasterRoshiHehe/Immersive-Skate): Skate 3 skateboarding, with the board as a weapon too
- [Immersive OStim](https://github.com/MasterRoshiHehe/Immersive-OStimLeonida): OStimGTA with the game's own look and controls (adults only)

## Credits

- **letilav0**: [VISE](https://github.com/letilav0/VISE) (MIT), its catalogue of places and its notes on the game's doors.
- **shyncf-source**: [gta6-runtime-hashes](https://github.com/shyncf-source/gta6-runtime-hashes), where that catalogue has its places from.
- **MasterRoshiHehe**: idea, decisions and playtesting. **Claude**: code and text.

## Licence

MIT, see [LICENSE](LICENSE). It covers this mod, not the game.
