# Full Sail

A 3D island exploration and gathering game for Windows, built in Godot 4.
Captain Max sails between islands, hunts treasure with his dog Biscuit, and builds a crew.

This is the first prototype: the tutorial island, Pup's Cove.

## How to play it

Download `FullSail-windows.zip`, unzip it, and double-click `FullSail.exe`. Nothing to install.

To open the project in the Godot editor instead, install Godot 4.7 and import `project.godot`.

## Building the Windows zip

`tools/make_windows_build.py <Godot 4.7 Windows exe with an embedded pack> . FullSail.exe`
swaps the embedded pack for this project's files. The runtime used so far is the one
inside `Hethra.exe` from deforddm/hethra (Godot 4.7.2).

## Controls

| Key | Action |
| --- | --- |
| W A S D | Move |
| Mouse | Look around |
| Space | Jump |
| Shift | Sprint |
| Left-click | Send Biscuit to whatever the + is aiming at |
| Right-click | Throw a clacker that distracts creatures |
| Q | Whistle Biscuit back |
| F | Toss Biscuit a snack |
| Tab | Treasure log |
| Esc | Free the mouse |

## What is in the prototype

- Ten big treasures. Biscuit carries each one to the cargo spot by the ship.
- Buried treasure that Biscuit sniffs out and digs up, and a boulder he can smash.
- Two creatures. Snapper Crabs are awake by day and Gloomspikes at night.
- Max has no weapon. He directs Biscuit, tosses snacks, whistles, and throws distractions.
- A day and night cycle with no timer. One treasure only appears at night.
- A step-by-step tutorial along the bottom of the screen.

Everything is drawn with simple shapes for now. Art, sound, sailing, more islands,
ship upgrades, and crew come in later stages.
