#!/usr/bin/env python3
"""Generates the three large Tiled maps (maps/*.tmx) and their placeholder tilesets.

  python3 tools/generate_maps.py            (needs Pillow: pip install pillow)
  python3 tools/generate_maps.py --preview  also writes maps/preview_*.png (one pixel block per tile)

Maps: Bunker (96x60, carved corridors and rooms), Factory (80x40, open hall with catwalks),
Spaceship (88x48, decks around a central hangar). All three are left/right symmetric so team
spawns are fair. Spawns and pickups are placed automatically (spread out, mirrored), so you can
reshape the terrain below and just re-run. You can also open the .tmx files in Tiled.

Layers of every map:
  tilebg, tile    tile layers (art only: replace maps/<theme>_tiles.png, keep the 4x2 grid of 64px tiles)
  collision       solid rectangles / polygons (physics, independent of the art)
  objects         sp_p_ / sp_a_ / sp_b_ spawns, wp_ pickups
Tile ids: 1 solid, 2 solid with lit top, 3 thin platform, 4 background wall, 5 slope up-right,
6 slope up-left, 7 solid variant, 8 background variant.
"""
import os
import random
import sys
import zlib
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from skimage import measure

T = 64
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, '..', 'maps'))

PICKUPS = {k: 'health' for k in 'wWhfg'}   # every spot is a medic kit spot
SPAWNS = {'p': 'sp_p', 'a': 'sp_a', 'b': 'sp_b'}
SOLID = set('#=/\\')


class Grid:
    def __init__(self, w, h, fill='.'):
        self.w, self.h = w, h
        self.c = [[fill] * w for _ in range(h)]
        self.bg = set()          # (r, c) cells that get the background wall tile
        self.marks = []          # (row, col, char)
        self.props = []          # (kind, x, y, flip) scenery, see place_props

    def put(self, r, c, ch):
        if 0 <= r < self.h and 0 <= c < self.w:
            self.c[r][c] = ch

    def rect(self, r0, c0, r1, c1, ch='#', bg=False, mirror=True, vmirror=False):
        """Fill a rectangle (inclusive). Mirrored left/right by default (slopes flip with it)."""
        spots = [(r0, c0, r1, c1, False)]
        if mirror:
            spots.append((r0, self.w - 1 - c1, r1, self.w - 1 - c0, True))
        if vmirror:
            spots += [(self.h - 1 - r1, a, self.h - 1 - r0, b, f) for (_, a, _, b, f) in list(spots)]
        for (a0, b0, a1, b1, flip) in spots:
            use = ch
            if flip and ch in '/\\':
                use = '\\' if ch == '/' else '/'
            for r in range(a0, a1 + 1):
                for c in range(b0, b1 + 1):
                    self.put(r, c, use)
                    if bg and ch == '.':
                        self.bg.add((r, c))

    def carve(self, r0, c0, r1, c1, room=False, vmirror=False):
        self.rect(r0, c0, r1, c1, '.', bg=room, vmirror=vmirror)

    def solid_at(self, r, c):
        return 0 <= r < self.h and 0 <= c < self.w and self.c[r][c] in SOLID

    def air_at(self, r, c):
        return 0 <= r < self.h and 0 <= c < self.w and self.c[r][c] == '.'


# ---------------------------------------------------------------------------------------- maps

