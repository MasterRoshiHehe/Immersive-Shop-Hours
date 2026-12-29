"""Builds immersive_shop_hours_places.luau from VISE's world_poi_catalog.hpp (MIT)."""
import re, sys, math, collections
src, out = sys.argv[1:3]
s = open(src, encoding='utf8').read()
rows = [(n, c[8:], float(x), float(y), float(z)) for n, c, x, y, z in re.findall(
    r'\{"((?:[^"\\]|\\.)*)",\s*"(poi_cat_\w+)",\s*0x[0-9A-Fa-f]+u,\s*(-?[\d.]+)f,\s*(-?[\d.]+)f,\s*(-?[\d.]+)f\}', s)]
rx = lambda *w: re.compile('|'.join(w), re.I)
GAS_SHOP = rx(r'^247', r'^Xero Food', r'^LTD Food', r"^RON Stop'N", r'^Globe Oil Food', r'^Eager Beaver', r'Pump N Go', r'Truck Stop',
              r'Gas\b', r'Pit Stop', r'^Emerald Springs Country Store', r"^Redshaw", r"^Emilio's Auto Center", r'Car Wash')
GUN = rx(r'\bGuns?\b', r'Ammu', r'Firearm', r'Hunting', r'Tackle & Shot', r'Shooting Range', r'Quickscope', r'Martez')
LIQUOR = rx(r'liquor')
BAR = rx(r'(?<!snack )\bbar\b(?! & grill)', r'tavern', r'cantina', r'lounge', r'cabaret', r'^Skeeter', r'^Tiki Touchdown', r'^Dutch Courage',
         r'^Lucky Longhorn', r'^Corked', r"^Mojito Mae", r'^Voodoo Tiki', r'^The Cheeky Mutineer', r'^Trouble & Strife', r'^The Fitz-Gerald',
         r"^Manatee's Rest", r'^NINE1NINE', r'^VYB', r'^Eris$', r'^The Vault', r'^Jack of Hearts', r'^The Banana Hole', r'^The Atoll', r'^Lot6',
         r'^The Rusty Anchor', r'^The Thirsty Wolf', r'^Zotico', r'Drinks Tent', r'^Cocktail', r'Bar & Grill', r'^Igigi')
HAIR = rx(r'\bhair\b', r'salon', r'barber', r'cutz', r'clip & fade')
GROC = rx(r'grocer', r'market', r'convenience', r'mini ?mart', r'supermarket', r'bargain', r'general store', r'country store', r'shopwell', r'cash & carry',
          r'bodega', r'produce', r'pantry', r'quick-mart', r'righto', r'dollar domain', r'food market')
def kind(n, c):
    if c in ('gas_ev',): return None if 'Vehicle Charger' in n else 'gas'
    if c in ('properties', 'banks', 'gyms', 'venues_crime', 'pay_n_spray'): return 'keep'
    if c == 'places' and re.search(r'\bmotel\b', n, re.I): return 'keep'  # rented rooms (Leonida Motels)
    if c in ('areas', 'missions', 'places', 'boats_impound'): return None
    if GAS_SHOP.search(n): return 'gas'
    if c == 'tattoo': return 'tattoo'
    if c == 'gun_stores' or GUN.search(n): return 'guns'
    if c == 'pawn_jewelry': return 'pawn'
    if LIQUOR.search(n): return 'liquor'
    if BAR.search(n): return 'bar'
    if GROC.search(n): return 'grocery'
    if c == 'clothing': return 'hair' if HAIR.search(n) else ('food' if 'Maximo Grill' in n else 'clothes')
    if c == 'bars_food': return {"Alpha Sports": 'retail', "De'Luge S": 'clothes', "Endzone - ": 'retail', "Jackson's ": 'retail', "Two Wheel ": 'retail'}.get(next((k for k in ("Alpha Sports","De'Luge S","Endzone - ","Jackson's ","Two Wheel ") if n.startswith(k)), ''), 'food')
    return 'retail'
P = []
for n, c, x, y, z in rows:
    k = kind(n, c)
    if k: P.append([n, k, x, y, z])
# Some shops are listed at the height of their sign or roof, with a second entry at the door
# ("Little Cuba Souvenir Store" 7.7, "Little Cuba Souvenirs" 1.2). The lowest one is the door's.
for p in P:
    low = min(z for _, _, x, y, z in rows if math.dist((x, y), p[2:4]) < 3)
    if p[4] - low > 2.5: print('height', p[0], p[4], '->', low); p[4] = low
pumps = [p for p in P if p[1] == 'gas']
moved = []
for p in P:  # the shop of a gas station is part of it
    if p[1] in ('grocery', 'clothes', 'retail', 'food') and any(math.dist(p[2:4], g[2:4]) < 30 for g in pumps):
        moved.append((p[0], p[1])); p[1] = 'gas'
