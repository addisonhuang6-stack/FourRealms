# Economy and workers

Shared rule sheet so every agent builds the same game. Numbers live in `scripts/catalog.gd`.

## 1. Resources

**Gold, Silver and Food are the three stocks.** They are the only numbers in the top bar that a player is meant to manage.

- **Population** is capacity, not a resource. It shows as `used / cap`.
- **Ore** is mine cargo. A silver mine produces it and a cart turns it into silver. It appears in the income line, never as a fourth counter.

| Resource | Where it comes from | What it pays for |
|---|---|---|
| Gold | Keep, gold mine, market | Buildings, soldiers, gold upkeep |
| Silver | Silver mine → ore → cart → silver | Silver-damage siege units |
| Food | Farms, with extra from peasants | Every peasant, every soldier, and one food a minute per living person |

Starting stocks: **200 gold, 20 silver, 150 food**.

## 2. The peasant

| Property | Value |
|---|---|
| Cost | **25 food**, no gold |
| Population | 1 |
| Gold upkeep | 0 |
| Food eaten | 1 a minute |
| Health | 40 |
| Damage | 0, it never fights |
| Trained at | Keep |
| Starting workforce | **2 per kingdom** |

Peasants are workers, tagged `worker`. They do not march with All March. They spawn behind the keep, off the road.

## 3. How work is assigned

- Automatic. No worker UI in this version.
- Each farm, gold mine and silver mine has **2 worker slots**.
- A peasant takes the nearest own resource building that still has a free slot.
- A peasant with no free slot produces nothing.
- One function decides the work: `worker_slots(seat)`. The payout and every preview call it.

## 4. Yields per minute

| Source | Base | Each worker adds |
|---|---|---|
| Farm | **12 food** | +6 food |
| Gold mine | 18 gold (Arab 22) | +6 gold |
| Silver mine | 4 ore | +2 ore |
| Keep | 30 gold (Byzantine 40) | — |
| Market | 8 gold | — |

A farm with two peasants therefore grows **24 food a minute**. Farms no longer pay gold.

## 5. Food costs

| Unit | Food to raise | Food eaten each minute |
|---|---|---|
| Peasant | 25 | 1 |
| Every soldier | 10 | 1 |
| Hell units | 0 | 0 |

Gold and silver costs of every unit are unchanged. Food is added on top. A shortage reports `Not enough food`. If the table cannot feed everyone this minute, food falls to 0 and nobody deserts for hunger.

## 6. Population

Unchanged. Peasants count 1 each. The keep gives 10. A house gives 6.

## 7. What workers cannot do

Peasants do **not** count toward the three-kingdom inner-ring ritual that drops Hell Keep's shield. They do **not** take a march order. The computer replaces a lost peasant before it spends gold on more buildings.

## 8. Unchanged

Wave timing, wave strength, damage, reach, map, terrain, victory and defeat, the 20-minute clock, the council, pacts and the traitor role are untouched.

## 9. Tests

`tests/economy_test.gd` checks starting stocks, starting peasants, worker yields, food upkeep, farm food instead of gold, peasant and soldier food costs, blocked recruitment, peasants excluded from the shield ritual, peasants ignoring a march order, and food surviving a save and load.
