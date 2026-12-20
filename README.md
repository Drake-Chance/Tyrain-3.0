# Tyrain 3.0 · Windows Playtest 2

Pilot the Kestrel in a single-player scrolling shooter built in Godot 4.7.2. Choose a sector, collect parts, and change your equipment during flight. Each of the three sectors has six stretches of formations, a midsector interceptor and a two-phase flagship. Allow about 3–5 minutes per successful flight.

## Start playing

1. Extract the entire ZIP into a fresh folder. Keep **Tyrain.exe** and **Tyrain.pck** together. Start **Tyrain.exe** on Windows x64. On Linux x86-64, run `./Tyrain.x86_64` (use `chmod +x Tyrain.x86_64` if needed).
2. Pick a sector along the bottom. Press **Enter** to launch. On a new profile, try **E** first to fit the purple Twin Lance.
3. Move your mouse over the playfield. The ship follows without a click. A white reticle shows the destination on longer moves. Weapons fire automatically. Use **right-click** when surrounded.

| Sector | Route | Flagship |
| --- | --- | --- |
| 1 · The Rift | Orbital stations, wedge formations and crossing squadrons | Warden fires sweeping fans |
| 2 · Ember Fault | Volcanic canyons, diving wings and heavy escorts | Furnace splits its fire around you |
| 3 · Neon Reach | City towers, pincers and rail batteries | Archon launches rotating rings |

## Controls

| Input | Action |
| --- | --- |
| Mouse movement | Steer in flight |
| WASD or arrows | Take over steering until you move the mouse again |
| Shift while moving | Dash with brief invulnerability |
| Right-click or Q in flight | Fire a pulse to clear incoming shots and beams, and damage enemies |
| F | Toggle automatic gunfire |
| Space or left mouse | Fire manually |
| I or Esc during combat | Pause for inventory or resume. Losing focus also pauses the flight. |
| M / B | Mute all audio / toggle music |
| 1, 2, 3 in hangar | Select a sector |
| Left click on a part | Inspect its stats and compare with the installed part |
| Drag | Move cargo or swap compatible parts |
| Right click, double click or E in inventory | Equip or unequip |
| Enter | Launch, resume or return after a sortie |

A pulse starts charged and refills after 12 kills. Red arrows mark a laser lane shortly before it fires. Fly over green crosses to repair the ship or orange lightning bolts for eight seconds of faster fire. Shields recharge between hits. After the interceptor and before the flagship, the ship gets up to 40 hull points, full shields and a fresh pulse.

## Equipment and progression

Eight mounts control main fire, homing missiles, targeting, reactor output, shields, hull, thrust and collection. The 32-slot cargo bay starts with 14 spare parts. The pulse cannon fires single shots, the twin lance fires two lighter rounds and the scattergun fires a wide burst. Damage is the base value before the weapon's shot multiplier. A backup gun works if the main mount is empty. Missiles require a launcher.

Each part rolls a primary stat. Rare parts add a random bonus, epic parts get two, and legendary parts also have a perk specific to their mount. Defeating the flagship guarantees a legendary. Each equipped part gains 3 XP for a light ship, 8 for a heavy or rail ship, 30 for an interceptor and 60 for a flagship. A part keeps its level and XP when moved. Levels improve its primary stat up to level 10.

Spend scrap to buy the next level or select Salvage twice to recycle unwanted cargo. When cargo is full, new legendary pickups wait for the next free slot. Other overflow converts to scrap. Parts that drift off screen are lost. Drops still on screen at the end of a flight are recovered.

Equipment, XP, scrap and pending legendary rewards persist through defeat. Closing the game ends the sortie. The game uses the original Playtest 1 save at `user://hangar-v1.json` under the Godot user data folder for Tyrain 3.0. Back it up before switching between builds since Playtest 1 cannot retain queued rewards.

## Develop

Import project.godot in Godot 4.7.2 and press F5, or run these commands from the checkout. The prepared cloud machine uses `. /workspace/.tyrain-godot/activate` before Godot commands.

```sh
godot --headless --import
godot --headless --script tests/run.gd
godot
```

The tests use isolated saves and fly through the three routes using mouse targets. With a display, `godot --script tests/screens.gd` captures hangar, flight and boss images under user://. The included art and music are ready to use. To regenerate them, tools/sky.py and tools/worlds.py use Python, NumPy, Pillow and SciPy. The loop in tools/soundtrack.py uses NumPy and FFmpeg.

Install matching Godot export templates before building releases.

```sh
mkdir -p exports/linux exports/windows
godot --headless --export-release Linux
godot --headless --export-release Windows
```

Include GODOT-NOTICES.txt when distributing the builds.
