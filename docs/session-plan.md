# Session Plan — Fizzarium

**Status:** Locked (v1 build order)
**Scope:** Get from zero to a playable, tunable core loop, then layer features on top

---

## Session 1 — Project setup — DONE

Decisions made this session:

- Working title **Fizzarium** (Fizzy = fish + Izzy, + terrarium). Repo name and store name can diverge later at near-zero cost.
- Repo `BCAvZ/Fizzarium`, **public**
- `assets/` split **by type** (`sprites/`, `audio/`, `fonts/`) rather than by source pack — provenance lives in `CREDITS.md`, so per-pack folders would duplicate it and scatter sprites once a second pack is in use

Delivered:

- Godot 4 project (`project.godot`, 1280×720 landscape, Forward+, `canvas_items` stretch)
- `scenes/` `scripts/` `assets/{sprites,audio,fonts}` `docs/`
- `CREDITS.md` with empty tables, a licence quick-reference and a pre-ship checklist
- `.gitignore` (`.godot/`, `.import/`, `export_presets.cfg`, build output)
- `.gitattributes` pinning LF endings and marking binaries

## Session 2 — Rough numbers pass
- Rough (not balanced) starting values: plant growth time, seed cost, coins per fish-feed, feed cooldown, starting slot count
- Good enough to code against — real tuning happens after Session 4 playtesting
- Candidate values later feed the Java balance simulator, not required yet

## Session 3 — Core loop build
- Pond scene with placement grid
- Drag-and-place seeds onto grid
- One fish, manually fed by the player
- Coin counter increments on feed
- No shop, no upgrades, no day/night cycle yet — just: can I plant something and get a coin

## Session 4 — Playtest & tune
- Play the Session 3 build, feel out the rough numbers in real time
- Adjust growth time, feed rate, coin values based on how it actually feels
- This is where the "relaxing, not grindy, not too fast" balance gets found

## Session 5 — Layer in remaining systems
- Shop (spend coins on upgrades)
- Second plant/fish tier
- Day/night cycle (sun → rain → fish sleeps → cash-in, per core design doc)
- First automation piece (auto-feeder or auto-planter)

---

## Notes
- Follows the numbered-session pattern used on Formless: test each step before moving on, lock decisions into docs as they're made
- Art/UI polish stays deferred throughout this plan, per the core design doc

## Open from Session 1
- Code licence not chosen (repo is public, so the default is all-rights-reserved until one is added)
- GitHub connector has read-only access to this repo, so pushes are manual for now
