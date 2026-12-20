# Flight study for Tyrain 3.0

This review follows [KScl/OpenTyrian2000 at aad5aca](https://github.com/KScl/opentyrian2000/tree/aad5aca01af139c0b089237c38ef765f7a84355d), an open-source port. The observations come from its source, control guide and file format notes. The separate checkout lacks the original game data. That limits conclusions about the exact DOS artwork, recorded samples, instrument patches and mix. Tyrain uses original Godot code, models, sounds and compositions. The port stays outside this project.

## Why turning felt wrong

The key distinction is between the heading of the nose and the attitude of the wings. In the port, lateral movement selects one of five bank frames. The nose keeps pointing along the direction of travel through the level. The input path bounds mouse deltas, adds acceleration, and decays velocity. It also draws a displaced silhouette in scenes where a shadow makes sense. See [input](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/mainint.c#L3787-L3819), [inertia](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/mainint.c#L4034-L4066) and [pose selection](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/mainint.c#L4138-L4214).

In Playtest 5, the entire Kestrel rotated on the screen. This aimed the drawn barrels sideways while the shots still flew straight. Playtest 6 models the aircraft in three dimensions. A fixed orthographic camera renders 13 poses around the nose-to-tail axis once. The canopy, guns, engine nacelles and wing surfaces occlude each other. The projected engine and weapon positions follow the same roll. The hit point stays at the flight coordinate.

The player asked for direct mouse following, so the modern game keeps absolute cursor destinations. Actual lateral displacement drives the pose. At a wall or a stationary pointer the wings level. Reduced motion locks the level pose.

## How to read a volley

The port describes weapons as patterns. A volley can have multiple launch points, different velocities, acceleration, duration, frames, guidance, shot trails and a firing interval. The pattern can change with a power level. Some shots oscillate or chain. Guided shots adjust course over time. Enemy shot animation and damage checks run separately. This lets a projectile telegraph a threat without making every glowing pixel dangerous.

* [Weapon and port data](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/doc/tyrian.hdt.txt#L18-L59) describes the pattern fields and power levels.
* [Player ballistics](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/shots.c#L164-L271) handles motion, trail effects, guidance and animation.
* [Enemy launch](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/tyrian2.c#L464-L535) and [flight](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/tyrian2.c#L1780-L1864) separate the launch pattern from acceleration, hit checks and impact response.

| Threat in Tyrain | Signal to watch | How to respond |
| --- | --- | --- |
| Dart fighter | Hot narrow tracer | Move off the firing line after the shot leaves. |
| Weaver | Magenta flechette with a sharp tip | Watch the projectile axis as the fighter crosses. |
| Ground gun | Bright brass flak shell from the tracked barrel | Move after the muzzle lights up. |
| Heavy | Large white torpedo with a red nose in the center of a flak spread | The center round accelerates. Leave space to cross the fan. |
| Interceptor or flagship | Red finned seeker in an aimed volley | Change direction after the short guidance window. |
| Friendly launcher | Blue fins, bright white nose and a curved exhaust wake | Let it track aircraft while the main gun strafes ground sites. |

The trail records past motion. Only the projectile core deals damage. Boosting or changing direction after launch can force an overshoot. The three launchers trade single-target fire rate, salvo width and explosive area. Energy weapons have a different visual language, with electric arcs, a piercing column or short escort bursts.

## Sound and pacing

The port runs a sequencer at about 69.5 updates per second and drives an OPL2 synthesizer. Its instrument code supports vibrato, tremolo, arpeggios and glides. It mixes effects on eight sample channels, with separate music and effect levels. A tempo in beats per minute is a separate musical choice from that update rate. See [sequencer and mixer](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/loudness.c#L52-L215), [instrument parameters](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/lds_play.c#L88-L162) and [file inventory](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/doc/files.txt#L18-L55).

The new score uses original phrases and a two-operator FM synthesis routine, with independently decaying modulation, pitch slides, stepped vibrato and answering motifs. Stereo delays wrap across the loop seam. The menu, three sectors and boss fights have separate tempos and arrangements. A short fade changes the score at launch and at the flagship. The effects use filtered noise, changing pitch and short FM envelopes. Frequent shots sit lower in the mix than shield breaks, destruction and discoveries. The aim is the articulation of a sequenced PC score with a modern stereo field.

## Terrain, progression and discoveries

The reference [scrolls layers independently](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/backgrnd.c#L165-L250), [separates ground encounters from airborne enemies](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/tyrian2.c#L1272-L1390), and [can change the next destination on a pickup](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/mainint.c#L4954-L4965). Discovery gets a musical response. The control guide also gives the rear weapon and sidekicks independent controls.

In Tyrain, scenery, moving enemies and the surface travel at different rates. Wrecks stay on their platforms. Destroying a gold dish triggers a unique musical signal and writes a new destination immediately. The pilot chooses when to fly it. Each equipped part has its own level and XP. The original eight mounts are joined by three support positions in Playtest 8.

## Event pacing in Playtest 7

The reference [changes the speed of three scrolling layers and can pause the map](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/tyrian2.c#L4308-L4358). It also [changes the color filter during a level](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/tyrian2.c#L4836-L4848). An event can change how the world moves and feels underneath the pilot.

In the story campaign, clearing a formation can start a rescue, a minefield, an escort or a generator attack. Each operation has a new low-altitude landscape and weather. A slow pass gives the pilot time to read the central landmark. The camera speeds up as the landmark passes. Once the second operation ends, the next descent starts relative to the actual clear time. This prevents faster or slower players from losing the last part of the level. Two original FM pieces play during these sections. The sector music continues from its previous phrase afterward.

## Controlling a loadout in Playtest 8

The port [cycles modes on a single button press](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/mainint.c#L4288-L4355). A rear weapon can have two banks of firing patterns with eleven power entries each. The [sidekick update](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/mainint.c#L4554-L4657) tracks the two devices separately. Some use a finite ammunition supply and refill over time. Others build a charge, use it to select a shot type, and reset after firing. Separate gauges explain when to press each button.

In Tyrain the two wings fire normally with the primary trigger. Each wing also holds one command charge. A pilot can spend it on a guided salvo, shield transfer or lightning fan. The charge stays with the physical wing during a refit to prevent repeated free shots. The rear weapon switches between tracking aircraft and fixed aft fire. This helps a mouse pilot target a formation behind the ship while strafing structures ahead. The two sidekick positions accept the same gear. The drone-wing primary is separate.

The level-10 cap in this project predates the study. Levels 4, 7 and 10 are now milestones that change the firing pattern in addition to ordinary damage growth. The cargo card shows the current pattern and the test range uses the real firing implementation for all four preview levels. Comparing trials from the same starting position helps distinguish damage per shot, rate and coverage.

## Connected targets and difficulty in Playtest 9

When a shot lands, the reference [checks the target's link number](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/tyrian2.c#L1517-L1614). Linked parts can light up the boss gauge and change animation or disappear at a damage threshold. This lets one visible machine respond in several places. Individual turrets have [separate firing clocks](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/tyrian2.c#L360-L376). Higher difficulties can shorten those clocks, [adjust aiming](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/tyrian2.c#L499-L518) and [change armor and rewards](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/tyrian2.c#L4075-L4155).

Each Tyrain flagship carries two weapon stations attached to a moving core. Their timing differs from the core's volleys. Destroying the prism cancels its charged laser but leaves the core's beam intact. Removing both stations eliminates their fire and the core's 36% damage reduction. Going straight for the center remains possible. The decision depends on which attack is hardest to dodge, how much of a spread hits the wings, and whether to break away to keep a scoring chain alive.

The four settings adjust durability, cooldowns, shot speed, damage, shield recovery and equipment XP. The balance simulation holds equipment and random seed constant. Its active pilot follows targets, avoids marked beams and uses the pulse and shield transfer. The stationary pilot only fires. The difference measures the combined effect of movement and commands. Neither script models a new player's reaction time.

## Special equipment in Playtest 10

The port's [special-action switch](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/varz.c#L507-L646) can launch a weapon, change the velocity of hostile shots, attract pickups, trigger a timed sequence of bursts or restore armor. Some sequences follow the pilot while others stay in the world. The [input path](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/varz.c#L753-L774) checks a repeat delay, a held-button flag and whether another flare is active. These abilities can change what happens to objects already on screen.

Tyrain ties its four original specials to sets of six chips fitted across the eleven mounts. Firestorm launches from the ship's changing wing positions. Mirror redirects nearby rounds and changes which targets they can hit. Thunderhead strikes three times, so a new formation can enter between discharges. Recovery pulls existing and newly dropped loot toward the pilot. The ship always carries the recharge timer through a refit. Swapping away from a set ends the ongoing effect. Four short FM phrases identify each command against the music.

## Navigating the frontier in Playtest 11

The port [draws the origin, destinations and dotted routes](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/game_menu.c#L1993-L2041) before it puts the interface on top. When the pilot selects a destination, the camera approaches the midpoint of the two planet sprites. The [two passes of the background grid](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/game_menu.c#L2126-L2163) shift at half the map speed. Together they show where a route starts and how it relates to the other choices. The port comments flag uncertainty about the timing in the original release.

Our chart keeps the four selectable planets in place so they stay under the mouse. Rotating spheres, a star field and moving dots identify the connected routes. Reduced motion freezes all three. Selecting a locked destination still shows the landscape and its objective. Each planet takes a different approach to secondary targets. The ore train is a moving line of targets along an unbroken railway. The Boneyard ties the last fight to the pilot’s destruction of ground installations earlier in the flight.

## Analog flight and menu control in Playtest 12

OpenTyrian [subtracts a threshold from each axis and scales what remains](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/joystick.c#L51-L78). The [flight update](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/mainint.c#L3679-L3708) distinguishes variable analog movement from fixed-speed directional input. In menus, the port [tracks the initial press and subsequent repeat](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/joystick.c#L156-L191) and [sends keyboard events](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/joystick.c#L234-L261).

For Tyrain the dead zone is a circle. The stick angle stays constant through it and diagonal movement has the same maximum speed as horizontal movement. At a 20% dead zone, moving 60% to the right requests half speed. Menu navigation takes a larger deflection and waits for a partial return to center before accepting another flick. A held direction repeats. A held command like salvage must be released and pressed again to confirm it. Disconnecting the active device pauses play and clears held inputs.

## Ship selection in Playtest 13

The [ship data reader](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/episodes.c#L143-L154) reads the small and large ship graphics, armor, animation, speed and cost as separate fields. [JE_getShipInfo](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/varz.c#L330-L384) loads the ship artwork and armor. It also chooses a wider or taller area for incoming shots. A large wing can extend beyond the vulnerable center. The speed field alone does not establish the movement behavior in the original game.

In Tyrain each airframe has a separate mesh, cockpit profile, engine spacing and projected nozzle positions. Shrike has swept wings and light armor. Bastille has two large engine pods and separate cannon barrels. Oriel’s crescent follows a curved spar. All use the same heading and camera. Projectile tests use an ellipse around the blue dot, independent of the projected wing tips. This keeps the vulnerable area consistent through a bank. Ship selection also affects dash recharge, firing patterns or pulse charge. The four-way balance run holds components and random seed fixed while measuring hits taken, health and flight times.

## Impacts and the jukebox in Playtest 14

The port [selects separate groups of sprites for ground and airborne explosions](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/varz.c#L970-L1014). [A timed sequence](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/tyrian2.c#L1897-L1969) moves the source, picks the next position and queues a sound. That makes a large enemy come apart over several frames. When the shield absorbs a hit, the game [places a group of effects around the player](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/varz.c#L1076-L1096). The drawing code can translate those effects as the pilot moves.

Our ships show the incoming direction on the shield. The arc follows the pilot, changing color and splitting as the shield breaks. The firing sound, lock warning and impact each have their own timing. A ground fire follows its platform. Secondary bursts follow a fixed schedule, so playing more explosions cannot change loot rolls or additional damage. A fuel depot's chain reaction remains a separate part of the combat rules. Fire and smoke render behind surviving ships, pickups and shots so you can still see a round crossing a wreck.

The port's [jukebox](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/jukebox.c#L37-L177) has a star field, a track selector and sample playback. It can fade a loop into another piece. Tyrain shows a frequency spectrum from the live mix and plays tracks in order, with a repeat option. The effects tab stops the score so you can compare the sound of a shield hit, a break and a hull strike at their in-game levels.

The three secret missions use original tracker arrangements. Listen for the plucked bass and flute in **Undertow**, the clipped double-time riff in **Magnetite** and the rapid chord figures behind the reed line in **Lights Out**. Each version runs for a full extraction. The instruments use separately decaying modulators, short glides and delayed vibrato. Their pitch updates on the sequencer clock while the oscillators keep continuous phase. The drum hits use synthesized noise and pitched envelopes.

## Comparing equipment in Playtest 15

The port [checks the merchant’s list for the current items and sorts the stock](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/game_menu.c#L192-L247). In the [upgrade menu](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/game_menu.c#L477-L528), moving the selection changes which item is displayed. Moving back to Done restores the previous weapon. Power and affordability are separate checks. The pilot can consider a gun in the context of the current ship.

Tyrain has distinct copies of a weapon with their own XP, random bonuses and chips. The storage screen sorts references to both bays, keeping each physical part in its existing location. Its filters never write inventory. Opening the Foundry shows a relic’s four ability levels and lets the pilot find the fitted or highest-level copy. A new roll arrives separately so it cannot overwrite a leveled part. Each relic ability has a different trigger, giving a use for movement, command timing and pickup routes in a damage build.

## Playtest protocol

1. Sweep left, stop, then dash right. Compare the nose to a vertical line through the blue center dot. Observe the canopy and exhausts. Hold against the edge and check that the ship levels.
2. Fly a heavy escort wave and watch the middle torpedo separate from its flak. Dodge a flagship seeker after launch. Cross the faded exhaust behind it.
3. Strafe the first dish in The Rift. Listen for the discovery cue. Pause and return to confirm music level changes and the saved route.
4. Try each primary and launcher in the range. Check for a distinct report and silhouette, particularly at the default 1152 × 720 window size.

## Flight controls and startup in Playtest 16

The reference [swaps two commands if a chosen key is taken](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/game_menu.c#L2804-L2863). The [flight loop](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/mainint.c#L3731-L3744) reads those settings for movement, firing, aiming and the two sidekicks. Tyrain adds dash, pulse and the six-chip special. The selected keys appear in the guide, flight manual, training and in-flight prompts. Keeping these settings in a separate file means changing the controls leaves pilot progress untouched.

The 13 poses for each airframe are now rendered at development time. Each image matched the output from the previous live 3D camera on the same renderer. The game loads the title first, then requests the art for nearby screens and missions in the background. In a pair of Linux runs at 1152×720 using llvmpipe and dummy audio, the time from script startup to the first draw fell from 8.75 to 2.16 seconds. The renderer reported 384 MiB of video memory in Playtest 15 and 144 MiB in Playtest 16 after 35 gameplay frames. These figures exclude Godot initialization and describe the test machine. Windows timing still needs measurement.

## Seeing equipment on the ship in Playtest 17

The reference [positions weapon graphics on the selected ship and draws both sidekicks and the shield](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/game_menu.c#L1700-L1755). The distance between the gun and the cockpit helps a pilot read an upgrade. In Tyrain each of the four airframes has its own mounting points. Their height affects where they appear during a roll. The projected positions also anchor the close-up view and the clickable mounts.

A stationary Kestrel with starter gear cleared The Rift on Pilot in Playtest 16 with seed 185. The steered Kestrel on Ace took 24 hits without losing hull. Crossfire, lead shots, fewer repairs and shorter overdrive windows now increase the cost of taking hits. Watch a formation fire, then reverse direction to slip under the predicted line of fire.

The Warden comparison uses the same Kestrel, weapons, seed and aiming logic. Only targeting, reactor, shield, hull, thrusters and collector change. Run `godot --headless --script tests/builds.gd -- 3 4` for Ace at starting level 4. An individual run measures the whole build, including its interactions with movement and kill timing. The scripted pilot makes the same decisions given the same situation, so it can miss opportunities a person might notice.

## Taking a carrier apart in Playtest 18

The reference [resolves hits across groups of enemies](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/tyrian2.c#L1555-L1638). Damage to one element can alter what happens to several others. On a scrolling screen that gives multiple targets the presence of a single large machine.

Each new carrier keeps one formation center. The three engines, two batteries and bridge use positions relative to it. An engine you destroy at the beginning stays visibly wrecked as the deck slides underneath. Silencing one battery also shuts off its beam. A completed stage gives the pilot a short reprieve to line up the next attack. Ground guns are occluded under the hull.

The sweeps test movement and damage output together. The chevrons predict the gap at your height and the timer gives you time to turn away from the target. Compare the same seed and equipment with and without steering into the safe channels. The pilot also uses its Mender, fires its special and pulses in dense fire. This test can reveal when a ship can absorb every attack while continuing to shoot. It cannot determine how well a person reads the danger signs.

## Aiming at a moving ship in Playtest 19

In [the reference collision loop](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/tyrian2.c#L1420-L1530), a shot's position and the target's damage state both matter. Each new rival carries a highlighted port. Its horizontal position determines whether a direct hit gets a 2.25× multiplier. Approaching Locke from the front reduces ordinary hull damage. Cinder rewards covering your tail during the charge warning. The two aircraft make different demands on the same ship.

With seed 185, level 4 starter parts and Ace difficulty, the scripted pilot took 21.1 seconds to beat Morrow while following the center, and 13.7 seconds targeting the marked port. Cinder took 15.0 and 17.0 seconds respectively. Tracking a moving port from behind can pull the ship away from a good firing lane. These examples include projectile travel time and the pilot's movement. Use the practice duel to see how a different loadout changes the result.

## Convoys, equipment and charging in Playtests 24–27

The reference [updates different groups of enemies as each ground layer moves](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/tyrian2.c#L1293-L1438). In Tyrain, the distance traveled by a boat, truck or express train depends on the age of the landscape underneath it. A wreck keeps its last position in that landscape. Flight time and left-right mirroring determine which point on each curve the pilot sees. The choice between saving and detonating a shipment works across all three routes.

The inspection camera and the bank frames use the same airframe geometry. The eleven equipment positions also come from one drawing. In inspection mode, cross sections through each part's painted outline give it depth. The pilot can turn the ship, move parts away from their sockets, and zoom toward a specific gun on a paired mount.

For a repeatable damage comparison run `godot --headless --script tests/run.gd` and find “Range DPS”. With seed 1729, a stationary pilot firing for ten seconds at a distance of 196 units measured 280.5 DPS with no traits, 490.88 with Lunge, 452.1 with Anchor and 662.47 with both. Critical hits were disabled for that test. In combat, moving costs the Anchor bonus and pulling away costs Lunge. Compare `tests/overrun.gd -- 3 6 1 2` with `tests/overrun.gd -- 3 7 1 2` to see how all eight traits affect a steered run.

In [the original port's weapon update](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/mainint.c#L4331-L4414), the second pilot stores charge in discrete stages. Rear weapon power and difficulty affect the timing. The current level determines which shot fires, and spending the charge restarts the counter.

In Tyrain, all six primary weapons have a solo charged attack. The pilot can tap the normal trigger to discharge whole cells while automatic fire continues. A level one weapon fills a cell in 2.6 seconds and a level ten weapon takes 1.91 seconds. Taking damage drains one whole cell, so spending early can save a shot in a difficult encounter. A refit preserves the bank and changes the pattern. Releasing a three-cell salvo does not spend wing charge, pulse or the chip ability.

## Discoveries inside secret missions

The [OpenTyrian 2000 enemy destruction path](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/tyrian2.c#L1697-L1707) can leave a special pickup behind. The [collection handler](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/mainint.c#L4954-L4964) changes the upcoming level and acknowledges the discovery with music and a timed message. Looking for breakable targets and physically reaching the reward are separate parts of the discovery.

In Tyrain, the final marked target in each secret mission drops a ring if the pilot has broken all six. A pilot must fly through it. Collector range and Vortex cannot pick it up. This permanently opens an optional guardian fight without replacing the current mission, so the player can finish the run and refit before tackling it. An audio cue and a radio message confirm the discovery. The three encounters use separate records, original art and fixed combinations of living equipment and combat traits.

Run `godot --headless --script tests/depth.gd -- 3 1` for a scripted Ace run with level ten legendaries. Change the last argument to `2` to test an all-living loadout, or to `0` to use the leveled starter gear. The pilot tracks one seal at a time, uses a pulse when under heavy fire and moves away from the sight lines and heat vents. The script reports incoming damage, lowest hull and when the seals broke.

## How much does socket placement matter?

Use `godot --headless --script tests/depth.gd -- 3 1 solid` and repeat with `breach`. Both ships have the same eleven items, six Ember chips, five Bastion chips, stats and special. The first carries Ember on all five weapons. The second carries Ember on the main gun and Bastion on its other four weapons. To remove the chips entirely, use `empty`.

In one script run, the solid setup defeated the crab in 40.8 seconds and the drake in 46.4. The mixed setup activated Breach 19 and 22 times and won in 31.1 and 37.2 seconds. Both lost to the Oracle. The test ship without chips lost all three. This controlled steering pattern helps check balance. A human pilot can use different lines and earlier charged attacks.

## Does the flagship telegraph help?

Run `godot --headless --script tests/flagships.gd -- 3 5 1` to compare two scripted pilots on Ace at Overrun V with the same level 10 legendary equipment. Each starts directly at the flagship. One tracks the core at all times. The other follows the escape wedge, doubles back through the first vent and orbits with the turning beams. Both use the repair wing and charged shots. The figures describe one repeatable seed.

| Flagship | Tracking the core | Reading the attack |
| --- | --- | --- |
| Warden | 24.4 seconds, 183 incoming damage | 27.9 seconds, 189 damage |
| Furnace | Defeated at 22.2 seconds | 28.6 seconds, 201 damage |
| Archon | 36.9 seconds, 407 damage | 36.4 seconds, 329 damage |

Following the warning paid off most against Furnace. Tracking the Warden directly kept more shots on target and happened to clear one of the two rings. The evasion bonus counts contact with the marked attack itself. In the first implementation a stray round 1.7 seconds before the ring appeared could withhold the bonus from a pilot who flew through the opening.

## How to check nozzle and stereo alignment

Try the Twin lance in the range and move the mouse left and right. Both barrels should stay attached to the rolled airframe. The projected separation follows the width of the chosen ship. The missile launcher and the rear turret share their socket coordinates with the hardware preview. Older shots and exhaust stay behind as the ship moves. The flight test checks twelve combinations of bank and airframe.

Run `godot --audio-driver Dummy --script tests/stereo.gd` with a display. It captures the mixed output from the engine, including the master limiter. The test uses the same rocket sound at the center, far left and far right. The centered RMS should agree with the old unpanned sample. The other two should have opposite channel balances. On the development machine they measured 0.01828 on both channels at center, and 0.02261 on the near side against 0.01375 on the far side. This verifies the mix before any physical output device.

## Can the ship finish an interception?

Run `godot --headless --script tests/dread.gd -- 1 0` and then `-- 3 0` for Pilot and Ace. Each flies 36 short sections at 60 physics steps per second, starting at wave three. These runs use ordinary steering and automatic fire. The right route tracks the right turret first, then the left, then the reactor. No special attacks or charged shots are used.

An early run with the Sunrail hit the wrong bay in Ember Fault. Bay selection now needs 0.32 seconds in the same lane. The revised controller reached the intended side in all 72 passes. The initial equipment won the guarded prize once on Pilot and never on Ace. Bringing those same parts at level 10 won three of three on Pilot and two on Ace. The four specialized builds recovered every guarded prize in this seed. The open route was possible on both difficulties with a fresh ship. This measures the time available to concentrate damage in a single encounter. It does not measure survival from launch or a human success rate.

## Linked formations and firing lanes

OpenTyrian 2000 uses identifiers to [move several enemies together](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/tyrian2.c#L4538-L4561) and [propagate damage between members](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/tyrian2.c#L1517-L1579). Tyrain's three formations take this in a tactical direction. A visible leader controls the entire firing order until its ring runs out. The linked craft approach along curves, take up stations, lock the aim at 1.65 seconds and open fire at 2.72. A missed interruption leaves a little over a second to change course after the lock.

The original experiment replaced a normal group and made The Rift easier. The ship in `tests/balance.gd` took 21 hits on Pilot, down from 29. Delaying the normal formation behind the linked ships raised that to 31. The Rift now also increases the share of distant fighters covering a second lane at waves 2 and 4 on Pilot. This preserves close-range openings and makes later waves harder for ships traveling at a constant speed.

Run `godot --headless --script tests/steering.gd -- 1 1 185` and replace the final seed to reproduce the following runs with the change. Both pilots move along the same horizontal line and steer away from beam warnings. The second also uses pulse when surrounded and the right wing to recharge shields. The same seed starts each pair with identical rolls. Later drops and enemy choices can diverge once the player takes a different action.

| Seed | Mouse only | Mouse, pulse and wing |
| --- | --- | --- |
| 185 | 51 hits, 84 minimum hull | 35 hits, 163 minimum hull |
| 927 | 41 hits, 141 minimum hull | 37 hits, 149 minimum hull |
| 475 | 53 hits, 117 minimum hull | 34 hits, 174 minimum hull |

All six cleared The Rift. The results cover fixed steering strategies and a small number of rolls. They are useful for comparisons across builds. To isolate the first coordinated attack in each sector use `godot --headless --script tests/squads.gd -- 1`. The second pilot targets the marked leader with a charged attack. In the first 16 seconds on Pilot the fresh ship interrupted one of three attacks with normal steering and all three by aiming for the leader.

## The four planetary engagements

The same attack timer and the same functions calculate the shape you see and the region that can hurt you. The geometry tests use a fresh ship with no dash. They approach each pattern from three horizontal positions at three difficulties, once using full keyboard presses and once using mouse steering. The 72 paths check just the marked attacks. All four planetary objectives remove a tested point from a danger zone. Clearing a bonus changes the route you can fly, even if a well-aimed pilot takes no damage either way.

Run `godot --headless --script tests/planet_flights.gd -- 2 1` for the full boss fights on Veteran. The first pilot steers under the core. The second follows the new guides during the counterattack. The third follows the same path after earning the bonus. The fixed level 10 loadout, support commands, starting seed and fire rules are the same in all three cases.

| Flagship | Damage chasing the core | Damage following the guides |
| --- | --- | --- |
| Whitecap | 82 | 34 |
| Iron Marshal | 13 | 32 |
| Orchid | 156 | 27 |
| Sundown | 150 | 32 |

The guides are useful against three bosses in this test. Against Iron Marshal the pilot could finish the fight before the first pattern ended. Change the last argument to `0` to use starter parts raised to level 10. That pilot had to face two volleys of trains and avoided both by steering between the rails. These are deterministic tests of specific builds and starting positions. Timing and equipment choices matter.

Against Sundown with the same level 10 starting equipment, the chase ended in defeat after 36.7 seconds. Following the opening won after 52.9 seconds, with 365 incoming damage before mitigation and a minimum of 172 hull. With all seven coils disabled, the same strategy won after 52.7 seconds with 218 incoming damage and a minimum of 208 hull. The coil objective changes both the moving shelter and the number of ordinary beam lanes.

## Living strain comparison

Run `godot --headless --script tests/strain_flights.gd -- 3` for the Archon alone. Append `sector` to run from takeoff. Both use seed 328 and the same level-five living equipment, once in each strain and once with three Feral parts, three Tidal parts and five Native parts. All runs use Ace. The full flight uses pulse and support commands. The short test follows the boss and uses dash and charged shots.

| Strain | Initial hull / shield | Archon alone | Minimum hull against Archon alone | Sector from takeoff | Hits in sector |
| --- | --- | --- | --- | --- | --- |
| Native | 184 / 85 | 17.3 s | 166 | 225.8 s | 22 |
| Feral | 63 / 0 | 6.3 s | 3 | 217.0 s | 10 |
| Tidal | 346 / 275 | 32.6 s | 247 | 236.3 s | 21 |
| Mixed | 194 / 137 | 13.2 s | 194 | 220.5 s | 4 |

The Feral loadout burned down Archon very quickly, with just 3 hull at the low point. The mixed loadout benefited from both set bonuses. Gear levels up during the long flight, and the two tests start the boss with different ship stats and different incoming attacks. These fixed inputs give useful regression cases. Other routes, loadouts and input choices can change the ordering.

## Capture a gameplay reel

Run `godot --disable-vsync --fixed-fps 30 --write-movie first-flight.avi --script tests/showcase.gd` from a graphical desktop with a writable output folder. The capture uses a private test pilot. It shows the title, the 3D shipyard, an organic simulation, two sectors and two late encounters, with the original *Siege* track held over the cuts. It jumps to specific sections and flies at two physics ticks per movie frame. The MP4 in the gallery uses H.264, stereo AAC and a short fade at each end. To see both evolved hulls and the strain menu, run `godot --script tests/showcase_art.gd` to save images in the local Godot user data directory.

## Flagship gauntlet balance

Run `godot --headless --script tests/gauntlet_flights.gd -- 2` to compare two level-10 ships on Veteran. Use 1 for Pilot or 3 for Ace. The first uses conventional legendary gear, the second uses the Brood. Both have six Ember chips and five Bastion chips. A fixed steering routine aims, pulses, uses both wing abilities, fires charged attacks and dashes. It does not deliberately dodge the flagship counterattacks. Each loadout tries repairs every time, then takes every risk. These are scripted tests of survivability and output, with a fixed seed for each launch.

| Difficulty | Conventional, repair | Conventional, all risks | Brood, repair | Brood, all risks |
| --- | --- | --- | --- | --- |
| Pilot | Clear in 89 s | Clear in 121 s | Clear in 81 s | Clear in 100 s |
| Veteran | Clear in 112 s | Lost on Orchid | Clear in 99 s | Lost on Orchid |
| Ace | Lost on Sundown | Lost on fight 4 | Clear in 122 s | Lost on Orchid |

A full repair path still leaves the Brood ship at a low of 30 hull on Ace. A risk added early affects more fights. Waiting until the last three fights to raise the stakes also earns the chip. Try a mix of Tidal shields and Feral dash larvae to spend charged cells on defense while aiming for the weapon pods.

## Testing shield pressure

Run `godot --headless --script tests/pressure_flights.gd -- 2 0 0` for Veteran, starter gear with the free legendary reactor, and the Rift. Arguments are difficulty, loadout and sector, starting at zero. The same seed, target tracking, shield transfer and pulse logic run twice. The second pilot steers for a loose fragment every five frames. Random outcomes diverge once the pilots move differently. Hull loss counts all hull damage before repairs.

| Difficulty and ship | Sector | Follow targets | Prioritize fragments |
| --- | --- | --- | --- |
| Pilot, starting gear with legendary reactor | Rift | 7 of 30 caught, 15 hull lost | 28 of 28 caught, 0 hull lost |
| Veteran, same gear | Rift | 10 of 35 caught, 274 hull lost | 52 of 54 caught, 2 hull lost |
| Veteran, level 10 legendary | Neon Reach | 3 of 12 caught, 0 hull lost | 8 of 8 caught, 0 hull lost |
| Ace, level 10 living | Neon Reach | 5 of 19 caught, 16 hull lost | 26 of 26 caught, 25 hull lost |

Adding `reactor` to the command disables fragment loss and compares the same builds with 0, 1.5 and 99 seconds between successful kill repairs. A 1.5-second delay reduced total reactor recovery from 349 to 195 on Pilot but left the same minimum hull. The game keeps the per-kill benefit. The player can recover shield capacity under fire or stay on course. A larger collector enables wider turns, and Vortex can recover distant fragments.

## Cover and ore in the last regular wave

The second low pass and freighter already have scheduled targets. The meteor belt comes after both of them in wave six. Test a thirty-two second slice with six fixed pilots per sector.

```
godot --headless --script tests/meteor_flights.gd
```

Each row uses the same equipment and random seed across three runs in a sector. The first pilot follows ships. The second prioritizes ore with direct fire. The third also tries to dash into nearby cores. These are scripted tests of a short encounter, so they do not predict a human success rate or a full flight's difficulty.

| Pilot and gear | Sector | Ship targets | Aim at ore | Aim and dash |
| --- | --- | --- | --- | --- |
| Pilot with starter gear | The Rift | 1 | 7 | 6 |
| Pilot with starter gear | Ember Fault | 3 | 7 | 7 |
| Pilot with starter gear | Neon Reach | 1 | 7 | 6 |
| Ace with a level 10 Shrike | The Rift | 3 | 7 | 5 |
| Ace with a level 10 Shrike | Ember Fault | 1 | 7 | 7 |
| Ace with a level 10 Shrike | Neon Reach | 1 | 6 | 5 |

The reward threshold is four of seven cores. The route and the armor of the cores keep the reward attainable on starting equipment while requiring some attention even on the Shrike. The HUD hides the convoy tally during the belt. Each rock's curved surface comes from a displaced sphere, with mineral seams shaded in local coordinates so they turn with the rock.

## Empress optional objectives

Run `godot --headless --script tests/claws_flights.gd` for twelve scripted fights at 60 physics steps per second. These start at the Empress, with full hull and a fixed selection of Bite, Regrowth, Quickening and Shell. Both strategies fire full weapon cells and use pulse. The second strategy prioritizes exposed claws until both are severed.

| Difficulty | Level 10 ship | Eyes first | Claws first |
| --- | --- | --- | --- |
| Pilot | Kestrel with Twin lance | Win in 31s | Razor in 32s |
| Pilot | Living Kestrel | Win in 28s | Razor in 26s |
| Pilot | Shrike with Sunrail | Win in 32s | Razor in 36s |
| Ace | Kestrel with Twin lance | Win in 52s | Lost after 46s |
| Ace | Living Kestrel | Win in 43s | Lost after 27s |
| Ace | Shrike with Sunrail | Win in 59s | Razor in 66s |

Originally, guided weapons targeted the extended claws first and all six pilots ignoring the bonus earned both cuts. Now direct aim matters. All six runs targeting the claws severed both, and none of the six runs focused on the eyes did. Earning the graft also requires surviving the rest of the encounter. The two Ace losses illustrate the extra exposure. These single-seed simulations do not measure player win rates.

## Glasswyrm and equipment choices

Run `godot --headless --script tests/wyrm_flights.gd -- all` to compare five level-10 loadouts across three sectors and three strategies. These 90 deterministic sessions start at the encounter with full hull. Each uses the same seed. The stationary pilot relies on automatic fire. Both active pilots steer, use charged attacks, pulse and wing commands. Only the order in which they target the head and hearts differs.

| Encounter | Strategy | Relic | Spore only | Wyrm escaped | Pilot lost |
| --- | --- | ---: | ---: | ---: | ---: |
| Veteran | Stationary | 4 | 0 | 0 | 11 |
| Veteran | Head first | 0 | 12 | 3 | 0 |
| Veteran | Hearts first | 13 | 0 | 2 | 0 |
| Ace, Overrun V | Stationary | 0 | 0 | 0 | 15 |
| Ace, Overrun V | Head first | 0 | 11 | 0 | 4 |
| Ace, Overrun V | Hearts first | 12 | 0 | 3 | 0 |

All three stationary living builds defeated the Veteran creature. To isolate how much their own repairs mattered, run `godot --headless --script tests/wyrm_repairs.gd`. This restores the pre-heal hull value immediately after living critical-hit and kill effects. The unchanged build finished The Rift with 93 hull and Neon Reach with 127. Removing those repairs left 74 and 90 respectively. In Ember Fault the living pilot won with 13 hull. Without the repairs it lost after 8.5 seconds. Gear and targeting both affect this result. These runs cover one set of rolls and begin with no damage from the first five waves.

The moving eyes and armor share a curve sampled by distance. Overlapping plates, jaws and fins use local meshes. The shape between the eyes lets shots through. Check the beam, delayed blast and sight lines at full speed using `tests/wyrm_art.gd` for reference frames.

## Damage that a pilot can read

In the [warning loop](https://github.com/KScl/opentyrian2000/blob/aad5aca01af139c0b089237c38ef765f7a84355d/src/tyrian2.c#L1988-L2045), low armor changes the sound interval, animates bars around the playfield and periodically requests a new aircraft with a randomized death event. The loop itself does not specify what each of those events gives the player.

Tyrain uses four bands of remaining hull. Damage follows left and right mounting points in the rolling pose and on the paused ship. The final warning starts at 24% and rearms above 32%. This avoids a repeating siren when a living hull repairs a few points at a time. The emergency drone arrives after 0.65 seconds of sustained danger. Its 7.6-second flight gives a pilot time to recharge a dash. The shrinking ring and the prompt stay visible with reduced motion. The drone can be missed and never respawns in the same flight.

Run `godot --headless --script tests/run.gd` to check both sides of the four airframes, sustained fire, short-lived emergencies, cooldown, high-speed catches on every difficulty, missed passes, training and Overrun exclusions, and damaged flagship mounts. Use `tests/damage_art.gd` to capture the rolled, paused and repaired ship and a flagship with its left weapon destroyed.

## Starting equipment, steering and cutter locks

Run `godot --headless --script tests/first_sortie.gd` for The Rift at seed 185 and repeat with `-- 1 929` for Ember Fault. The first argument is the sector index and the second is the seed. A third argument can limit the difficulty. Append `park` to run the stationary pilot only. Add `baseline` to keep the cutter patrols away, as in `-- 0 185 1 park baseline`.

In the original stationary comparison on The Rift, the starter Kestrel on Pilot went down in 39 seconds. With just the six Kiln parts from its own cargo it won in 219 seconds without moving, having survived 134 hits. A level-10 living build could survive even on Veteran. The objective was to make steering important while keeping the different equipment and the 0.7-second Anchor trait useful.

Paired cutters now aim at a position held within a 92-unit radius, after 5.9 seconds on Pilot, 4.8 on Veteran or 4.2 on Ace and Overrun. After the first nine seconds, Veteran and higher can also attack a moving target periodically. The center line stays fixed during the countdown. A hit enables a stronger follow-up if the ship remains in place. Successive locks deal 27, 41 and 86 base damage per hit before difficulty and mitigation, with a minimum of 0.82 seconds between beam hits. Leaving the area or pulsing breaks the sequence. The same lane damages enemies. The pilot can lure a cutter over a gun battery and dash clear.

Each of the following cells reports the outcome and duration in seconds with the same steering script. It picks a target every six ticks, uses pulse, wings, specials and charged attacks, and avoids some hazards. It has no specific handling for cutters. The script does not make midflight equipment changes. The four starting ships differ only in which of the initial cargo items they fit. The last two are separate level-10 comparison ships with chips.

| Equipment | Rift, Pilot | Rift, Veteran | Ember, Pilot | Ember, Veteran |
| --- | --- | --- | --- | --- |
| Stock | Win 211 | Lost 125 | Win 232 | Lost 181 |
| Twin lance | Win 205 | Win 236 | Win 229 | Lost 218 |
| Six Kiln parts | Win 200 | Win 231 | Win 222 | Win 250 |
| Six Kiln parts and Twin lance | Win 201 | Win 224 | Win 219 | Lost 185 |
| Level 10 legendary | Win 188 | Win 196 | Win 202 | Win 211 |
| Level 10 living | Win 188 | Win 194 | Win 202 | Win 210 |

The same 24 configurations with an idle pilot and automatic fire all lost within 64 seconds. In the steered Rift comparison on Pilot, stock took 27 hits and Kiln took 16. For the Ember Veteran run, the Kiln ship had a low of 152 hull, while the version with Twin lance lost on wave five. Changing the gun changes firing cadence, decisions, critical hits and the subsequent sequence of combat rolls. This is evidence of different outcomes on these seeds, not a ranking of weapons or an estimate of player win rates.

## Practice against the same target

The Flight manual now runs seven combat exercises using a separate instance of the flight simulation. It shares the active controls and audio output with the main pilot. Its inventory is a deep copy of a loaner, equipped or saved ship. Its rewards, encounters and statistics live only in memory. On retry it loads the selected build again, so damage and temporary XP do not carry over. The same lesson always uses the same event schedule and keeps the last attempt for comparison. Critical rolls and player movement can still change the outcome.

The result screen links a missed opportunity in the last flight to one exercise. For example, a cutter hit suggests lane practice. The test suite completes all seven lessons and checks that leaving them restores the original report. It checks for changes to the actual save file and for shared references in chips, weapon attributes and sidekicks. The original and next build use the same targets, time limit and difficulty within a lesson. A missed repair pass ends a drone attempt. A cutter pulse and a successful dodge each count as one lane cleared.

With the default 1152 by 720 window, run `godot --script tests/guide_art.gd` to inspect the lesson picker, controls, seven exercises, comparison and results shortcut. `godot --script tests/exercise_cards.gd` renders the seven illustrations for the Flight manual into a single texture from the same flight code. Follow with `godot --headless --import`.

## Capture the equipment and combat video

Run `godot --disable-vsync --fixed-fps 30 --write-movie living-flight.avi --script tests/living_flight.gd` with a graphical display. The script uses test pilots, scripted steering and direct jumps between encounters. It shows the starter hangar and Twin lance, an eleven-part Brood build, an exploded 3D inspection, a cutter patrol, the meteor belt, a Glasswyrm hunt and the Empress. The music is the original track *Coronation*. The gallery MP4 preserves the 1,378 frames at 30 fps with stereo sound and fades at each end.

## How much does a different build change practice?

Run `godot --headless --script tests/practice_builds.gd` for the standard goals. Append `-- ace` for the Ace objectives. This runs each equipment choice on seeds 185, 929 and 1731 against the belt, the Glasswyrm and the Empress. It aims every five ticks, fires charged shots with full cells and tracks the first live target. On Ace the pilot also uses pulse under fire, its first available chip special after 1.8 seconds and its right wing below 20 shield. It does not dodge lunges in this comparison.

These are individual scripted attempts. In particular, all four starter configurations below use only the parts in a new cargo bay. This table uses seed 185. The other two seeds give the Twin lance seven cores instead of two.

| Build | Standard, hearts destroyed | Ace, cores mined | Ace, Glasswyrm hearts and head | Ace, claws severed |
| --- | --- | --- | --- | --- |
| Starter | 1 | 1 | 0 of 4 | 0 |
| Twin lance | 1 | 2 | 0 of 4 | 0 |
| Kiln | 2 | 7 | 0 of 4 | 0 |
| Kiln and Twin lance | 2 | 7 | 1 of 4 | 0 |
| Legendary, level 10 | 3 | 7 | 4 in 15.15 s | 2 in 16.93 s |
| Living, level 10 | 3 | 7 | 4 in 10.60 s | 1 |

The living ship finished the hunt faster but fell to the Empress after taking one claw. Standard and Ace attempts keep separate comparison records. Standard Glasswyrm practice needs only the three hearts. Ace adds the head and uses Overrun V. No rewards or record changes carry back from either setting.

Use `-- ace loaner dodge` for an independent check of the free training ships. Against the Empress this pilot moves vertically, sidesteps an approaching claw, pulses into the lunge and saves Mirror until 8.9 seconds. The first loaner broke one claw on each seed. Giving that ship Rapid fire, First strike and Plating mastery resulted in two clears out of three, with 24 and 6 hull left. The Ace Glasswyrm loaner with six Ember chips finished all three hunts in 17.17 to 17.63 seconds. The standard loaner without those chips ran out of time after three hearts on all three Ace attempts.

| The saved Bastille with all eleven living mounts | A second attempt at the cutter drill |
| --- | --- |
| ![The Bastille preview beside the Ace Glasswyrm objective](gallery/saved-ship.png) | ![An equipped ship dodged both beams after a failed loaner attempt](gallery/comparison.png) |

The second picture uses different steering on the two attempts. It demonstrates the comparison interface. For the controlled equipment comparisons, use the scripts and seeds above.

### Practice reentry

Run `godot --script tests/practice_reentry.gd` on a graphical display. It opens the seven exercises eight times each, switching saved gear, changing objectives and simulating focus loss. It checks the pilot file after every exit. The 56 attempts used the same three 3D renderers and 154 child nodes in every pass on the Linux test machine. This check can detect a growing scene tree. It does not measure graphics driver memory.

## Cutter artwork and timing

The new drone's lens stays at the end of the collision segment during the live beam. Only the approach and departure move the sprite. The timer sits above friendly projectiles, and enemy ammunition stays visible over both. Reduced motion keeps the sprite still on entry and exit. Low flash suppresses the moving electric filaments.

The lead-in consists of two actuator clicks and an accelerating motor. The next cue begins 520 ms before ignition and lasts 470 ms. A low electrical rasp marks the first dangerous frame. An interrupted lock skips subsequent cues. Try all three in the Jukebox. The exercise and the main sector use the same emitter code.

Run `godot --script tests/vanguard_art.gd` to check the warning, beam and screen edges in all three sectors. The captures use low flash over the foundry and reduced motion over the city. Run `godot --script tests/mount_art.gd` for the matching gear and wing-selection screens.

## The first five themes

The [65-second sampler](gallery/flight-score.mp3) uses the stereo files heard in flight. Daybreak uses a bell above a held D before the rhythm section enters. Updraft opens with a guitar-like FM lead over clipped bass notes. Crucible groups hammer strikes in threes and twos. Nightfall trades them for short alternating arpeggios. The warning horn doubles the opening of Siege two octaves below the melody.

The instruments and notes are in `tools/flight_band.py`. They use separate envelopes for the carrier and modulator, note bends, a delayed stepped vibrato and stereo echoes timed to the beat. All five are original performances. No music or samples were taken from the reference game.

In Playtest 58, Updraft put about 55% of the energy of its mono signal below 146 Hz, measured in 250 ms Hann windows. The new arrangement puts about 27% there. The loudness pass sets one constant gain per song, aiming for −13.5 LUFS before Vorbis encoding. The in-game crossfade lasts 480 ms at all music settings. It starts the new track on the first beat and restores the earlier phrase after an operation. In the jukebox the handoff is shorter, at 210 ms.

## Listening under fire

The stereo mixer groups sound by function. Ordinary weapons and explosions play on Combat. Music and Alerts have their own buses. The Alerts signal drives two compressors, with more reduction on Combat than Music. When the player triggers several effects at once, an ordinary shot cannot take a voice away from an alert. The master limiter follows all three buses.

With a sustained −15.5 dBFS test signal on each bus, the measured reduction was about 8 dB on Combat and 2.5 dB on Music. A short or quiet warning may reduce the level much less. These are digital mixer measurements. The game does not require surround speakers.

The close-pass whistle shares the 52-unit Slipstream check. Only a projectile moving away from the pilot can trigger it. A bullet gets one pass, the sound has a 330 ms cooldown, and a dash suppresses it. Equipment choices still govern which grazes grant Overdrive.

### A flight with the new mix

[Watch the opening run](gallery/feedback-flight.mp4) to see the mount highlights, Twin Lance, the first Solar Tide and a cutter lock in the same encounter. The capture uses the starting equipment and a temporary profile. To record it, run `godot --resolution 1152x720 --disable-vsync --fixed-fps 30 --write-movie flight.avi --script tests/feedback_flight.gd` from the project root. The MP4 has 5 dB of playback gain and a short fade at the end.