def build_bunker():
    """96x60. Everything is rock; corridors and rooms are carved out. 4-fold symmetric terrain."""
    g = Grid(96, 60, '#')
    V = dict(vmirror=True)
    # outer ring corridor, mid corridor, shafts
    g.carve(3, 3, 8, 92, **V)
    g.carve(3, 3, 56, 8, **V)
    g.carve(28, 9, 31, 86, **V)
    g.carve(9, 22, 50, 25, **V)
    g.carve(9, 45, 50, 50, **V)
    # central hall
    g.carve(20, 34, 39, 61, room=True, **V)
    # rooms off the shafts (with their own doors)
    g.carve(12, 11, 24, 20, room=True, **V)     # west room
    g.carve(19, 21, 23, 21, **V)                # door west room -> shaft
    g.carve(19, 9, 23, 10, **V)                 # door west room -> ring
    g.carve(12, 28, 24, 43, room=True, **V)     # north-west chamber
    g.carve(19, 26, 23, 27, **V)                # door to shaft
    g.carve(19, 44, 23, 44, **V)                # door to centre shaft
    # platforms: stepping plates in shafts, ledges in rooms and the hall
    # (the shafts get elevators instead of stepping plates, see below)
    g.rect(24, 4, 24, 7, '=')                   # ring corridor plates
    g.rect(35, 4, 35, 7, '=')
    g.rect(18, 13, 18, 18, '=')                 # west room ledges
    g.rect(41, 13, 41, 18, '=')
    g.rect(26, 44, 26, 51, '=', mirror=False)   # centre pad
    # a few mounds with ramps in the ring corridors and hall
    g.rect(8, 14, 8, 17, '#')
    g.put(8, 13, '/'); g.put(8, 18, '\\')
    g.put(8, 96 - 14, '\\'); g.put(8, 96 - 19, '/')
    g.rect(38, 40, 38, 55, '#', mirror=False)
    g.put(38, 39, '/'); g.put(38, 56, '\\')
    g.rect(21, 40, 21, 55, '#', mirror=False)   # low roof lip in the hall (cover from above)
    place(g, spawn_a=4, spawn_free=6, guns=10, power=2, health=3, fuel=3, grenade=2, seed=11)
    place_props(g, seed=21)
    # elevators: one per shaft (left, centre, right), riding the whole shaft on a loop
    for x, phase in ((24 * T, 0.0), (48 * T, 8.5), (g.w * T - 24 * T, 0.0)):
        g.props.append(('elevator', float(x), 3232.0, False, {'top': 896, 'phase': phase}))
    # blast shutters in the room doorways (rows 19-23, mirrored down and across). Group 0 doors lock
    # down in even cycles, group 1 in odd cycles, so every room always keeps one open exit.
    for (c, group) in ((21, 0), (26, 0), (10, 1), (44, 1)):
        for (top, bottom) in ((19, 23), (g.h - 1 - 23, g.h - 1 - 19)):
            for cc in (c, g.w - 1 - c):
                g.props.append(('shutter', (cc + 0.5) * T, top * T, False,
                                {'h': (bottom - top + 1) * T, 'group': group}))
    return g


def build_factory():
    """80x40. Open hall: furnace block in the middle, four catwalk levels, side machine bays."""
    g = Grid(80, 40)
    g.rect(0, 0, 1, 79, '#', mirror=False)          # ceiling
    g.rect(0, 0, 39, 1, '#')                        # walls
    g.rect(37, 0, 39, 79, '#', mirror=False)        # floor
    # furnace block with ramps
    g.rect(31, 34, 36, 45, '#', mirror=False)
    g.put(36, 33, '/'); g.put(36, 46, '\\')
    g.rect(29, 36, 29, 43, '=', mirror=False)       # platform above the furnace
    # machine bays at the ends
    g.rect(31, 4, 36, 11, '#')
    g.put(36, 12, '\\')
    g.rect(29, 5, 29, 10, '=')
    # catwalks
    g.rect(30, 16, 30, 27, '=')
    g.rect(23, 18, 23, 31, '=')
    g.rect(16, 8, 16, 21, '=')
    g.rect(9, 24, 9, 55, '=', mirror=False)
    # support columns and crates
    g.rect(24, 26, 36, 27, '#')
    g.rect(33, 18, 36, 20, '#')
    g.rect(17, 40, 22, 41, '#', mirror=False)       # hanging counterweight
    g.rect(2, 36, 5, 37, '#')
    # background wall in the lower half; the painted backdrop shows above
    for r in range(18, 37):
        for c in range(2, 78):
            if g.c[r][c] == '.':
                g.bg.add((r, c))
    place(g, spawn_a=4, spawn_free=5, guns=8, power=2, health=3, fuel=3, grenade=2, seed=7)
    return g