# Who a shop is for: the general kinds above split up by name.
SPLIT = {
 'food': [('diner', rx(r'^Down Time Caf', r'waffles', r'diner', r'truck stop')),
          ('fastfood', rx(r'burger shot', r'burger', r'pollo diablo', r'taco', r'pizza', r'homeslice', r'crust fund', r'peewees', r'yuma', r'hotdog', r'glizzies', r'los bollos', r'chihuahua', r'under the bun', r'dicken buns', r'grubbies', r'fresh mexican', r'chido', r'buck.s burgers', r'aficiona', r'temaki', r"alderney joe's", r"po' co", r'cluck', r'speaker', r'marbles', r"chacey's")),
          ('stand', rx(r'stand\b', r'stall', r'kiosk', r'juice', r'ice cream', r'creamery', r'gelato', r'nitrogen', r'milk king', r'scoop', r'cone castle', r'coconut', r'refreshment', r'queen.s cream', r'slush', r'lickety', r'candy', r'snack bar', r'cup & squeeze', r'merry berry', r'sipster', r'soy boy', r'sugar', r'peanut', r'picnic', r'snack shack', r'food counter', r'cocktail hut', r'towels', r'cherry popper', r'ripe guys', r'pith heads', r're:pear', r'salty nut', r'romeo cole ice')),
          ('cafe', rx(r'caf[eé]', r'coffee', r'brew', r'espresso', r'baker', r'bread', r'panader', r'donut', r'dough', r'bagel', r'deli\b', r'bandstand', r'roast', r'cafeter', r'crop circles', r'robusta', r'volcano', r'mezzasega', r'torreri', r"baker's rack", r'dirt merchants'))],
 'bar': [('club', rx(r'cabaret', r'NINE1NINE', r'^VYB', r'^Eris', r'^The Vault', r'^Jack of Hearts', r'^The Atoll', r'^Lot6', r'^Zotico', r'Jagua', r'VIP bar', r'^Acai Dreams')),
         ('hotelbar', rx(r'hotel', r'poolside', r'pool bar', r'rooftop', r'champagne', r'lobby', r'condo', r'apartments', r'country club', r'opera', r'museum', r'beach bar', r'beachside', r'outdoor bar', r'deck bar', r'vineyard', r'rowing club', r'tower', r'zoo', r'raceway', r'living bar', r'corked', r'igigi', r'brasserie', r'RV park'))],
 'clothes': [('streetwear', rx(r'slinger', r'callus', r'stock 305', r'urban legend', r'rogue rag', r'drip drops', r'^mid - ', r'this / that', r'oomph', r'black eagle', r'big shots', r'thongs', r'tropik haze', r'vice style', r'shiners')),
             ('boutique', rx(r'gabriel wexler', r'au courant', r'wells rosa', r'coquina', r'woodhatch', r'delgado', r'señorita', r'barnacle beaut', r'el jardin', r'covgari', r'better you')),
             ('beachwear', rx(r'beach', r'surf', r'swim', r'flip flop', r'sunglass', r'island wear')),
             ('thrift', rx(r'thrift', r'yard sale', r'froogal', r'outfitters', r'farms', r'vaca'))],
 'retail': [('souvenirs', rx(r'souvenir', r'gift', r'beach', r'kahuna', r'lagoon', r'golf', r"siren's", r'whale', r'waves', r'sunshine', r'shipwreck', r'billie', r"claws n'", r'lost mines')),
            ('streetwear', rx(r'callus', r'WHS')), ('boutique', rx(r'covgari', r'florence', r'miller designs', r'telegraphe', r'all that glitters', r'timeless'))],
 'pawn': [('jeweler', rx(r'jewel(?!ry & pawn|ry pawn)', r'blanc', r'brilliant', r'crown', r'donovan', r'icegem', r'joyeria(?! emp)', r'kowalski', r"marshal's", r'^peacock', r'plush', r'rococo', r'skala'))],
}
for p in P:
    p[1] = next((k for k, r in SPLIT.get(p[1], []) if r.search(p[0])), p[1])

