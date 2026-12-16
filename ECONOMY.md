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
- A peasant with no free slot is counted by `idle_peasants(seat)` and shown in the income
  line, so a surplus worker is visible instead of silently wasted.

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

Gold and silver costs of every unit are unchanged. Food is added on top. A shortage reports `Not enough food`.

**An empty granary costs one unit a minute.** If the store cannot feed everyone this
minute, food falls to 0 and one unit leaves. Peasants leave last. Among soldiers the
order is the same as for unpaid gold: higher silver cost first, then higher gold upkeep,
then higher gold price, so a 35 gold archer goes before a 15 gold militia. The loss is
one unit per minute no matter how many went unfed, so a player has time to build a farm
before the army melts away.

The income line forecasts that shortfall after this minute's harvest: it warns only when
the store plus what the farms will bring in cannot feed the mouths. Exact coverage shows
no warning and costs nobody.

## 6. Population

Unchanged. Peasants count 1 each. The keep gives 10. A house gives 6.

## 7. What workers cannot do

Peasants do **not** count toward the three-kingdom inner-ring ritual that drops Hell Keep's shield. They do **not** take a march order. The computer replaces a lost peasant before it spends gold on more buildings.

The computer also stops building siege gear during the 25-wave defence. A siege yard,
sappers and the four population slots reserved for them only make sense in the siege
mode, where Hell Keep has to be broken. In the defence they were dead weight: the
computer held a siege yard and kept 4 of its 16 population free while its army stopped
at 8 soldiers.

## 8. Unchanged

Wave timing, wave strength, damage, reach, map, terrain, victory and defeat, the 20-minute clock, the council, pacts and the traitor role are untouched.

## 9. Tests

`tests/economy_test.gd`, 45 checks: starting stocks, starting peasants, worker yields, food upkeep, farm food instead of gold, peasant and soldier food costs, blocked recruitment, peasants excluded from the shield ritual, peasants ignoring a march order, food surviving a save and load, an empty granary costing one soldier a minute while peasants stay, a working farm keeping the whole roster, a mixed roster leaving in silver then gold-upkeep then gold-price order, and the computer not building siege gear in the defence while still building it in the siege mode and holding four free slots for its sappers there.

`tests/economy_hud_test.gd`, 20 checks on the real scene: Gold, Silver, Food and count
`used / cap`; the income line reporting food in, eaten and idle peasants; the income
line turning red while food falls; the departure warning appearing only when the store
plus that minute's harvest falls short, and staying quiet on exact coverage; and the
recruit cards reading `25 food` and `15 gold 10 food` rather than `Free + 25 food`.

Whole project, Godot 4.7.2: rules 44, survival 37, UI 37, economy 45, economy HUD 20,
zero failures. Both economy suites exit non-zero when a check fails. Headless startup
prints `SIJING ready actors=20 structures=9`.
