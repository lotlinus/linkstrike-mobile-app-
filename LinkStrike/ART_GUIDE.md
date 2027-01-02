# Art guide: swapping the placeholders for real sprites

The soldier is built from layered parts. Each part looks for a PNG in `res://art/soldier/`
named exactly as below. If the file is missing, that part keeps its flat placeholder, so you can
add art one piece at a time and the game always runs.

## Rules
- Characters face RIGHT. Transparent background (cut the magenta out first).
- Skin, clothing and hair art are drawn in WHITE / LIGHT GREY, with dark outlines. The game tints them
  (skin tone, shirt, pants, hair colour), so one set of art gives every outfit. Keep the light areas bright
  (about 90% or more): tinting can only darken.
- "Untinted" art (eye, shoe, jetpack, guns) is drawn in its real colours.
- Body, clothing, shoe, jetpack and eye art is sized automatically from the table in `scripts/sprite_kit.gd`
  (`SPECS`: game pixels per art pixel, joint position, placement). Draw each piece at a similar scale to the
  ones already in `art/soldier/` and it will fit. To resize a piece, change its `scale` in `SPECS`.
- Hair and guns are stretched into a fixed box (tables below), so keep their proportions.

## Soldier parts (all in `art/soldier/`)
| File | Layer | Joint (where it rotates) |
|---|---|---|
| head.png | skin (tinted) | centre. Blank face: no eyes, no hair |
| eye_neutral.png, eye_angry.png, eye_happy.png | untinted | centre |
| torso.png | skin (tinted) | centre |
| shirt.png | clothing (tinted) | centre (the hoodie, drawn over the torso) |
| arm_front.png | skin (tinted) | shoulder at the left end. Arm points RIGHT |
| sleeve_front.png | clothing (tinted) | shoulder, left end |
| hand.png | skin (tinted) | centre. Sits at the end of the arm, in front of the gun |
| arm_back.png | skin (tinted) | top centre. Arm hangs DOWN |
| sleeve_back.png | clothing (tinted) | top centre |
| leg_front.png, leg_back.png | skin (tinted) | top centre (hip). Leg hangs DOWN |
| pants_front.png, pants_back.png | clothing (tinted) | top centre |
| shoe.png | untinted | centre, drawn over the bottom of the leg |
| jetpack.png | untinted | centre, drawn behind the torso |

## Hair (tinted, one pair per style)
`hair_<style>_front.png` is drawn over the head, `hair_<style>_back.png` behind it. Pieces keep their art
proportions: the size and position of each is set in `HAIR_LAYOUT` in `scripts/soldier_rig.gd`
(centre and size in game px). Styles: short, flat, long, afro (front + back) and mohawk (front only).
"bald" has no art. To add a style: add it to `HAIR_STYLES` in `scripts/outfit_db.gd`, drop the PNGs in, and add
its entry to `HAIR_LAYOUT`. A style without a "back" entry has no back piece.

## Facial hair (tinted with the hair colour): `art/soldier/facial_<style>.png`
Styles: mustache, goatee, beard, handlebar. The art is the LEFT HALF only: the character faces right, so the
cut edge sits on the front edge of the face. Position and size: `FACIAL_LAYOUT` in `scripts/soldier_rig.gd`.
Add a style to `FACIAL_HAIR` in `scripts/outfit_db.gd`.

## Guns (untinted): `art/soldier/gun_<weapon id>.png`
Draw them pointing RIGHT, in real colours. Each gun's size, grip point (where the hand holds it) and muzzle point
(where bullets leave) are set in `GUN_SPECS` in `scripts/sprite_kit.gd`, as fractions of the art, so any
proportions work. Ids: vosk, zyrek, gnashar, thrael, kharn, brakk, xurath, dromm, vrask.
The Dromm shell is `art/projectiles/rocket.png` (points right).

## Maps: tilesets and backdrops
Each map has its own tileset image in `maps/`: `bunker_tiles.png`, `factory_tiles.png`, `spaceship_tiles.png`
(a 4x2 grid of square tiles; any size works, e.g. 256x128 or 1024x512, the game scales them to 64px; the factory and spaceship ones start as flat-colour placeholders). Replace them keeping the positions:
1 solid, 2 solid with lit top, 3 thin platform (top 24px), 4 background wall, 5 slope up-right, 6 slope up-left,
7 solid variant, 8 background variant (7 and 8 are sprinkled in for variety).
Collision is separate (the collision layer of each .tmx), so new art never changes how a map plays.

Painted backdrops (optional, wide 21:9, about 2560x1080): `art/maps/bunker_bg.png`, `factory_bg.png`,
`spaceship_bg.png`. They scroll slowly behind the map. Until a file exists, a flat colour is used.
The background wall tile only covers part of each map (rooms in the bunker, the lower half of the factory,
the engine rooms and lower deck of the spaceship); everywhere else the backdrop shows through.

Map layouts: edit `tools/generate_maps.py` and re-run it (`python3 tools/generate_maps.py --preview` also
writes a quick picture of each layout). Spawns and pickups are placed automatically, spread out and mirrored.

## Tips for the AI image tools
Generate one part (or one set of parts) per request, white/grey for tinted layers, on the magenta
background, then cut them out into separate transparent PNGs. Reuse the same style block for every request
so the parts match.

