# Level Best

A first person incremental game about taking down a city everyone has already left. You start in an empty house with a wine glass and your bare hands, and you finish when the skyline is flat.

This is an early build. **Maple Court**, the first of six districts, can be played from start to end: 60 houses, 24 kinds of thing to break and the first five tools.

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
| Use the van | E | X |
| Clipboard: upgrades, tools, map | Tab | View |
| Survey: show what holds a house up | Q | Y |
| Change tool | Wheel, 1 to 5 | LB, RB |
| Jump | Space | A |
| Pause | Esc | Menu |

Break small things for money, and spend it on Strength. Buy tools at the green van, which parks near where you're working. Once you have a sledgehammer and enough Strength, survey a house, knock out the yellow walls and get clear.

## What's in it, and what isn't yet

Working: every thing in Maple Court breaks into its own pieces; what stood on it falls; walls, windows and doorways can be broken and walked through; a house that has lost enough of its street level walls comes down; lots go green over time; seven upgrades' worth of rules (six on sale); saves; the opening; settings and controller play.

Not built yet: the other five districts, guns, machines and explosives, the crew, residents' notes and keepsakes, the practice yard, heavy swings and throwing, online boards, and packaging. The rules and numbers for all of the city are in place and tested.

## Privacy

When a released build starts (not one run from source), it sends one anonymous launch ping to the LinuxGroove game server: the game's id and version, your operating system and its version, the processor type, and a random number made on first run. Set `DO_NOT_TRACK=1` to turn it off. Play test recording is off unless you start the game with `-- --playtest`, and stays on your computer.

## Working on it

See [CLAUDE.md](CLAUDE.md) for how the code is laid out, how to test it and how the assets are made. Credits are in [CREDITS.md](CREDITS.md).
