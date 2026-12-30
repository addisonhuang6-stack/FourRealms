# Economy and workers

Survival pays gold, food and ore every 5 seconds. The amount scales with current staffing. Wages and meals are still due every 60 seconds. The top bar previews the next gross payment and the right panel shows the net rate after upkeep.

## 1. Resources

**Gold, Silver and Food are the three stocks.** They are the only numbers in the top bar that a player is meant to manage.

- **Population** is capacity, not a resource. It shows as `used / cap`.
- **Ore** is mine cargo. A silver mine produces it and a cart turns it into silver. It appears in the income line, never as a fourth counter.

| Resource | Where it comes from | What it pays for |
|---|---|---|
| Gold | Keep, gold mine, market | Buildings, soldiers, gold upkeep |
| Silver | Silver mine → ore → cart → silver | Wardens, Silver Guards, special units and silver mines |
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

Peasants are workers, tagged `worker`. They do not march with All March. The two starting workers in survival spawn near the farm.

## 3. How work is assigned

- Select workers with **I**, **Shift + I**, a click or a selection box. Right-click a building or site to reserve a post. Right-click empty ground to wait. **A** restores automatic work.
- Each farm, gold mine and silver mine has two worker slots. In survival, walls, gates and corners take up to two builders. Other sites take four. One to four builders produce 1×, 1.7×, 2.2× and 2.5× progress while present. Repairs take no workers. Extra builders return to automatic work after a plot opens.
- Free villagers prefer construction and then fill reachable resource jobs. They keep their current gathering assignment when possible. If every available gatherer is manually assigned, one can help build and then return to the reserved post.
- The building panel shows current and incoming workers. **+ Worker** prefers idle hands, then transfers an automatic gatherer. **− Worker** releases one worker to wait nearby.
- A building starts paying its base yield once finished. The numbers in the HUD and each settlement count only live, present workers. The bonus is based on staffing at settlement time. Time spent walking does not generate a separate payment.
- A silver mine supplies ore. When ore is ready, a cart leaves on the next ten-second mark after the harvest. Travel takes six seconds. Arab carts save two seconds, and a surviving kingdom of the same culture saves another two. Persian carts deliver one silver per ore. Other kingdoms convert 70% and carry fractional silver into the next delivery.

## 4. Yields per minute

| Source | Base | Each worker adds |
|---|---|---|
| Farm | **36 food** | +18 food |
| Gold mine | 54 gold (Arab 66) | +18 gold |
| Silver mine | 12 ore | +6 ore |
| Keep | 90 gold (Byzantine 120) | — |
| Market | 24 gold | — |

With two workers a farm produces **6 food every five seconds**, or 72 per minute. A standard keep alternates 7 and 8 gold. Each resource carries its fraction into the next payment, including across saves.

The first completed Storehouse grants Wheelbarrow and Heavy Plow. They add 6 food per farmhand, 6 gold per gold miner and 18 food per farm each minute. The first completed Market grants Horse Collar, adding 12 food per farm per minute.

Legacy siege uses one third of these production rates, a 60-second harvest and a 40-second cart schedule.

## 5. Food costs

| Unit | Food to raise | Food eaten each minute |
|---|---|---|
| Peasant | 25 | 1 |
| Every soldier | 10 | 1 |
| Hell units | 0 | 0 |

Gold and silver costs of every unit are unchanged. Food is added on top. A shortage reports `Not enough food`. If the table cannot feed everyone this minute, food falls to 0 and nobody deserts for hunger.

## 6. Population

Peasants count 1 each. The keep gives 10. A completed house gives 6, or 8 for Sengoku. District halls and markets add no slots.

## 7. What workers cannot do

Peasants do **not** count toward the three-kingdom inner-ring ritual that drops Hell Keep's shield. They do **not** take a march order. The computer replaces a lost peasant before it spends gold on more buildings.

## 8. Tests for assignments

`tests/workforce_test.gd` checks manual orders, capacity, routes, construction, destroyed plots, income, save restoration, recruitment and return to formation.

## 9. Tests

`tests/economy_test.gd` checks starting stocks, starting peasants, worker yields, food upkeep, farm food instead of gold, peasant and soldier food costs, blocked recruitment, peasants excluded from the shield ritual, peasants ignoring a march order, and food surviving a save and load.

## War Council bonuses in survival

Full shifts adds 12 gold or food per minute per worker present at a gold mine or farm. Guilds raises market income from 24 to 60 gold per minute without increasing population capacity. Caravan guards grants 15 gold per successful silver delivery. Contracts cost 45 gold and 20 food for two troops, dropping to 30 gold and 20 food with Caravan guards. Hires still need two population slots and their normal upkeep.

Sengoku houses provide eight slots each. Surviving defenses show a green hammer and recover 8 HP/s for free after eight seconds without damage. Masons raises this to 16 HP/s. No workers leave construction or resource production to perform repairs.

Use **K** to start rapid repairs on a completed building. A gold hammer marks this mode, which replaces automatic recovery and works under fire. Each second restores up to 20 HP and costs 2 gold. The job stops when the building is fully repaired, funds run out or you click the building again in repair mode.

The checks in `tests/commands_test.gd` cover the first five-second payment, income across a save, fractional silver, repairs and sale refunds.
