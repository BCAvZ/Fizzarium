# Fizzarium

A relaxing incremental aquarium game. You tend a contained pond: plant seeds, place fish, and let the sun grow the plants while the fish turn them into coins. As the day ends the rain comes in, every fish tucks itself under a plant and falls asleep, and the day's earnings convert into shop currency.

Working title. Godot 4, Steam-first, Windows + Linux.

## Design pillars

1. **Relaxing** — no performance anxiety, no fail states, nothing punishes neglect
2. **Satisfying loop** — play → upgrade → repeat, with feedback on every action
3. **Easy access** — no tutorial, no reading required to understand what to do
4. **Built-in replayability** — each day is a light prestige cycle, not a bolted-on reset

Full design rationale: [`docs/core-design.md`](docs/core-design.md).

## Status

Session 1 — project setup. Nothing playable yet.

| Session | Goal | Status |
|---|---|---|
| 1 | Repo, Godot project, folder structure, licensing hygiene | done |
| 2 | Rough (unbalanced) starting numbers to code against | next |
| 3 | Core loop: grid, drag-and-place seeds, one fish, coin counter | |
| 4 | Playtest and tune the numbers by feel | |
| 5 | Shop, second tier, day/night cycle, first automation | |

Build order and per-session detail: [`docs/session-plan.md`](docs/session-plan.md).

## Stack

- **Godot 4** / GDScript
- **Local saves only** (`user://`), Steam Cloud for sync — no backend
- **GodotSteam** (GDExtension) for achievements and Cloud, added later
- **CC0 art and audio**, primarily [Kenney](https://kenney.nl)
- A separate repo will hold a **headless Java balance simulator** for modelling the economy curve

Full reasoning: [`docs/tech-stack.md`](docs/tech-stack.md).

## Repo layout

```
scenes/          .tscn files — pond, fish, plant, UI
scripts/         .gd files
assets/
  sprites/       art
  audio/         music and SFX
  fonts/         typefaces
docs/            locked design and planning docs
CREDITS.md       every third-party asset, source and licence
```

`assets/` is split by type rather than by source pack. Provenance is already tracked in `CREDITS.md`, so per-pack folders would duplicate that and scatter sprites the moment a second pack gets used.

## Running it

Open the project folder in Godot 4. There is no main scene yet, so Godot will prompt for one the first time you hit play — that arrives in Session 3.

`project.godot` deliberately omits `config/features`. Godot writes it on first save to match whichever 4.x you have installed, which avoids a spurious "project was created with a different version" warning.

`export_presets.cfg` is gitignored: it can carry Steam credentials and machine-specific paths, so export presets get configured per machine rather than committed.

## Assets and licensing

**No asset goes into `assets/` until it has a row in [`CREDITS.md`](CREDITS.md).** Steam requires confirming rights to all shipped content at submission, and reconstructing where a sprite came from six months later is miserable. Adding the row takes ten seconds at download time.

## Licence

Code licence not yet chosen. Third-party asset terms are tracked in `CREDITS.md`.