def build_spaceship():
    """88x48. Upper deck, lower deck, central hangar open to both, engine chambers at the ends."""
    g = Grid(88, 48, '#')
    g.carve(4, 3, 10, 84)                           # upper deck
    g.carve(35, 3, 44, 84)                          # lower deck
    g.carve(11, 30, 34, 57, room=False)             # hangar atrium (backdrop shows through)
    g.carve(13, 4, 34, 19, room=True)               # engine chamber
    g.carve(11, 10, 12, 13)                         # shaft to the upper deck
    g.carve(22, 20, 27, 29, room=True)              # mid-level door to the hangar
    # engine chamber contents
    g.rect(20, 5, 20, 10, '=')
    g.rect(40, 8, 44, 15, '#')                      # reactor pedestal (lower deck)
    # hangar: pads, ramps, shuttle mound
    g.rect(24, 36, 24, 51, '=', mirror=False)
    g.rect(30, 32, 30, 38, '=')
    g.rect(44, 40, 44, 47, '#', mirror=False)
    g.put(44, 39, '/'); g.put(44, 48, '\\')
    g.rect(43, 42, 43, 45, '#', mirror=False)
    g.put(43, 41, '/'); g.put(43, 46, '\\')
    # upper deck cover
    g.rect(10, 26, 10, 29, '#')
    g.rect(35, 24, 36, 27, '#')                     # lower deck ceiling lumps
    place(g, spawn_a=4, spawn_free=6, guns=9, power=2, health=3, fuel=3, grenade=2, seed=5)
    return g


# ---------------------------------------------------------------------------------- placement

def place_props(g, seed):
    """Scenery for the bunker: placed on the left half and mirrored (right side is flipped).
    kind -> how many on the left half. Floor items need clear floor under their width."""
    rng = random.Random(seed)
    half = g.w // 2
    used = set()                       # cells taken by scenery or by pickups/spawns
    for r, c, _ in g.marks:
        for dc in range(-2, 3):
            for dr in range(-3, 1):
                used.add((r + dr, c + dc))

    for c in (21, 26, 10, 44):                     # keep scenery out of the shutter doorways
        for r in list(range(17, 25)) + list(range(g.h - 25, g.h - 17)):
            for dc in range(-2, 3):
                used.add((r, c + dc))

    def air(r, c):
        return g.air_at(r, c)

    def floor_ok(r, c, width, head):
        cells = [(r - h, c + dc) for dc in range(width) for h in range(head)]
        if any((rr, cc) in used or not air(rr, cc) or cc >= half - 1 for rr, cc in cells):
            return False
        return all(g.c[r + 1][c + dc] == '#' for dc in range(width))

    def take(cells):
        used.update(cells)

    floor_spots = [(r, c) for r in range(3, g.h - 2) for c in range(3, half - 2)]
    rng.shuffle(floor_spots)
    ceil_spots = list(floor_spots)
    # (kind, count, width in cells, headroom rows, needs background room?)
    floor_items = [('door', 3, 3, 4, True), ('console', 3, 3, 2, True), ('bunk', 2, 3, 2, True),
                   ('locker', 3, 1, 3, True), ('crates', 4, 2, 1, None), ('sandbags', 3, 2, 1, None),
                   ('barrel_red', 5, 1, 2, None), ('barrel_dark', 3, 1, 2, None),
                   ('ladder', 2, 1, 3, True), ('doorway', 2, 3, 4, True)]
    for kind, count, wcells, head, room in floor_items:
        done = 0
        for r, c in floor_spots:
            if done >= count:
                break
            if room is True and (r, c) not in g.bg:
                continue
            if room is None and kind.startswith('barrel') and (r, c) in g.bg and rng.random() < 0.6:
                continue
            if not floor_ok(r, c, wcells, head):
                continue
            cells = [(r - h, c + dc) for dc in range(-1, wcells + 1) for h in range(head)]
            take(cells)
            x = (c + wcells / 2.0) * T
            y = (r + 1) * T
            g.props.append((kind, x, y, False))
            g.props.append((kind, g.w * T - x, y, True))
            done += 1
    # steam pipes hang from the ceiling of open corridors and halls
    done = 0
    for r, c in ceil_spots:
        if done >= 4:
            break
        if g.c[r - 1][c] == '#' and all(air(r + dr, c + dc) and (r + dr, c + dc) not in used
                                       for dr in range(0, 3) for dc in range(-1, 2)) and 3 < c < half - 3:
            take([(r + dr, c + dc) for dr in range(0, 3) for dc in range(-2, 3)])
            g.props.append(('steam', (c + 0.5) * T, r * T, False))
            g.props.append(('steam', g.w * T - (c + 0.5) * T, r * T, True))
            done += 1
    # ceiling lamps that flicker; kept out of the shafts (elevator cables) and doorways
    done = 0
    for r, c in ceil_spots:
        if done >= 8:
            break
        if 21 <= c <= 26 or 44 <= c <= 51 or not (3 < c < half - 3):
            continue
        if g.c[r - 1][c] == '#' and all(air(r + dr, c) and (r + dr, c + dc) not in used
                                       for dr in range(0, 4) for dc in range(-3, 4)):
            take([(r + dr, c + dc) for dr in range(0, 4) for dc in range(-4, 5)])
            g.props.append(('lamp', (c + 0.5) * T, r * T, False))
            g.props.append(('lamp', g.w * T - (c + 0.5) * T, r * T, True))
            done += 1
    # wall lights and fans: mounted on a wall, a little above head height
    done_a = done_f = 0
    for r, c in ceil_spots:
        if done_a >= 5 and done_f >= 3:
            break
        if (r, c) in used or not air(r, c) or not air(r + 1, c) or not air(r + 2, c):
            continue
        if not any(g.c[r + k][c] == '#' for k in range(3, 6)):
            continue
        if g.c[r][c - 1] == '#' and done_a < 5 and (r, c) not in g.bg:
            take([(r + dr, c + dc) for dr in range(-1, 2) for dc in range(-2, 3)])
            g.props.append(('alarm', (c + 0.5) * T, (r + 0.5) * T, False))
            g.props.append(('alarm', g.w * T - (c + 0.5) * T, (r + 0.5) * T, True))
            done_a += 1
        elif (r, c) in g.bg and done_f < 3:
            take([(r + dr, c + dc) for dr in range(-1, 2) for dc in range(-2, 3)])
            g.props.append(('fan', (c + 0.5) * T, (r + 0.5) * T, False))
            g.props.append(('fan', g.w * T - (c + 0.5) * T, (r + 0.5) * T, True))
            done_f += 1


