extends RefCounted
## Date-based daily contracts: twenty templates per lane, no finite queue.
const LANES := ["PURSUIT", "HANDLING", "COLLECTION"]
const MAX_STATS := ["best_score", "max_combo", "power_variety"]
const STEPS := [7, 9, 3] # Each is coprime to 20: no template repeats within 20 days.
const OFFSETS := [5, 11, 17]
const LABELS := {"takedowns": "Takedowns", "near_misses": "Close calls", "clean_exits": "Clean exits", "score": "Points earned", "coins": "Coins collected", "pickups": "Power-ups collected", "caches": "Coin Caches", "nitro_takedowns": "Nitro takedowns", "shield_saves": "Shield saves", "spike_takedowns": "Spike takedowns", "shockwave_takedowns": "Shockwave takedowns", "magnet_coins": "Coins with magnet", "shield_pickups": "Shields collected", "nitro_pickups": "Nitros collected", "spikes_pickups": "Spike pickups", "shockwave_pickups": "Shockwaves collected", "magnet_pickups": "Magnets collected", "best_score": "Best single-run score", "max_combo": "Highest multiplier", "power_variety": "Different powers in one run", "clean_runs": "600+ point runs / no damage"}
const OFFERS := [
 [
  {
   "title": "INTERCEPTOR HUNTER",
   "goals": {
    "takedowns": 5
   },
   "reward": 75
  },
  {
   "title": "POINT BREAK",
   "goals": {
    "score": 2200
   },
   "reward": 75
  },
  {
   "title": "CUT THEM OFF",
   "goals": {
    "takedowns": 3,
    "near_misses": 3
   },
   "reward": 100
  },
  {
   "title": "NITRO PAYBACK",
   "goals": {
    "nitro_takedowns": 2
   },
   "reward": 100
  },
  {
   "title": "TRAP MASTER",
   "goals": {
    "spike_takedowns": 2
   },
   "reward": 100
  },
  {
   "title": "BLAST ZONE",
   "goals": {
    "shockwave_takedowns": 2
   },
   "reward": 100
  },
  {
   "title": "SECOND CHANCES",
   "goals": {
    "shield_saves": 3
   },
   "reward": 75
  },
  {
   "title": "CLEAN GETAWAY",
   "goals": {
    "score": 1500,
    "takedowns": 4
   },
   "reward": 100
  },
  {
   "title": "CHAIN REACTION",
   "goals": {
    "takedowns": 4,
    "max_combo": 4
   },
   "reward": 100
  },
  {
   "title": "TWO WAYS OUT",
   "goals": {
    "spike_takedowns": 1,
    "nitro_takedowns": 1
   },
   "reward": 100
  },
  {
   "title": "PUSH BACK",
   "goals": {
    "shockwave_takedowns": 1,
    "takedowns": 4
   },
   "reward": 100
  },
  {
   "title": "ARMOURED STRIKE",
   "goals": {
    "shield_saves": 2,
    "takedowns": 3
   },
   "reward": 100
  },
  {
   "title": "FULL CHAIN",
   "goals": {
    "score": 1800,
    "max_combo": 5
   },
   "reward": 100
  },
  {
   "title": "DANGER ZONE",
   "goals": {
    "takedowns": 5,
    "near_misses": 4
   },
   "reward": 100
  },
  {
   "title": "PERSONAL CHALLENGE",
   "goals": {
    "best_score": 1400
   },
   "reward": 100
  },
  {
   "title": "UNTOUCHED",
   "goals": {
    "clean_runs": 2
   },
   "reward": 100
  },
  {
   "title": "NITRO SCORE",
   "goals": {
    "nitro_takedowns": 1,
    "score": 2000
   },
   "reward": 100
  },
  {
   "title": "SPIKE SCORE",
   "goals": {
    "spike_takedowns": 1,
    "score": 2000
   },
   "reward": 100
  },
  {
   "title": "SHOCK SCORE",
   "goals": {
    "shockwave_takedowns": 1,
    "score": 2000
   },
   "reward": 100
  },
  {
   "title": "FLEET BREAKER",
   "goals": {
    "takedowns": 7
   },
   "reward": 100
  }
 ],
 [
  {
   "title": "SLIDE AND STRIKE",
   "goals": {
    "clean_exits": 8,
    "takedowns": 2
   },
   "reward": 100
  },
  {
   "title": "CLOSE QUARTERS",
   "goals": {
    "near_misses": 6
   },
   "reward": 75
  },
  {
   "title": "FIND YOUR RHYTHM",
   "goals": {
    "clean_exits": 6,
    "near_misses": 3
   },
   "reward": 100
  },
  {
   "title": "SCORE AND SLIDE",
   "goals": {
    "best_score": 1200,
    "clean_exits": 5
   },
   "reward": 100
  },
  {
   "title": "CLEAN LINES",
   "goals": {
    "clean_runs": 1,
    "near_misses": 3
   },
   "reward": 100
  },
  {
   "title": "ON THE EDGE",
   "goals": {
    "max_combo": 5,
    "near_misses": 4
   },
   "reward": 100
  },
  {
   "title": "SAFE EXIT",
   "goals": {
    "clean_exits": 5,
    "shield_saves": 2
   },
   "reward": 100
  },
  {
   "title": "LATE TRAP",
   "goals": {
    "near_misses": 4,
    "spike_takedowns": 1
   },
   "reward": 100
  },
  {
   "title": "BOOST AND BAIT",
   "goals": {
    "clean_exits": 6,
    "nitro_takedowns": 1
   },
   "reward": 100
  },
  {
   "title": "BLAST PAST",
   "goals": {
    "near_misses": 4,
    "shockwave_takedowns": 1
   },
   "reward": 100
  },
  {
   "title": "PRECISION RUN",
   "goals": {
    "best_score": 1400,
    "near_misses": 3
   },
   "reward": 100
  },
  {
   "title": "SLIDE SESSION",
   "goals": {
    "clean_exits": 7,
    "score": 1800
   },
   "reward": 100
  },
  {
   "title": "COIN LINE",
   "goals": {
    "near_misses": 5,
    "coins": 25
   },
   "reward": 75
  },
  {
   "title": "CLEAN PERSONAL BEST",
   "goals": {
    "clean_runs": 1,
    "best_score": 1500
   },
   "reward": 100
  },
  {
   "title": "CLOSE SAVE",
   "goals": {
    "near_misses": 5,
    "shield_saves": 1
   },
   "reward": 100
  },
  {
   "title": "MAGNETIC SLIDE",
   "goals": {
    "clean_exits": 7,
    "magnet_coins": 15
   },
   "reward": 100
  },
  {
   "title": "LINK YOUR EXITS",
   "goals": {
    "max_combo": 4,
    "clean_exits": 6
   },
   "reward": 100
  },
  {
   "title": "ADAPT AND ESCAPE",
   "goals": {
    "near_misses": 5,
    "power_variety": 4
   },
   "reward": 100
  },
  {
   "title": "POWER SLIDES",
   "goals": {
    "clean_exits": 5,
    "pickups": 6
   },
   "reward": 75
  },
  {
   "title": "NEEDLEWORK",
   "goals": {
    "near_misses": 7,
    "takedowns": 3
   },
   "reward": 100
  }
 ],
 [
  {
   "title": "POCKET CHANGE",
   "goals": {
    "coins": 50
   },
   "reward": 75
  },
  {
   "title": "POWER RUN",
   "goals": {
    "pickups": 8
   },
   "reward": 75
  },
  {
   "title": "CACHE HUNTER",
   "goals": {
    "caches": 4
   },
   "reward": 75
  },
  {
   "title": "MAGNETIC SWEEP",
   "goals": {
    "magnet_coins": 25
   },
   "reward": 75
  },
  {
   "title": "TRY EVERYTHING",
   "goals": {
    "power_variety": 5,
    "coins": 30
   },
   "reward": 100
  },
  {
   "title": "PAID PURSUIT",
   "goals": {
    "coins": 35,
    "takedowns": 3
   },
   "reward": 100
  },
  {
   "title": "FULLY CHARGED",
   "goals": {
    "pickups": 6,
    "score": 1800
   },
   "reward": 100
  },
  {
   "title": "DOUBLE COLLECTION",
   "goals": {
    "caches": 3,
    "magnet_coins": 15
   },
   "reward": 100
  },
  {
   "title": "SHIELD SUPPLY",
   "goals": {
    "shield_pickups": 3,
    "coins": 25
   },
   "reward": 75
  },
  {
   "title": "NITRO SUPPLY",
   "goals": {
    "nitro_pickups": 3,
    "coins": 25
   },
   "reward": 75
  },
  {
   "title": "TRAP SUPPLY",
   "goals": {
    "spikes_pickups": 2,
    "pickups": 5
   },
   "reward": 75
  },
  {
   "title": "SHOCK SUPPLY",
   "goals": {
    "shockwave_pickups": 2,
    "coins": 25
   },
   "reward": 75
  },
  {
   "title": "STRONG ATTRACTION",
   "goals": {
    "magnet_pickups": 3,
    "magnet_coins": 20
   },
   "reward": 100
  },
  {
   "title": "CACHE AND SLIDE",
   "goals": {
    "caches": 3,
    "clean_exits": 4
   },
   "reward": 75
  },
  {
   "title": "RISKY RICHES",
   "goals": {
    "coins": 40,
    "near_misses": 4
   },
   "reward": 100
  },
  {
   "title": "GOLDEN CHAIN",
   "goals": {
    "coins": 30,
    "max_combo": 4
   },
   "reward": 100
  },
  {
   "title": "CLEAN COLLECTION",
   "goals": {
    "pickups": 6,
    "clean_runs": 1
   },
   "reward": 100
  },
  {
   "title": "MIXED LOADOUT",
   "goals": {
    "power_variety": 5,
    "score": 1500
   },
   "reward": 100
  },
  {
   "title": "BUNDLE RUN",
   "goals": {
    "caches": 4,
    "pickups": 7
   },
   "reward": 100
  },
  {
   "title": "COIN SWEEP",
   "goals": {
    "coins": 60
   },
   "reward": 100
  }
 ]
]
const LEGACY_OFFERS := [[{"goals": {"takedowns": 1}, "reward": 50}, {"goals": {"takedowns": 3}, "reward": 75}, {"goals": {"takedowns": 2, "near_misses": 2}, "reward": 100}, {"goals": {"score": 750}, "reward": 75}, {"goals": {"nitro_takedowns": 1}, "reward": 100}], [{"goals": {"clean_exits": 3, "takedowns": 1}, "reward": 50}, {"goals": {"near_misses": 3}, "reward": 75}, {"goals": {"clean_exits": 5, "near_misses": 2}, "reward": 100}, {"goals": {"score": 500, "clean_exits": 3}, "reward": 75}, {"goals": {"near_misses": 5}, "reward": 100}], [{"goals": {"coins": 15}, "reward": 50}, {"goals": {"pickups": 3}, "reward": 50}, {"goals": {"caches": 2}, "reward": 50}, {"goals": {"coins": 30}, "reward": 75}, {"goals": {"pickups": 4, "score": 500}, "reward": 100}]]

