# Tyrain 3.0 · Windows Playtest 79

**[Download the Windows x64 ZIP](https://github.com/Drake-Chance/Tyrain-3.0/raw/refs/heads/playtests/windows/Tyrain-Windows-x64.zip)** · [Releases](https://github.com/Drake-Chance/Tyrain-3.0/releases) · [Watch the new Ship screen](https://github.com/Drake-Chance/Tyrain-3.0/raw/refs/heads/main/docs/gallery/ship.mp4)

You pulled survivors from the wreck of the Lantern convoy. Now the Ministry claims you ordered the strike. Two derelict freighters carry the evidence that can clear your name.

Fly in any direction, raid the freighters and follow stargates into scrolling battles. The same ship carries your equipment, crew contracts and discoveries through the investigation. Tyrain 3.0 is a single-player game in development with Godot 4.7.2.

## Start playing

1. Extract the whole Windows ZIP into a new folder. Run **Tyrain.exe** with **Tyrain.pck** beside it. The engine is included.
2. Choose **Explore**. Accept Jade’s 160 scrap advance at Breakwater.
3. Press **I** to open **Ship**. A new pilot has a spare Twin lance. Select it, then choose **Test fire** to compare it with the Pulse cannon. Press **1** for your current gun or **2** for the Twin lance. Press **Esc** to return, **Enter** to equip it and **Esc** to leave Ship.
4. Press **5**, then **Enter** to jump to Picket Drift. Click the gold diamond to approach The Rift, or open the map with **Tab** and choose a freighter.

Pilots from Playtest 69 onward keep their progress. Earlier versions start a fresh pilot in `explore-v1.json` and leave the prior files untouched. Continuing brings you back to Breakwater. Windows saves live in `%APPDATA%\Godot\app_userdata\Tyrain 3.0`.

## Build your ship

Click a mount **on the ship** or on one of its eleven tiles. Matching spares light up in both Cargo and Stash. Click any spare for a preview. Read the stat changes and set bonuses before fitting it. The displaced part takes its place in storage.

![Comparing Crosswind with the fitted thrusters on a pilot who cleared The Rift](docs/gallery/ship.png)

This pilot would gain guided rockets on dash and 34 shield by fitting Crosswind. The swap also costs 30 speed, 42 pickup range and the Glacier set’s Ice wall. Check the numbers on your own copy. Each drop has its own roll.

The ship stays on the left as you change tools. **Back** closes Ship in one step. A pickup, purchase receipt or flight report opens that same screen with the exact part selected.

| Tool | What you can do |
| --- | --- |
| Parts | Compare, equip, remove, pin, transfer or sell. Switch wings with **Q**. |
| Upgrade | Spend scrap to train a part, tune one bonus or pick a mastery at level 10. |
| Chips | Fit chips at level 4. Pair two weapon colors, match three for a bonus or match six for a special. |
| Builds | Save three ships, change airframes and flight cores, or put together a set from parts you own. |
| Craft | Build a weapon, recover an earned relic, or grow and evolve living equipment under Designs. |
| Storage | Filter and sort both bays, set pickup rules and mark spares to salvage at Breakwater. |

Use **3D view** or **V** to turn the ship. You can still click its mounts. At Breakwater, **F2** tests your preview on a temporary ship. No equipment, XP or scrap changes carry out of the range.

[Equipment tables and controls](docs/pilot-guide.md#build-your-ship) · [See an angled preview](docs/gallery/ship-3d.png) · [Watch the comparison and upgrade](https://github.com/Drake-Chance/Tyrain-3.0/raw/refs/heads/main/docs/gallery/ship.mp4)

### Try your first weapon link

At level 4, open **Ship → Chips**. Fit **Ember** to your main gun and choose **Next weapon**. Fit **Bastion** on your missiles. Both chips come with a new pilot. Hit one enemy with both weapons within 1.65 seconds to trigger **Breach**. The broken ring marks a target taking 30% more weapon damage for three seconds.

The same chips work in free flight and through a stargate. Six chips of one color unlock an active power. Try it at Breakwater with **Try** in Chips, even before you own six.

[Watch Thunderhead in action](https://github.com/Drake-Chance/Tyrain-3.0/raw/refs/heads/main/docs/gallery/powers.mp4) · [Compare all six weapon links](docs/pilot-guide.md#weapon-links)

## Explore

Start with either wreck in Picket Drift. Hunt the officer with the bridge key, defeat the commander and recover the evidence. Visit side holds for lockers and prisoners. The two logs open a route through Crown Reach to the High Court transmitter.

At Breakwater, **1** opens Ship, **2** buys known gear, **3** gambles for a mount, **4** hires a wingmate, **5** opens Waypoints and **6** opens your case file. Each mercenary has one life. Order them into cover before a dangerous attack or leave them safely at port.

| Action | Mouse and keyboard | Controller |
| --- | --- | --- |
| Steer | Hold left mouse or use WASD | Left stick or D-pad |
| Plot a course | Click a location or entrance | View, choose a marker, then A |
| Aim and fire | Hold right mouse | Right stick |
| Interact | E or Enter | A |
| Dash | Shift | RB |
| Pulse | Q | X |
| Six-chip power | R or click the power | LT |
| Cover or attack | C | Press left stick |
| Open Ship | I | Y |
| Open map | Tab | View |
| Recall to port | T | LB |
| Pause | Esc | B or Start |

While paused at Breakwater use **H** or **Y** to change difficulty. Damage interrupts recall. A temporary beacon lets you jump back to the spot you left during the same session.

### Turn a mine against its commander

On Pilot difficulty and above, circling a commander for half a turn can leave a **trail mine** in your path. Leave the yellow circle before it turns red. Steer around it on your next pass or dash through it with **Shift** or **RB**. If the commander is in sight, the mine interrupts the attack and exposes the hull. Keep firing while the health bar is green.

### Recover the second recorder

Board **Cinder Maru** northwest of Breakwater’s jump point in Picket Drift. Open the Officer’s safe or rescue Dockhand Sol. Follow the southern freight lift to **Black Foundry**. Take a side gallery for equipment or dash over the live furnace jets. At the presses, cross the red wire with a dash to expose Hammer and Anvil.

![Hammer and Anvil patrol Black Foundry](docs/gallery/presses.png)

[Watch the crossing and boss fight](https://github.com/Drake-Chance/Tyrain-3.0/raw/refs/heads/main/docs/gallery/black-foundry.mp4) · [Read the route guide](docs/pilot-guide.md#recover-the-second-recorder) · [Compare dash timing](docs/exploration-study.md#when-should-you-save-your-dash)

## Stargates

Gold diamonds open scrolling flights. Coral marks a lock, green a victory. Approach a signal to keep it on the map. At a locked gate, **Track lead** points toward the missing requirement. At an open one, choose **Flight school** for a loaner lesson or **Enter** to take your own ship through.

Move the mouse to steer in a scrolling flight. **Shift** dashes, **Q** or right-click clears shots, **E** activates your six-chip power, **I** pauses in Ship and **Esc** resumes. After the flight, **D** opens your damage log and **Enter** returns you to the point of departure in Explore.

[Find all 21 stargates](docs/pilot-guide.md#stargates) · [Meet the wingmates](docs/pilot-guide.md#fly-with-a-wingmate) · [Descend to Saltglass](docs/pilot-guide.md#descend-to-saltglass) · [Hunt an ace](docs/pilot-guide.md#hunt-a-ministry-ace)

## Controls

In Ship, use **A / D** to change mounts, **[ / ]** to change tools and **Page Up / Page Down** to compare spares. **Enter** activates the highlighted command. **Esc** returns to your flight or briefing.

### Controller

Move the left stick sideways to select a mount. In Parts, move it up to inspect the fitted part or down for a spare. Use the D-pad to browse, LB and RB to cycle matching spares, LT and RT to change tools, A to confirm and B to leave Ship. Flick the right stick sideways to turn the ship.

[Full controls](docs/pilot-guide.md#inputs-and-settings) · [Add your own music](docs/pilot-guide.md#play-your-music-in-a-mission) · [Download the music kit](https://github.com/Drake-Chance/Tyrain-3.0/raw/refs/heads/main/docs/gallery/Tyrain-Music-Kit.zip)

## Develop

Open `project.godot` in **Godot 4.7.2** and press **F5**. For a terminal check, run the following from the source checkout.

```sh
godot --headless --import
godot --headless --script tests/expedition.gd
godot --headless --script tests/explore_outfit.gd
godot --headless --script tests/run.gd
```

[Build and test instructions](docs/development.md) · [Exploration and pacing study](docs/exploration-study.md) · [Flight study](docs/flight-study.md) · [Pilot guide](docs/pilot-guide.md)

The source is on `main`. Windows ZIPs are on `playtests/windows`. OpenTyrian 2000 remains a separate reference. Tyrain runs without any files from the original game.
