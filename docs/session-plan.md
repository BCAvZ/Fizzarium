# Build Plan — Fizzarium

**Status:** Locked 2026-12-04 (replaces the original 5-session plan)
**Rule:** one step = one pull request = one build you can play on your phone.

| # | Step | Done when |
|---|---|---|
| 1 | Foundations: `GameState` autoload, `balance.tres`, main scene, Android APK built by CI | APK installs on Android, tap gives coins |
| 2 | World 1 scene (fishbowl on the beach) + avatar walks where you tap | avatar moves around the bowl |
| 3 | Plants: plant seed, grow on a timer, tap to harvest fruit | fruit drops from a ripe plant |
| 4 | Fish + flick fruit to feed, coins, pop-up numbers | **core loop is fun** (fix it here if not) |
| 5 | Debug panel: game speed ×1/×5/×20, coin cheat | a full day can be tested in seconds |
| 6 | Save/load (JSON in `user://`) | closing the app keeps progress |
| 7 | Day/night: sun → rain + dark, fish sleeps under a leaf, shop opens | a full day cycle plays out |
| 8 | Shop + upgrades (spend coins at night). Start with 2 plant spots; no second fish | first purchase lands in day 1 |
| 8b | Seed types and tools (Bart's idea): e.g. fast cheap seeds vs slow rich ones, a tool that helps Fi | more choices at the shop |
| 9 | Fish growth + world change to the pond (fish grabs avatar, hops out) | world 2 reachable |
| 10 | World 3, the ocean; thank-you screen with fireworks, then endless free play | game can be finished |
| 11 | Automation: bubble wand (auto-harvest + auto-feed) and Bigger bubbles | pond runs itself late game |
| 12 | Juice pass: Kenney art, rain/water ambience, particles | it feels good |
| 13 | Menus, settings, credits screen. PC/Steam build later | ready to show off |

## Notes
- Worlds are **data**, not separate code: a world is a background, a plant set, fish size and prices. Worlds 2 and 3 should cost mostly art and tuning.
- Placeholder shapes until step 12. Art is CC0 (Kenney), not AI-generated.
- Every tunable number lives in `data/balance.tres`.
