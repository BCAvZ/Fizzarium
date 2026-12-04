"""Rough pacing model of a full Fizzarium run (python3 tools/pace_sim.py).

Plays an idealized player: plants the best unlocked seed in every spot, needs
HANDLE seconds per fruit (harvest + flick), and buys the cheapest upgrade each
night. Real players are slower, so aim the total a bit under the target time.
Keep the numbers in step with data/*.tres and GameState when tuning.
"""
DAY, NIGHT, HANDLE = 30, 8, 4.0  # NIGHT: time spent in the shop
GROW, FRUIT, FEED, START_SPOTS, START_COINS = 6, 5, 12, 2, 25
JUICY, FASTER = 1.15, 0.85  # per level, see GameState.feed_coins / grow_time
# id, base cost, cost growth, max level (repeatables scale with world cost_mult)
UPGRADES = [("more_spots", 30, 1.6, 5), ("longer_days", 25, 1.7, 8), ("faster_growth", 60, 1.8, 10),
            ("juicier_fruit", 80, 1.9, 10), ("seed_bubble_pod", 50, 1, 1),
            ("kick_boots", 90, 1, 1), ("seed_golden_coral", 150, 1, 1),
            ("shell_basket", 220, 1, 1), ("bubble_wand", 400, 1, 1),
            ("bubble_speed", 300, 1.9, 8)]
REQUIRES = {"bubble_speed": "bubble_wand"}
SEEDS = {"kelp": (5, 1.0, 1.0), "bubble": (4, 0.5, 0.6), "coral": (15, 2.0, 3.0)}
# name, meals_to_leave, value_mult, cost_mult, extra_spots, spot count
WORLDS = [("bowl", 1000, 1, 1, 0, 7), ("pond", 8000, 2, 3, 3, 10),
          ("ocean", 20000, 4, 9, 5, 12)]


def run():
    lv = {u[0]: 0 for u in UPGRADES}
    coins, t = START_COINS, 0
    for name, meals, vm, cm, extra, max_spots in WORLDS:
        growth, plants, days, start = 0, [], 0, t
        while growth < meals:
            days += 1
            spots = min(START_SPOTS + lv["more_spots"] + extra, max_spots)
            seed = ("coral" if lv["seed_golden_coral"] else
                    "bubble" if lv["seed_bubble_pod"] else "kelp")
            while len(plants) < spots and coins >= round(SEEDS[seed][0] * cm):
                coins -= round(SEEDS[seed][0] * cm)
                plants.append([seed, 0.0, 0.0])
            speed = FASTER ** lv["faster_growth"]
            handle = HANDLE * (0.6 if lv["kick_boots"] else 1) * (0.7 if lv["shell_basket"] else 1)
            budget = 0.0
            wand = 0.0
            for _ in range(DAY + 5 * lv["longer_days"]):
                budget += 1 / handle
                if lv["bubble_wand"]:
                    wand += 1 / (3 * 0.8 ** lv["bubble_speed"])
                for p in plants:
                    tm = SEEDS[p[0]][1] * speed
                    if p[1] < 1:
                        p[1] = min(1, p[1] + 1 / (GROW * tm))
                        continue
                    p[2] += 1 / (FRUIT * tm)
                    if p[2] >= 1 and (budget >= 1 or wand >= 1):
                        p[2] = 0
                        if wand >= 1:
                            wand -= 1
                        else:
                            budget -= 1
                        value = SEEDS[p[0]][2]
                        coins += round(FEED * JUICY ** lv["juicier_fruit"] * vm * value)
                        growth += value
            t += DAY + 5 * lv["longer_days"] + NIGHT
            while True:  # night shop: buy cheapest affordable
                opts = [(round(c * g ** lv[n] * (cm if m > 1 else 1)), n)
                        for n, c, g, m in UPGRADES
                        if lv[n] < m and (n not in REQUIRES or lv[REQUIRES[n]])]
                opts = [o for o in opts if o[0] <= coins]
                if not opts:
                    break
                cost, n = min(opts)
                coins -= cost
                lv[n] += 1
        print(f"{name}: {days} days, {(t - start) / 60:.0f} min, coins left {coins}")
    print(f"total {t / 60:.0f} min")


if __name__ == "__main__":
    run()