static func today() -> int:
    return int(Time.get_unix_time_from_datetime_string(Time.get_date_string_from_system(false) + "T00:00:00") / 86400)

static func for_day(day: int) -> Array:
    var result: Array = []
    for i in 3: result.append({"sequence": day * 3 + i, "progress": {}, "claimed": false})
    return result

static func clean(raw: Variant) -> Array:
    var slots: Array = []
    for i in 3:
        var value: Variant = raw[i] if raw is Array and raw.size() > i and raw[i] is Dictionary else {}
        var stats := {}
        var saved: Variant = value.get("progress", {})
        if saved is Dictionary:
            for key in LABELS:
                var amount := clampi(int(saved.get(key, 0)), 0, 100000000)
                if amount > 0: stats[key] = amount
        var state := {"sequence": clampi(int(value.get("sequence", 0)), 0, 100000000), "progress": stats, "claimed": false}
        state.claimed = bool(value.get("claimed", false)) and complete(i, state)
        slots.append(state)
    return slots

static func offer(slot: int, state: Dictionary) -> Dictionary:
    var day := floori(float(state.sequence) / 3)
    var index: int = posmod(day * STEPS[slot] + OFFSETS[slot], OFFERS[slot].size())
    var entry: Dictionary = OFFERS[slot][index].duplicate(true)
    var rng := RandomNumberGenerator.new()
    rng.seed = day * 104729 + slot * 15485863
    var tier := rng.randi_range(0, 2)
    for key in entry.goals:
        var target: int = entry.goals[key]
        if target >= 5 and key not in ["max_combo", "power_variety"]:
            entry.goals[key] = ceili(target * (1.0 + tier * 0.1))
    if slot == 2:
        for key in entry.goals:
            entry.goals[key] = maxi(1, ceili(entry.goals[key] * 0.5))
    entry["template"] = index
    return entry

