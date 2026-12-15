# Full Sail

A 3D island exploration and gathering game for Windows, built in Godot 4 and made for Max.
Captain Max sails between islands, hunts treasure with his dog Biscuit, and builds a crew.

## How to play it

Download `FullSail-windows.zip`, unzip it, and double-click `FullSail.exe`. Nothing to install.
The game saves by itself (every minute, and when the window closes).

## Controls

| Key | Action |
| --- | --- |
| W A S D | Move (at sea: W sail, S slow, A D steer) |
| Mouse | Look around |
| Space / Shift | Jump / sprint |
| Left-click | Send Biscuit to whatever the + is aiming at |
| Right-click | Throw a clacker that distracts creatures |
| Q | Whistle Biscuit back |
| F | Toss Biscuit a snack |
| C | Biscuit's big bark (dizzies creatures) |
| T | Pet Biscuit |
| R | Ride Biscuit (needs the saddle) |
| G | Send the deckhands |
| E | Use the ship, hire crew, land on an island |
| Tab | Treasure log |
| P | Pause: rename the dog and ship, mouse speed, badges |
| M / H / F11 | Music on or off / hide the controls list / full screen |
| Esc | Free the mouse |

A gamepad also works for moving, looking, the main actions and the ship menu
(the pause screen lists the buttons). It has only been tested with simulated input.

## What is in the game

- Nine islands: a tutorial island, seven more with their own creatures and treasures,
  and a secret island that appears after the ending. 76 treasures in all.
- Sailing between islands, with crates, message bottles, sunken chests, dolphins,
  sea serpents, and a timed race through orange gates.
- Three ships, 14 upgrades, six crew members to recruit, and deckhands to hire.
- Max has no weapon. He directs Biscuit and the crew, tosses snacks, whistles and throws distractions.
- Biscuit levels up, can be ridden, and has a big bark.
- Day and night with no timer, rain showers, shooting stars, ranks and badges.

Everything is drawn with simple shapes and all sound is generated in code.

## Building the Windows zip

`tools/build.sh` checks the scripts and writes `FullSail-windows.zip`. It uses
`tools/make_windows_build.py`, which takes a Godot 4.7 Windows exe with an embedded pack
and swaps the pack for this project's files. The runtime used is the one inside
`Hethra.exe` from deforddm/hethra (Godot 4.7.2).

## Testing

`FullSail.exe --headless -- --selftest` runs through the game and prints `SELFTEST` lines,
ending with `SELFTEST OK`. `-- --start=<island id or sea>` jumps straight to a place using
a separate test save.

## Self-playing test

`FullSail.exe -- --start=<island> --autoplay` (add `--own=<id>` as needed) makes the game play itself for up to 170 seconds: Max walks to the boss or the nearest treasure, barks, sends Biscuit and the crew, and tosses snacks. It prints one `AUTOPLAY` line a second and ends with `AUTOPLAY END`. When run with a window it also saves pictures to `user://shots`. It needs no keyboard, mouse or window focus, and works with `--headless` too (no pictures then).
