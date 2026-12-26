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

- Fourteen islands: a tutorial island with a lighthouse and a Trophy Row, eight more with their own
  creatures, bosses and treasures, Giant's Garden, a secret island after the ending, and two
  more beyond the Storm Wall in the Far Sea.
- Sailing between islands, with crates, message bottles, sunken chests, dolphins, sea serpents,
  Old Blue the whale, schools of leaping fish, a Ghost Ship at night, and a timed gate race.
- Three ships, ship upgrades, eight crew members to recruit, and deckhands to hire.
- A daily wish from the lighthouse keeper, shown on the sea chart.
- Max has no weapon. He directs Biscuit and the crew, tosses snacks, whistles and throws distractions.
- Biscuit levels up, can be ridden, and has a big bark.
- Day and night with no timer, rain and rainbows, shooting stars, ranks and badges, F3 photos.
- Sea friends: Old Blue the whale, Mossback the giant turtle, a Ghost Ship at night, leaping fish.
- A Coin Dash race on every island, a golden bone buried on each one for Biscuit to sniff out,
  bouncy mushrooms, penguins and bunnies, northern lights over the cold islands.
- Six hats for Max, sail colours and sail emblems.
- The game updates itself, and F2 sends a bug report.

Everything is drawn with shapes built in code. Music and sounds are rendered by `tools/make_audio.py`.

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
