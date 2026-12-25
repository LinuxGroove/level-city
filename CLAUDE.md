# Level Best

A first person incremental game in Godot 4.7.2 (GDScript, Forward+, Jolt). It follows the plan for idea 51 in the game-ideas repository.

## Layout

- `data/`: written by `tools/export_data.py` from `tools/balance.py`. Never edit the JSON by hand. Change the numbers in `balance.py`, run it (its bot has to finish the city), then export.
- `game/sim/`: the whole game as plain objects with no nodes: `Catalog`, `Rules` (the one damage and payout formula), `Progress` (you), `City`, `Lot`, `HousePlan` and `ShopPlan` (where everything in a building goes) and `Structure` (what holds it up). The buildings past Market Row extend `BigPlan` (`WalkUpPlan`, `FactoryPlan`, `ChimneyPlan`, `OfficePlan`, `TowerPlan`). `Letters` is the residents' cards. Anything that decides something belongs here.
- `game/game.gd`: the autoload `Game`: the city and progress being played, the chain, and saves.
- `game/world/`: shows the sim. `Site` runs a district (`Progress.place`), `Street` builds the place, `House` turns a `Lot` into nodes while you're near and one merged mesh when you're not, `Debris` is a fixed pool of bodies, `Thrown` is a thing in the air, `Mats` holds every material by the name the models use.
- `game/player/`, `game/ui/`: you, and the screens. `Hands` holds what's swung, aimed or leaned on, `Machine` is the excavator and wrecking ball from the cab, and `Charges` what's stuck on and set off.
- `game/people/`: Dot and the crew, who stand by the van.
- `addons/linuxgroove/`: the shared add-on. Don't change it here alone: a fix goes to the other games too.

## Rules of the house

- Things in a save go by their place in a plan's list, so add new things to the end of a district's list in `balance.py`.
- Nothing respawns. Every change to the city goes in a `Lot`, so it's in the save.
- The game's name is in `GameConfig.TITLE` and `project.godot`, and in the snap's `snapcraft.yaml` and desktop file.
- Comfort settings (bob, shake) stay off by default.
- `SERVER_KEY` stays `defaultkey`.
- Playable with no server and no network.

## Check a change

```sh
godot --headless --path . --import
godot --headless --path . tools/check_scripts.tscn
godot --headless --path . --fixed-fps 60 tests/run_tests.tscn             # all, about 20 seconds
godot --headless --path . --fixed-fps 60 tests/run_tests.tscn -- --only=_test_rules
python3 tools/balance.py                                                  # pacing of the whole city
godot --path . --fixed-fps 60 tools/shots.tscn -- --out=/some/folder      # pictures of set moments
```

Set `DO_NOT_TRACK=1` while developing. `-- --play --money=5000` starts straight in Maple Court without saving; add `--place=1` for Market Row, up to `--place=5` for The Spires.

## Assets

The models in `assets/` are made from checkouts of the Quaternius and Kenney libraries beside this one, and committed so the game builds without them:

```sh
pip install bpy pillow numpy      # Blender as a module
python tools/vendor_assets.py --quaternius ../quaternius-assets --kenney ../kenney-assets --materials <the MegaKit's Godot materials>
python tools/blender/things.py --quaternius ../quaternius-assets --kenney ../kenney-assets [names]
python tools/blender/tools.py --quaternius ../quaternius-assets --kenney ../kenney-assets
python tools/people.py ../quaternius-assets
python tools/gunshots.py                       # the guns, power tools, charges and machines, as sounds
python tools/font/make_font.py                 # the typefaces: pip install fonttools shapely
godot --headless --path . --script res://tools/make_anims.gd -- <full path to quaternius-assets>
```

The typefaces hold only the letters, digits and marks the game uses; anything else falls back to Godot's own. Add a mark to `MARKS` in `make_font.py`.

A model's materials are picked by name in `Mats`, so a new model needs its material names there.

## The snap

`snap/` is laid out as in the other LinuxGroove games: `snapcraft.yaml` exports the game with the presets in `export_presets.cfg`, `snap/local/level-best` starts it with saves in the snap's common folder, and `snap/gui/` has the desktop file and a copy of `icon.svg`. After changing the icon, copy it there and run `godot --headless --path . -s tools/svg_to_png.gd -- icon.svg icon.png 512`.

`.github/workflows/snap.yml` builds it on pull requests and on pushes to `main`. It publishes only once the snap name is registered, the `STORE_LOGIN` secret is set and the `PUBLISH_SNAP` variable is `true`: pushes to `main` to `edge`, releases to `candidate`. The version comes from `tools/version.sh` (`vYYYY.WW.MINOR` tags); nobody edits it by hand.