def standing_spots(g):
    spots = []
    for r in range(2, g.h - 2):
        for c in range(2, g.w - 2):
            if (g.c[r][c] == '.' and g.c[r + 1][c] in '#=' and
                    g.c[r - 1][c] == '.' and g.c[r - 2][c] == '.' and g.c[r - 3][c] == '.' and
                    g.c[r][c - 1] != '#' and g.c[r][c + 1] != '#'):
                spots.append((r, c))
    return spots


def pick_spread(spots, n, rng, taken, vw=1.6, prefer=None):
    """Farthest-point sampling over the given spots, away from already taken ones."""
    chosen = []
    pool = list(spots)
    rng.shuffle(pool)
    for _ in range(n):
        best, best_d = None, -1.0
        for (r, c) in pool:
            ds = [((r - r2) * vw) ** 2 + (c - c2) ** 2 for (r2, c2) in taken + chosen]
            d = min(ds) if ds else 1e9
            if prefer:
                d += prefer(r, c)
            if d > best_d:
                best, best_d = (r, c), d
        if best is None:
            break
        chosen.append(best)
        pool.remove(best)
    return chosen


def place(g, spawn_a, spawn_free, guns, power, health, fuel, grenade, seed):
    rng = random.Random(seed)
    half = g.w // 2
    left = [s for s in standing_spots(g) if s[1] < half - 1]
    taken = []

    def take(ch, n, prefer=None, pool=None):
        pool = pool if pool is not None else left
        for (r, c) in pick_spread(pool, n, rng, taken, prefer=prefer):
            taken.append((r, c))
            g.marks.append((r, c, ch))
            g.marks.append((r, g.w - 1 - c, {'a': 'b'}.get(ch, ch)))

    # team spawns hug the outer third, free spawns anywhere, power weapons near the middle
    outer = [s for s in left if s[1] < g.w * 0.28]
    take('a', spawn_a, pool=outer)
    take('p', spawn_free)
    mid = [s for s in left if s[1] > g.w * 0.22]
    take('W', power, pool=mid, prefer=lambda r, c: -abs(c - half) * 2.0)
    take('w', guns)
    take('h', health)
    take('f', fuel)
    take('g', grenade)


