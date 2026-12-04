# Fizzarium

A relaxing incremental aquarium game. You tend a contained pond: plant seeds, place fish, and let the sun grow the plants while the fish turn them into coins. As the day ends the rain comes in, every fish tucks itself under a plant and falls asleep, and the day's earnings convert into shop currency.

Working title. Godot 4.7, Android first (landscape), PC/Steam later. Free.

## Design pillars

1. **Relaxing** — no performance anxiety, no fail states, nothing punishes neglect
2. **Satisfying loop** — play → upgrade → repeat, with feedback on every action
3. **Easy access** — no tutorial, no reading required to understand what to do
4. **Built-in replayability** — each day is a light prestige cycle, not a bolted-on reset

Full design rationale: [`docs/core-design.md`](docs/core-design.md).

## Status

All 13 planned steps are in: three worlds, the ending and free play, bubble-wand automation, Kenney art and sound, title screen, settings and credits. Next: playtest feedback and polish.

## Stack

- **Godot 4.7.2** / GDScript, GL Compatibility renderer
- **Android APK built by GitHub Actions** on every push and PR
- **Web build on GitHub Pages** from `main`, playable in iPhone Safari: <https://bcavz.github.io/Fizzarium/play/> (one-time setup: Settings > Pages > Source: GitHub Actions)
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

**On PC:** open the folder in Godot 4.7.2 and press F5.

**On your Android phone:** open the latest run under the repo's *Actions* tab → *Android build*, download the `fizzarium-android-…` artifact, unzip it, copy `fizzarium.apk` to the phone and open it (allow "install unknown apps" once).

To let new builds install over old ones (keeping your save), the build needs a fixed signing key stored as the repo secret `ANDROID_DEBUG_KEYSTORE_B64` (a base64-encoded debug keystore). Without it each build gets a fresh key and you must uninstall the old app first.

`export_presets.cfg` is committed so CI can build. Since Godot 4.1 passwords and keystore paths live in `.godot/export_credentials.cfg`, which is gitignored, so the preset file holds no secrets.

`*.gd.uid` files are committed on purpose: Godot 4.4+ uses them to keep references working when scripts are moved or renamed.

## Assets and licensing

**No asset goes into `assets/` until it has a row in [`CREDITS.md`](CREDITS.md).** Steam requires confirming rights to all shipped content at submission, and reconstructing where a sprite came from six months later is miserable. Adding the row takes ten seconds at download time.

## Licence

Code licence not yet chosen. Third-party asset terms are tracked in `CREDITS.md`.