## Menu / UI art (`art/ui/`)
Sliced from the UI sprite sheet. The screens (menu, customize, weapons, settings) are built from these in code
(`scripts/ui_kit.gd`, `scripts/ui_button.gd`); replace a PNG with the same file name to restyle everything at once.
bg_hex (background), panel (framed panel, 9-sliced: 30px sides, 70px header), btn_dark / btn_orange (slanted
menu and tab buttons, lit = orange), action_orange (START, RANDOMIZE), action_dark, pill_off / pill_on (toggle switch),
slot / slot_selected (grid squares; the selected one is drawn 10% bigger for its glow and tick), bar (title plate),
back (round back button), icon_skin / icon_eyes / icon_hair_style / icon_hair_color / icon_facial_hair / icon_shirt /
icon_pants (customize tab icons). Not used yet: slot_locked, rare, epic, legend, action_dark.
The button art has no emblems on purpose, so the text sits on a clean face.


## Sound effects (`sfx/`)
Sound names are listed in AUDIO_NAMES.md.
Phone vibration needs the VIBRATE permission ticked in Project > Export > Android.

## Music (`music/`)
Put your tracks in `music/` as `menu.ogg` and `match.ogg` (mp3 and wav work too; ogg wins if several exist).
Extra match tracks: `match_2.ogg`, `match_3.ogg` ... one is picked at random each match. `menu.wav` and `match.wav` are silent placeholders.

## Bot names (`bot_names.txt`)
One name per line, `#` lines ignored; bots pick from it at random each match. For the exported Android build add `*.txt` (and `*.tmx`)
to Project > Export > Resources > "Filters to export non-resource files". Edit it inside the project and re-export.

## Spaceship art
`maps/spaceship_tiles.png` (4x2 grid: light hull plate, lit-top plate, thin platform, dark wall, two slopes, dark trimmed plate, porthole wall)
and `art/maps/spaceship_bg.png` are now the real art.

## Weapons (alien set)
Nine guns, ids: vosk, zyrek, gnashar, thrael, kharn, brakk, xurath, dromm, vrask. Art is `art/soldier/gun_<id>.png`
(untinted, facing right); grip and muzzle points are in `GUN_SPECS` in `sprite_kit.gd`. Sounds: `sfx/shot_<id>.wav`.
Firing modes are data in `weapon_db.gd` (burst, bloom, pierce, knockback, chain, lifesteal).

## Palette (used by all code-drawn UI)
Midnight #10131C (background), Gunmetal Blue #263449 (panels), Ice Blue #55B9E8 (navigation, survivors, sliders, XP),
Combat Red #F05252 (hunters, health, danger), Frost White #E5E7EB (text, icons). The constants are in `ui_kit.gd`
(MIDNIGHT, GUNMETAL, ICE, RED, FROST). The sprite sheet art in `art/ui/` is still orange-accented until it is regenerated.

## Font
Download a font (suggested: Chakra Petch Bold, or Russo One / Rajdhani Bold, all free under the SIL Open Font Licence from
Google Fonts), rename it `ui.ttf` (or `ui.otf`) and put it in `fonts/`. It is picked up automatically for every label.

## Blood and bodies
Settings > Blood Effects (off by default) turns on droplets and stains. Amounts follow the Performance slider.
Dead soldiers now stay as loose bodies (`corpse.gd`) until that player respawns.
Running: speed follows how far the stick is pushed (full speed at about 75%, a short sprint at the very edge).

## Rounded maps
`tools/generate_maps.py` builds every map from one smooth shape: `maps/<name>_mask.png` (clips the tile art with a dark rim),
a `terrain` object group (collision outline) and a `navgrid` group (bots only). Re-run with `--preview`; add `--tilesets`
only if you want to overwrite the tile art with the placeholder tiles. Radius is `R_SOLID` / `R_AIR` in the script.

## Bunker props (`art/props/`)
Sliced from your bunker sheet: door, door_open (doorway), console_0/1, alarm_0..2, fan_0/1, pipe + steam_0/1, barrel_red, barrel_dark,
ladder, bunk, locker, crates, sandbags. The map places them (tmx group `props`, made by `place_props` in tools/generate_maps.py).
Animated: console (blink), alarm (pulse + red glow), fan (spin). Gameplay: red barrels explode when shot (chain reactions, back after 25 s),
steam pipes burst on a timer (warning puffs, then a jet that hurts). Sizes are set per kind in `map_prop.gd` (KINDS, "h" = height in px).
Doors, doorways, ladders and beds are scenery only.

## Lockdown shutters (`shutter.gd`, art `shutter_*.png`)
Sixteen shutters sit in the bunker's room doorways. Every 48 s one group of them locks down: siren (`sfx/siren.wav`, optional), flashing light,
then the slab drops, stays down about 8 s and rises. Each room has one door of each group, so nobody is sealed in. A fighter under the slab
stops it closing. Bots treat a closed shutter as a wall. Timings are the constants at the top of `shutter.gd`.

## Elevators and flickering lamps (bunker)
`elevator.gd`: three lifts ride the shafts on a loop (6.5 s per trip, 2 s pauses). The platform is one-way, so jetpacks pass up through it.
`lamp.gd`: ceiling lamps flicker at random and all dip together in a brownout every 70 s. Both are drawn in code in the palette (no art files).
Speeds and timings are constants at the top of each script.