def validate(name, g):
    seen = set()
    for r, c, ch in g.marks:
        assert g.c[r][c] == '.' and g.c[r + 1][c] in '#=', f"{name}: bad marker {ch} at {(r, c)}"
        assert (r, c) not in seen, f"{name}: duplicate marker at {(r, c)}"
        seen.add((r, c))
    # everything must be reachable by jetpack (4-connected air with 2 rows of headroom)
    def free(r, c):
        return g.air_at(r, c) and g.air_at(r - 1, c)

    start = next((r, c) for r, c, ch in g.marks if ch == 'a')
    todo, reach = [start], {start}
    while todo:
        r, c = todo.pop()
        for dr, dc in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (r + dr, c + dc)
            if n not in reach and free(*n):
                reach.add(n)
                todo.append(n)
    for r, c, ch in g.marks:
        assert (r, c) in reach, f"{name}: marker {ch} at {(r, c)} cannot be reached"
    open_cells = sum(1 for r in range(g.h) for c in range(g.w) if free(r, c))
    print(f"{name}: {open_cells - len(reach)} open cells not reachable from the spawns (0 is ideal)")
    # corridor sanity: no pocket a player can enter but not leave is checked by the flood fill above


# ------------------------------------------------------------------------------------- output

def tile_gid(g, r, c, rng):
    ch = g.c[r][c]
    if ch == '#':
        top = (r == 0 or g.c[r - 1][c] != '#')
        if top and r > 0:
            return 2
        return 7 if (not top and rng.random() < 0.12) else 1
    return {'=': 3, '/': 5, '\\': 6}.get(ch, 0)


def bg_gid(g, r, c, rng):
    if (r, c) in g.bg and g.c[r][c] != '#':
        return 8 if rng.random() < 0.05 else 4
    return 0


def solid_rects(g):
    rects, open_ = [], {}
    for r in range(g.h + 1):
        runs = set()
        if r < g.h:
            c = 0
            while c < g.w:
                if g.c[r][c] == '#':
                    c0 = c
                    while c < g.w and g.c[r][c] == '#':
                        c += 1
                    runs.add((c0, c - c0))
                else:
                    c += 1
        for key in list(open_.keys()):
            if key not in runs:
                start = open_.pop(key)
                rects.append((key[0] * T, start * T, key[1] * T, (r - start) * T))
        for key in runs:
            if key not in open_:
                open_[key] = r
    return rects


def platform_rects(g):
    rects = []
    for r in range(g.h):
        c = 0
        while c < g.w:
            if g.c[r][c] == '=':
                c0 = c
                while c < g.w and g.c[r][c] == '=':
                    c += 1
                rects.append((c0 * T, r * T, (c - c0) * T, 24))
            else:
                c += 1
    return rects


