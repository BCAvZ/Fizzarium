# Tech Stack — Fizzarium

**Status:** Locked
**Scope target:** One escalation phase, 30–45 min playtime, extensible later

## Reference / inspiration
- *My Fire Is Bigger Than Yours* (Punch Pancake) — physics-based incremental, throw items into a fire, branching upgrade tree, escalation phases, Steam + itch.io release
- Their full game: 3–4 hour run, 200+ upgrades, three escalation phases (built in Unity) — noted as scope to explicitly *not* match on v1

## Engine
- **Godot 4**, GDScript
- Rationale: existing familiarity (used for Formless), strong 2D/UI/particle support, native Windows + Linux export (Steam Deck-friendly), same project can later export Android/iOS

## Platform
- **Steam-first**, landscape orientation
- Windows + Linux builds at launch
- Mobile (portrait, touch) is an explicit later port, not a day-one constraint — but avoid designs that hard-depend on hover states or fine mouse precision, to keep the port viable

## Backend
- **None.** Local save only (`user://`, JSON or ConfigFile)
- Steam Cloud handles cross-machine save sync — config only, no custom code
- Steam achievements/stats via the same integration — build in early, strong retention lever for the genre

## Steam integration
- **GodotSteam** (GDExtension, Godot 4 build)
- Steam Direct fee (~€100/app) recoupable against sales

## Java
- **Not in the shipped game.** Lives in a separate repo as a **headless balance/economy simulator**
- Purpose: model the upgrade/resource curve, run many simulated playthroughs across upgrade paths, chart time-to-milestone, catch grind/dead-end problems before they're hand-tested in engine
- Optional: a dashboard for the output curves (could reuse React skills), but not required for v1

## Art & audio
- **CC0 asset packs**, primarily **Kenney** (kenney.nl)
  - CC0 = public domain, free for commercial use, no attribution required (crediting "Kenney" appreciated, not mandatory)
  - Pull from one artist/pack family where possible for visual coherence, rather than mixing sources
- Other CC0/permissive sources if needed: game-icons.net (CC-BY, attribution required), OpenGameArt (check licence per item), Google Fonts (OFL)
- **Maintain `CREDITS.md` in the game repo from day one** — every asset, source URL, licence. Steam requires confirming rights to shipped content; this is painful to reconstruct later
- Focus area is "juice" over original art: particles, screen shake, popping/fading numbers, click sounds, one strong typeface, tight palette

## Explicitly deferred
- Mobile build and monetisation model (ads/IAP vs paid)
- UI/UX visual design — functional only for now
- Multi-phase escalation, full upgrade tree scope
