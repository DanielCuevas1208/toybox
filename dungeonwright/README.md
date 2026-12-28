# Dungeonwright

Explore three floors of a seeded dungeon, unlock doors, and face the boss. Share a challenge code to try the same dungeon again or compare runs with a friend.

```
####.D.############
##.........####..###
#######.#####.#..#E#
##...##......##.#..#
##.D.###.####.#####.
##......##.....#...#
##########.D..######
```

[Detailed reference](REFERENCE.md) · [Architecture](REFERENCE.md#architecture) · [Tests and validation](REFERENCE.md#tests-and-validation)

## Requirements

- Godot 4.6 or newer.

## Setup

1. Install Godot 4.6 from the official site.
2. Clone Toybox and open the `dungeonwright` folder.
3. Set `GODOT_BIN` to the Godot executable path.
4. Run `tools/run_game.ps1` on Windows.
5. Run `tools/run_game.sh` on Linux or macOS.

The scripts find Godot on PATH automatically.
On Windows they also search common install locations.

## Controls

Move with WASD or the arrow keys.
Attack with Space, J, or a mouse click.
Throw a bomb with B.
Press N for a new run.
Press M to toggle the minimap.
Press Escape to pause.

Choose Browse biomes in the menu.
Use the buttons or arrow keys to change pages.
Press Escape to return to the menu.

Choose View showcase in the menu.
Choose View run history in the menu.
Review completed runs before starting a new run.
Confirm the clear action before removing saved records.
Press Play this seed to start the featured run.

Paste a challenge code to preview its rules before play.
Use `DW1-XXXXXX-M` as the challenge format.

Stand on a shrine and press E to inspect or buy its offer.

A gamepad works too.
Move with the left stick or the d-pad.
Attack with A or the right shoulder button.
Throw a bomb with X.
Press B at a shrine.
Press Y for a new run.
Press Select to toggle the minimap.
Press Start to pause.

## Features

- A new map for every run, driven by a seed.
- Three floors per run with a depth counter.
- Rooms, corridors, locked doors, and keys.
- Five biomes with different generation rules.
- Monsters with simple combat and balanced drops.
- Ranged monsters that fire dodgeable projectiles.
- A bomb item that blasts a crowd of monsters.
- An emblem item that boosts sword damage.
- An aegis crest that absorbs incoming damage.
- A boss floor guarded by the Warden.
- The Warden fires bolt volleys and enrages below half health.
- A relic that ends the run when the Warden falls.
- Monsters grow stronger on deeper floors.
- Procedural pixel art with no bundled image files.
- Procedural sound and music with no bundled audio files.
- A minimap, a health bar, and run summary overlays.
- Run statistics for damage dealt, damage blocked, and bombs thrown.
- Deterministic generation for replayable runs.
- Full gamepad support with analog movement.
- An in-game biome gallery for quick visual comparison.
- A capture-ready showcase frame for the featured biome.
- Interactive shrines that trade shards for floor-only combat buffs.
- Persistent run history that survives game launches.
- Shareable challenge codes with four fixed rule sets.
- Readable Bonewalker melee attacks with deterministic timing.
- Challenge codes in saved run history and the main-menu history view.
- Readable Bone Archer bolts with a growing cyan aim beam.

## Limitations

The game includes five biomes.
Each run spans three floors.
One boss type guards the final floor.
The hero has one melee attack and one thrown bomb.
Audio is instrumental, with no voice acting.
Gallery previews use fixed seeds.
The showcase frame features one fixed biome.
Run history stores five completed runs.
Run history stores no dates, screenshots, or personal information.
Shrine buffs expire on floor descent and are not saved.
Challenge codes support four fixed modifiers.
Challenge codes use generator version one.
Bonewalkers and Bone Archers use telegraphed attack cycles.
The Warden still fires volleys without a telegraph.
Other enemy timings remain unchanged.

## License

MIT.
See the LICENSE file for details.
