# Core Design — Fizzarium

**Status:** Locked (v1 scope)
**Scope target:** One escalation phase, 30–45 min playtime per session, extensible later


## Decisions 2026-12-04 (override anything below that conflicts)
- **Android first**, free. Landscape only so one layout serves phone and PC. Steam/PC later; monetization later, if ever.
- **~2 hours** of play, with fun and QoL over length.
- **Three worlds**, each a world change: baby fish in a fishbowl on the beach → fish grows, grabs the avatar and hops into a nearby pond → grows more and reaches the ocean (via rain) as the final stage. After the ocean: a short thank-you with fireworks and a happy fish picture, then endless free play.
- **Fi** (the player character): a small, cute, gender-neutral two-legged fish creature who walks the floor. Fi is smaller than the pet fish on purpose: the size gap hints that the fish will one day carry Fi out of the bowl. Tap to walk, tap a plant to harvest, drag-and-release a fruit to flick it. No virtual joystick.
- **The name:** Fi + Zzz (the pet fish, who sleeps at night) + arium. Zzz is much bigger than Fi to sell the sense of scale; 2.5D is an option for later. The zzz joke shows up as z-bubbles from the sleeping fish at night and in the title logo.
- **Feeding:** a flicked fruit that hits the fish is always eaten. If it bounced off the glass first (**Bank shot!**) or flew out of the bowl's open top and splashed back in (**Splash shot!**), it pays double. Fruit that lands on the beach outside is lost.
- **Seeds:** Kelp berry (default), Bubble pod (2x fast, 0.6x value), Golden coral (2x slow, 3x value). **Tools:** Kick boots (tap a fruit = perfect kick to Zzz), Shell basket (harvest all ripe at once). Bubble wand saved for automation.
- **Sound notes (step 12):** trick shots need a satisfying chime ("bing bong"); slow coral play should feel peaceful.
- **One coin.** Shop opens only at night. Night = rain and darkness, the fish hides under a background leaf and sleeps. Morning = rain stops, sun out, fish is hungry and looks for food.
- **World change:** Zzz grows with every meal (weighted by fruit value; HUD bar). When full, the night panel offers "Leap to the pond with Fi": Zzz swims to Fi, Fi climbs on, Zzz leaps out of the opening. **Coins, seeds, tools and upgrades carry over; the new world starts empty** with more spots, 3x fruit value and 3x seed prices (Bart, 2026-12-04).
- **Ocean and ending:** world 3 is the ocean (12+ spots, 9x value/prices). When Zzz is fully grown there, the night panel offers "Celebrate with Zzz and Fi": a thank-you screen with fireworks and a happy Zzz carrying Fi, then endless free play.
- Godot **4.7.2**, GL Compatibility renderer (runs on the widest range of phones).

## Design pillars (why this genre, why this game)
1. Relaxing — no performance anxiety, no fail states that punish neglect
2. Satisfying play → upgrade → repeat loop
3. Easy access — no tutorial, no reading required to understand what to do
4. Built-in replayability via a prestige-style structure, not bolted on after launch

## Sensory direction
- Ambient nature sounds — rain, water — are core to the mood, not decoration
- Satisfying audio-visual feedback on every action (feeding, growth, currency gain)
- Automation fantasy: hand-tending early → self-sustaining pond late

## Core fantasy
A contained aquarium/pond you tend and grow. Sun arcs overhead during the day, feeding plant growth. Fish placed in the pond eat nearby plants to produce currency. At night, rain begins, each fish tucks itself under a plant and falls asleep, and the day closes.

Explicitly *not* a fire/burning theme (avoids reading as a reskin of the reference game, *My Fire Is Bigger Than Yours*), though a light sun/heat mechanic is retained for plant growth.

## Interaction model
- **Drag & place.** Seeds and fish are dragged from an inventory/tray onto a grid inside the pond.
- Early game is fully hand-tended: player manually plants seeds and drags food to fish.
- Later game introduces automation (auto-planter, auto-feeder) — same objects, less manual input, per the automation pillar.

## The day cycle (replaces a hard "run")
- A day is **real-time**, roughly 2–4 minutes; a session covers several days.
- Day: sun moves across the sky, plants grow, fish are fed by hand (or automated later), fish eat plants for currency.
- Night trigger: as the cycle ends, rain begins, each fish swims under a plant and falls asleep — a calm, telegraphed close, not a countdown or threat.
- **Nothing is destroyed at day's end.** The pond persists exactly as it was left — plants stay grown, fish remain in place.

## Carry-over rules
| Element | Behaviour across days |
|---|---|
| Plants | Persist permanently once placed; continue growing if immature |
| Fish | Persist permanently once placed; hunger resets each morning |
| Currency earned that day | Converts to spendable shop currency at night — this is the "cash out" beat, without any loss |
| Shop upgrades | Permanent, carry forward always |

## Prestige, reframed
Rather than a separate harsh reset layered on top, **each day *is* a light prestige cycle**: earn → cash in → upgrade → repeat, with the pond itself standing as visible long-term progress. This satisfies the "replayability via prestige" pillar without a second, harsher system for v1.

A bigger optional reset (empty the pond for a permanent multiplier + unlock new species) is a natural **post-v1 extension**, once there's enough accumulated progression to make resetting meaningful — not required to ship the first escalation phase.

## Pacing (re-tuned 2026-12-04 after playtest 2)

Days are 20 s (Bart's pick); "Longer days" adds 5 s per level (8 levels). Plants
grow in 6 s and fruit in 5 s, Zzz is hungry again 2 s after a meal, and the bubble
wand blows every 3 s. `python3 tools/pace_sim.py` (idealized: 4 s per fruit, 8 s in
the shop each night) reports bowl 26 / pond 25 / ocean 50 = 101 min. Meals to leave:
1000 / 8000 / 20000. Coins still pile up in the pond and ocean once everything is
maxed; more coin sinks are a known gap.

World 1 is now a rectangular aquarium on the beach (about 80% of the screen, whole
top open): `is_tank` in WorldData switches the geometry from ellipse to rectangle.

## Automation (step 11)

Bubble wand (400, one-time): by day, the ripe fruit nearest Zzz is blown into a
bubble every 3 s and floats over to be eaten (normal pay, never a trick shot).
Bigger bubbles (300 × 1.9 per level, 8 levels, shown once the wand is owned):
20% more often per level. At night bubbles pop. Flicking still pays trick bonuses,
so the wand keeps things ticking without replacing play.

## Explicitly deferred
- Full prestige/reset-for-multiplier system (post-v1)
- Multiple escalation phases beyond the first
- Automation beyond auto-feeder/auto-planter (e.g. full self-managing pond)
- Any punishing or fail-state mechanic (deliberately excluded from design, not just deferred)
- UI/UX visual polish — functional only for now
- Mobile/portrait considerations (tech stack already flags this as a later port)

## Open questions for next session
- Exact plant → fish → currency conversion values (candidate for the Java balance simulator)
- Number and variety of plant/fish tiers for the first escalation phase
- Shop structure: flat upgrade list vs. branching tree (reference game uses a branching tech tree)