# Where it is: party (the beach strip), city (inner Vice City), suburb, town, country.
# Middle and reach of each, from the shops that carry the district's name ("Slinger - Ocean Beach").
AREAS = [
 ('party', 1700, 700, 1700), ('party', 1650, -600, 900),                                             # Ocean Beach, Dalton Island
 ('city', -600, 150, 950), ('city', -950, -1000, 750), ('city', -550, 1100, 750), ('city', 240, 460, 500),  # Downtown, Tequesta/Peacock Bay, Bayside/Crosstown, Waxman
 ('city', -400, 2250, 600), ('city', -1250, 500, 700),                                                # Decor District, Little Cuba, Rockridge
 ('suburb', -650, 1750, 650), ('suburb', -1700, -300, 700), ('suburb', -1700, -2160, 700), ('suburb', -2850, 600, 700),
 ('suburb', -1300, 2700, 900), ('suburb', -1300, -1700, 500), ('suburb', 150, -1800, 900), ('suburb', 1000, 2700, 900),
 ('town', -6500, 3600, 800), ('town', -5400, 3500, 500), ('town', -6750, 250, 900), ('town', -2300, -3300, 800), ('town', -2100, -5600, 1100),
 ('town', -300, 3950, 700), ('town', -2750, 4000, 800), ('town', -1450, 6200, 500), ('town', -5750, 6630, 300), ('town', -4950, -3350, 700),
 ('town', -2950, -6500, 500), ('town', -4300, 100, 500), ('town', -6400, -6360, 300),
]
SHOPS = [p for p in P if p[1] != 'keep']
def area(p):
    hits = [(math.dist(p[2:4], a[1:3]) / a[3], a[0]) for a in AREAS]
    d, k = min(hits)
    if d > 1: return 'country'
    if k in ('town', 'suburb') and sum(math.dist(q[2:4], p[2:4]) < 250 for q in SHOPS) < 4: return 'country'  # on its own
    return k
# Bars and clubs that never close (24), or close in the morning: name begins with, area, hour.
# Every bar entry within 15 m belongs to the same place and keeps the same hour.
# 0.4.2: a bar in a hotel shares the hotel's doors: it never closes (the Y Hotel is home in chapter 4).
for p in Q:
    if p[1] == 'hotelbar' and re.search(r'\bHotels?\b|Lobby', p[0]): p[1] = 'keep'
LATE = [("Jack of Hearts", 'city', 24), ("NINE1NINE", 'city', 24), ("The Banana Hole", 'party', 24), ("Dunk's Bar", 'city', 24),
        ("VYB", 'party', 9), ("The Vault", 'city', 9), ("Acai Dreams", 'party', 8.5), ("Eris", 'city', 8), ("Janus Bar", 'party', 8),
        ("Trouble & Strife", 'city', 7.5), ("Voodoo Tiki", 'suburb', 7.5), ("Lucky Longhorn", 'suburb', 7), ("Delights Cabaret Bar", 'town', 7)]
seen, Q = set(), []
for p in P:
    k = (p[1], round(p[2]), round(p[3]), round(p[4]))
    if k not in seen: seen.add(k); Q.append(p + [area(p)])
NIGHT = [p for p in Q if p[1] in ('bar', 'hotelbar', 'club')]
def late(p):
    if p not in NIGHT: return None
    hits = [(math.dist(p[2:5], q[2:5]), h) for q in NIGHT for n, a, h in LATE if q[0].startswith(n) and q[5] == a]
    d, h = min(hits)
    return h if d <= 15 else None
for n, a, h in LATE: assert any(q[0].startswith(n) and q[5] == a for q in NIGHT), n
Q = [p + [late(p)] for p in Q]
for p in Q:
    if p[6]: print('late', p[6], p[1], p[0], p[5])
Q.sort(key=lambda p: (p[1], p[0], p[2]))
with open(out, 'w', encoding='utf8', newline='\n') as f:
    f.write('--!strict\n-- Immersive Shop Hours: every shop it knows: kind, x, y, z, name, area, and for late bars the hour they close (24 = never).\n'
            "-- Made by tools/gen_shops.py from VISE's world_poi_catalog.hpp (MIT; places from shyncf-source/gta6-runtime-hashes).\n"
            '-- "gas" and "keep" (homes, banks, gyms, garages, venues) are never closed; they are here so their doors are left alone.\nreturn {\n')
    for n, k, x, y, z, a, h in Q: f.write('\t{ "%s", %.1f, %.1f, %.1f, "%s", "%s"%s },\n' % (k, x, y, z, n, a, ', %g' % h if h else ''))
    f.write('}\n')
by = collections.defaultdict(set)
for p in Q: by[p[1]].add(p[0])
print(collections.Counter(p[1] for p in Q)); print('at gas stations:', sorted(set(moved)))
print(collections.Counter(p[5] for p in Q if p[1] not in ('keep', 'gas')))
if '-v' in sys.argv:
    for k in sorted(by): print('\n##', k, '; '.join(sorted(by[k])))
    for a in ('party', 'city', 'suburb', 'town', 'country'): print('\n@@', a, '; '.join(sorted({p[0] for p in Q if p[5] == a and p[1] not in ('keep', 'gas') and (' - ' in p[0] or a == 'country')})))
