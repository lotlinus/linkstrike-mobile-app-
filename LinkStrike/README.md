# Link Strike

Offline jetpack arena shooter. Open this folder in Godot 4.7 and press Play.

## Phase 1 (base game)
- Three maps (Bunker, Factory, Spaceship), one chosen gun, unlimited ammo and fuel, medic kits.
- Sticks and pause sit where LinkStrike had them; zoom is in the pause menu. Stick size, button size and opacity are in Settings.
- Audio: see AUDIO_NAMES.md.
- Bots are LinkStrike's, moved onto this movement and these maps.

## Android export
Use the Android preset. It already includes *.tmx and *.txt and has vibration ticked.
Set your keystore and SDK paths in Editor Settings.

## Powers
Menu > POWER UPS: pick any 4 of the 12. In a match, tap a power button by the aim stick.
Keyboard: 1 to 4 use a power. Bots get 4 random powers.

## LAN play
Menu > LAN PLAY. One phone hosts, the rest join on the same Wi-Fi or hotspot. All phones need the same version.
The Android export needs the internet and Wi-Fi permissions (already ticked in export_presets.cfg).

## Training
Menu > TRAINING. It also opens once on first run.

## Menu art
The menu works with the built-in placeholders. To use your own, add or replace in `art/menu/`:
`background.png` (16:9), `logo.png` (transparent), and `icon_character/weapon/powers/settings/exit/daily/missions/stats/multiplayer/invite.png`
(white on transparent; the game tints them).

## Export (Android)
Godot 4.7: Project > Export > Android. Internet, Wi-Fi and vibrate permissions are already ticked.
