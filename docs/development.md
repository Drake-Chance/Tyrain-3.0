# Development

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
godot --headless --script tests/explore_bay_parts.gd
godot --headless --script tests/explore_bay_model.gd
godot --headless --script tests/explore_bay_storage.gd
godot --headless --script tests/explore_bay_upgrade.gd
godot --headless --script tests/explore_bay_builds.gd
godot --headless --script tests/explore_bay_designs.gd
godot --headless --script tests/explore_bay_links.gd
godot --headless --script tests/explore_links.gd
godot --headless --script tests/explore_link_art.gd
godot --headless --script tests/explore_special.gd
godot --headless --script tests/explore_special_art.gd
godot --headless --script tests/explore_power_controls.gd
godot --headless --script tests/explore_sentry.gd
godot --headless --script tests/explore_pressure.gd
godot --headless --script tests/explore_trail.gd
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
godot --audio-driver Dummy --script tests/explore_audio_chips.gd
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

For a new playtest, match both Windows version fields in `export_presets.cfg` to the four version numbers in `project.godot`. For example, `0.1.0-prototype.77` uses `0.1.0.77`. The packaging script checks the embedded name, version and export headers and creates `exports/windows/Tyrain-Windows-x64.zip`. Include GODOT-NOTICES.txt when distributing the builds. It includes the SIL Open Font License notices for Rajdhani and Exo 2.
