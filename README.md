# Tyrain 3.0 · Windows Playtest 76

**[Download for Windows x64](https://github.com/Drake-Chance/Tyrain-3.0/raw/refs/heads/playtests/windows/Tyrain-Windows-x64.zip)** · [Releases](https://github.com/Drake-Chance/Tyrain-3.0/releases) · [Exploration study](docs/exploration-study.md) · [Music kit](https://github.com/Drake-Chance/Tyrain-3.0/raw/refs/heads/main/docs/gallery/Tyrain-Music-Kit.zip)

You pulled the survivors of the Lantern convoy from the wreckage. The Ministry put your name on the firing order. Two derelict freighters still carry the evidence that can clear you.

**Explore** begins at Breakwater. Fly in any direction, raid the freighters and follow gold stargates into scrolling battles. The same ship carries your equipment, earnings and discoveries between them. This is a single-player playtest built in Godot 4.7.2.

**[Find Black Foundry](#recover-the-second-recorder)** · [Watch the crossing and boss fight](https://github.com/Drake-Chance/Tyrain-3.0/raw/refs/heads/main/docs/gallery/black-foundry.mp4) · [How Bellwire changes the way you fly](docs/exploration-study.md#when-should-you-save-your-dash)

**[Meet the wingmates](#fly-with-a-wingmate)** · [Watch the same encounter with three pilots](https://github.com/Drake-Chance/Tyrain-3.0/raw/refs/heads/main/docs/gallery/wingmates.mp4) · [Compare contracts and flight results](docs/wingmate-study.pdf)

**[Watch the Saltglass highlights](https://github.com/Drake-Chance/Tyrain-3.0/raw/refs/heads/main/docs/gallery/saltglass-flight.mp4)** · [Find the descent](#descend-to-saltglass) · [Compare four loadouts](docs/saltglass-study.pdf)

| Picket Drift | The Rift |
| --- | --- |
| ![A gold stargate on the approach from Breakwater](docs/gallery/picket-drift.png) | ![A crossing shows the destination, flight time and relic](docs/gallery/gate-briefing.png) |

[First launch](#start-playing) · [Free flight](#explore) · [Stargates](#stargates) · [Build your ship](#build-your-ship) · [Flight controls](#controls) · [Controller](#controller) · [Development](#develop)

## Start playing

1. Download the **Windows x64 ZIP** above. Extract the entire archive into a fresh folder and run **Tyrain.exe** with **Tyrain.pck** beside it. The engine is included. GitHub’s source archives contain the project files.
2. Press **Enter** for **Explore**. Accept the advance, then press **Enter** to open Waypoints and **Enter** again to fly to Picket Drift. To try a different gun first, use **1 → Enter → Esc** in port.
3. Click the gold stargate ahead to approach it and inspect The Rift. Read the reward and flight time, try Flight school on a loaner ship or cross with your own ship. Going straight for the freighters is also a valid start.
4. Open **Tab** to see your current objective and chart a course. Fly to either freighter to begin investigating the warrant.

**Saves** carry forward from Playtest 69. Coming from Playtest 68 or earlier starts a new pilot in `explore-v1.json` and preserves the previous files. Continue returns you to Breakwater with your equipment, contracts, losses, rescues, case progress and discovered gates. Your audio, display, control and difficulty settings carry over. Windows saves live in `%APPDATA%\Godot\app_userdata\Tyrain 3.0`.

## Stargates

Gold diamonds mark open stargates, coral marks a lock and green marks a victory. Approach a signal to add it to your chart. Bulkheads can block the scan. You can fly past the gate now and come back later. Hover over a charted signal to see its time and reward. Click a name or marker to plot your approach.

* **At the gate** use **O** to outfit your ship, **F2** for Flight school or **Enter** to cross. Use left and right to adjust a blockade’s Overrun rank or choose a living part at the Hive and Gauntlet.
* **At a lock** choose **Track lead** with **L** or gamepad **Y**. Follow the bearing to the missing requirement, through the next waypoint or freighter and back to the original gate. Selecting another pin replaces this lead. Tracking lasts until you return to the title or change warrants.
* **Through the gate** the terrain scrolls forward automatically. Move the mouse to steer, right-click to pulse and use Shift to dash. **I** pauses for a refit. An enlisted pilot holds the gate safely and can [send support](#fly-with-a-wingmate).
* **Coming back** press **Enter** after a win or loss to return to the same place in Explore. Your crew, enemies and damage from free flight are preserved. Drops, experience and unlocks come back with you. To withdraw, pause with **Esc**, select **End flight** and confirm.

<details>
<summary>Where to look for all 21 stargates</summary>

| Region | Blockade | Ferry escort | Frontier | Hidden strike → Vault |
| --- | --- | --- | --- | --- |
| Picket Drift | The Rift | Lifeboats | Iona | Ghost Current → Undertemple |
| Cinder Maru | Ember Fault | The firebreak | Red Mesa | Magma Siphon → Iron Hollow |
| Blue Mercy | Neon Reach | Silent city | Nacre | Blackout → Amethyst Choir |

Crown Reach holds The Boneyard and three carrier hunts, Rook, Crucible and Silkworm. High Court hides the Hive and the seven-flagship Gauntlet. Each blockade offers five Overrun ranks for a total of 36 scored flights per difficulty. Regular blockades take roughly three to five minutes. A hidden strike takes 78 seconds.

Follow Jade’s ferry through the three escorts in order. Iona leads to Red Mesa and Nacre. Clearing either leads to Sundown in The Boneyard. Destroy a gold dish in a blockade to expose its hidden strike. Destroy all six marked targets in that strike and intercept the gold ring to trace a vault.

</details>

## Explore

### Your first trip

1. Accept [Jade’s offer](docs/gallery/warrant.png) for a one-time **160 scrap** advance. In Breakwater, click a service, press its number, or fly close and press **E**. Try **1 → Enter** on a fresh pilot to fit the Twin lance. Press **Esc** to close a panel.
2. Open **4** for [Mercenaries](docs/gallery/mercenaries.png). Rook fires a fast twin cannon, Kit repairs your hull in battle and Nox fires heavy volleys. **Each has one life per pilot profile.** Hire one at a time. Select your wingmate again to leave them safely in port or call them back for free. If killed, they stay dead through reloads and new warrants. You can hire a surviving pilot or finish solo.
3. Press **5 → Enter** to reach Picket Drift. Use the gold stargate or open **Tab** and click either freighter to approach and board. Movement cancels the course. You can also steer toward any entrance and press **E** nearby.
4. Hunt the named officer for the bridge key. Fly through the east bulkhead and defeat the boss. Check the side holds for lockers and green detention pods. Defeat the jailer, then open the pod to rescue a witness. The three witnesses aboard Cinder Maru, Blue Mercy and High Court award a living part for your priority slot, or a Fang bloom if none is set.
5. Take the west exit or return to port. After both freighters, take Picket Drift’s north gate to Crown Reach, defeat Marshal Pell and board High Court. Defeat Voss to broadcast the evidence. You can keep exploring or start a tougher replay from **Case file → New warrant** in town. New warrants change patrol composition and hatch routes, reopen lockers and reset waypoints. They preserve gear, earnings, wins and crew deaths.

| Flight input | Action |
| --- | --- |
| WASD, arrows or hold left mouse | Steer in any direction. With the mouse, bring the pointer toward the center to slow down. Release to stop. |
| Tap left mouse | Plot a route around walls or approach an entrance. Tap an entrance under the ship to open it. Drag away to leave. Steering takes over from a plotted course. |
| Right mouse held | Aim and fire at the pointer while flying independently. Automatic fire tracks nearby enemies by default. Hold Space for target tracking with auto-fire off. |
| Shift, Q | Dash through danger or clear nearby rounds with a pulse. Kills shorten the pulse cooldown. |
| C | Order your wingmate into cover or back on attack. In cover, your pilot shares shields with them and a pulse repairs 16 wing hull. |
| E, Enter | Board a ship, take a gate or open nearby cargo. |
| Tab | Pause for the area map and case file. Click to fly, or right-click a marker to pin it for manual navigation. Use arrows and **Q** or D-pad and **X** to pin. Click the bearing at the screen edge to take its route. |
| I | Open both bays, compare and equip gear. Use **O** here for full outfitting. Select a sidekick and use Q to switch wings. |
| T | Return to port. Taking damage interrupts the jump. Use the marked waypoint to return to that spot during the session. |
| F | Toggle automatic fire. On a controller use the right stick to aim and fire independently, or hold RT to shoot at nearby threats. |
| Esc | Pause, resume or save and exit. **S** or gamepad **X** opens Settings. **H** or gamepad **Y** while paused in port changes difficulty. |

### Fly with a wingmate

Click the **Wing bay** at [Breakwater](docs/gallery/breakwater.png) or press **4** to choose a pilot. On attack, look for two small gold arrows around a shot coming your way. Steer toward it and dash through with **Shift** or **RB**. A perfect dodge calls your pilot into action. An equipped Razor can catch the shot for you on a head-on dash.

| Pilot | Hire | Support on a perfect dodge |
| --- | ---: | --- |
| Rook Vale | 70 | Crossfire sends him across your bow, firing bursts at nearby ships. |
| Kit Arden | 100 | Patch kit restores hull and shield and clears shots around you. |
| Nox Sato | 135 | Rail burst pierces enemies in a line. Draw a patrol into a corridor for him. |

**Keep them alive.** Press **C** or click the left stick to call your pilot into cover. They stop attacking and share your shield once they catch up. Use Pulse to repair them, switch back when the danger passes, or take them home. Each fallen pilot leaves a light on the bay. Click it to read their record.

**Crossing a gate** keeps an enlisted pilot safe. Set their order before you cross. On attack they send support through the gate when you dash through a shot or skim past one while moving. In cover they hold fire. Gate support recharges in 17, 16 or 15 seconds by rank.

**Service XP** goes to the enlisted pilot in either stance. Free flight awards 1 per regular kill, 3 per elite and 6 per boss. A gate victory earns 12. Practice, withdrawal and staying in port earn none. A recruit becomes a Wingmate at 12 XP and a Veteran at 72. Each promotion strengthens their ability and shortens the wait between calls in free flight from 10 to 9 to 8 seconds. Existing crews begin with a blank service record.

### Take the bridge

Open **Tab** on a freighter or aboard High Court. Select the commander on the east side to see the key holder, tactics and reward. The first course takes you to the officer if the bridge is still sealed. Rescue a detained witness before the fight for a tip over the radio.

| Commander | Opening | Counter |
| --- | --- | --- |
| Warden Krail | The armored bow closes and orange strips mark the furnace blast. | Fly around the bow and fire at the green vent. Below half hull, dash through his ram. |
| Director Ives | A green capsule travels to her ship. | Catch it to restore up to 24 shield and cancel her cuts. Leave the circles before she floods the ward. |
| Chancellor Voss | Each artillery mark follows your last position. | Draw the marks onto her ship and dash away. Enter the eye of a sweep to drop her shield. |

Fire while the hull reads **Exposed**. At half hull, each commander changes attacks and the music shifts. **I** or **Y** on the evidence screen takes you to the exact legendary part you recovered. If both bays are full, free a slot to collect it.

| Cinder Maru | High Court |
| --- | --- |
| ![Sol points out Krail’s vent during the furnace attack](docs/gallery/krail.png) | ![Voss reverses her transmitter sweep in overdrive](docs/gallery/voss.png) |

### Recover the second recorder

Someone loaded two recorders onto **Cinder Maru**. Only one reached the bridge. Board the freighter in northwest Picket Drift and open **Tab**. Open the **Officer’s safe** in the southeast hold or rescue **Dockhand Sol** in the southwest. Either reveals a freight lift in the south hold. If you already did one of those things on this warrant, the lift is waiting.

| Cross the smelter | Cut the wire |
| --- | --- |
| ![Steam and fire vents along the central bridge at Black Foundry](docs/gallery/foundry.png) | ![Hammer and Anvil power their shields through a moving cable](docs/gallery/presses.png) |

1. **Pick a route.** Cross on green, wait out an ignition or dash through a live jet. The two cooler galleries have patrols and lockers. The north locker holds an Aegis field and the south holds an Arc emitter. You can come back for both.
2. **Split the pair.** Fly east to the casting bay. Dash through the red wire between Hammer and Anvil with **Shift** or **RB**. The short exposes both ships to 50% more damage.
3. **Watch the survivor.** During Reel, duck inside the green ring, stay beyond the sweep or dash through the live arm. A successful cut drains 10% of the coil and stuns the ship.
4. **Claim the recording, 180 scrap and Bellwire.** This legendary sidekick fits either wing. A light on the weapon means a dash can arc through up to three nearby enemies. Try it in free flight and in a stargate. Fit both locker items with Bellwire for three Storm chips, worth +6% critical chance and +12% fire rate before the parts’ own attributes.

The west lift takes you back to the same hold. **T** returns you to Breakwater and leaves a temporary beacon for the trip back. Choosing another destination clears the beacon. The lift remains open for the warrant. The tape changes what you hear from Jade and Voss. You still need both freighter logs.

Waypoints remembers which bridge keys and logs you have. A tracked flight or bounty comes first, followed by an active beacon, then an unfinished destination you can reach. Select **Cinder Maru** after the rescue to read the recording. Starting another warrant clears the clues, lockers and kills. You keep the gear.

### Intercept a convoy

Look for the gold freight symbol on the Waypoints board. In flight, open **Tab** and select the moving convoy to preview its cargo. Plot a course to follow the ship or steer into its wake yourself. The escorts stay with it until you close in.

1. Get behind the engines. Fire while the arc is green. Each drive has its own health bar.
2. If the wake turns red, dash across it. The Crown Mint always has this defense. The Tithe Runner gains it on Veteran, Ace or a later warrant.
3. Once both engines stop, stay inside the transfer ring for 1.6 seconds. Use **I** or **Y** on the pickup notice to compare your prize. Each convoy pays once per warrant. Your first copy is pinned.

| Convoy | Where it appears | Prize |
| --- | --- | --- |
| Tithe Runner | Southwest in Picket Drift after a local stargate victory or your first freighter log | **Wake coil** thrusters halve dash cooldown. Gain 105 scrap. |
| Crown Mint | Northwest in Crown Reach | **Resonance core** restores 5 shield per kill. Gain 175 scrap. |

| Track the Tithe Runner | Disable its drives |
| --- | --- |
| ![Map with both drives and the gear reward](docs/gallery/intercept.png) | ![Flying behind a Ministry convoy and targeting the second engine](docs/gallery/wake.png) |

### Descend to Saltglass

Win a stargate flight in Picket Drift or capture the Tithe Runner. Open **Tab** and plot a course to the planet in the east. Your first landing adds Saltglass to Breakwater’s Waypoints board.

The Ministry has a dredge anchored off the coast. **Destroy any two pumps** to drop its shield. The one you leave running feeds an extra attack to Dredge Nine. Close within 360 m and press **Q** or gamepad **X** while a pump charges to break its defenses. Hit the exposed core for 50% extra damage.

| Pump left running | Attack | How to escape |
| --- | --- | --- |
| Intake | Geyser | Move clear of the marked row. |
| North lift | Shear | Sidestep the beams, then move back to center. |
| South lift | Bloom | Cut inside the fan. |

Cross the gap in Dredge Nine’s wave or dash through it to stun the ship. Watch the bow when the captain cuts the moorings. Sink her for **180 scrap** and a **Hatchling** wing that launches a swarm on Pulse.

| Tideworks | Dredge Nine |
| --- | --- |
| ![The Intake charging its geyser over a coastal bridge](docs/gallery/saltglass.png) | ![Dredge Nine preparing a wave across the bay](docs/gallery/breaker.png) |

<details>
<summary>Secret in the southern shallows</summary>

Cut all three pumps before or after the boss fight. Follow the green lights along the south coast by hand or plot a course to the nursery. Each one saves your progress. The first restores your shield, the second readies Dash and Pulse, and the last awards **Molt jets** that leave live spores when you dash. Both living rewards start at level 6 or higher and wait for space if your bays are full.

Equip both to activate the two-piece **Brood** bonus. Every eighth kill sends three larvae after a nearby enemy. Additional living parts grow the swarm.

</details>

### Hunt a Ministry ace

Look southeast on the Picket Drift map for Lt. Mara Pike. Hover over her badge or use the D-pad to inspect her squad and see the reward. Each region has an optional ace. The bounty list appears after your first win against Pike or a visit to a second region. **L** or **LS** cycles through known pilots on the map. Pin a target with **Q** or **X** to follow it through port. Press **Enter** or **A** to approach.

| Region | Ministry ace | Counter | Prototype |
| --- | --- | --- | --- |
| Picket Drift | Lt. Mara Pike | Dash across her charge path. | **Slipjet** thrusters fire missiles when you dash with a rack fitted. |
| Cinder Maru | Cmdr. Rusk | Pulse before the mines burst. | **Shattercap** missiles hit harder against wounded targets. |
| Blue Mercy | Dr. Vela | Dash through the shield links to her escorts. | **Lifeline** repairs a critically damaged hull once per sortie. |
| Crown Reach | Marshal Sable | Fly through a gap or dash through the ring. | **Eventide** rewards close-range gunfire. |
| High Court | Judge Tern | Wait for the crosshairs to lock, then leave both lines. | **Verdict** releases shards every fifth kill. |

Each ace pays once per warrant. Inspect a cleared badge to read the intercepted record. Your first copy of a prototype is pinned. If both bays are full, it waits for a free slot.

| Pike lines up a charge | Compare her thrusters |
| --- | --- |
| ![Pike telegraphs her approach in gold](docs/gallery/pike-charge.png) | ![Two thruster options with Slipjet selected](docs/gallery/slipjet.png) |

### Distress calls and freighter hazards

Clear a stargate flight in each of the first three regions. Follow the [green rescue cue](docs/gallery/after-rift.png) after returning, or come back later. Each checkpoint saves as you reach it. Returning from a past playtest with a victory in the region also unlocks its call. Hover over a rescued ship at Breakwater to review its permanent benefit.

| Region | Rescue | Benefit |
| --- | --- | --- |
| Picket Drift | Fly through the three escape pods west of the Rift. | Dash recharges 12% sooner. |
| Cinder Maru | Stay inside the tug’s ring while slipping clear of the orange cutting beam three times. | Pulse recharges 15% sooner. |
| Blue Mercy | Meet the medical shuttle in the east passage. Lead it south inside its ring. | Your hull and surviving wingmate recover between fights. |

Aim at a fuel cell to chain an explosion through a patrol. Break a green repair unit and stay inside the cloud to restore damaged hulls and shields. Shoot a sentry while its beam locks, or pulse nearby. Bulkheads block the effects. Repeat warrants rearrange the passages while preserving rescue progress and the bridge seal.

### Breakwater services

* **1 · Stash** shows green corners on unreviewed drops from this session. **N** or controller **LT** inspects the next find, rarest first. **T** transfers the selected part, **Enter** equips it and **X** twice sells it in town. Saved, pinned and socketed parts are protected. In port, **L** opens Manage for sorting and bulk salvage. Press **L** again there to set loot rules.
* **2 · [Outfitter](docs/gallery/arcade-shop.png)** sells exact parts. **3 · Gamble** lets you choose a slot and roll a random model and stats for scrap. Odds are 45% common, 35% rare, 16% epic and 4% legendary. Both shops show the current price and require free storage.
* **4 · Mercenaries** manages the roster. **5 · Waypoints** jumps to previously visited areas. **6 · Case file** shows objectives, witnesses and progress.

The outfitter and stash compare actual ship totals, including model tuning, fitted chips and set bonuses. Look for matching spares before buying another copy. Choose a wing with **Q** before buying a sidekick. Use **0** for the tenth slot. [Gamble](docs/gallery/gamble.png) reveals the part and its effect on your build. After a purchase press **I** or gamepad **Y** to select that exact part, even if it went straight to reserve.

* **Compare a mount.** Click a part in the top row of Cargo & stash. The outlined replacements include both bays. Click the mount again to cycle. **F** or **RT** toggles mount selection. Move left or right to switch mounts and up or down to compare parts. To review the fitted unit when you have no spares, press **O** or **RS**.
* **Inspect a drop.** Press **I** or **Y** while its pickup notice is visible. The hold opens on that copy, even if a rarer part is waiting. During a level-up notice **O** or **RS** selects the part that grew. At level 10 this opens its first free mastery choice.
* **Watch your charge.** Charge masteries, three Tidal parts and complete level 7 sets light up three cells beside your scrap counter. When full, your next targeted volley activates your charged gun or set power. Pulse commands Echo and Relay wings. Dash triggers Feral volleys and Razor deflections.
* **Adjust flight feedback.** An arc around your hull points toward incoming hits. In Settings, Reduced motion centers the camera and Controller vibration sets the strength of impacts, dashes and pulses.

Press **O** at port, in your inventory or at a gate for full outfitting. Press **Enter** or **Start** to go back to Cargo, port or the gate. During a scrolling flight this resumes play. **Esc** or **B** closes the spare list or cancels a pending sale first. Open Settings with **F3** or **RB → Start**. Explore and scrolling battles share your airframe, gear, part XP, scrap and stash. Each uses its own flight model and cooldowns. Manual sidekick commands and six-chip specials are available during gate flights.

## A first build to try

1. In port, press **1 → Enter → Esc** to equip the Twin lance. Swap back and compare the firing patterns. Use **O** to inspect all your mounts.
2. Hire Rook and practice cover orders. If the wing starts taking fire, press **C** and use **Q** when ready. Return to Breakwater to restore both ships.
3. Clear The Rift for Crosswind. Equip the thrusters and dash to fire a fan of guided rockets.

Defeat leaves your gear, levels and scrap intact. Windows profiles are in `%APPDATA%\Godot\app_userdata\Tyrain 3.0`. Extract an update into a fresh folder.

### Practice a difficult encounter

Press **F2** on the title screen, click **Practice** or pull **RT**. The Flight manual includes eight short playable lessons. Choose one with **1–8**, the arrow keys, the D-pad or the mouse. Press **Enter** or **A** to launch.

* Press **R** or **Y** to cycle through a loaner, your equipped ship and up to three saved builds. The Razor drill requires a Razor part and the shield drill needs at least 32 shield capacity. A suitable loaner is always available.
* Choose **H** or **LT** for an optional **Ace** challenge in lessons **3, 5, 6, 7 and 8**. Dodge three cutter locks, mine all seven cores, kill the Glasswyrm after its hearts on Overrun V, sever both Empress claws or evade three narrow solar tides. The Ace boss loaners include Firestorm for the Glasswyrm and Mirror for the Empress. Use **E** or **Y** in combat to activate them.
* Results compare time, progress and remaining hull with your previous attempt in that lesson and mode. Press **R** or **Y** there to immediately try the next eligible ship. Practice uses copies of your equipment. Check the illustrated preview for the mounted parts, set wings and core of a personal ship.
* Learn to catch shield fragments, dash through a repair drone and escape a cutter beam. Try reflecting incoming rounds with a Razor graft.
* Mine the meteor belt, hunt three Glasswyrm hearts or sever an Empress claw. The loaner ships and targets use the same combat systems as the campaign.
* At the end of each lesson, press **Enter** or **A** to retry, **Tab** or **RB** for the next one. Leave with **Esc** or **Start**. Practice records your clears for the current session only. It costs nothing and leaves your equipment, rewards and flight log alone.

After a mission, look below your score for an exercise based on that flight. Press **F2** or **X** to open it. Back out of the exercise and the manual to return to your results.

### Flight school · Breakwater

Select **Flight school** at a stargate with **F2** or **X** on a controller. Captain Jade walks you through steering, dashing, strafing two supply crates, clearing an incoming volley, commanding a sidekick and intercepting a formation above the harbor. A self-repairing loaner lets you practice each maneuver at your own pace. Pause with **Esc** or **Start**. From there, use **Enter** or **A** to resume, or **Esc** or **B** to leave.

Your first graduation earns 90 scrap. The course keeps your own equipment, inventory and XP separate. Use **F1** or the **View** button for the controls guide, including during practice or combat. Opening the guide freezes the flight. Cycle the pages with the arrow keys or bumpers.

## Build your ship

### Equipment and progression

Eleven mounts control main fire, homing missiles, targeting, reactor output, shields, hull, thrust, collection, two sidekicks and a rear turret. The cargo bay starts with one spare Twin lance. When its 32 slots fill up, another 32 slots open in reserve. You can switch between bays at any time while outfitting. Damage is the base value before the weapon's shot multiplier. A backup gun works if the main mount is empty. Missiles require a launcher.

Each part rolls a primary stat. Rare parts add a random bonus, epic parts get two, and legendary parts also have a perk specific to their mount. Defeating the flagship guarantees a legendary. In gate flights each equipped part gains 3 XP for a light ship, 8 for a heavy, rail ship, guard or bomber, 12 for a flagship weapon, 30 for an interceptor and 60 for a flagship. A part keeps its level and XP when moved. Levels improve its primary stat up to level 10. Main gun and missile patterns improve at levels 4, 7 and 10. These milestones take 240, 920 and 4,270 total XP respectively.

Epic and legendary gun drops can keep the level 4 or 7 firing pattern your current mount has earned. Ship XP still levels fitted gear in combat. The last three upgrades cost 550, 950 and 1,400 scrap if you choose to pay instead.

Spend scrap to buy the next level or select Salvage twice to recycle unwanted cargo. Use **Pin** to protect your favorites. Parts in saved loadouts and parts with fitted chips also have salvage protection. **Sort** puts pins first and groups by mount, rarity and level. **Salvage common** previews the total, then recycles unprotected common parts in the current bay on confirmation. When both bays are full, new legendary and socketed pickups wait for the next free slot. Other overflow converts to scrap. Parts that drift off screen are lost. Drops still on screen at the end of a flight are recovered.

Equipment, XP, scrap and pending rewards persist through defeat. Closing the game ends the sortie. The last valid session at start is saved in `explore-v1.json.bak`.

### Watch your equipment take its place

[Watch the 45-second outfitting walkthrough](https://github.com/Drake-Chance/Tyrain-3.0/raw/refs/heads/main/docs/gallery/outfitting-flight.mp4). Compare two spares at 0:04, test fire at 0:08, separate the assembly at 0:13 and fly all nine turns on Ace at 0:22.

![Selecting the main gun highlights matching parts across both bays](docs/gallery/matching-parts.png)

Click a mounted weapon on the ship or select its card. Cyan outlines and two pointers mark every matching spare, even on an empty mount. Cargo and Reserve count matches separately. You can still see and select other gear.

* Click **Next**, scroll over the grid or use **Page Up / Page Down** to browse matching parts across both bays. On a controller, select a mount with the D-pad and flick the right stick left or right. **Show all** clears the highlight.
* Click **List** or press **Space** to bring the matching parts from both bays together. Each row shows the slot, level and the change to the mount’s main stat. If another stat changes, a second line shows one example, giving losses priority. Press **X** for the full comparison.
* Use **Up / Down** for parts and **Left / Right** for pages. On a controller, tilt the right stick down to open the list, use the D-pad to browse and tilt the right stick up to return to the grid. You can equip from either view with **E** or **A**. Closing the list keeps your place.
* For a specific wing, select that sidekick first. The preview, **Compare**, **Tune part**, **Mastery** and **Equip** follow that wing. You can also drag a spare directly onto the ship.
* The Shipyard labels the source of each design. **Fitted** marks current gear, **Cargo** and **Reserve** identify stored copies, and **Build** or **Grow** indicates a blueprint. Use **C** or press **Start** on a controller to see every copy in the Shipyard.

![Previewing a Twin lance shows the new guns and changes to damage, fire rate, shields and hull](docs/gallery/twin-preview.png)

Open **Ship outfitting**, select a part and press **E**. The outgoing part pulls away and the new one moves into place. Paired guns travel to both wings. Living parts grow veins toward the hull and pulse as they attach. Both types have new sounds in the Jukebox.

* Click a spare to preview it on your ship. **Replaces** names the fitted part and lists the stat changes. Moving the pointer over other items leaves that preview in place. Press **X** to compare both ships before you equip the part.
* Try the **Set planner** with **Q**. Fit a proposal and return to outfitting to see multiple parts attach in sequence.
* **Reduced motion** keeps the mount highlights and skips the movement. **Low flash** removes the fitting sparks. You can launch, refit or resume immediately.

### Compare gear

In **Ship outfitting**, click **Compare** or press **X**. On a gamepad, open Builds with **RB** and click the left stick on the sockets page.

* The left ship shows your fitted part. The right ship shows the selected copy from cargo or reserve. Compare the hardware, rolls, traits, upgrades and ship totals. Look below the totals for gains and losses from sets, chip bonuses, special attacks and weapon links.
* Use **Up / Down** to select any of the eleven mounts, including either wing. Use **Left / Right**, the mouse wheel or the icons to browse every compatible spare. **Tab** or **Y** pages through bonus changes if needed.
* Between missions, **R** or gamepad **X** takes both ships to the range. Switch between the fitted and proposed ships with **1 / 2** or **D-pad Up / Down**. Each switch resets the targets and records the previous damage per second. **Esc** or **Start** returns to the same comparison. Trials leave the pilot and inventory untouched.
* **E** or gamepad **A** installs the chosen copy. You can also compare and swap while paused. Use **Esc** or gamepad **B** to leave without making a change.

### Compare a pickup in flight

A new part appears in the bottom left for 4½ seconds. The colored number shows the change to its main stat if fitted, including set bonuses. If that stat stays the same, the card shows another stat that would change. Compare to see all changes and special effects.

* Click the card, press **Tab** in combat or click the **left stick** to pause and compare the newest unreviewed part. The shortcuts work after the card fades. Compare uses the exact copy, even if you sorted the reserve or have two identical rolls.
* Use **E** or **A** on a controller to fit the part. Use **Esc** or **B** to leave it in storage. Both return to outfitting. Press **I** or **Start** to resume flight.
* Look for **NEW** on other pickups from this flight. Comparing a copy or fitting it removes its marker. The card skips automatically salvaged items and parts still waiting for a free slot.
* After a swap, watch the corresponding sockets on your ship and the numbers beside your ship totals. Green shows gains and red shows losses. Moving the pointer over another part previews it. **Reduced motion** keeps the socket markers still.

### Plan a set from the equipment you own

In **Ship outfitting**, press **Q**, or open **Builds** and click **Set planner**. On a controller open Builds, then pull the left trigger.

* Choose **1–4** or move left and right. The planner looks through equipped parts, cargo and reserve. It prefers matching parts at level 7 or higher, then stronger primary stats, then higher rarity. Equal rolls favor the fitted part.
* Click a row, or move up and down and press **Space** or **Y**, to keep the current part on that mount as you switch families. Green bars identify proposed swaps. The ship, set counts and stats update as you edit.
* Press **R** or **X** to fly the proposal for free while docked. Return with **Esc** or **Start**. Press **Enter** or **A** twice to fit the real parts. **Esc** or **B** cancels confirmation.
* You keep the same airframe and flight core. Fitting moves your old parts to storage. Existing saved ships still reference their original equipment.

Press **Q**, then **2** to see which Kiln pieces you already own. Keep a favorite mount and see how the set bonuses and handling change as you collect parts.

### See where your bonuses come from

Choose **Synergies** at the top right of **Ship outfitting**, or press **S**. On a controller open Builds with **RB**, then use **RT**.

* **Equipment sets** highlights the parts earning each bonus. See what is active, what needs more training and which pieces to keep. Press **Enter** to open that family in the Set planner.
* **Chip powers** shows the six-chip specials and three-chip bonuses. **Enter** selects an available socket and the chip color when possible.
* **Weapon links** shows which weapons contribute to each reaction. **Enter** suggests the missing color or opens the linked weapons. No chip is bought or moved until you install it.

Try any of the fourteen bonuses with **R** or **X** while docked. The range lends you the right gear. Fire a fully charged shot for a set power, click the lower button for a chip special, or hit one enemy with both weapon colors. Use **Esc** or **Start** to return to your ship.

### Chip sockets and saved ships

Press **K** in outfitting to open **Builds**. Each equipped part has a socket at level 4. Pilots start with one of each chip. Destroy a flagship weapon or clear a secret mission for another. You can also spend 110 scrap to make a chip when you run out. The game asks before spending scrap.

Use **↑ ↓** to choose a mount and **1–4** to pick a chip. **Enter** fits it. Press **R** to remove a fitted chip for free. Replacing a chip returns the original to storage. A part keeps its chip when unequipped. Only chips on installed parts count toward bonuses.

| Chip | Per chip | Three fitted | Six fitted, press E |
| --- | --- | --- | --- |
| Ember | +1 damage | +8 missile power | Firestorm fires five guided barrages |
| Bastion | +6 shield | +24 hull | Mirror reflects nearby rounds for 5 seconds |
| Storm | +2% critical chance | +12% fire rate | Thunderhead sends three waves of lightning through enemy ships |
| Vortex | +12 pickup range | +45 speed | Recovery restores 40 hull and pulls in drops for 8 seconds |

Click the chip on the flight display or press **E** to use the special. All four share a 28-second cooldown that survives mid-flight refits. A new sortie starts with the ability ready. Mirror cannot turn away a laser.

From **Builds**, press **Tab** for **Saved ships**. Choose a slot with **1–3**, then press **Enter** to save an empty slot or equip an existing loadout. **R** overwrites a saved loadout and **Delete** clears it. Confirm either action a second time. Each loadout saves the current airframe and core. In flight you can only switch to builds with the same airframe and core. Older loadouts use the Kestrel. A saved loadout shares the actual parts with other ships, including any later upgrades. In storage, an **S** marks a saved part. To salvage it, clear or overwrite every loadout using it, remove its chip and unpin it. If an empty mount would leave no storage for the displaced part, the whole swap is canceled.

Regular kill rewards are saved within four seconds during combat. Level changes, part pickups, map discoveries, chips, pauses, inventory changes and flight reports save immediately. A normal window close also saves the pilot.

### Weapon links

In **Ship outfitting**, press **K** for chip sockets and **L** for Weapon links. Use **RB** from the controller’s socket screen. Click any of the five weapons or press **1–5** to edit its socket. Level 4 opens the socket. Removing a chip returns it to storage.

Hit one enemy with two different weapons carrying different chip colors within 1.65 seconds. A small colored mark shows the first hit. The second weapon triggers the pair in either order. All pairs share a 1.4-second cooldown.

| Weapon chips | Result |
| --- | --- |
| Ember + Bastion | **Breach** increases weapon damage to this enemy by 30% for three seconds. |
| Ember + Storm | **Arc flash** chains lightning to up to three nearby enemies. |
| Ember + Vortex | **Flare** fires ten fragments outward from the target. |
| Bastion + Storm | **Induction** restores 10 shield unless jammed or corroded. |
| Bastion + Vortex | **Stasis** slows hostile rounds in the field by 65% for two seconds. |
| Storm + Vortex | **Surge** banks half a cell for a charged shot. |

All eleven sockets still contribute to set bonuses. For a focused build, use **Ember** on the main gun and **Bastion** on the other four weapons, then put five Embers and one Bastion on the remaining parts. You get Breach, Firestorm and the Bastion hull bonus. Check the flight log to see which links fired.

### Equipment mastery

At level 10 every part gets a choice of two specializations. Select a part in **Ship outfitting** and press **U** or click **Mastery**. Press **R** before launch to test both in the firing range. Swap with **1** and **2** while watching damage per second. Leaving the range keeps your original equipment and scrap.

The first choice is free and pins the part. Each change costs 120 scrap and asks for confirmation. An orange triangle or cyan diamond marks your selection on the part, including in the shipyard. The choice travels with the part across saved builds. Both wings specialize independently.

| Part | Orange triangle | Cyan diamond |
| --- | --- | --- |
| Main gun | Rapid fire increases firing speed by 25% | Heavy charge adds 50% charged damage |
| Missiles | Cluster adds three rockets at 48% damage per rocket | Siege deals 45% more damage to large targets |
| Targeting | First strike adds 25% damage above 70% enemy health | Execution adds 35% damage below 35% enemy health |
| Reactor | Fast charge fills cells 40% faster | Reserve restores two cells per pulse |
| Shield | Rebound restores 8 shield per cell fired | Shockwave clears nearby rounds when the shield breaks |
| Hull | Plating reduces hull damage by 20% | Regrowth repairs 4 hull per second after five safe seconds |
| Thrusters | Afterburn grants 0.8 seconds of overdrive on dash | Phase extends dash protection to 0.65 seconds |
| Collector | Salvager grants 20 extra scrap per part collected | Fuel cell restores a cell per part collected |
| Each wing | Echo adds four rockets to each command | Relay recharges the other wing by 40% |
| Rear gun | Crossfire adds a weaker burst in the opposite direction | Tail guard stops a round from behind every two seconds |

Try Heavy charge, Fast charge and Rebound together. Watch the cell meter and fire a burst to repair a failing shield. A level 10 gun also fills a cell reliably at the exact charge interval.

### Tune the equipment you actually fly

Select any owned part in Ship outfitting and press **V** or click **Tune part**. On a controller use **LB**, then **RB**.

* Replace one secondary stat or add one to a blank part. Choose the bonus with **Tab**, pick its replacement with the arrow keys, and compare the projected totals. The primary stat and second bonus stay intact.
* Four grades open at levels 1, 4, 7 and 10. Tuning costs scrap. Higher grades use 1, 3 or 6 spores in total. Changing the target keeps the grade you paid for. Colored marks identify the tune on the part.
* Try the proposed equipment with **R** before paying. In the range, switch between **1** for current and **2** for proposed to compare damage per second. **Esc** returns without spending anything.
* Confirm a purchase twice. The part is pinned and updates in every saved ship that uses it. Restore the exact original roll with **Delete** and confirm. Spent materials stay spent.

Grade selection uses **1–4**. On a controller, use **Y** to change the bonus slot, the D-pad to pick a replacement, **LB/RB** for grade, **A** to approve, **B** to cancel and **Start** to request a reset. Press **X** to try the proposed ship and D-pad **Up/Down** to compare. The firing range is available before launch. In a paused flight you can still preview and apply a tune.

The workbench compares the same part before and after the change. A stored part is shown as if installed on the ship. The item keeps its location, level, XP, chip and special effects. One bonus may be tuned at a time. Restore first to work on a different bonus. Each tune costs 60 scrap plus 15 per item level and 30 per rarity step above common.

### Eight traits for epic drops

New **purple parts dropped in combat** each roll a trait. Clear a commander squadron for a guaranteed epic drop, then look for the colored emblem in cargo or the flight log. The effect applies to the whole ship. It grows at levels 4, 7 and 10. Different traits work together. Duplicate traits use the highest grade.

* **Lunge** boosts main gun damage near an enemy. **Anchor** boosts it after holding still for 0.7 seconds. You can combine them if you can survive close to the target.
* **Slipstream** rewards four narrowly dodged rounds with overdrive. Taking a hit resets the four lights. **Wildfire** sends shards out of every fifth kill.
* **Salvo** adds guided rockets when you dash with a launcher fitted. **Cull** boosts missile damage against enemies at 35% health or less.
* **Scavenger** recharges the wings when you collect equipment. **Reprieve** repairs the hull once per flight when it falls to 30% or below. Refitting cannot reset it.

Existing equipment keeps its original attributes. Find epic traits on combat drops, in secret mission caches and on the three living vault specimens. Legendary perks, named weapons and living technology keep their own effects.

### Airframes

In outfitting, click your ship’s name or press **P** to see all four airframes. In **Builds** press **Tab** twice. With a controller use **RB** and then **Y** twice. The preview shows your current equipment fitted to each ship. The colored numbers compare it with your active ship.

| Ship | How to unlock | Tradeoffs with the same gear |
| --- | --- | --- |
| Kestrel | Available immediately | Balanced patrol fighter. Standard dash recharges in 2.4 seconds. |
| Shrike | Finish flight school or clear The Rift | +78 speed, +8% critical chance, −28 hull, narrow core and a 1.5-second dash recharge |
| Bastille | Win any secret mission or clear Lifeboats | +62 hull, +15 missile power, −62 speed and a wider core. Every third missile volley adds two rockets. |
| Oriel | Clear the story campaign or defeat Sundown on the star chart | +37 shield, +70 pickup range, −18 hull and a wider, shallower core. Pulse recharges after eight kills. |

Use **1–4** or the arrows to preview. Press **R** for a free test flight, even with a locked ship. **Esc** returns to the preview. On a controller use **X** to test and **Start** to return. Press **Enter** or **A** to take an unlocked ship into service. Wins on any difficulty count, including earlier playtests. Each ship keeps your eleven equipment mounts. Only the area around the blue center dot takes hits from projectiles.

### Inspect your ship in 3D

Open **Ship outfitting → Shipyard → Inspect 3D** or press **O**, then **I** from outfitting. The inspection view uses the same four airframes and eleven mounting positions as the game.

* Drag to orbit, click a part to select it, and scroll to zoom in up to 250%. Tap **Space** to separate the parts from the hull. The dotted guides show where they fit. Use **Home** to reset the view.
* Use **↑ ↓** to select a mount and **← →** to compare designs. Watch the ship totals change. **Tab** previews a fully organic build and **R** takes the preview into a test flight. Browsing and trial flights cost nothing.
* On a controller, press **LB** in the Shipyard, orbit with the right stick, zoom with the triggers and separate parts with **RB**. The D-pad selects mounts and variants. **B** returns to the plan view.
* Fitted chips, upgrades, flight cores, tuned bonuses, Overrun weapons and living conduits have physical details in the inspection view.

### Sidekicks and rear guns

All pilots start with Comet on the left, Mender on the right and a Tail lance. The wings and turret fire with the main trigger. Click the three buttons at the bottom of the flight screen or use the shortcuts below.

| Part | Standard fire | Special command |
| --- | --- | --- |
| Comet | Paired darts | Launch seven guided missiles |
| Mender | Restore 1 shield point per hit, 2 on Cadet | Transfer shield energy and clear a carrier jam. Veteran restores 65% of the usual amount and Ace restores 42%. |
| Prism | Chain lightning | Fire three arcs in a fan |
| Tail lance | Track targets with twin barrels | Fire directly aft |
| Buckshot | Fire a three-round spread | Cover a wide rear cone |
| Spore pod | Fire an explosive charge | Leave proximity mines behind |

**Z** uses the left wing and **X** the right. Each wing has its own charge meter. Swapping equipment keeps the remaining charge. Drag a sidekick onto either wing or swap the wings directly. **V** or middle mouse toggles the rear gun. The Wing drones primary works alongside both sidekicks.

### Foundry and firing range

Press **G** from outfitting. Pick a weapon and rarity, then confirm the scrap cost. Press **E** after building to equip it. Rare parts cost 95 scrap, epic parts 240, and legendary parts 980. You can also find every model in flight.

| Primary | Firing pattern |
| --- | --- |
| Pulse cannon | Single precise stream |
| Twin lance | Two parallel bolts |
| Scattergun | Five shells in a fan |
| Arc emitter | Lightning jumps to two nearby targets |
| Sunrail | Pierces a column of ships and ground targets |
| Wing drones | A forward cannon plus two escorts with assisted aim |

The Wasp rack launches single homing missiles. Talon fires a pair. Hornet spreads damage to aircraft near the impact.

At levels **4, 7 and 10**, primary guns and missile racks gain new firing patterns. Watch the pulse fan or quad salvo become more frequent, gain extra shells, jump lightning farther through a formation, fire secondary rails, or widen missile coverage. The Hornet gains blast radius.

While docked, try any recipe for free with **R**. The range uses your non-weapon equipment and one test weapon without random bonuses. Use **1–4** to preview levels 1, 4, 7 and 10. Each change resets the targets and damage meter. Its damage readout counts actual target damage, capped at remaining target health. Press **Esc** to return. No purchases, loot or XP carry out of the range.

### Relics

Every sector, chapter, frontier or secret mission victory awards a named legendary part. Secret missions issue theirs at level 4. A story chapter awards the same relic as its sector. You retain the legendary mount perk, two random bonuses and the normal socket progression. The new ability grows at levels 4, 7 and 10. Your first copy is pinned. Extra copies can roll different bonuses.

| Relic | Recover from | Ability from level 1 to 10 |
| --- | --- | --- |
| Crosswind | Warden | Dashing launches 3–6 rockets. |
| Caldera | Furnace | A Hornet impact throws 6–12 fragments. |
| Crown Glass | Archon | Five critical hits restore 8–17% charge to each wing. |
| White Keel | Whitecap | Once per flight, survive a fatal hit with 15–30% hull and two seconds of immunity. |
| Switchback | Iron Marshal | Switching aim fires 5–11 shells astern. Three-second cooldown. |
| Firefly | Orchid | Command the wing to repair 12–30 shield as it fires. |
| Far Field | Sundown | Picking up a part gives 2–5 pulse charge. |
| Undertow | Ghost Current | Every fourth volley adds a bolt with 2–5 lightning jumps. |
| Mantle | Magma Siphon | Every ten consecutive kills give 2–5 seconds of overdrive. |
| Night Veil | Blackout | A broken shield clears shots within 122–224 pixels. |

Open **Foundry → Relics** or press **J** in outfitting. On a controller press **LB** and then **Y** twice from Weapons. Choose a blueprint to see its source and all four power levels. **Locate** selects a fitted copy first, otherwise your highest-level stored copy. Previous wins on any difficulty unlock the matching blueprint. **Rebuild** creates another level 1 copy for 660 scrap after confirmation. You can also replay the mission for another drop.

### Loot rules

In **Ship outfitting**, press **R** for Manage storage, then **L** for Loot rules. On a controller open storage through the Foundry and click the left stick. Both settings are optional.

* **Priority mount** directs every third random enemy or crate drop to the type of part you want. This keeps the usual rarity roll. The count resets at launch. Fixed rewards, living drops and specialist parts are separate.
* **Green arrows** highlight matching pickups in flight. They skip auto-salvage. If both bays fill up, matching epic pickups wait for space alongside legendary and socketed items. Full bays still convert unprotected common and rare pickups to scrap.
* **Auto-salvage** converts new level 1 commons to 12 scrap. You can include rares for 24 scrap. Orange numbers under the pickup show its value. The flight log reports these conversions separately from overflow. Pins, fitted chips, living parts, traits, leveled gear, stored items and mission prizes are protected from this rule.

Use the arrows or D-pad for the mount, **1–3** or the bumpers for the rule and **Enter** or **A** to apply. Enabling or expanding auto-salvage asks for confirmation. Cancel to leave the settings unchanged. Existing profiles start with both options off.

### Managing storage

Press **R** or click **Manage storage** in outfitting. The grid groups both bays by mount and model. C marks cargo, R marks reserve. The upper right shows the part’s level. Click to review, then choose **Inspect** to find the part in its bay. Filters and marks do not move your gear.

| Action | Keyboard or mouse | Controller |
| --- | --- | --- |
| Open storage | R | LB twice |
| Cycle mount or rarity | Tab or C. Hold Shift or right-click a filter to go back. | LB or RB |
| Mark or unmark a part | Enter, right-click or double-click | A |
| Mark visible level 1 common and rare parts | G | Y |
| Clear all marks | X | LT |
| Review and confirm salvage | Delete twice | Start twice |
| Inspect or return | E or Esc | X or B |

The total includes parts marked under other filters. **Esc** cancels confirmation. Bulk actions here protect legendary parts, pins, socketed parts and saved loadouts. You can still salvage an unprotected legendary individually in outfitting. When both bays are full, pending legendary or socketed items arrive as room opens.

### Flight log

Press **D** in outfitting or on the result screen. During flight pause with **I** first. Select a recovered part to compare stats with the fitted part. **L** toggles the pin. **Enter** or a double click locates the actual part even after sorting or moving it to reserve. Use **Page Up** and **Page Down** or the mouse wheel for hauls over 24 items. A legendary or socketed part marked **Queued** will be delivered when space opens up. **Sold** indicates salvage.

Press **Tab** to compare damage per second with your last flight of at least ten seconds on the same route and difficulty. The log counts damage after armor and caps it at each target’s remaining health. It includes splash damage and chain hits. Passive buffs count toward the firing weapon. Extra shots from relics, living parts and flight cores have their own rows. If you change weapon models in flight the row reads **Mixed**. A dash through fire can keep a ship alive while lowering its damage output, so check the shield and hull losses too.

Training and the firing range leave your flight history intact. The log lasts until you close the game. Inventory, records and pins stay saved.

### See what kept your ship alive

In the **Flight log**, press **V** or click **Defense**. Open the log with **D** after a flight, or pause with **I** first. On a controller use **LT** in the log.

* See how much hull and shield each part, perk and supply pickup actually restored. A repair that exceeds your capacity only gets credit for the points you gained. Repairs can fill the extra capacity from leveling equipment.
* Check rounds cleared by Pulse and Ice Wall, reflected by Mirror, converted by Razor or caught by other gear. Hull damage prevented by Plating has its own counter.
* Press **Tab** or **Y** to switch to rates per minute. Fly the same route again on the same difficulty to compare with the last flight lasting at least ten seconds. Trials leave this report alone. Flight logs last until you quit.
* **Night Veil** now clears nearby fire immediately, including shots already queued to move this frame. The shot that broke your shield counts as a hit.

## Living technology

| The Glasswyrm · Destroy the three hearts | The Empress · Aim for the claws |
| --- | --- |
| ![The Glasswyrm fires over Neon Reach](docs/gallery/wyrm.png) | ![Claw practice in the Hive](docs/gallery/empress.png) |

### Shipyard and living tech

In **Outfit**, select a cargo item to preview a swap. The brackets show which part will change and the stat panel shows the difference. Click the ship, choose **Shipyard** or press **O** for the enlarged view. On a controller press **RB** then **LB**. Click a mount on the ship or choose a row on the left. Use the arrows to change mounts and compare parts. Green under a model marks the fitted copy and blue marks a stored one. The number beside each mount counts all its spares, including duplicate designs.

**Test fire** a main gun or missile rack in top view. Click the button or press **Space** (**RT** on a controller). Switch designs with Left and Right during a burst to hear and see each one. Each burst lasts three seconds. The little ticks show where each projectile crossed the line. The counter records volleys and the reload time includes your equipment. This test has no targets. Use **R** for a full flight with guidance, critical hits and enemies.

![Scattergun spread and its marks on the measuring line](docs/gallery/test-fire.png)

![Comparing a pinned Fang bloom with other stored main guns in 3D](docs/gallery/spares-inspection.png)

* Click the **spares** button or press **C** (**Start** on a controller). Browse with Left and Right, the mouse wheel over the parts, or the page buttons. Press **I** to keep comparing in 3D.
* **C01** means cargo slot 1. **R01** means reserve slot 1. **P** marks pinned gear, **S** marks a part in a saved build and the gem shows its installed chip.
* Press **E** to fit that exact copy for free. The old part takes its place in storage. Press **C** again to return to designs and build new equipment.

* **E** or **A** fits a stored part. To build a missing model, confirm a second time. A mechanical blueprint costs 180 scrap. The previous part goes to storage. Each blueprint displays the exact stats you’ll get.
* **R** or **X** tries the preview in the firing range. For an all-alien trial, press **Tab** or **Y** first. **Esc** or **Start** returns you to the preview. You keep your original ship, currency and inventory. Trials and paid builds are available between flights.
* Living equipment can drop from an interceptor or flagship. The chance per elite is 2.5%, 6%, 13% or 21% from Cadet through Ace. Living parts start pinned. You can also grow one for **4 spores and 240 scrap**. Each victory awards 1 spore on Cadet or Pilot, 2 on Veteran or 3 on Ace. A secret mission awards an extra spore.
* More living parts change the color of the hull and spread veins across the wings. They work with all four airframes, chips, item XP and saved loadouts. Explore pilots keep living gear and spores across updates starting with Playtest 69.

Targeting, reactor, shield, hull, thrusters and collector models have different tradeoffs. A Titan shell adds 55 hull and costs 68 speed. Carbon weave adds 70 speed and costs 30 hull. Check the bonuses before replacing a matching piece.

| Set | First bonus | Second bonus |
| --- | --- | --- |
| Glacier | 3 parts grant 18 shield | 5 parts add 25 hull |
| Kiln | 3 parts grant 16 missile power | 5 parts add 7 gun damage |
| Raptor | 3 parts grant 15% fire rate | 5 parts add 15% critical chance |
| Brood | 2 living parts hatch a swarm every 8 kills | 4 living parts also repair 12 hull per swarm |

At **level 7**, six trained parts from one set add physical wing attachments and unlock a power. Match the targeting unit, reactor, shield, hull, thrusters and collector for a mechanical set. Brood can use any six living parts. Tap Fire with all three charge cells full to trigger the power with your regular charged shot. You keep the smaller set bonuses. Removing a required part stops the effect.

* **Glacier** sends out an ice wall that sweeps incoming fire away.
* **Kiln** calls down three blasts on airborne and ground targets. Watch the impact circles as the targeting locks in.
* **Raptor** launches a pair of interceptors for five seconds.
* **Brood** drains up to three nearby ships for four pulses, repairing 2 hull per successful hit. Hive corrosion blocks repairs.

Click a set card or press **1–4** in the Shipyard to preview a trained set. Click the right stick on a controller to cycle through sets. Inspect the new wings with **I** or launch a trial with **R**. The firing range starts with all three cells charged for Shipyard set trials. **Tab** restores your real parts in the preview.

All eleven mounts count toward Brood. Fang bloom hatches larvae every third volley. Egg sac scatters spines on impact. Hunt eye heals on every sixth critical hit. Second heart accelerates fire with shields down. Spore veil strikes back when shields break. Carapace trades 30 shield capacity for hull repairs on kills. Molt jets leave mines when dashing, and Tendrils repair hull on part pickups. Command a Hatchling to release larvae or switch Stinger’s aim to lay a mine.

### Two ways to evolve living equipment

Open **Ship outfitting → Shipyard** with **O**, then press **Tab → G**. Try Native, Feral or Tidal across all eleven mounts. **I** opens the 3D inspection view. **Space** separates the parts and **R** takes the preview to the firing range. On a gamepad use **Y**, **left stick click**, **LB**, **RB** and **X** respectively.

| Strain | Tradeoff | Bonus for three fitted parts |
| --- | --- | --- |
| Feral | Red barbs favor offense or speed at the cost of protection, speed or pickup range. | Dash releases seven guided larvae. |
| Tidal | Blue fins favor survival or pickup range at the cost of offense or speed. | Charged shots create one shield per spent cell. Each stops one projectile and lasts up to six seconds. |

You can run both bonuses together. Try Feral on your main gun, missile rack and targeting unit, then Tidal on your shield, hull and left wing. Tidal holds up to three shields at once. Beams and contact damage bypass them.

To change one part, leave the full simulation, select a living part you own and press **G**. Compare the real stat changes. Press **E** twice to confirm. Each change to Feral or Tidal costs one spore. Returning to Native is free. The copy stays in its original slot and keeps its level, chip, bonuses, mastery and Brood membership. Saved loadouts that use it reflect the change.

| Feral simulation | Tidal simulation |
| --- | --- |
| ![Feral barbs on a Kestrel](docs/gallery/feral.png) | ![Tidal fins on a Kestrel](docs/gallery/tidal.png) |

### Hunt the Glasswyrm

A sixteen-segment creature crosses your path after wave five in standard **Veteran** and **Ace** sectors, and in **Overrun** at any difficulty. You have 25 seconds. If it escapes, your flight continues into the meteor belt.

* The amber eye is the head. Each green heart blocks 21% of damage to the head and fires its own torpedo.
* Move away from the red target and the line leading to it. The beam leaves a second blast at the marked spot. Wait for the ring to clear before returning. A pulse can interrupt the attack.
* Kill the head for one spore. Break all three hearts first and finish the head in time to earn a pinned living relic as well.

The Rift awards **Tidal Borealis**, Ember Fault awards **Feral Sunspore** and Neon Reach awards **Tidal Duskthorn**. Relics start at level 7, gain one level on Ace and one for every two Overrun ranks, up to level 10. A full inventory sends the relic to storage for later delivery.

### The Hive

Chart the Hive in High Court and choose one of ten living mounts at its stargate. Level 7 or better is a good starting point.

* Survive four chambers over a living chasm. Open gold cocoons for spores. Green eggs hatch moths and pink thorns fire a ring of spines. Acid pools block passive repairs for five seconds.
* At each exit, take one of two mutations and risk your spores, or extract and bank them. Mutations last one run. Losing the ship or aborting costs the unbanked spores. Your other loot, item XP and scrap stay with you.
* Defeat the Empress in two minutes. Break both green eyes before firing into the central heart. The living part you chose arrives pinned at level 7, 8, 9 or 10 according to difficulty. A full inventory queues delivery.
* Two original FM tracks, **Chitin** and **Coronation**, are also available in the jukebox.

Choose a reward with **1–0**, the arrows or the D-pad. **I** or **X** opens outfitting. **H** or **Y** changes difficulty. Confirm with **Enter** or **A**. At a checkpoint, select a card, then confirm again. **Esc** or **B** backs out of a pending choice. Each descent restores shields and pulse charge.

For the scripted encounter test, run `godot --headless --script tests/survival.gd -- 3 1`. The two arguments select the difficulty from 0 to 3 and a level-10 configuration from 0 to 4. Add `park` to leave the pilot stationary with automatic weapons.

### Take both claws from the Empress

The Hive has a new optional objective. Break both green eyes and the heart to win as usual. Sever **both claws** before destroying the heart to add **Razor** to your chosen living reward.

* Watch the amber line and circle. Dodge the lunge or interrupt it with a pulse. An uninterrupted strike throws a ring of spines.
* Aim at the round gland inside the claw. Fire during the green **×2** window. Automatic targeting stays on the main enemies. Each claw you sever adds a spore to your run.
* Fit a Razor part to catch up to **three** enemy rounds on each dash and send them back as guided thorns. Additional Razor parts raise the limit by one each, up to eight. Look for pink hooks on the equipment.

Dash through the pink rounds to evade the Empress. Use your pulse to clear a path when boxed in.

## In combat

### Flight and weapons

Move sideways to roll. The nose stays pointed up the screen. The Kestrel levels its wings at the cursor or edge of the field. The blue center dot marks the center of your hit area. **Reduced motion** locks the wings level and disables projectile wakes.

Watch the leading tip of each round. Darts fire narrow tracers, Weavers use magenta flechettes, and ground guns fire brass flak. Heavy ships launch a white torpedo that accelerates out of the spread. Red finned seekers steer for 0.8 seconds and then coast. The trailing smoke is safe to cross. Your blue-finned missiles accelerate and steer toward aircraft.

The [flight study](https://github.com/Drake-Chance/Tyrain-3.0/blob/main/docs/flight-study.md) links the OpenTyrian 2000 source observations to these controls, weapons and the original FM music cues. The reference stays in its own repository. This project needs no original game files.

### A charged attack for each gun

Watch the three cells under **Shield**. Tap **left mouse**, **Space** or the remapped Fire key to spend every full cell. On a controller tap **A** or **RT**. Automatic fire keeps working while you save up. With auto-fire off, hold for normal volleys and press again to discharge.

* A direct hit costs one full cell. Fractional progress carries over when you fire, take damage or refit. Main guns recharge faster at levels 4, 7 and 10.
* **Pulse cannon** fires a wide penetrating spear. **Twin lance** crosses two beams. **Scattergun** throws a fan of up to 17 flechettes.
* **Arc emitter** jumps between up to seven targets. **Sunrail** fires up to seven parallel rails. **Wing drones** launch a guided swarm.
* Try all six attacks in the firing range. The jukebox has five new effects, including the soft rising cue for three full cells.

### Flight hardware and stereo combat

* Twin lances, paired side shots and the rear turret now fire from their visible mounts. The ports roll with the airframe. Single missiles alternate between left and right racks, including on the wider Bastille.
* Engine trails follow your actual path through a turn or dash. Living thrusters leave green trails. Reduced motion suppresses the trails and keeps the neutral bank. Low flash dims weapon ignition.
* Listen for cannon fire, homing launches, beam locks and explosions on the side they come from. A maxed mechanical gun sounds higher than a fresh one. Living guns have a lower note. Menus, music and critical status cues stay centered.
* The Windows executable uses the Tyrain emblem and includes the playtest number in its file properties.

### Difficulty and flagships

Press **H** while paused at port or in outfitting to cycle difficulty. The game saves the choice and locks it for that flight. Each setting tracks its own best scores and clears. Chapter unlocks, medals, gear and secret missions carry across settings.

| Setting | What changes |
| --- | --- |
| Cadet | 40% less incoming damage, slower fire and faster shield recovery |
| Pilot | Crossfire, shorter overdrive and slower shield recharge |
| Veteran | Gunners lead your movement, reduced repairs and 30% more equipment XP |
| Ace | Weavers fire seekers, very limited repairs and 60% more equipment XP |

Watch the bottom edge for orange arrows. Two fighters are about to sweep in from behind. Use **V** to cover your tail. Shoot the cyan guard drone to drop the shield around its formation. Bombers launch three accelerating torpedoes.

Each flagship carries two separate weapons. Guns fire a fan of shells, missiles track you briefly and the prism marks a beam lane. Each intact weapon blocks 18% of core damage. Destroy one to disable its attack and weaken the core. You can also go straight for the core. Below half health the flagship moves faster and spreads its weapons.

### Recover your shield

On Pilot, Veteran and Ace, hits in standard sectors, Overrun and Frontier can knock **blue fragments** off your shield. A striped orange section of the shield bar shows the missing capacity. Recharge, kill bonuses and repair items can only fill the remaining space.

* Catch a fragment before its ring closes to unlock its capacity and get half the charge back immediately. A fragment lasts just over five seconds. Missed capacity returns at the next wave.
* A collector with more pickup range can catch fragments from farther away. The **Recovery** special from six Vortex chips draws in every loose fragment once it separates from your ship.
* When you’re under heavy fire, consider dashing past a fragment or leaving it behind. Press **D** after the flight to see how much capacity you recovered.

The hit itself deals the same damage. At least 28% of your shield capacity remains available on Pilot, 15% on Veteran and 8% on Ace. Cadet, story chapters, training and standalone challenges keep their previous rules.

### Battle damage and emergency repairs

Watch the wings and see the damage up close in **Ship outfitting** during a flight. Heavy hits scorch the side that took the impact. Mechanical armor burns amber and living carapaces glow green. Restoring hull seals the burns. Your equipment keeps its stats, levels and upgrades.

* At **24% hull** or less, listen for the warning and watch for a green cross. Steer toward the drone and dash through its ring with **Shift** or **LT**. Crossing it in normal flight leaves the repair available. The green arc shows how much time remains.
* The drone can make one pass per regular sector or Frontier flight. It delivers 46 hull on Cadet, 39 on Pilot, 32 on Veteran or 25 on Ace. Check its contribution under **Flight log → Defense**. Overrun and standalone challenges receive no drone.
* A destroyed flagship gun now leaves a burning socket. Interceptors and flagships show more damage at 48% and 21% health.
* **Reduced motion** disables smoke and flying sparks. **Low flash** keeps the burn marks steady. The Jukebox includes the new hull warning and repair sounds.

### Ride a solar tide

The moving shelter from Sundown appears on waves **1 and 4** in The Rift, Ember Fault and Neon Reach. Veteran, Ace and Overrun add a third pass on wave **5**. The first warning comes about 13–16 seconds into the flight.

* On the two-note horn, move the center dot of your ship inside the green lane. Keep firing. The arrows show which way the shelter moves. Listen for a ping on the new side just before it turns.
* The first **Solar tide** turns twice. Wave four brings a three-turn **Switchback**. The extra **Slalom** on wave five has four turns. The green arrow shows the current direction. The amber arrow and short countdown announce the next turn before you hear the ping.
* Use the mouse, arrow keys or left stick. A dash gives you a moment of protection outside the lane. Ships below 235 speed have extra time to steer through the same route. They also face enemy fire for longer.
* Finish without taking a wall hit to earn **four seconds of Overdrive**. Ordinary enemies keep shooting, so use the full height of the lane. Cutters, artillery and rail weapons wait to start new locks until the tide clears.
* For **150 points** per turn, line up your cockpit dot with the gold brackets just as the arrows reverse. Any height works. A rising note and a gold dot confirm the turn.
* Center every turn without taking a wall hit for a **perfect tide**. Win the sector with two perfect tides for **one bonus spore**. Check the totals under **Flight log → Defense** with **D → V** after the run. Practice tracks your accuracy without awarding points or spores.
* Press **F2 → 8 → Enter** on the title screen to rehearse. **H** switches to three narrower Ace tides. Practice never spends your equipment.

![Gold turn target and the next reversal over Neon Reach](docs/gallery/perfect-turn.png)

### Evade the cutters

Two drones can lock a diagonal strip across the sky during the first six waves of a standard sector. Watch the amber lens between the curved arms. Listen for the motors and a rising three-note warning half a second before they fire. Press **F2 → 3 → Enter** from the title to practice.

* Watch for **amber stripes**. Follow either arrow out of the lane before it turns red. The marked line stays fixed. Dash across a live beam or spend a **pulse** to cancel the attack.
* The beam also strikes aircraft and ground targets. Cyan brackets show which targets are in the lane as the cutters aim. Move clear and watch the **Crossfire** counter. It counts hits during the current beam, including repeat hits against armored targets.
* After a hit, a fresh lock on the same spot is stronger. Look for the three bars under the warning. Move about two ship lengths away or use a pulse to break the sequence.
* On **Pilot**, they hunt you for holding position. **Veteran**, **Ace** and **Overrun** also send patrols against moving pilots. Regular Cadet, story, Frontier and special missions stay clear.

![Cutters firing through a heavy aircraft over the river delta](docs/gallery/crossfire.png)

For a hard test with your own gear, use **H** in outfitting to select Ace. Choose Overrun V at a blockade stargate. Each sector has its own rewards.

### Mine the meteor belt

In wave six of a regular sector or Overrun, look for seven tumbling rocks with glowing veins. Use them for cover, mine them with direct fire or dash through them. A normal collision destroys the rock and damages your ship. Guided weapons stay on enemy aircraft.

* Every glowing core mined adds one charge cell, up to three.
* Mine **four cores** to earn a pinned **level 7** part. The Rift gives Glacier equipment, Ember Fault gives Kiln and Neon Reach gives Raptor.
* To choose the part, mark a mechanical set slot in **Loot rules** before the belt. Otherwise the game looks for a missing or undertrained part, starting with targeting.
* Ace and Overrun III–V give legendary equipment. The other ranks give epic equipment.

Use the pickup shortcut, **Tab**, to compare your reward during flight.

### Turn ground fire against the enemy

On Pilot and above in the standard sectors and Frontier, and at every Overrun rank, ground batteries fire timed flak shells.

* The **amber circle** marks the impact area. The dashed line leads to the gun. Strafe the gun before launch for **750 bonus points** and a cancelled salvo.
* When the circle turns **red**, the shell is airborne. Move clear, dash through the blast or use a pulse before impact. Destroying the gun after it fires leaves its shells in flight.
* You can draw a shot onto another battery, a fuel depot or passing fighters. A direct blast deals 180 damage to ordinary aircraft and static ground targets. Watch for flying debris after the explosion.
* Veteran gunners lead your movement. Ace and Overrun add a second impact area. Overrun IV and V can cover three lanes at once.

Ordinary Cadet patrols and story and secret missions keep their original ground fire.

### Break the formation

Five coordinated attacks now appear in each standard sector on Pilot, Veteran and Ace. Overrun has them at every difficulty. Look for them in waves 1, 2, 4, 5 and 6. Regular Cadet, story chapters and special missions keep their previous encounters.

* Follow the gold links and destroy the marked leader before its ring runs out. This detonates the remaining escorts, cancels their volley, adds **1,500 points** and restores **one charge cell** if you have room. A charged main gun shot helps.
* **Scissors** crosses the firing lines twice. **Spearhead** sends three quick volleys in a widening fan. **Bulwark** spreads across the screen and launches torpedoes between flak rounds. When the red sights appear the aim is fixed. Move clear or use pulse once the shots leave the guns.
* In **The Rift** on Pilot, more enemies cover a second lane from wave 2 onward. This gives you a reason to vary your route as the sector progresses. The higher difficulties retain their lead shots and pursuit fire.

Press **D** after the mission to see formations broken and chain reaction damage in the flight log. The **Flight manual** has new Intercepts and Refitting pages with diagrams, target order, comparison controls and gear progression tips.

### Six enemy specialists

Specialists make two attack runs before retreating. Watch for a gold countdown around their ship. Fill the gold bar to interrupt the attack and stun the specialist. Any weapon can interrupt. The weapon shown above the target fills the bar three times faster.

Open **Flight manual → Specialists** for the six silhouettes, evasive maneuvers and rewards. The flight log records kills and interrupts. Standard sector and story flights have two specialists on Pilot, four on Veteran and six on Ace. Overrun sends all six. Cadet skips specialists.

| Specialist | Threat | Best counter | Epic drop on interrupt and kill |
| --- | --- | --- | --- |
| Kite | Four seeking rockets | Main gun | Salvo missiles with Ember |
| Siphon | Steals shield energy in a circle | Missiles | Reprieve shield with Bastion |
| Prism | Three angled beams | Wings or rear gun | Cull sidekick with Storm |
| Razorbill | Dives down a marked lane | Missiles | Lunge main gun with Ember |
| Locust | Two offset rings of spines | Main gun | Wildfire reactor with Vortex |
| Pulsar | Rotating barrage | Wings or rear gun | Slipstream rear gun with Storm |

Interrupt and then destroy a specialist to make it drop the listed epic. Fly over the part to collect it. The part starts at level four with a fitted chip. Overrun adds one level per rank.

Socketed drops now wait for a free slot if both bays are full. In **Manage storage**, select a stored part and click **Recover chip**, press **U** or click the right stick to return its chip to stock. This keeps the item and its trait. Pins and saved loadouts protect their chips.

### Flagships under fire

The Warden, Furnace, Archon and four Frontier flagships deploy their side weapons as they enter. The short labels show the weapon type and the exact chip you can recover. Watch the arc on each mount to see how close it is to breaking.

Each surviving weapon absorbs 18% of incoming core damage. You can shoot off both for two chips and full damage, or race the core while dodging their attacks. Watch the armor and health percentages above the fight.

The flagship horn quotes the opening of *Siege*. When the core gives way, the hull splits along twelve moving panels with a new impact sound. **Reduced motion** skips the tumbling panels and pressure wave. To hear the new cues separately, press **J**, then **Tab** from the title and choose samples 41 and 42.

### Flagship counterattacks

All three sector flagships and the four Frontier flagships can counterattack. Watch for it at 50% core health on Pilot or 72% on Veteran, Ace and any Overrun rank. Standard Cadet keeps the regular attacks. See [Planet objectives](#planet-objectives-weaken-the-flagship) for the four planetary patterns.

* **Warden** sends an expanding ring across the screen. Move into the green opening before the ring reaches you, or dash through it.
* **Furnace** marks your current position. Move clear of the first circle. Watch the orange edges fill on the other six and double back after the center cools.
* **Archon** marks six beam paths in violet. The chevrons show which way the beams will rotate. Stay between two lines and follow the turn. A tighter orbit needs less speed.

Avoid damage from the marked attack to expose the flagship core for four seconds. A green ring shows the window for **35% extra core damage**. Use it for a charged shot or a wing command. The core still takes damage throughout the attack. Hits from other weapons do not cancel your bonus.

### Commanders and five Overrun ranks

At The Rift, Ember Fault or Neon Reach, cycle through five Overrun ranks with **Left / Right**. Each rank keeps separate scores by sector and difficulty.

* Commanders also patrol standard sectors and campaign chapters. Pilot has one on wave four. Veteran adds another on wave six. Ace and Overrun also get one in wave one. Standard Cadet has none.
* Blast Bastion’s shield drones, shoot Howitzer’s mines before their rings close and destroy either of Lattice’s prisms to break the moving beam. Each commander retreats after 21 seconds.
* Overrun increases enemy hull and incoming damage. At rank three and above, flank batteries mark horizontal lanes. Move once the chevrons appear or intercept the rounds with a pulse.
* Take down at least two commanders and finish an Overrun sector to claim a pinned weapon alongside the regular relic. **Sentry** in The Rift creates a wing shield. **Backdraft** in Ember Fault fires explosive missiles every second volley. **Stormglass** in Neon Reach branches into three lightning arcs every third volley.

Each rank adds 28% to standard fighter hull, 46% to flagship hull, 11.5% to incoming damage, 150 scrap and one spore to the clear bonus. Weapons arrive at levels 6 through 10. Sentry’s active shield follows its wing for three seconds and intercepts rounds within 122 pixels. Beams and contact damage still get through.

For the automated flight, run `godot --headless --script tests/overrun.gd -- 3 1 5 2`. The arguments select difficulty (0–3), loadout (0–5), rank (0–5), and sector (0–2). Use loadout 2 for all living gear and 5 for a missile build with Sentry and Backdraft. Append `ignore` to ignore flanking warnings or `park` to use only automatic fire.

## Missions

### Charting your next flight

Press **Tab** in Explore to see your case file. Gold stargates appear on the chart as you approach. Select a label or marker to plot your course. Locks tell you which objective to tackle first.

### Story campaign · The last ferry

Find **Lifeboats** east of The Rift in Picket Drift. Defend the ferry through Cinder Maru and Blue Mercy. You can refit at any chapter gate before launching.

The passenger ferry is under attack from the city’s own defense grid. Captain Anya Jade and Chief Tomás Vega guide you across the delta, through the power plant and under the city bridge. Each chapter adds two 38-second operations to its sector. Allow 4–6 minutes per chapter.

| Chapter | First objective | Second objective |
| --- | --- | --- |
| Lifeboats | Fly through 4 of the 6 green rings | Keep mines away from the ferry |
| The firebreak | Destroy 5 violet generators | Shoot down 12 mines |
| Silent city | Shoot down 12 mines | Protect the ferry through the city |

Every successful operation pays 90 scrap and 3,500 points immediately. If you miss one, keep flying. Defeating the flagship adds 200 scrap and 5,500 story points to the usual clear rewards, saves medals for completed objectives and opens the next chapter. Replay chapters to earn missed medals. Chapter scores are separate from free flight and secret missions.

### Star chart · Frontier

Locate Iona in eastern Picket Drift. The next two Frontier stargates lie inside the wrecks. The last one is in Crown Reach.

Iona opens two routes. Clear either Red Mesa or Nacre to reach the Boneyard. You can go back for the other route. Each planet has six legs, a flagship and a music track of its own. Allow 3–5 minutes per planet. Unlocks carry across all four difficulties. High scores are separate.

| Planet | Bonus target | Chip | Flagship |
| --- | --- | --- | --- |
| Iona | Shatter 12 ice mines before the red rings close | Bastion | Whitecap fires paired shard volleys |
| Red Mesa | Destroy 8 striped freight cars on the canyon railway | Ember | Iron Marshal fires volleys of torpedoes and seekers |
| Nacre | Break 14 bloom pods before or after they cast spores | Vortex | Orchid grows new blooms during combat |
| The Boneyard | Destroy 7 power coils in the lunar drydock | Storm | Sundown loses two beam lanes at 3 coils and another two at 7 |

Each bonus pays one chip, 150 scrap and 6,500 points once per flight. You keep it after a defeat. On Red Mesa, you can fly over the train safely. Watch the blue arc at the locomotive’s nose. Fire across it from the side or wait for the shield to drop. Only the striped cars count for the bonus.

### Planet objectives weaken the flagship

Follow the Frontier gates. On Pilot and above, dodging a flagship’s marked attack opens a four-second window for 35% extra core damage. Clearing the bonus objective changes the attack for that flight.

| Route | Evasion | Advantage |
| --- | --- | --- |
| Iona | Steer through the green gaps in Whitecap’s three ice waves. | Shatter 12 mines to widen all three openings. |
| Red Mesa | Stay between the angled rails when Iron Marshal calls in the trains. | Destroy 8 freight cars to disable every other track. |
| Nacre | Move inside the green center or stay beyond Orchid’s rotating petals. | Break 14 bloom pods to shrink the petals. |
| The Boneyard | Follow Sundown’s moving shelter between the red walls. | Disable 7 coils to widen the shelter and reduce beam lanes. |

The four fights keep their regular attacks on Cadet.

### Low flights over the river, foundry and city

* **The Rift** has falling water, ripples in the pools, mist and flocks of birds that lift from the jungle.
* In **Ember Fault**, watch sparks rise over lava, smoke trail from chimneys and molten metal bubble in the foundry.
* **Neon Reach** has rain on the canal and commuter trains on the curved elevated lines. The red and gold vehicles with targeting brackets are the armed convoy.

Water, furnace and train sounds pan across the playfield with the landmarks. They are also available in the Jukebox. **Reduced motion** switches off the new ambient animation. Use the effects slider for sound.

These details follow the actual terrain in regular flights, secret raids and story chapters. The new scenery is decorative and does not absorb weapons or deal damage.

### Ground attack and secret missions

Your forward guns can hit structures on the ground. Guided missiles pursue aircraft. Destroy a turquoise crate for equipment, a twin cannon for repairs or a red tank for an explosion that can catch other tanks and aircraft. Each target yields 10 scrap and 500 points. You can fly safely over the structures.

Look for an encrypted signal as you descend. Each of the three sectors hides a separate 78-second mission. Once you reveal a mission it stays available, even after a defeat. After returning to Explore, follow the location hint to the covert stargate. Destroy the highlighted targets and survive until extraction for a legendary part of at least level 4 and 120 scrap. Secret missions have their own records.

<details>
<summary>Reveal the first location</summary>

In The Rift, look left of the first bridge around 20 seconds into the flight. Line up with the gold dish and keep firing until it breaks. If you miss it, watch for another one during the second descent. You can finish the sector or pause and use **End flight** to try the new mission straight away.

</details>

### Three vaults hidden in secret missions

Destroy **all six marked targets** in a single secret mission. Fly through the gold ring before it fades. It stays open for up to ten seconds. The discovery saves as soon as you touch it, even if the ship goes down.

Find the vault stargate in the same region as the raid. Break both seals, hit the guardian, and break its new seals at half health. You have 90 seconds.

| Vault | Threat | Guaranteed living gear |
| --- | --- | --- |
| Undertemple | Slip through gaps in the tide of shards. | **Tideglass** combines Hunt eye and Slipstream. Grazing four rounds triggers overdrive, doubling the rate of critical-hit repairs. |
| Iron Hollow | Leave the orange circles before the rings close. | **Caldera** combines Egg sac and Salvo. Dash to launch missiles that scatter spines on impact. |
| Amethyst Choir | Move clear of the Oracle’s laser sights. | **Afterimage** combines Molt jets and Reprieve. The once-per-flight emergency repair also casts a ring of eight explosive spores. |

A clear earns 250 scrap across the four seals and the guardian. Every specimen comes pinned at level 5, 6, 7 or 8 depending on difficulty. Find the matching lights on the fitted part. The ordinary secret mission quota and reward still apply if you skip the ring.

### Carrier hunts

Find the three carriers in Crown Reach. These are endgame missions. Bring leveled equipment, fit chips and try Pilot before Ace. You have 3 minutes 30 seconds to stop the carrier from jumping. Destroy the three engines, both deck turrets and the command tower. The first two stages each award a chip and refill your pulse. Defeat or timeout preserves banked chips. Records are separate for each carrier and difficulty.

Follow the cyan chevrons at your ship's height as the plasma wall approaches. A clean pass scores 450. A well-timed dash or pulse also lets you survive a crossing. A hit deals 56 damage before difficulty scaling and jams passive shield recovery for five seconds. A repair pickup or Mender command clears the jam early.

| Hunt | Hazards | Level 4 reward |
| --- | --- | --- |
| Rook | Crossfire and two fixed openings per sweep | **Borealis** hatches Fang bloom larvae every third volley and fires Undertow lightning every fourth |
| Crucible | Thermal lances and one crossing lane | **Sunspore** scatters Egg sac spines and Caldera fragments on a Hornet impact |
| Silkworm | Swarm missiles and two drifting openings | **Duskthorn** clears nearby rounds with Night Veil and hatches Spore veil larvae on shield break |

These living relics count toward Brood and keep their legendary perk. They start pinned with an open socket and can reach level 10. Only the carrier drops the hybrid. The Foundry rebuilds the ordinary relic once you unlock its blueprint on its own route.

### Freighter interceptions

Watch for a freighter just after **01:00** in any standard or Overrun sector. The part names, icons and time left appear in flight. Hold the ship under one bay for a third of a second. When the second border and arrow light up, keep firing. The first bay you break seals the other.

* **Purple bay** awards a loose chip. Hit the reactor for a pinned epic part with a trait and a matching chip already installed.
* **Green bay** awards a spore. Destroy the two red turrets, then the armored reactor, to capture the pictured living part. The turrets fire at your last position above Cadet. Move when their barrels light up.
* The reactor is worth 7,500 extra points. Both prizes start at level 4 on Cadet, 5 on Pilot, 6 on Veteran or 7 on Ace. Each Overrun rank adds a level up to 10. If the reactor gets away you still keep the first reward. Full storage queues the equipment for later.

Choose a **priority mount** with **R** then **L** in outfitting to target a specific type of part before takeoff. For example, select Thrusters in Neon Reach and choose between Helix drive and Molt jets. Without a priority the sectors offer main guns, missiles and rear guns respectively.

| Route | Ship | Chip | Default epic | Default living part |
| --- | --- | --- | --- | --- |
| The Rift | Iron courier | Storm | Pulse cannon | Fang bloom |
| Ember Fault | Ash runner | Ember | Talon pod | Egg sac |
| Neon Reach | Silk barge | Bastion | Spore pod | Stinger |

For a gun on Overrun, choose Main gun as your priority. The Rift offers an Arc emitter, Ember Fault offers a Sunrail and Neon Reach offers Wing drones.

### Ambush the supply lines

Standard and Overrun sectors now have four moving convoys per flight. Follow river patrols through The Rift, hit fuel trucks on the foundry bridge in Ember Fault, or chase express freight along the highways above Neon Reach.

* Shoot both red escorts, then the gold freighter. Two lights on the freighter turn green as its guards go down. Finish the job for **one spore and 2,750 bonus points**. Use direct fire to pick targets. Seeking missiles stay on aircraft.
* Need a quick escape? Shoot the freighter first to set off its cargo. The blast catches nearby aircraft and escorts at the cost of the sample.
* Recover all four shipments in one flight for a pinned living part. The Rift carries **Molt jets**, Ember Fault carries **Second heart**, and Neon Reach carries **Hunt eye**. You'll keep recovered spores and parts even if you lose the ship.

### Rival pilots and flight cores

Two rivals join each normal sector or story chapter, one in wave 2 and one in wave 5. Their gold ports take 2.25× direct damage. They retreat after 23 seconds. Defeat them before they escape to keep their flight cores, even if your ship goes down later. Repeat victories pay an extra 120 scrap. A rival that gets away can be challenged on another run.

Open **Ship outfitting → Rivals** or press **Y** in outfitting. On a controller press **RB**, then **Y** three times. Choose a pilot with the arrows, **1–6** or the D-pad. Press **R** or **X** on a controller to train with that pilot's core on a copy of your ship. The duel restarts automatically after each win, loss or escape. Use **Esc** or **Start** to return. Training works for locked cores and leaves your profile unchanged.

Fit one unlocked core with **Enter** or **A** on a controller. Press again to remove it. Lights next to the cockpit show which one is active. You can switch between flights. Loadouts remember your choice.

| Route | Pilot | Core benefit | Cost |
| --- | --- | --- | --- |
| The Rift · 2 | Locke | Rebound restores 40 shield on pulse and fires eight arc bolts | −20 fire rate points |
| The Rift · 5 | Cinder | Redline dashes fire two piercing rails and have a 25% shorter cooldown | −30 shield |
| Ember Fault · 2 | Flint | Battery launches missile volleys 60% more often | −28 fire rate points |
| Ember Fault · 5 | Finch | Tandem speeds up wing and rear fire by 55% and wing recharge by 30% | −8 gun damage |
| Neon Reach · 2 | Morrow | Prism arc fires three lightning bolts every fourth volley | −35% missile power |
| Neon Reach · 5 | Vesper | Chrysalis hatches two larvae every fifth volley. Each living part adds 12% to their damage. | −48 hull |

### Flagship gauntlet

Find the Gauntlet gate beyond the bridge at High Court. Choose one of ten living parts with the arrows. Bring high-level gear, especially on Veteran and Ace.

Defeat seven flagships in sequence. You have **75 seconds per fight**. Shoot the weapon pods to strip armor, dodge the telegraphed attack and hit the exposed core. Your cooldowns, shield and hull carry over. After each of the first six fights, choose with left or right and confirm with **Enter** or **A**.

* **Repair and rearm** restores 35% of maximum hull, refills shield and pulse, and keeps the prize level.
* **Raise the stakes** adds 16% of base damage and 18% of base hull to every remaining flagship. Each risk adds one prize level, one spore and 125 scrap on victory.

Win all seven to earn your chosen **Crowned** part with a fixed combat trait. It starts at level 4 and comes with a fitted chip at three or more risks. Take all six risks for a level-10 part ready for mastery. Look for gold prongs on the inventory icon, the 3D model and the ship in flight. You can still evolve it to Feral or Tidal.

The gauntlet has separate records for each difficulty. A timeout or hull loss ends the run. You keep collected drops and XP. To unlock the campaign rewards, play their original missions.

## Inputs and settings

### Controls

To customize flight keys, open **Settings → Flight keys** or press **K** in Settings. Click a command or select it with the arrows and press **Enter**, then press a key. Choosing an assigned key swaps the two commands. **Esc** cancels a change. Press **Delete** twice to restore the default flight keys. The arrows always steer, **I** and **Esc** still pause, and menu, mouse and controller commands stay the same. Press **F1** for your current controls. The table shows the defaults.

| Input | Action |
| --- | --- |
| F2 at a stargate | Start flight school |
| F1 in a gate flight | Pause to view controls |
| F2 at the title or a suggested lesson | Select a practice encounter |
| Enter at the title | Start or continue Explore |
| Tab in Explore | Plot a course and review case progress |
| O at port, in inventory or at a gate | Outfit your ship |
| Left / Right at a blockade gate | Choose an Overrun rank |
| Mouse movement | Steer in flight |
| WASD or arrows | Take over steering until you move the mouse again |
| Shift while moving | Dash with brief invulnerability |
| Right-click or Q in flight | Fire a pulse to clear incoming shots and beams, and damage enemies |
| E in flight | Activate a six-chip special |
| Z / X | Use the left or right sidekick’s charged ability |
| V or middle mouse | Switch the rear gun between tracking and firing behind you |
| H before launch | Cycle flight difficulty |
| F | Toggle automatic gunfire |
| Space or left mouse | Tap for charged attack, hold for manual fire |
| I or Esc during combat | Pause for inventory or resume. Losing focus also pauses the flight. |
| Tab during a flight | Compare the newest unreviewed pickup |
| F11 | Switch fullscreen or windowed mode |
| Esc in hangar | Cancel a salvage request, return to Explore or resume a sortie |
| M / B | Mute all audio / toggle music |
| Left click on a part or arrows in the hangar | Inspect stats and compare with the installed part |
| U | Spend scrap to level the selected part |
| Home | Sort the current bay |
| Delete twice | Confirm salvage of one unprotected stored part |
| End while paused | Open the end-flight confirmation |
| Q / S in the hangar | Plan a set / inspect active and available bonuses |
| O in the hangar | Shipyard, 3D inspection and living gear |
| X in the hangar | Compare the selected equipment and try it in the range |
| V in the hangar | Tune the selected part |
| D from the hangar or results | Flight log. Choose Defense with V. |
| K in the hangar | Open chip sockets. Tab cycles through saved ships and airframes. |
| P in the hangar | Choose an airframe or take a free test flight |
| Tab in the flight manual | Cycle through all eight pages |
| G in the hangar | Open the foundry |
| Tab in the foundry | Switch between weapons and support gear |
| R in the foundry | Try a weapon in the firing range while docked |
| 1–4 in the range | Restart a trial at level 1, 4, 7 or 10 |
| C | Switch cargo and reserve |
| L | Pin or unpin the selected part |
| T or Shift-click | Transfer a stored part to the other bay |
| Drag | Move cargo or swap compatible parts |
| Right click, double click or E in inventory | Equip or unequip |
| Enter | Launch, resume or return after a sortie |

A pulse starts charged and refills after 12 kills, or eight on the Oriel. Red arrows mark a laser lane shortly before it fires. Fly over green crosses to repair the ship or orange lightning bolts for faster fire. Overdrive lasts 8, 5, 4 or 3.25 seconds from Cadet through Ace. Shields recharge between hits. After the interceptor and before the flagship, the ship gets up to 40, 20, 12 or 6 hull points respectively, full shields and a fresh pulse.

Each kill extends a five-second chain. Every fifth kill raises the multiplier up to ×5. Taking damage breaks the chain. A clear earns 5,000 extra points plus up to 2,000 for remaining hull. The mission cards track the best score and clear count for each sector. **End flight** on the pause screen returns you to the results with your earned gear.

Use **Settings** in the main menu or hangar to adjust volume, mouse steering, automatic fire, fullscreen, critical hit numbers and reduced motion. These preferences live in `user://hangar-v1.cfg` beside the save.

### Controller

Use an Xbox-style controller recognized by Godot. The game follows the last active input device. Unplugging the active controller pauses the flight. **Settings** includes an adjustable stick dead zone from 10% to 35% and a separate **Reduced flashes** switch. This dims explosions, removes the broad pulse rings and turns off bright hit effects. The game still contains moving lights and gunfire.

| Where | Controls |
| --- | --- |
| Practice | RT at the title or X at a suggested exercise. Y to change ships, A to start or retry, RB for the next lesson and Start to leave. |
| Menus | D-pad or stick to move, A to confirm, B to go back, View for controls |
| Explore | Left stick or D-pad to steer, A to interact, X for pulse, RB for dash, LB to recall, Y for gear, View for map, click left stick for wing orders and right stick to outfit at port |
| Gate briefing | A to cross, B to leave, X for Flight school, right stick for outfitting, D-pad to choose rank or reward |
| Flying | Left stick for proportional speed, D-pad for full speed, B or LT to dash |
| Weapons | Tap A or RT for charged attacks, hold for manual fire, X for pulse, Y for special, LB and RB for sidekicks, press right stick for rear aim |
| Outfitting | Start to resume or return to Explore. B asks before ending a paused sortie. |
| Parts | A to equip or remove, X to pin, Y to level, LT to change bays, RT to transfer |
| Storage | Press left stick to sort. Press right stick twice to salvage. |
| Foundry and builds | Open with LB or RB from outfitting. Y changes tabs, X enters the range, removes a chip or overwrites a loadout. |
| Firing range | Left stick to fly. D-pad up, down, left or right for levels 1, 4, 7 or 10. Start returns to the foundry. |

Open the **Flight log** with **Y** on the result screen or press the right stick on the **Chip sockets** page in Builds. Use the D-pad for parts, bumpers for pages, **X** to pin, **A** to inspect, **Y** for DPS and **B** to return.

### Jukebox and combat audio

[Play the 65-second score sampler](https://github.com/Drake-Chance/Tyrain-3.0/raw/refs/heads/main/docs/gallery/flight-score.mp3) to hear the five new arrangements. It starts with **Daybreak** in the hangar. **Updraft** enters at 0:09 over The Rift, **Crucible** at 0:23 over Ember Fault, **Nightfall** at 0:40 over Neon Reach and **Siege** at 0:53 for the flagship battles.

[Listen to the Frontier themes](https://github.com/Drake-Chance/Tyrain-3.0/raw/refs/heads/main/docs/gallery/frontier-score.mp3). **Whitewater** opens over the ice on Iona. Listen for the train rhythm in **Switchyard** at 0:14 and the triplets of **Pollination** at 0:28. **Redshift** starts at 0:42. Its rising phrase follows the four notes you can earn during a Slalom.

Choose **Jukebox** on the title screen or press **J**. On a controller press **X**. Click any track or use the arrows to start it. The spectrum follows the live audio. **Space** pauses and resumes, **R** restarts, and **L** switches between the whole playlist and repeating a single track. **Tab** isolates the effects. On a controller use **A** to pause or replay a sample, **Y** to switch repeat modes and **RB** to change tabs. The player uses your existing audio settings.

The starter cannon gives a short pulse. Twin Lance fires a double note, Scattergun rattles, the arc weapon crackles, Railgun charges before a sharp crack and Drone Wing fires a rising triplet. Listen for a lower resonance under living weapons. Each gun varies its pitch slightly across a long burst.

A round that just misses the cockpit whistles past on the side it passed you. Slipstream still requires four close passes to earn Overdrive. Important countdowns and the low hull alarm briefly lower ordinary combat noise and music. All 58 effects are available in the jukebox.

The three secret sorties have their own FM pieces. Listen for the descending warning when the shield breaks and the rising notes when regeneration starts. A blue arc shows which side absorbed the hit. Amber marks a broken shield and red signals hull damage. A two-tone lock warning precedes a beam. Leave the marked lane before the shot ignites.

### Play your music in a mission

[Download the music kit](https://github.com/Drake-Chance/Tyrain-3.0/raw/refs/heads/main/docs/gallery/Tyrain-Music-Kit.zip) for nine editable multitrack MIDI scores, ten drum hits, ten instrument samples and a timing sheet. Import the MIDI in your music software and export a song as audio. The game's original arrangements and synthesized samples are included.

1. From the title screen press **J**. Choose a song by its destination. Try **Updraft** for The Rift.
2. Press **C** for **Your music**, then drag one Ogg Vorbis, MP3 or WAV file onto the window. The preview loops on that slot while you work. Choose a file between 2 seconds and 15 minutes, up to 64 MiB.
3. Press **J** to return to the title and fly. A dropped draft stays active until you quit. Keep the source file available while playing.
4. To keep it across launches, press **K** on the music page. This saves a named copy to your personal Music folder. If a song already occupies that slot, use **O** to open the folder and move the previous copy first.

**I** compares the built-in and local versions for this session. **Delete** forgets a temporary draft without deleting any files. **U** rescans the folders after a change. Use Left and Right to change the destination. Song choices leave your pilot save alone.

**Loop & volume** opens with **L** when a local song is playing on the Your music page. Play the intro once and repeat from a point you choose.

* Click the timeline or press **P** to mark the playback position. Left and Right adjust the marker by 100 ms, or by 10 ms with Shift and 1 ms with Ctrl. The final second is reserved for playback.
* **T** previews the transition from the ending to your marker. Up and Down change this song by 1 dB at a time, from −18 to +6 dB. **Home** restores the default volume and loops the entire song.
* **K** keeps a draft and its mix. **S** saves a mix for a song already in your library. The game writes settings to `Music/Mix` in your user folder. The source audio stays intact. **Esc** returns to the song page.

![Choosing an intro length and a volume in the jukebox](docs/gallery/loop-editor.png)

You can also put named files in the `Music` folder next to `Tyrain.exe` or in `%APPDATA%\Godot\app_userdata\Tyrain 3.0\Music`. For example, `updraft.ogg` changes the music in The Rift. The game tries your active draft first, then your personal folder, then the folder next to the executable. Within a folder the order is Ogg Vorbis, MP3, WAV. Invalid replacements fall back to the built-in score.

| Destination | Filename without extension | Destination | Filename without extension |
| --- | --- | --- | --- |
| Hangar | `daybreak` | The Rift | `updraft` |
| Ember Fault | `crucible` | Neon Reach | `nightfall` |
| Flagships | `siege` | First operation | `shelter` |
| Second operation | `pursuit` | Iona | `whitewater` |
| Red Mesa | `switchyard` | Nacre | `pollination` |
| The Boneyard | `redshift` | Ghost Current | `undertow` |
| Magma Siphon | `magnetite` | Blackout | `lightsout` |
| The Hive | `chitin` | The Empress | `coronation` |

## Develop

Run `godot --audio-driver Dummy --script tests/music_mix.gd` with a display to check song transitions. Run `godot --audio-driver Dummy --script tests/warnings.gd` to check the three audio buses, signal priority, near misses and weapon voices. Run `python3 tools/music_kit.py` with Mido 1.3, NumPy and SciPy to export the editable arrangements. Run `python3 tools/score_sampler.py` to rebuild the short music preview. Run `python3 tests/audio.py --playback` with a display, FFmpeg, NumPy and Godot to verify the built-in audio and exercise local Ogg, MP3 and WAV playback, repeat and scene transitions.

The source lives on `main`. Windows releases link to a ZIP on the separate `playtests/windows` branch. To download only the current source and the game assets, use a shallow checkout.

```sh
git clone --depth 1 --single-branch --branch main https://github.com/Drake-Chance/Tyrain-3.0.git
cd Tyrain-3.0
```

Import project.godot in Godot 4.7.2 and press F5, or run these commands from the checkout. The prepared cloud machine uses `. /workspace/.tyrain-godot/activate` before Godot commands.

```sh
godot --headless --import
godot --headless --script tests/run.gd
godot --headless --script tests/arcade.gd
godot --headless --script tests/expedition.gd
godot --headless --script tests/stargates.gd
godot --headless --script tests/explore_title.gd
godot --headless --script tests/explore_combat.gd
godot --headless --script tests/explore_piloting.gd
godot --headless --script tests/explore_helm.gd
godot --headless --script tests/explore_foundry.gd
godot --headless --script tests/explore_forge.gd
godot --headless --script tests/explore_foundry_map.gd
godot --headless --script tests/explore_foundry_art.gd
godot --headless --script tests/explore_press_art.gd
godot --headless --script tests/explore_bellwire.gd
godot --headless --script tests/explore_harbor.gd
godot --headless --script tests/explore_service.gd
godot --headless --script tests/explore_formation.gd
godot --headless --script tests/explore_formation_art.gd
godot --headless --script tests/explore_relay.gd
godot --headless --script tests/explore_saltglass.gd
godot --headless --script tests/explore_nursery.gd
godot --headless --script tests/explore_surface_map.gd
godot --headless --script tests/explore_tide.gd
godot --headless --script tests/explore_tide_art.gd
godot --headless --script tests/explore_coast.gd
godot --script tests/explore_paintings.gd
godot --headless --script tests/explore_convoy.gd
godot --headless --script tests/explore_convoy_art.gd
godot --headless --script tests/explore_freight_intel.gd
godot --headless --script tests/explore_haul.gd
godot --headless --script tests/explore_trader.gd
godot --headless --script tests/explore_response.gd
godot --headless --script tests/explore_mounts.gd
godot --headless --script tests/explore_outfit.gd
godot --headless --script tests/explore_bridge.gd
godot --headless --script tests/explore_bridge_intel.gd
godot --headless --script tests/explore_command.gd
godot --headless --script tests/explore_flagship_art.gd
godot --headless --script tests/explore_hangar.gd
godot --headless --script tests/explore_rewards.gd
godot --headless --script tests/explore_intel.gd
godot --headless --script tests/explore_pursuit.gd
godot --headless --script tests/explore_detour.gd
godot --headless --script tests/explore_ace_art.gd
godot --headless --script tests/explore_mastery.gd
godot --headless --script tests/explore_mastery_perks.gd
godot --headless --script tests/explore_bearing.gd
godot --headless --script tests/gate_lead.gd
godot --headless --script tests/lantern.gd
godot --headless --script tests/explore_decks.gd
godot --headless --script tests/explore_environment.gd
godot --headless --script tests/explore_fit.gd
godot --headless --script tests/explore_salvage.gd
godot --headless --script tests/explore_inventory.gd
godot --audio-driver Dummy --script tests/explore_audio.gd
godot --audio-driver Dummy --script tests/explore_audio_bridge.gd
godot --audio-driver Dummy --script tests/explore_audio_convoy.gd
godot --audio-driver Dummy --script tests/explore_audio_surface.gd
godot --audio-driver Dummy --script tests/explore_audio_wing.gd
godot --audio-driver Dummy --script tests/explore_audio_forge.gd
python3 tests/explore_profile.py
python3 tests/package_windows.py
godot
```

See the [flight study](https://github.com/Drake-Chance/Tyrain-3.0/blob/main/docs/flight-study.md) for design notes, reproducible flight comparisons and the commands used to capture both videos. With a display, run `godot --script tests/guide_art.gd` to capture the manual and practice scenes. To regenerate the illustrations from the engine, use `godot --script tests/exercise_cards.gd` in the default window and repeat the import step.

Use `godot --script tests/logbook.gd` with a display to check flight comparisons and paginated recovery. Use `godot --headless --script tests/duels.gd -- 3 4` to compare aiming at a rival’s center and aiming at the marked port on Ace with level 4 equipment. Use `godot --script tests/rivals.gd` with a display to capture the six pilots and their attacks.

Use `godot --headless --script tests/hunts.gd -- 3 1` to fly all three carrier hunts on Ace with the Mender build. Append `tank` to ignore plasma gaps. The second number selects a level 10 build, from 0 for starter gear through 1 for Twin lance, 2 for Brood, 3 for a missile gunship and 4 for a Sunrail interceptor. Use `godot --script tests/carriers.gd` with a display to capture hunt menus, phases, attacks and rewards.

Use `godot --headless --script tests/builds.gd -- 3 4` to compare five builds starting at level 4 against the Warden on Ace. Use `godot --script tests/shipyard.gd` with a display to capture the Shipyard, trials, purchase confirmation and four fully equipped airframes.

Run `godot --headless --script tests/balance.gd -- 1` with sector 1, 2 or 3 to compare parked and steered flights at each difficulty with the same seed and starter gear. Append `ships` to compare all four airframes on steered flights instead. The tests use isolated saves and fly through all three sectors, three secret missions, three story chapters and four planets using mouse targets. With a display, `godot --script tests/screens.gd` captures menu, hangar, flight, boss and result images under user://. Use `godot --script tests/chart.gd` to capture the planets, armored train and four flagships. Use `godot --script tests/school.gd` to capture the training lessons and `godot --script tests/ships.gd` for all four ship previews, hangars and flight poses. With a display, `godot --audio-driver Dummy --script tests/jukebox.gd` checks live playback, transport, automatic advance and spectrum data. Use `godot --script tests/relics.gd` to inspect storage, relics and reward screens. The suite injects Godot controller events. Check the controller mapping on physical hardware as part of a platform playtest.

To regenerate the four 13-pose airframe sheets from the 3D models, run `godot --script tools/poses.gd` with a display, then `godot --headless --import`. The checked-in sheets let players fly without rendering the 3D models at startup. `godot --script tests/controls.gd` captures customized controls and training prompts. `godot --audio-driver Dummy --script tests/performance.gd` measures the time from script startup to first draw and 180 gameplay frames. Use the same display size, graphics driver and machine load for comparisons.

The included art and music are ready to use. The title illustration, sector paintings, landscapes, character portraits, spacecraft, explosion frames and structure sprites are original AI-generated art. For the procedural backdrops, tools/sky.py and tools/worlds.py use Python, NumPy, Pillow and SciPy. The 16 music cues and 58 effects are already rendered. To reproduce them with NumPy, SciPy and FFmpeg, run `python3 tools/score.py`, `python3 tools/frontier.py`, `python3 tools/raids.py`, `python3 tools/hive.py`, `python3 tools/effects.py` and `python3 tools/signals.py`. Use `python3 tests/audio.py` to decode and check levels and loop boundaries. The earlier single-loop composition remains in tools/soundtrack.py.

Explore adds 87 original sound clips. Use `python3 tools/explore_audio.py` with NumPy and FFmpeg to regenerate them. The audio tests above use a display and Godot’s stereo mixer. Listen for a distinct call from each wingmate and a passing engine as a ferry crosses Breakwater. The freighter distress signal follows the nearest missing log and stops once both are recovered. On Saltglass, listen for the foghorn, the rising pitch of the three lights and the change in rhythm when the dredge breaks free.

Install matching Godot export templates before building releases.

```sh
mkdir -p exports/linux exports/windows
godot --headless --export-release Linux
godot --headless --export-release Windows
python3 tools/package.py
```

For a local Linux x86-64 build, run `./exports/linux/Tyrain.x86_64` after export.

For a new playtest, match both Windows version fields in `export_presets.cfg` to the four version numbers in `project.godot`. For example, `0.1.0-prototype.67` uses `0.1.0.67`. The packaging script checks the embedded name, version and export headers and creates `exports/windows/Tyrain-Windows-x64.zip`. Include GODOT-NOTICES.txt when distributing the builds. It includes the SIL Open Font License notices for Rajdhani and Exo 2.