def write_tmx(name, tileset, g):
    validate(name, g)
    field, loops = write_terrain(name, g)
    rng = random.Random(zlib.crc32(name.encode()))
    oid = [0]

    def nid():
        oid[0] += 1
        return oid[0]

    L = ['<?xml version="1.0" encoding="UTF-8"?>',
         f'<map version="1.10" tiledversion="1.10.2" orientation="orthogonal" renderorder="right-down" '
         f'width="{g.w}" height="{g.h}" tilewidth="{T}" tileheight="{T}" infinite="0" nextlayerid="6" nextobjectid="99999">',
         f' <tileset firstgid="1" name="{tileset}" tilewidth="64" tileheight="64" tilecount="8" columns="4">',
         f'  <image source="{tileset}_tiles.png" width="256" height="128"/>',
         ' </tileset>']

    def layer(lid, lname, rows):
        L.append(f' <layer id="{lid}" name="{lname}" width="{g.w}" height="{g.h}">')
        L.append('  <data encoding="csv">')
        L.append(',\n'.join(','.join(str(v) for v in row) for row in rows))
        L.append('</data>')
        L.append(' </layer>')

    layer(1, 'tilebg', [[bg_gid(g, r, c, rng) for c in range(g.w)] for r in range(g.h)])
    layer(2, 'tile', [[tile_gid(g, r, c, rng) for c in range(g.w)] for r in range(g.h)])
    L.append(' <objectgroup id="3" name="navgrid">')
    for x, y, w, h in solid_rects(g) + platform_rects(g):
        L.append(f'  <object id="{nid()}" x="{x}" y="{y}" width="{w}" height="{h}"/>')
    for r in range(g.h):
        for c in range(g.w):
            ch = g.c[r][c]
            if ch in '/\\':
                pts = "0,64 64,64 64,0" if ch == '/' else "0,0 0,64 64,64"
                L.append(f'  <object id="{nid()}" x="{c * T}" y="{r * T}"><polygon points="{pts}"/></object>')
    L.append(' </objectgroup>')
    L.append(' <objectgroup id="5" name="terrain">')
    for loop in loops:
        pts = ' '.join(f'{x:.1f},{y:.1f}' for x, y in loop)
        L.append(f'  <object id="{nid()}" x="0" y="0"><polygon points="{pts}"/></object>')
    L.append(' </objectgroup>')
    L.append(' <objectgroup id="4" name="objects">')
    counters = {}
    for i, p in enumerate(g.props):
        kind, x, y, flip = p[:4]
        extra = p[4] if len(p) > 4 else {}
        items = ([('flip', 1)] if flip else []) + list(extra.items())
        fl = ('<properties>' + ''.join(f'<property name="{k}" value="{v}"/>' for k, v in items) + '</properties>') if items else ''
        L.append(f'  <object id="{nid()}" name="prop_{kind}#{i:03d}" x="{x:.1f}" y="{y:.1f}"><point/>{fl}</object>')
    for r, c, ch in sorted(g.marks, key=lambda m: (m[2], m[1], m[0])):
        if ch in SPAWNS:
            prefix = SPAWNS[ch]
            counters[prefix] = counters.get(prefix, 0) + 1
            x, y = (c + 0.5) * T, (r + 1) * T
            L.append(f'  <object id="{nid()}" name="{prefix}_{counters[prefix]:02d}" x="{x}" y="{y}"><point/></object>')
        else:
            counters['wp'] = counters.get('wp', 0) + 1
            x, y = (c + 0.5) * T, (r + 0.5) * T
            L.append(f'  <object id="{nid()}" name="wp_{counters["wp"]:02d}" x="{x}" y="{y}"><point/>'
                     f'<properties><property name="weapons" value="{PICKUPS[ch]}"/></properties></object>')
    L.append(' </objectgroup>')
    L.append('</map>')
    with open(os.path.join(OUT, name + '.tmx'), 'w') as f:
        f.write('\n'.join(L) + '\n')
    kinds = {}
    for _, _, ch in g.marks:
        kinds[ch] = kinds.get(ch, 0) + 1
    print(f'{name}: {g.w}x{g.h} tiles ({g.w * T}x{g.h * T}px)  markers {kinds}  outline loops {len(loops)}, points {sum(len(l) for l in loops)}')
    return field


# --------------------------------------------------------------------------- rounded terrain
# The collision and the art are both generated from one smooth shape, so no edge is square.
#   maps/<name>_mask.png   white = terrain. The game uses it as a soft mask over the tile art.
#   "terrain" object group  closed outlines of the playable space (collision, as line segments).
# The old "navgrid" group still holds the plain tile rectangles: bots use it for route finding.
S = 4                  # pixels of map per mask pixel
R_SOLID = 30           # corner radius of rock, in map pixels
R_AIR = 30             # radius of inside corners
PAD = 12


