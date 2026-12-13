# Economy and workers — agreed rules (v1 draft)

Shared rule sheet so every agent builds the same game. Numbers are in `scripts/catalog.gd`.
Anything marked **open** still needs the producer's decision.

## 1. Resources

**Gold, Silver and Food are the three primary resource counters.** They are the only
numbers in the top bar that a player is meant to manage.

- **Population** is capacity, not a resource. It shows as `used / cap`.
- **Ore** is internal cargo. A silver mine produces it and a cart converts it into silver.
  It appears in the income line as a mining detail, never as a fourth counter.

| Resource | Where it comes from | What it pays for |
|---|---|---|
| Gold | Keep, gold mine, market | Buildings, soldiers, upkeep |
| Silver | Silver mine → ore → cart → silver | Silver-damage siege units |
| Food | Farms, worked by peasants | Every peasant and every soldier |

Starting stocks: **200 gold, 20 silver, 150 food**.

## 2. The peasant

| Property | Value |
|---|---|
| Cost | **25 food**, no gold |
| Population | 1 |
| Gold upkeep | 0 |
| Health | 40 |
| Damage | 0, it never fights |
| Speed | 0.55 |
| Trained at | Keep |
| Starting workforce | **2 per kingdom** |

Peasants are workers, not soldiers. They are tagged `worker`.

## 3. How work is assigned

- Automatic. No manual assignment, no worker UI in v1.
- Each farm, gold mine and silver mine has **2 worker slots**.
- A peasant takes the nearest own resource building that still has a free slot.
- A peasant with no free slot produces nothing.
- Assignment is recomputed on demand, so it needs no save data.
- **One function decides the work:** `worker_slots(seat)`. The payout and every income
  preview both call it, so the number on screen is the number the farm actually pays.
  A peasant with no free slot adds nothing to either.

**Open:** whether assignment should require the peasant to physically stand at the
building. v1 ignores distance, which is easy to reason about but lets a peasant work from
anywhere. Positional work is the natural next step.

## 4. Yields per minute

| Source | Base | Each worker adds |
|---|---|---|
| Farm | **12 food** | +6 food |
| Gold mine | 18 gold (Arab 22) | +6 gold |
| Silver mine | 4 ore | +2 ore |
| Keep | 30 gold (Byzantine 40) | — |
| Market | 8 gold | — |

A farm with two peasants therefore feeds **24 food a minute**.
Farms no longer pay gold. That is the main deliberate change to the old economy.

## 5. Food costs

| Unit | Food |
|---|---|
| Peasant | 25 |
| Every soldier | 10 |
| Hell units | 0 |

Gold and silver costs of every unit are **unchanged**. Food is added on top, it does not
replace anything. A shortage reports `Not enough food`.

## 6. Population

Unchanged. Peasants count 1 population each, the keep gives 10, a house gives 6.

## 7. What workers cannot do

Peasants do **not** count toward the three-kingdom inner-ring ritual that drops Hell
Keep's shield. Only non-worker units count. Without this rule three kingdoms could park
peasants in the courtyard and switch the shield off for free.

## 8. Unchanged

Wave timing, wave strength, damage values, reach, map, terrain, victory and defeat, the
doom clock, the council, pacts and the traitor role are all untouched.

## 9. Measured behaviour

Isolated run, all four kingdoms on computer control, 1,500 ticks.

| Mode | Result |
|---|---|
| 25-wave defence | keep falls at tick 1,152, `hell` wins |
| Traitor siege | dooms at tick 1,500 as before |

Two problems the numbers expose, both **open**:

1. **Food has no sink.** Long games stockpile 800–900 food because nothing consumes it
   between training. A per-minute food upkeep, or a food cap, would fix it.
2. **Peasants die to waves and are not replaced fast enough.** In the defence run all four
   kingdoms reach zero peasants and zero soldiers by around tick 961, while holding 40 food
   and plenty of gold. The computer does not recover its workforce.

## 10. Tests

`tests/economy_test.gd`, 25 checks: starting stocks, starting peasants, worker yields,
farm switching from gold to food, peasant and soldier food costs, blocked recruitment,
peasants excluded from the shield ritual, and food surviving a save and load. The three
that guard this agreement:

- the food preview equals the food a farm actually paid
- the ore preview equals the ore a mine actually produced
- a peasant with no free slot changes neither number

Whole project, Godot 4.7.2, isolated copy: rules 44, survival 37, UI 37, economy 25, all
zero failures; headless startup `SIJING ready actors=20 structures=9`.
