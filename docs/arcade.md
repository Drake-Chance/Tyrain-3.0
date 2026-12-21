# Explore · Rogue pilot

[How to fly](../README.md#explore) · [Pacing study](exploration-study.md) · [Playtest 68 boarding](gallery/arcade-flight.mp4)

## The route

The pilot fled after the Ministry falsified a firing order. Two freighters hold different kinds of proof. The Cinder Maru log shows when the call sign was spliced in. Blue Mercy's manifest names survivors the Ministry listed as dead.

```text
                        Cinder Maru   · forged order
                       /
Breakwater ⇄ Picket Drift ⇄ Crown Reach ⇄ High Court
                       \      ↑               ↑
                        Blue Mercy       Marshal Pell
                        survivor list
```

Fly back through Picket Drift after each wreck. The north gate requires both logs. Marshal Pell guards the High Court approach. Voss controls the transmitter. His defeat sends the evidence and ends the warrant. Each interior also holds a witness. Rescuing all three pays a living part, even if the last rescue happens after the broadcast.

## Why these areas connect

Diablo II's act structure alternates short excursions with decisions at a safe hub. Its outdoor routes lead to optional dungeons, named enemies, quest gates and major encounters. Returning to town is part of building a character. The useful questions for this mode are where to go, what to carry home and how much risk to take on the next trip.

| Familiar action RPG decision | Explore implementation |
| --- | --- |
| Push ahead or visit town | Recall takes 1.35 seconds without a hit. A beacon takes you back to the same spot during this session. Permanent waypoints return you to area entrances. |
| Pick a route through a branching act | Either freighter can come first. Each has 15 connected rooms, a different key holder and optional side holds. |
| Investigate a signal or continue | A stargate appears on approach and stays charted. It offers a reward and flight time before commitment. A return trip restores the exact previous battlefield and crew. |
| Hunt a boss or explore | Officers drop epic equipment. Defeating a bridge boss earns a legendary item. Detention pods and cargo lockers are separate rewards. |
| Buy a known item or take a chance | The Outfitter lists the exact model and modifiers. The broker guarantees the mount and shows the rarity odds. Both use scrap. |
| Bring a companion or protect them | The player can dock a surviving hire for free. Death permanently removes that pilot from the three-person roster. |
| Replay after a clear | A new warrant alternates hatch patterns, reseeds the patrols and raises their strength. It keeps your equipment and crew history. |

## Persistence and tests

The optional `arcade` field in a v7 pilot holds discovered waypoints, consumed locations, defeated ships, the active hire, casualties and clears. A kill and its loot are saved together. A casualty immediately records the death and clears the contract. A normal reload starts in port. Partially damaged enemies reset when the area is rebuilt.

* `world/rogue.gd` owns the saved case, shops and contracts.
* `world/stargates.gd` tracks 21 contacts. A sector gate supports five extra Overrun ranks. Records and discoveries persist across warrants.
* `ui/expedition.gd` suspends exploration during a sortie, lesson or refit. It preserves the position and state of ships on the approach. The scrolling flight has its own damage and ammunition.
* `tests/expedition.gd` steers from a clean pilot through the Warden encounter and back. It then checks all destinations with fixture unlocks. `tests/stargates.gd` checks requirements, routes and records at each difficulty.
* `world/rogue_map.gd` builds the room links and bulkheads used for flight, navigation, shots and the chart.
* `world/rogue_battle.gd` simulates weapon patterns, targeting, allied ships, loot and encounters.
* `ui/arcade.gd` routes player input and travel. Its companion scripts draw the ship, sector and interface.

Run `godot --headless --script tests/arcade.gd` after the initial import. The two campaign tests use navigation, targeting and pulse inputs with a starting ship, a Twin lance and Rook. The fixture tests also force damage and loss to exercise edge cases. Use `godot --fixed-fps 30 --write-movie /path/to/boarding.avi --script tests/arcade_flight.gd` with a display to reproduce the walkthrough.
