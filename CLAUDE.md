# Level Best

A first person incremental game in Godot 4.7.2 (GDScript, Forward+, Jolt). It follows the plan for idea 56 in the game-ideas repository.

## Layout

- `data/`: written by `tools/export_data.py` from `tools/balance.py`. Never edit the JSON by hand. Change the numbers in `balance.py`, run it (its bot has to finish the city), then export.
- `game/sim/`: the whole game as plain objects with no nodes: `Catalog`, `Rules` (the one damage and payout formula), `Progress` (you), `City`, `Lot`, `HousePlan` and `ShopPlan` (where everything in a building goes) and `Structure` (what holds it up). The buildings past Market Row extend `BigPlan` (`WalkUpPlan`, `FactoryPlan`, `ChimneyPlan`, `OfficePlan`, `TowerPlan`). `Letters` is the residents' cards. Anything that decides something belongs here.
- `game/sim/session.gd`: one game in progress, and the only thing that moves it on. `tick(seconds)` for time played, `away(seconds)` for time that passed without you, `break_thing`/`break_panel` for what you did. It answers in signals.
- `game/sim/career.gd`: what you take from city to city: reputation, perks, awards and tallies. `Session.sign_contract()` is the prestige: it swaps the city and calls `Progress.start_city()`.
- The firm: `tools/firm.py` has the tables for machines and plans (and how the bot runs them), `Progress` owns what you've bought, `Session.working_on()` picks the building machines are on, and `game/ui/firm_pages.gd` and `game/show/fleet.gd` show it. Machines get `haul` of a building's worth; what falls in your district creaks first (`Lot.wrecked`), and elsewhere or while you're away it's just gone.
- `game/sim/boosts.gd`: the one place where upgrades, plans, awards, perks and a surge are added up. Ask `Progress` (`worth`, `damage_to`, `swings_per_second`, `pace`, `boosts()`), never the upgrade levels, so nothing is left out.
- `game/sim/surge.gd`: the surge meter and Dot's rush jobs. Not saved, and it stands still while you're away.
- `game/sim/num.gd`: every number on the screen: `Num.money` (rounds down), `Num.price` (rounds up), `Num.count`, `Num.plain`. Never format one by hand.
- `game/sim/deal.gd`, `forecast.gd`, `offers.gd`: what several levels cost at once, what a purchase would change (tried on `Progress.imagine()`, never on you) and how many things you can afford. `Session.a_minute()` is what you've been earning lately.
- `game/save/`: `SaveCodec` (a `Session` to text and back, versions, the copied string), `SaveStore` (which copy to read, older copies, never losing one it can't read) and `SaveShelf`/`BrowserShelf` (files, or `localStorage` in a browser).
- `game/game.gd`: the autoload `Game` joins the `Session` to the engine: real time in, autosaves out, signals passed on.
- `game/world/`: shows the sim. `Site` runs a district (`Progress.place`), `Street` builds the place, `House` turns a `Lot` into nodes while you're near and one merged mesh when you're not, `Debris` is a fixed pool of bodies, `Thrown` is a thing in the air, `Mats` holds every material by the name the models use.
- `game/show/`: scenery that follows the game: `Look` works out what there should be from the `Session`, `Showing` listens to `Game` and passes it on, and `Atmosphere` (lights, air, bloom), `Depot`, `Crew`, `HillTown` and `Birds` draw it. `Batch` draws anything there are many of, and `OrbitCamera` is the view from above (title, and `Overlook` from the Map page).
- `game/player/`, `game/ui/`: you, and the screens. `Hands` holds what's swung, aimed or leaned on, `Machine` is the excavator and wrecking ball from the cab, and `Charges` what's stuck on and set off.
- `game/people/`: a person, and Dot, who stands by the van. The crew are in `game/show/`.
- `addons/linuxgroove/`: the shared add-on. Don't change it here alone: a fix goes to the other games too.

## Rules of the house

- `game/sim/` uses no nodes, settings or clock of its own. Screens and `game/world/` ask the `Session` to change things and listen to `Game`'s signals, never to `Game.progress` or `Game.session` directly: a load replaces both.
- `game/show/` only reads. A new thing to see gets a number in `Look`, never a place in the save.
- Repeated things go through `Batch.put` or `Street.many`, never one node each. Run `tools/measure.tscn` before and after.
- To change what's saved, raise `SaveCodec.VERSION`, add a step to `_migrate` and a test with an old save. A field that starts empty needs no step. Loading must cope with any text at all.
- Screens: `Rails` are the tabs at the sides, `Clipboard` the glass sheet they open. A new page is a row in `Clipboard.PAGES`, an action `page_<id>`, an `Icon` and a case in `_build`. Anything you buy is a `BuyCard` whose offer is asked for again on every refresh. Plates come from `SiteTheme.plate` (`Glass`), buttons on them from `Glass.button`. Nothing on a sheet may cover the middle of the screen.
- Upgrades, marks, awards, perks, surges and jobs are tables in `tools/balance.py`, machines and plans in `tools/firm.py`. A new row needs no code if it gives a boost that's in `BOOSTS`. A perk comes after the one it needs. A machine, upgrade or plan can wait for a plan by naming it. The script fails if any bot is stuck, a district takes longer than the one before it, or a later city takes longer than the one before.
- Whatever grows for ever has to grow evenly: a city's toughness, its reputation and the Seasoned perk all go up by steps, not by shares, so nobody hits a wall.
- `Session.yours` is what machines leave alone: `Site` keeps it to the buildings near you. Anything that brings down a building by itself has to ask `_for_machines` or `_wanted` first.
- A button that does something else once it's been pressed rests first (`BuyCard.rest`), and a card buys the number it said (`Clipboard._said`), never "as many as I can afford" at the click.
- After signing or loading, the old city stays on the screen until the fade's over. Anything a `Lot` can change in the `Session` checks `_here(lot)` first.
- Found a way to break it? It goes in `tests/test_attacks.gd` before the fix does.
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
godot --headless --path . --fixed-fps 60 tests/run_tests.tscn             # all, about 90 seconds
godot --headless --path . --fixed-fps 60 tests/run_tests.tscn -- --only=_test_rules
godot --headless --path . --fixed-fps 60 tests/run_tests.tscn -- --suite=saves   # one file, so they can run side by side
python3 tools/balance.py                                                  # pacing of the whole city
godot --path . tools/measure.tscn -- --place=1                            # draw calls and triangles, early and late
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
