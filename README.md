# Level Best

A first person incremental game about taking down a city everyone has already left. You start in an empty house with a wine glass and your bare hands, and you finish when the skyline is flat.

This is an early build. The first two of six districts can be played from start to end: **Maple Court**, 60 houses, and **Market Row**, 64 corner shops. Between them there are 38 kinds of thing to break and seven tools.

## Play it from source

You need [Godot 4.7.2](https://godotengine.org/download).

```sh
godot --path . --import   # the first time
godot --path .
```

| | Keyboard and mouse | Controller |
|---|---|---|
| Move, look | WASD, mouse | Sticks |
| Swing (hold to keep swinging) | Left button | RT |
| Heavy swing: hold to wind up, let go to hit | Right button | LT |
| Pick up, put down, use the van | E | X |
| Throw what you're carrying | Left button, or hold right to aim and let go | RT, or LT |
| Guns: shoot, aim, reload | Left button, right button, R | RT, LT, X |
| Clipboard: upgrades, tools, map | Tab | View |
| Survey: show what holds a house up | Q | Y |
| Change tool | Wheel, 1 to 7 | LB, RB |
| Jump | Space | A |
| Pause | Esc | Menu |

Break small things for money, and spend it on Strength. Buy tools at the green van, which parks near where you're working. Once you have a sledgehammer and enough Strength, survey a house, knock out the yellow walls and get clear.

With bare hands or gloves you can pick up loose things and throw them, once you're a good deal stronger than they are. Once half of Maple Court is down, the permit for Market Row is on the clipboard's Map page, and you can drive back and forth from there. Guns are sold there; *Settings, Guns: off* takes them out of the game.

## What's in it, and what isn't yet

Working: every thing in both districts breaks into its own pieces; what stood on it falls; walls, windows and doorways can be broken and walked through; a house that has lost enough of its street level walls comes down; lots go green over time; heavy swings; carrying and throwing; the pistol and shotgun; eight upgrades; permits and travel; saves, with a string to copy out or load; the opening; settings and controller play. When half of Market Row is down you can sign for another city: you leave your money and tools and take your reputation, which buys perks for good. There are 26 awards, surges for keeping a chain full, and rush jobs from Dot. Upgrades, tools, the map, your reputation, awards and settings slide in from the sides as glass sheets (U, T, M, P, K, O, or Tab), with a glowing count when you can afford something, and buy 1, 10, 100 or as many as you can. Big numbers read as 1.25M or 1.25e6, as you like. Your depot grows, your crew turn up and the air clears as buildings go; **See it from above** on the Map page gives a view of the whole district.

Not built yet: the other four districts, the rest of the guns, machines and explosives, the crew as people you can see (their pay bonus works), visible tune-ups, residents' notes and keepsakes, the practice yard, online boards, and packaging. The angle grinder is held back until there's something to cut. The rules and numbers for all of the city are in place and tested.

## Privacy

When a released build starts (not one run from source), it sends one anonymous launch ping to the LinuxGroove game server: the game's id and version, your operating system and its version, the processor type, and a random number made on first run. Set `DO_NOT_TRACK=1` to turn it off. Play test recording is off unless you start the game with `-- --playtest`, and stays on your computer.

## Working on it

See [CLAUDE.md](CLAUDE.md) for how the code is laid out, how to test it and how the assets are made. Credits are in [CREDITS.md](CREDITS.md).