static func fraction(slot: int, state: Dictionary) -> float:
    var goals: Dictionary = offer(slot, state).goals
    var value := 0.0
    for key in goals: value += clampf(float(state.progress.get(key, 0)) / goals[key], 0, 1)
    return value / goals.size()

static func complete(slot: int, state: Dictionary) -> bool:
    for key in offer(slot, state).goals:
        if int(state.progress.get(key, 0)) < int(offer(slot, state).goals[key]): return false
    return true

static func add(slot: int, state: Dictionary, stats: Dictionary) -> bool:
    if bool(state.get("claimed", false)) or complete(slot, state): return false
    for key in offer(slot, state).goals:
        var amount := maxi(0, int(stats.get(key, 0)))
        if amount > 0:
            var previous := int(state.progress.get(key, 0))
            state.progress[key] = mini(int(offer(slot, state).goals[key]), maxi(previous, amount) if key in MAX_STATS else previous + amount)
    return complete(slot, state)

static func pending_credits(slots: Array) -> int:
    var total := 0
    for i in 3:
        if not bool(slots[i].get("claimed", false)) and complete(i, slots[i]): total += int(offer(i, slots[i]).reward)
    return total

static func legacy_credits(raw: Variant) -> int:
    var total := 0
    if not raw is Array: return total
    for i in mini(3, raw.size()):
        if not raw[i] is Dictionary: continue
        var entry: Dictionary = LEGACY_OFFERS[i][posmod(int(raw[i].get("sequence", 0)), 5)]
        var stats: Variant = raw[i].get("progress", {})
        if not stats is Dictionary: continue
        var finished := true
        for key in entry.goals:
            if int(stats.get(key, 0)) < int(entry.goals[key]): finished = false
        if finished: total += int(entry.reward)
    return total
