# Level Best

A first person incremental game about taking down a city everyone has already left. You start in an empty house with a wine glass and your bare hands, and you finish when the skyline is flat.

The whole of Saltmere can be played from the first glass to the last tower: six districts, 334 buildings, more than a hundred kinds of thing to break and sixteen tools, from your bare hands to a wrecking ball. Then there's another city.

## Install

Level Best is packaged as a snap for amd64 and arm64. It isn't in the Snap Store yet: every pull request builds one, attached to its **Snap** run on GitHub. Unzip it and install it with

```sh
sudo snap install --dangerous level-best_*.snap
```

Saves, settings and logs are in `~/snap/level-best/common/.local/share/level-best`.

## Play it from source

You need [Godot 4.7.2](https://godotengine.org/download).

```sh
godot --headless --path . --import   # the first time, and after pulling changes
godot --path .
```

If houses are missing their outsides, the import didn't finish: run the first line again.

| | Keyboard and mouse | Controller |
|---|---|---|
| Move, look | WASD, mouse | Sticks |
| Swing (hold to keep swinging) | Left button | RT |
| Heavy swing: hold to wind up, let go to hit | Right button | LT |
| Pick up, put down, take a keepsake, use the van | E | X |
| Throw what you're carrying | Left button, or hold right to aim and let go | RT, or LT |
| Guns: shoot, aim, reload | Left button, right button, R | RT, LT, X |
| Charges: stick one on, set them all off | Left button, right button | RT, LT |
| Clipboard: upgrades, tools, notes, map | Tab | View |
| Survey: show what holds a house up | Q | Y |
| Change tool | Wheel, 1 to 9 | LB, RB |
| Jump | Space | A |
| Pause | Esc | Menu |

Break small things for money, and spend it on Strength. Buy tools at the green van, where Dot is, which parks near where you're working. Once you have a sledgehammer and enough Strength, survey a house, knock out the yellow walls and get clear.

Bigger buildings want bigger tools. Factories, offices and towers stand on columns: stick charges on them, step back and set them off. Take columns from all round and the building falls in its own footprint, which pays a quarter more. The excavator and the wrecking ball are driven from the cab and reach further than your arms.

With bare hands or gloves you can pick up loose things and throw them, once you're a good deal stronger than they are. Once half of a district is down, the permit for the next is on the clipboard's Map page (free if it's all down), and you can drive back and forth from there. Guns are sold from Market Row on; *Settings, Guns: off* takes them out of the game.

The residents left forty cards on things around the city. Most ask you to break something. Twelve want a keepsake sent on: take it with the use button and drop it at the van. None can be missed; the crew find whatever a building buries.

There are 33 awards, surges for keeping a chain full, and rush jobs from Dot. Upgrades, tools, machines, cards, the map, plans, your reputation, awards and settings slide in from the sides as glass sheets (U, T, V, N, M, L, P, K, O, or Tab), with a glowing count when you can afford something, and buy 1, 10, 100 or as many as you can. Big numbers read as 1.25M or 1.25e6, as you like. Your depot grows, your crew turn up and the air clears as buildings go; **See it from above** on the Map page gives a view of the whole district.

Hire a crew from Market Row on. They add to what everything pays, finish off districts two behind yours, and sort your rubble into money while the game is shut, for up to eight hours.

Money buys upgrades, tools and two things that make the rest go faster and faster. **Machines** (V) wreck buildings by themselves, eight kinds from a labourer to a tower eater, and every tenth of a kind makes all of that kind twice as fast. **Plans** (L) are bought once: 33 of them, each changing how something works or putting something new on sale, such as dominoes (a falling building takes next door with it) and aftershocks. Machines keep off whatever you're working on and anything with a card you haven't answered.

When half of the last district is down you can sign for another city: a new layout, everything tougher and better paid. You leave your money, tools, machines and plans behind and take your reputation, which buys perks for good. When the last building is down there's an ending first.

## What isn't in it

Online boards, a practice yard and tune-ups you can see on the tools. Nobody has yet played the whole city by hand: the pacing (a little over four hours for the first, two and a half for the second, under one by the sixth) comes from a bot (`tools/balance.py`), and the tests check that everything can be reached and broken and that every kind of building comes down.

## Privacy

When a released build starts (not one run from source), it sends one anonymous launch ping to the LinuxGroove game server: the game's id and version, your operating system and its version, the processor type, and a random number made on first run. Set `DO_NOT_TRACK=1` to turn it off. Play test recording is off unless you start the game with `-- --playtest`, and stays on your computer.

## Working on it

See [CLAUDE.md](CLAUDE.md) for how the code is laid out, how to test it and how the assets are made. Credits are in [CREDITS.md](CREDITS.md).
