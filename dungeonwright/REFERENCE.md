# Dungeonwright reference

[Back to the README](README.md)

- [Exploring a dungeon](#exploring-a-dungeon)
- [This release: Ranged enemy telegraphs](#this-release-ranged-enemy-telegraphs)
- [Previous release: Challenge run records](#previous-release-challenge-run-records)
- [Previous release: Readable enemy attacks](#previous-release-readable-enemy-attacks)
- [Previous release: Shareable seeded challenges](#previous-release-shareable-seeded-challenges)
- [This release: Main-menu run history](#this-release-main-menu-run-history)
- [Previous release: Persistent run history](#previous-release-persistent-run-history)
- [Previous release: Interactive shrines](#previous-release-interactive-shrines)
- [Previous release: Aegis Crest](#previous-release-aegis-crest)
- [Architecture](#architecture)
- [Tests and validation](#tests-and-validation)
- [Sample output](#sample-output)
- [Roadmap](#roadmap)

## Exploring a dungeon

Dungeonwright generates connected, solvable dungeons on every run.
You explore rooms and corridors.
You find keys, open locked doors, and reach the exit.
Monsters fight in melee or shoot from a distance.
You can throw bombs and gather damage emblems or defensive aegis crests.
All pixel art and sound effects generate in code at run time.
Every run replays identically from its seed.
Challenge codes bundle a seed, generator version, and fixed rules.

The main menu includes a biome gallery.
It previews real generated maps before you start a run.
It also includes a capture-ready showcase frame.
The frame explains one fixed run and can launch that seed.

Shrines offer a clear choice during exploration.
Spend three shards for Might or Ward.
Each blessing lasts for the current floor.

## This release: Ranged enemy telegraphs

Bone Archers draw a cyan beam toward the hero during windup.
The beam grows for 0.55 seconds before the bolt releases.
The release window lasts 0.08 seconds.
Recovery lasts 0.35 seconds before the next shot.
Hide behind a wall or break line of sight to cancel the bolt.
The showcase includes a capture-ready card for the ranged cycle.

## Previous release: Challenge run records

Challenge runs now save the canonical code with each completed record.
The main-menu history view shows that code instead of the bare seed.
Older history files still load when no challenge code is stored.
Clearing history still needs confirmation and removes every record type.

## Previous release: Readable enemy attacks

Bonewalkers show an amber ring before a melee hit.
The ring grows during a 0.45 second windup.
Damage lands during a 0.12 second attack window.
The ring fades during a 0.28 second recovery.
Move away before the ring flashes to avoid the hit.

The showcase includes a capture-ready timing card.
It uses the same timing model as the live enemy.

## Previous release: Shareable seeded challenges

Paste a code such as `DW1-002N9C-I` into the main menu.
The menu shows the challenge rules before play.
The code keeps the seed, generator version, and modifier together.
The HUD and result screen keep the code visible during the run.

Challenge modifiers:

| Code | Name | Rules |
| --- | --- | --- |
| `S` | Standard Descent | Normal healing and monster growth. |
| `I` | Iron Descent | No healing between floors. |
| `F` | Frenzy Descent | Faster monster growth. |
| `G` | Gauntlet | No healing and faster monster growth. |

Invalid codes show an error.
Ordinary seeds keep the existing start flow.

## This release: Main-menu run history

The main menu shows the five latest completed runs.
Each entry shows the outcome, seed, reached floor, coins, time, and combat totals.
The view reads the existing versioned JSON store.
Opening the view does not start or change a run.
Clear saved history requires confirmation.
Missing data starts with an empty history.
Invalid records are skipped.

## Previous release: Persistent run history

The result screen saves each completed run.
The store keeps copied records, so later runs cannot change older entries.
Dungeonwright stores records in versioned JSON at `user://dungeonwright_run_history.json`.
The result screen also shows saved records after a run.

## Previous release: Interactive shrines

Each generated floor places one or two shrines in room interiors.
Shrines offer Might or Ward from a seeded offer table.
Press E when the hero stands on a shrine.
Spend three shards to gain four sword damage or two defence.
The HUD lists active floor buffs.
Shrines become spent after one purchase.
Buffs clear when the hero descends.

The result screen reports three combat counters.
It shows enemy health removed, damage absorbed by defence, and bombs thrown.
Counters cover every floor and reset when a new run starts.

## Previous release: Aegis Crest

That release added the Aegis Crest defensive item.
Monsters can now drop aegis crests.
Each crest adds one point of defence to the hero.
Defence absorbs incoming melee and projectile damage.
Damage never falls below the minimum of one point.
The hero carries defence bonuses across all floors.
The HUD displays held crests in the bottom loot row.

## Architecture

The project separates pure generation logic from the live scene.

- `scripts/dungeon`: Pure data dungeon generator, spanning-tree corridor carvers, and solvability verifier.
- `scripts/combat`: Pure combat math, monster specifications, and weighted drop tables.
- `scripts/actors`: Hero, monsters, projectiles, bombs, and collectible pickups.
- `scripts/audio`: Procedural waveform synthesis, sound bank cues, and looping biome music themes.
- `scripts/core`: Deterministic multi-floor rules and runtime state tracking.
- `RunStats` keeps run counters separate from the live scene.
- `RunHistory` snapshots completed runs and persists challenge codes for the result and main-menu overlays.
- `ShrineOffer` keeps shrine costs and effects in pure data.
- `scripts/ui`: In-game HUD, pause menu, history view, biome gallery, and showcase overlay.
- `scripts/world`: Procedural pixel art, map rendering, and shrine actors.

Read [docs/architecture.md](docs/architecture.md) for detailed architecture documentation.

## Tests and validation

Run `tools/run_tests.ps1` on Windows.
Run `tools/run_tests.sh` on Linux or macOS.

The script installs GUT, imports the project, and runs the suite.
Tests run headless, so no window opens.

Test status:
- 286 tests pass across 32 test scripts with 6,830 assertions.
- 0 failing tests and 0 deprecation warnings in the GUT suite.
- Result screens show damage dealt, damage blocked, and bombs thrown.
- Persistence tests cover round trips, invalid data, retention, and clearing.
- Headless smoke test passes with seed 12345.
- Menu history tests cover missing, corrupt, valid, challenge, and confirmed-clear records.
- Challenge tests cover code round trips, fixed rules, menu previews, and solvable floors.
- Telegraph tests cover phase timing, damage windows, range cancellation, and showcase evidence.

## Sample output

Headless smoke test output:

```
[smoke] loading main scene
[smoke] scene added
[smoke] starting run with seed 12345
Smoke test passed: seed 12345 spawned a solvable dungeon across floors.
```

Recorded GUT suite summary:

```
==============================================
= Run Summary
==============================================

Totals
------
Scripts              32
Tests               286
Passing Tests       286
Asserts            6830
Time              <duration>

---- All tests passed! ----
```

Result screen counters:

```
Damage dealt: <enemy health removed>
Damage blocked: <damage absorbed>
Bombs thrown: <bombs used>
```

Main-menu history:

```
Run history
Completed runs stay on this computer.
1. WON | DW1-002N9C-I | F3/3 | 4c | 0:10 | dmg 42 blk 8 bomb 1
```

Challenge preview:

```
Challenge: DW1-002N9C-I
Iron Descent — Three floors with no healing between floors.
Seed 002N9C | Generator 1
```

Enemy telegraphs:

```
Bonewalker
Windup 0.45s | Attack 0.12s | Recovery 0.28s
Move before the ring flashes.

Bone Archer
Windup 0.55s | Release 0.08s | Recovery 0.35s
Break line of sight before the beam flashes.
```

Shrine prompt:

```
Shrine of Might: Sword damage +4 this floor | 3 shards | Press E
```

## Roadmap

Done in this release:
- Readable Bone Archer bolts with windup, release, and recovery phases.
- Cyan aim beams that identify shot direction before spawn.
- Line-of-sight cancellation when the hero hides during windup.
- A showcase card that demonstrates the ranged telegraph timing.
- Unit and integration tests for ranged timing and shot cancellation.

Done in earlier slices:
- Interactive room shrines with deterministic Might and Ward offers.
- Single-floor buffs that consume three shards.
- Shrine prompts, procedural art, activation audio, and HUD buff state.
- Unit and smoke coverage for shrine placement, purchase, and expiry.
- Run statistics on the result screen.
- The Aegis Crest defensive item and damage absorption.
- Carried defence bonuses across multi-floor runs.
- Procedural pixel art and pickup audio for the Aegis Crest.
- HUD armour counter in the loot row.
- Unit and integration tests for defence scaling and drop balance.
- Bounded run history with copied completion records.
- Result-screen history for wins and defeats.
- Main-menu history before a new run.
- Versioned JSON storage for five completed runs.
- Confirmed clearing from both history views.
- Unit and integration tests for history ordering, retention, storage, and reset.
- Integration tests for menu loading and active-run protection.
- Shareable challenge codes with fixed modifiers.
- Challenge previews before play.
- Challenge code visibility in the HUD and result screen.
- Unit and integration tests for challenge parsing, rules, and reachability.
- Readable Bonewalker attacks with fixed windup, attack, and recovery phases.
- Amber windup and red impact feedback in the live scene.
- A showcase card that demonstrates the same timing before play.
- Unit and integration tests for attack timing and range cancellation.

Done in earlier releases:
- Capture-ready showcase frame and biome gallery.
- Tidebound Archive biome and matching music theme.
- Boss floor with the Warden and relic victory.
- Damage emblems and bomb combat.
- Procedural waveform audio synthesis and sound bank.
- Ranged combat with Bone Archers and dodgeable bolts.
- Multi-floor descent with difficulty scaling.

Next up:
- Warden bolt volley telegraphs with visible fan aim lines.
- Copy challenge codes from main-menu history rows.

Read the full release plan in [docs/roadmap.md](docs/roadmap.md).
