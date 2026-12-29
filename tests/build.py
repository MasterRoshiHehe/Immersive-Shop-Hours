import sys, pathlib
r = pathlib.Path(__file__).resolve().parent.parent; out = sys.argv[1]
rd = lambda p: pathlib.Path(p).read_text(encoding='utf8').replace('\r\n', '\n')
w = lambda head, body: head + '\n' + body + '\nend\n'
pathlib.Path(out).write_text(
    w('local function SETTINGS_SRC()', rd(r/'scripts/lib/immersive_shop_hours_settings.luau')) + w('local function REAL_PLACES()', rd(r/'scripts/lib/immersive_shop_hours_places.luau'))
    + w('local function LOAD(vise: any, require: any)', rd(r/'scripts/immersive_shop_hours.luau').replace('export type','type')) + rd(r/'tests/sim.luau'), encoding='utf8')