def disk_open(mask, radius_px):
    """Morphological opening with a disk: removes sharp convex corners (rounds them)."""
    r = radius_px / S
    inner = ndimage.distance_transform_edt(np.pad(mask, 1, constant_values=False))[1:-1, 1:-1] > r
    outer = ndimage.distance_transform_edt(~np.pad(inner, 1, constant_values=False))[1:-1, 1:-1] <= r
    return outer


def terrain_field(g):
    k = T // S
    w, h = g.w * k, g.h * k
    solid = Image.new('L', (w, h), 0)
    d = ImageDraw.Draw(solid)
    for r in range(g.h):
        for c in range(g.w):
            ch = g.c[r][c]
            x0, y0 = c * k, r * k
            if ch == '#':
                d.rectangle([x0, y0, x0 + k - 1, y0 + k - 1], fill=255)
            elif ch == '/':
                d.polygon([(x0, y0 + k), (x0 + k, y0 + k), (x0 + k, y0)], fill=255)
            elif ch == '\\':
                d.polygon([(x0, y0), (x0, y0 + k), (x0 + k, y0 + k)], fill=255)
    m = np.array(solid) > 127
    # pad with rock so the map border is never rounded, round, then crop again
    m = np.pad(m, PAD, constant_values=True)
    m = disk_open(m, R_SOLID)                       # rounds the rock's outside corners
    air = disk_open(~m, R_AIR)                      # rounds the inside corners (air = rock's inverse)
    m = ~air
    m = m[PAD:-PAD, PAD:-PAD]
    # thin platforms: pills, added after the rounding so they keep their thickness
    plat = Image.new('L', (w, h), 0)
    pd = ImageDraw.Draw(plat)
    for x, y, pw, ph in platform_rects(g):
        pd.rounded_rectangle([x // S, y // S, (x + pw) // S - 1, (y + ph) // S - 1], radius=ph // S // 2, fill=255)
    m = m | (np.array(plat) > 127)
    # a light closing so a platform meeting a wall gets a small fillet

    m = ndimage.gaussian_filter(m.astype(np.float32), 2.0) > 0.5     # smooths the stair-steps of the arcs
    f = ndimage.gaussian_filter(m.astype(np.float32), 1.1)
    return f


def write_terrain(name, g):
    f = terrain_field(g)
    Image.fromarray((np.clip(f, 0, 1) * 255).astype(np.uint8), 'L').save(os.path.join(OUT, name + '_mask.png'))
    padded = np.pad(f, 2, constant_values=1.0)
    loops = []
    for cont in measure.find_contours(padded, 0.5):
        if len(cont) < 4:
            continue
        pts = measure.approximate_polygon(cont, 0.35)
        if np.allclose(pts[0], pts[-1]):
            pts = pts[:-1]
        if len(pts) < 3:
            continue
        loops.append([((c - 2 + 0.5) * S, (r - 2 + 0.5) * S) for r, c in pts])
    return f, loops


PALETTES = {
    # solid, edge, light(top), platform, platform-top, bg, bg-edge
    'bunker': ((88, 92, 90), (44, 48, 46), (132, 138, 120), (96, 86, 70), (150, 130, 90), (40, 44, 44), (50, 54, 54)),
    'factory': ((104, 84, 76), (52, 40, 36), (170, 130, 60), (110, 100, 96), (200, 170, 70), (56, 44, 42), (66, 52, 48)),
    'spaceship': ((120, 132, 150), (50, 60, 80), (90, 190, 230), (130, 140, 160), (90, 210, 240), (28, 34, 52), (36, 44, 66)),
}


def write_tileset(theme):
    solid, edge, light, plat, plat_top, bg, bg_edge = PALETTES[theme]
    img = Image.new('RGBA', (256, 128), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    def box(i):
        return (i % 4) * 64, (i // 4) * 64

    def col(c):
        return tuple(c) + (255,)

    for i, variant in ((0, False), (1, False), (6, True)):
        x, y = box(i)
        d.rectangle([x, y, x + 63, y + 63], fill=col(solid), outline=col(edge), width=2)
        if variant:
            d.line([(x + 10, y + 16), (x + 40, y + 48)], fill=col(edge), width=3)
            d.ellipse([x + 44, y + 12, x + 54, y + 22], fill=col(edge))
    x, y = box(1)
    d.rectangle([x + 2, y + 2, x + 61, y + 12], fill=col(light))
    x, y = box(2)
    d.rectangle([x, y, x + 63, y + 23], fill=col(plat), outline=col(edge), width=2)
    d.rectangle([x + 2, y + 2, x + 61, y + 7], fill=col(plat_top))
    for i in (3, 7):
        x, y = box(i)
        d.rectangle([x, y, x + 63, y + 63], fill=col(bg), outline=col(bg_edge), width=1)
        if i == 7:
            d.ellipse([x + 22, y + 22, x + 42, y + 42], outline=col(bg_edge), width=3)
    x, y = box(4)
    d.polygon([(x, y + 63), (x + 63, y + 63), (x + 63, y)], fill=col(solid), outline=col(edge))
    d.line([(x, y + 63), (x + 63, y)], fill=col(light), width=4)
    x, y = box(5)
    d.polygon([(x, y), (x, y + 63), (x + 63, y + 63)], fill=col(solid), outline=col(edge))
    d.line([(x, y), (x + 63, y + 63)], fill=col(light), width=4)
    img.save(os.path.join(OUT, theme + '_tiles.png'))


def preview(name, g, field=None):
    s = 8
    img = Image.new('RGB', (g.w * s, g.h * s), (24, 26, 34))
    d = ImageDraw.Draw(img)
    for r in range(g.h):
        for c in range(g.w):
            ch = g.c[r][c]
            x, y = c * s, r * s
            if ch == '#':
                d.rectangle([x, y, x + s - 1, y + s - 1], fill=(110, 112, 120))
            elif ch == '=':
                d.rectangle([x, y, x + s - 1, y + 2], fill=(220, 190, 90))
            elif ch in '/\\':
                pts = [(x, y + s), (x + s, y + s), (x + s, y)] if ch == '/' else [(x, y), (x, y + s), (x + s, y + s)]
                d.polygon(pts, fill=(160, 160, 170))
            elif (r, c) in g.bg:
                d.rectangle([x, y, x + s - 1, y + s - 1], fill=(40, 44, 56))
    if field is not None:
        big = Image.fromarray((np.clip(field, 0, 1) * 255).astype(np.uint8), 'L').resize((g.w * s, g.h * s), Image.BILINEAR)
        base = Image.new('RGB', (g.w * s, g.h * s), (16, 19, 28))
        for (r0, c0) in g.bg:
            ImageDraw.Draw(base).rectangle([c0 * s, r0 * s, c0 * s + s - 1, r0 * s + s - 1], fill=(38, 52, 73))
        rock = Image.new('RGB', base.size, (96, 108, 126))
        img = Image.composite(rock, base, big.point(lambda v: 255 if v > 127 else 0))
        d = ImageDraw.Draw(img)
    colors = {'a': (80, 140, 255), 'b': (255, 90, 90), 'p': (255, 255, 255), 'w': (120, 255, 120),
              'W': (255, 140, 0), 'h': (255, 60, 160), 'f': (80, 220, 255), 'g': (255, 230, 80)}
    for r, c, ch in g.marks:
        d.ellipse([c * s - 1, r * s - 1, c * s + s + 1, r * s + s + 1], fill=colors[ch])
    img.save(os.path.join(OUT, f'preview_{name}.png'))


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    if '--tilesets' in sys.argv:       # only on request: it overwrites the real tileset art
        for theme in PALETTES:
            write_tileset(theme)
    for name, theme, build in (('bunker', 'bunker', build_bunker), ('factory', 'factory', build_factory),
                               ('spaceship', 'spaceship', build_spaceship)):
        grid = build()
        field = write_tmx(name, theme, grid)
        if '--preview' in sys.argv:
            preview(name, grid, field)
