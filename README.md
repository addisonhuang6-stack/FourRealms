# Four Realms: Hell Gate

An angled 2.5D real-time defense game, made with Godot 4.7.2.

## Interactive tutorials

Choose **Tutorial · 新手教學** on the title screen. Start any lesson in Traditional Chinese or switch to English with **EN**. Gold outlines mark the next action. **Locate** recenters the camera or opens the relevant panel. The sight map pauses time. Follow the instructions inside Diplomacy and close it with **Esc** to let replies and deliveries arrive.

- **Defend the gate** teaches worker assignment, harvests, mines, housing, arrow towers, archers and formation orders. Seven attackers approach the east gate once the archers arrive.
- **Traitor** starts during wave 20. Read an aid request with full vision, bluff, understate the wave, move the clearance slider to 80% and redirect the first wave-21 formation.
- **Caravans** covers offering a trade, locating a wagon, dispatching an escort and collecting cargo. **Skip journey** advances the carts along their actual routes.
- **Diplomacy** covers requesting food assistance, exchanging tower vision and voting on the wave-20 defense plan.

Lessons use a fixed Frankish town on seed 3, scripted situations and no regular waves or upkeep. Use the lesson menu to restart or switch lessons. Practice does not write or load campaign saves. A normal **New Game** restores the full rules.

## Start

Unzip the game. In Godot Project Manager choose **Import**, select the unpacked `four-realms/project.godot`, and press **F5**. Select **New Game**, then choose your role, kingdom, map seed and speed. **How to Play** explains the opening. The default is 1.5×. Survival has no time limit. The wave clock shows elapsed game time. You can switch between 1×, 1.5×, 2× and 4× during a match.

Leave **Map seed** blank for a fresh random map. Enter a number from 0 through 999999 to reproduce a map from this version. The pause menu and results show the actual seed. Restarting or choosing **Play Again** retains it. Loading a saved game preserves its original terrain.

Use **Menu → Restart Match → Restart Now** for a fresh start with the same settings. **Play Again** also restarts directly from the result. Choose **Main Menu** to switch kingdoms. Restarting leaves the last F5 save intact. **Continue Last Save** loads it paused.

**Shift + M** or **Sight map** above the minimap pauses play for a tactical view. The green outline marks current sight. Grey terrain is remembered and dark tiles are unexplored. The four kingdom buttons change sectors without granting vision. Click a point to move the camera there, right-click to switch between a 40×40 sector and the world, or press **Esc** to leave the camera alone. Closing the map restores the previous pause state. The traitor has full vision.

**Ask for aid**, **Share sight** and **Trade** open the corresponding screen directly. Pick a kingdom, choose a location, tower or exchange, then send the offer. Close the map to let time advance. Press **Shift + M** for your **Inbox** and the **Wave 20 vote**. Three votes pass a plan. [四國外交與內鬼指南](DIPLOMACY.md)

**Troops (E)** includes all land units and workers. **Shift + W** filters ranged troops and **R** filters cavalry and siege units. **Town → Building upgrades** and **V** both open the technology tree.

The battlefield opens with the resource strip, wave clock, command tabs and minimap. Click a tab to open its orders. Click it again to close it. **More** contains the town overview, worker, repair and sell commands, camera shortcuts and the optional event log. Select a unit or building to show its actions along the bottom.

## Technology through construction

Press **V** to see costs, building progress and the next unlock. Click an available card to place a building. Completion grants each bonus once. There is no research charge or second timer. A demolished facility keeps its technology but cannot produce troops until rebuilt.

| Tier | Finish | Unlocks |
|---|---|---|
| 1 | Barracks | Spearmen, kingdom infantry and the Smithy. Melee infantry hit harder and infantry move faster. |
| 2 | Smithy | Silver Guards at the Barracks and the Storehouse. Stronger melee weapons, 20% more building HP and faster construction. |
| 3 | Storehouse | Siege Yard, stronger towers, faster workers and improved harvests. |
| 4 | Siege Yard | Sappers and the Persian Ballista on R. Ranged troops gain 1 damage and 0.5 range. |

The Archery Range, Stable and Market are independent. Build them in any order for advanced archers, cavalry or farm bonuses. The War Council on **C** still handles strategy choices separately. Older saves retain completed upgrades and credit an already paid study on load.

### City walls

**Field Atlas → Fortifications** lets you compare walls, corners and gates for all three cultures. Use the tier buttons to switch designs. **Rotate** previews all eight gate directions. These controls preview the artwork without changing the match.

| Tier | Appearance | Wall HP | Gate HP |
|---|---|---:|---:|
| Opening | Pointed palisade | 650 | 800 |
| 1 · Barracks | Timber parapet on a stone footing | 715 | 880 |
| 2 · Smithy | Stone rampart | 858 | 1,056 |
| 3 · Storehouse | Buttressed bastion with arrow slits | 936 | 1,152 |
| 4 · Siege Yard | Covered fighting gallery | 1,053 | 1,296 |

These values include Masonry from tier 2 onward. Ming and War Council bonuses apply separately. Each kingdom upgrades its own existing walls, corners and gates when the facility is completed. Existing damage is preserved as a fraction of maximum health. New construction and districts use the current tier. Every piece still occupies one tile.

## Your first orders

- Press **E** and choose **Archer** at the top, or press **Shift + W** to compare ranged units. All six kingdoms can train a basic archer from the keep for 35 gold, 10 food and one population slot. The Archery Range unlocks additional ranged options. Ming retains its separate crossbowman.
- The keep supplies 10 slots. Every finished **House** adds 6, or 8 for Sengoku. Press **Q** to place one. Neither the market nor the district hall supplies housing.
- Foundations, frames and rafters mark construction progress on the final footprint. One to four workers build at 1×, 1.7×, 2.2× and 2.5× speed. Walls, corners and gates take two builders at most. Select the site to check its active crew.
- Select a squad to see its routes. The map draws up to three full paths plus destination markers. Melee troops take the front rank. **G** widens active defense. Focused attacks roll up into one readout with health lost and number of strikes. Each attacker has an independent cooldown.

## Combat rhythm and court interface

Combat and movement resolve in tenths of a game second. The wave timer, construction, burn effects, healing and income keep their original clocks. Each weapon takes 0.1 to 0.3 seconds to wind up. This time is part of its normal cycle. A soldier checks reach again on contact. Retreating behind a wall or stepping out of range spoils a swing. Hits on a shared target resolve independently. Ranged damage resolves at release and the projectile shows its path. Saves retain pending strikes.

Ground troops occupy circles measured in tiles. A militia soldier has a radius of 0.21, an Iron Ram 0.41 and a Tidelord 0.49. Flyers and ships use separate collision layers. A melee hit requires the two body radii plus the weapon's reach. Against a structure, measure to its nearest exposed face. A shield blocks 45% of every fourth eligible frontal blow. Other ground fighters brace against 22% of every sixth. Rear attacks bypass the guard. Workers and carts cannot fight.

| Unit | Seconds between attacks |
|---|---:|
| Samurai | 0.5 |
| Militia | 0.6 |
| Light cavalry | 0.7 |
| Spearman | 0.9 |
| Archer | 1.1 |
| Warden | 1.4 |
| Ming crossbowman | 1.6 |
| Iron Ram | 1.9 |
| Ballista in siege mode | 2.2 |

Select a soldier to see the time until the next strike. A group shows how many weapons are ready. After a focused kill, the next queued move starts on the following movement sample, even while the weapon is recovering.

Recruitment cards include technology bonuses in attack and range. Hover to see sustained damage per second before situational bonuses. The field atlas lists base intervals. Shock Troops reduces eligible melee and cavalry intervals by 20%, rounded to tenths. Watch Rotation changes the tower interval from 3 to 2 seconds.

The six courts have distinct rooflines, panel joinery, portrait frames and dispatch bindings. Hover over the kingdom heading to see its special rules. The field sprites use individual scales for the Hell army and a shared scale for human infantry. Militia and Embers both stand about 30 world pixels tall. Long spears and banners extend above the helmets of foot soldiers.

## The walled start

Start a new survival match to get the 14×14 town. Existing saves keep their buildings. Each town has six staffed **Arrow Towers**. Four cover the corners and two guard the entrances. Towers shoot automatically, including at flying enemies. Each arrow deals 7 damage every 3 seconds within 4.5 tiles before upgrades. Select a tower to see its range and reload time. Press **W** and choose **Arrow Tower** to build another for 60 gold.

- **Gates** open to friendly troops and block ground invaders. Select a gate or place a new one. Click a compass arrow or press **,** and **.** to turn it in 45° steps. Facing changes the artwork. A gate occupies one walkable tile in any orientation.
- **Expansion** unlocks on wave 5. Press **Q** and choose **District Hall** for 240 gold. Pick an explored center with 9×9 clear land and a route for workers. The hall occupies 2×2 tiles. Build houses inside the new perimeter for more population. Its perimeter includes two gates and two arrow towers. A shared gate can line up with an existing entrance. Trees and stones are decorative and yield to construction.
- Select a structure and click **Dismantle** or press **Delete** or **Backspace**. Confirm within four seconds to accept the displayed refund. The keep is permanent. Wait eight seconds after taking damage. Preserve enough housing for everyone. Purchased buildings return half their gold cost multiplied by remaining health. Starting buildings and included walls and towers return zero. Removing a district hall clears the defenses that came with it. Independently placed buildings stay.
- **Reading units** starts with their equipment. Look for the straw hat and basket on a worker, the green hood and short bow on an archer, the purple cloak and longbow on a warden, and the horizontal weapon on a Ming crossbowman.
- **Income meters** show the next gold and food settlement and the current silver stage. Silver passes through mining, waiting for a cart and delivery. The thin bar above each completed farm or mine shows time to harvest. The population meter shows occupied housing.
- **Survival income** arrives every 5 seconds. Gross production is three times the legacy rate. A staffed farm with two peasants produces 72 food per minute before upgrades. Upkeep is still paid once a minute. Silver carts depart every 10 seconds when ore is ready, then take 2–6 seconds to arrive.

## Reading the battlefield

One main mountain range and three secondary ranges shape the land. Six lakes of different sizes link the rivers that descend from the mountains to five coastal outlets. Two streams share an outlet after a confluence. Ground armies travel around the ranges. No road builder or route repair can cut through them. Snow and exposed rock mark the high ground on both the battlefield and minimap.

Scroll all the way out to see the entire map within the limits of your current visibility. Press **H** to return home.

Open **Field Atlas** from the start or pause menu. Select **Units** to compare the silhouettes, training sites and base stats of all 20 human units. Browse the 18 building types in all three cultures, two Hell fortifications and three road pieces. Gold and silver mines and markets are available in survival. The Smithy, Storehouse and Siege Yard now work in survival. Docks are for legacy siege games.

The 2D battlefield, buildings, troops and scenery use a 30° elevation and 45° heading for 2∶1 diamonds. Local roads link the keep, gates and workplaces. They follow the current town layout and give no speed bonus. The plot preview shows the final footprint and platform height. Sloping sites have a horizontal foundation with a retaining wall on the downhill side. Press **Shift + L** to show or hide contour lines. Teal marks the lowland boundary. Gold lines separate higher slopes. One elevation level adds 0.45 tiles of sight to the existing vision radius. Placement shows the height of the anchor cell and the corresponding sight bonus. Terrain type controls travel speed.

## Workers and formations

- Press **I** to cycle villagers, starting with idle workers. **Shift + I** selects them all. Click or box-select workers to give them orders. A mixed box selects soldiers first.
- Right-click a farm, mine or construction site to assign workers. Right-click open ground to move and wait. Press **A** to return to automatic work.
- Click a resource building for its current production, staffed positions and incoming workers. Use **+ Worker** and **− Worker** to adjust staffing. Each farm or mine has two positions. A worker starts contributing on arrival.
- Recruits fill the inner ranks first. Select the keep, barracks, range, stable or siege yard and right-click open ground to rally recruits from that facility. Right-click its footprint to clear the flag. Soldiers pursue nearby enemies and return to their post. A new structure can move a post aside. Right-click to set a new post or press **S** to hold where the troops are.

## The 25-wave match

A fresh campaign has **7,000 regular enemies** across 25 waves and four gates. Each gate sends 1,750. The last wave includes exactly one Tidelord. The optional rift encounter adds three raiders outside this quota. In older saves, troops already dispatched keep their existing numbers.

The opening lasts 30 game seconds. Wave 1 sends seven enemies toward each kingdom. From then on, the countdown starts once the required share of the current wave is dead. The default is 90%. The traitor can set any whole percentage from 80 to 100. For example, with 28 enemies and an 80% threshold, the timer starts on the 23rd defeat. The remaining five can still fight. Earlier survivors and extra rift troops do not affect the new wave’s quota.

**Watch the center.** Every wave forms inside the fortress at the center of the map. Four columns leave through the four Hell Gates. Each gate first sends seven soldiers, followed by ranks of up to five every three game seconds. They leave at wider intervals when kingdoms fall or all four columns target one keep. Undeployed troops still count toward the wave total and survive a save. Ground troops navigate around mountains, seas and lakes. Troops go around a ridge at their usual pace. Bridges can connect towns across water. The traitor can change the destination from wave 21. New troops still depart from the center and units already marching turn from their current positions. Extra rift raiders use the same starting area.

**Read the wave clock.** “Departs in” counts down to the next departure from Hell Gate. The clearance bar covers all four kingdoms. Your own fight may still be going when the countdown begins. Embers use the unupgraded militia's base speed of 2.40625 tiles per game second. Ranged troops match archers, heavy ground units match spearmen, and mounted troops and flyers use the base speed of light cavalry. Terrain, flight and the Reaver's combat charge still apply. Neither distance from the keep nor a change of target speeds up a column. Fog can hide much of the trip, especially at 4× speed.

The clock identifies waves in live sight. For example, “W01 + W02” means you can see troops from both waves. Hover for departure time and clearance. Select an enemy to identify its wave or a rift reinforcement. Attack alerts name the attacking wave and flag air attacks. **Space** jumps to the last attack. Wave 25 requires clearing every surviving invader.

| Upcoming strength | Threat points across four formations | Countdown after clearance |
|---|---:|---:|
| Small | 155 or fewer | 5 s |
| Medium | 156–365 | 8 s |
| Massive | 366 or more | 11 s |

An Ember counts for one point, an Iron Ram for four and the Tidelord for sixteen. The full weights are in [wave_plan.gd](scripts/wave_plan.gd). An elite formation can give you more preparation time than a larger group of Embers.

**Guard the breach.** Ground troops cannot slip through diagonal seams, and melee attacks cannot reach through intact fortifications. Ground troops can reroute through a nearby opening. Flying units can cross walls and archers can fire over them. They engage defenders in reach, then attack buildings along the way to the keep. They only stop to batter walls, corners and gates that block their route. A second ring can slow them down. Visible invaders make the buildings that hide them fade temporarily.

- **Defender** — Keep your city alive and clear all 25 waves. One computer kingdom is a traitor. If an ally falls, its future column marches on you until an army order overrides the route.
- **Traitor** — Protect your own city while bringing down two rival keeps. Your troops still defend your city. The Hell army can also destroy you if you neglect your own defenses.

### War Council

Press **C** to pause and spend your opening point. Gain one more point when waves 5, 10, 15, 20 and 25 start. Unspent points carry over. Each rank stays active when you switch paths. Hover a rank for its rule. Four events arrive on waves 3, 8, 13 and 18. The oldest unanswered event stays on the council screen.

- **Vanguard • Shift + Q** sends selected troops to intercept a formation, or all soldiers when the selection is clear. Press Shift + Q again to recall when at least half are deployed. Land soldiers fight harder beyond ten tiles from the keep.
- **Bastion • Shift + E** halves incoming building damage for 18 seconds and increases tower range passively. Guard both entrances and watch the flanks. Leave space on the sides for recruits. Friendly archers beside a completed wall, corner or gate hold position and gain one tile of range, two with Crossfire. Elevation level two or more adds another half tile.
- **Commerce • Shift + R** hires a Spearman and an Archer for 45 gold, 20 food and two population slots. Ming gets a Crossbowman in the second slot. Later ranks strengthen staffed production, markets and contracts.

After eight seconds without a hit, surviving keeps, towers, gates, walls and corners automatically recover **8 HP/s** for free, or **16 HP/s** with Masons. A green hammer appears above the work. New damage interrupts automatic recovery. Press **K** and click a completed building to start rapid repairs even under fire. A gold hammer means you pay 2 gold per second for up to 20 HP/s. Only one repair rate applies at a time. Both modes leave workers at their regular jobs. A destroyed building must be rebuilt.

### Dispatches

The left-hand report appears only when the army deploys. It fades after five seconds of active play. Its size estimate can be false. There is no verification action.

The traitor has live vision of the entire battlefield and minimap from the start. The **Traitor** panel opens at the start. It shows the real incoming force and labels each possible report **Truth** or **Lie**. Pick one report per wave or stay silent to send the truth. Use the slider to choose when the next countdown starts. The slider locks once a recovery countdown starts. The setting carries over until changed. The opening always lasts 30 game seconds. The true formation determines the countdown length regardless of the report.

Trust starts at 100. A lie costs 35 points at launch. A truthful report or silence restores 10, up to 100. Below 50, computer defenders ignore estimates. A trusted small report delays their interception and reduces recruitment urgency. Computer kingdoms also train ranged defenders, improve their economy, expand housing, move to intercept approaching columns and pay for urgent repairs.

### The final push

Starting on wave 21, click **Attack** to focus every invader, including the Tidelord and future reinforcements, on a standing rival. **NE**, **SW** and **SE** show the rival keeps and their health. Pick a new target to redirect the army. Troops regroup and march across the map toward the new target. When their target falls, they head for the weakest surviving rival. Computer traitors focus on your city. They save false reports for larger attacks and promise help without actually reinforcing their current target.

Defenders can **Call volley** once enemies enter a 10-tile radius of their keep. Each living loyal ally contributes 12 damage per shot against each of the five nearest invaders in range. The archers fire every 4 seconds for 20 seconds and can be called again 45 seconds after the order. Time the volley for a dense group. With five or fewer invaders left after wave 25 starts, press **J** to cycle through their positions.

| First wave | Threat | Response |
|---|---|---|
| 3 | Iron Ram | Intercept with spears before it hits buildings. |
| 6 | Bone Hawk | Wardens cover the air above walls. |
| 9 | Liar | Close the range with cavalry. |
| 12 | Fallen Knight | Protect archers with spears. |
| 15 | Pyre Caller | Rush it with cavalry to stop repeated burn damage. |
| 18 | Frostwing | Keep anti-air units near home. |
| 21 | Citadel Breaker | Intercept this heavy siege beast with spears. |
| 24 | Dusk Reaver | Brace for a second charge after each hit. |
| 25 | Tidelord | The boss starts with 1.6 seconds between strikes. At half health, the interval drops to 0.9 seconds. |

You start with two peasants. They work farms and mines on their own. The three stocks you manage are gold, silver, and food. Food is grown on farms, spent to raise peasants and soldiers, and eaten each minute. See [ECONOMY.md](ECONOMY.md).

The field uses Godot 2D nodes and flat isometric art. Armies have eight-direction idle, move, attack, and death clips. A kingdom is known by the color under its feet. A health bar shows when a unit is hurt or selected. The three building sets are drawn to the grid.

## Controls

Press **F1** in a match or menu for the complete [keyboard and mouse guide](SHORTCUTS.md). Switch between Traditional Chinese and English in the top right. **F1** or **Esc** closes the guide and restores the previous pause state. On Mac, Command also works for Ctrl orders and Option for Alt. Try **fn + F1** if the key controls screen brightness.

Press **Tab** to pause and see the field commands and four keeps. Press it again to return to your previous speed and pause state. On Mac, Command also works for Ctrl bindings.

| Keys | Action |
|---|---|
| Q / W / E / R | Town, fortifications, infantry and villagers, cavalry and siege. Shift + W opens the ranged roster. Press Q or W again to cycle affordable plans. |
| V / C | Building technologies, War Council. Shift + Q / E / R activates the unlocked strategy skills. |
| K / L | Repair or sell. Hover over a building for the quote. Each repair costs 2 gold per second for up to 20 HP. Click again to stop. A district sale requires a second click within four seconds. |
| Left-click or drag / Shift | Select one or box-select a squad. Shift adds units. Click to place one building, Shift-click for repeated placement or drag a wall. Right-click cancels placement. |
| Right-click / Ctrl + Shift + left-click | Right-click ground to march to a post. Right-click an enemy to focus fire. Ctrl + Shift + left-click to stop and fight along the route. |
| Alt + left-click | Move without stopping to engage. Normal defense resumes on arrival. |
| Ctrl + left-click / Ctrl + Alt + left-click | Focus an enemy or cover the clicked area. Add Alt to escort an ally or guard an area. |
| D / G | Deploy in place for 25% less incoming damage and +1 ranged reach, or expand guard sight and pursuit. Press again to release. |
| X / S | Scatter, or stop and engage only within reach. Stopped workers wait for A. |
| Z | Start a route. Click to move or target enemies, adding up to 24 extra stops. Press Z again to finish plotting. S clears the orders. |
| Ctrl + 0–9 / Shift + 0–9 | Assign a group or add your selection. Keep workers separate from soldiers. Tap the digit to select, twice to center. |
| T / P / Y / U | Match the selected type on screen, select all troops, elites or wounded troops. Double-tap T to match across the map. |
| M / N / I / Shift + I | Next soldier, previous soldier, cycle workers, select all workers. |
| A | Resume auto work for selected workers. Otherwise request allied support, available to defenders from wave 21. |
| Arrows / middle drag / wheel | Pan or zoom. Click the minimap to travel. |
| H / F / Space / J | Home, toggle follow, go to the latest alert, cycle final invaders. |
| Ctrl + F1–F4 | Save a selected building or the current camera view. Recall the first bookmark with Shift + F1 and the remaining three with F2, F3 and F4. |
| B / Shift + C | Place a local beacon or show a cheer. F6–F8 and F10–F12 mark local signals for 12 seconds. |
| Tab / Enter / Home / End / slash | Open the single-player command panel. Click a kingdom to inspect it. |
| Shift + L / comma / period | Show terrain contours or rotate a selected gate left or right. |
| Backtick or Pause / Esc | Pause or resume. Esc cancels tools, placement or selection, closes an open drawer, then opens the pause menu. |
| F5 / F9 | Quick save or load. Saves include groups, bookmarks, queued orders and production remainders. |
| O | Navy page in legacy siege games. |
| Atlas arrows | Left and right change tabs. Up and down browse buildings. |

[RULES.txt](RULES.txt) keeps the earlier traitor-siege rules. Legacy siege saves retain their own rules. New saves preserve wave progress, the clearance threshold, a running countdown, forged reports, army orders, volley cooldowns and technology. For saves made before wave tracking, living invaders form the first clearance group on load. Earlier saves also gain the appropriate wall upgrades.

## Rebuilding the sprites

The PNGs in `assets/sprites` are ready to play. The optional offline generator uses Blender 5. The install script uses Python with Pillow and checks all 56 transparent images and pivots before copying. The town pass renders three halls, 24 gate angles and seven scenery sprites. Run these commands from the project folder.

```sh
blender --background --factory-startup --python tools/architecture/render.py -- ../buildings-30
python3 tools/architecture/install.py ../buildings-30
blender --background --factory-startup --python tools/architecture/render.py -- ../buildings-30 town
python3 tools/architecture/install_town.py ../buildings-30
blender --background --factory-startup --python tools/architecture/render.py -- ../ramparts ramparts
python3 tools/architecture/install_ramparts.py ../ramparts
```

The atlas and building cards load the same textures as the battlefield. Legacy siege roads are painted in batches by the terrain renderer so diagonal paths and bridges connect over height changes. The standalone road pieces are included for art reuse.

The 38 mobile sheets cover 20 human units, a cart, ten Hell creatures and seven ships. All have eight directions. The 28 human, cart and ship sheets use 35 frames per direction. Each of the ten Hell sheets has 59 frames per direction, including four eight-frame attacks.

Enemies rotate through a horizontal sweep, diagonal slash, overhead cleave and straight thrust. Riders use their blades, the Tidelord uses its hook and beasts use horns, wings or beaks. Casters use matching hand gestures. The fifth frame plays on a confirmed strike. Breaking contact cancels the swing without advancing the sequence. The motion changes neither damage nor reach.

Idle breathing and hovering run on real time even at 4× game speed. Ground and naval poses share a fixed sampling rectangle and interpolate two aligned poses. If a local editor import has the wrong sheet dimensions, the loader rebuilds the texture from the source PNG for that session. Each soldier has an individual rhythm. A guard arriving at an occupied post settles next to its ally and can immediately respond to a new order. The cart and worker keep civilian behavior. Rendering uses a larger frame for long weapons and heavy creatures. Transparent padding and mipmaps keep the silhouette stable at different zoom levels. Godot only needs the PNGs at runtime.

To regenerate them with Blender 5, Godot and Python with Pillow, use fresh output folders. The thirteen original Hell and navy models live in the ignored Godot tool directory. The renderer skips completed files when you reuse an output folder.

```sh
blender --background --factory-startup --python-exit-code 1 --python tools/miniatures/render.py -- "$PWD/../troop-frames" "$PWD/tools/miniatures/sources"
godot --headless --path . --script "$PWD/tools/miniatures/pack.gd" -- "$PWD/../troop-frames" "$PWD/../troop-atlases"
python3 tools/miniatures/install.py ../troop-atlases
```

Run `godot --headless --path . --script tests/contact_test.gd` for ten mixed skirmishes, interrupted attacks, guards, wall contact, crowd separation and all 38 animation sets.

Check wall breaches, threat estimates and worker-free repairs with `godot --headless --path . --script tests/breach_test.gd`. Run the combat timing and sprite checks with `godot --headless --path . --script tests/tempo_test.gd`. Run the focused gameplay and interface checks with `godot --headless --path . --script tests/diamond_test.gd` after importing the project.

Run `godot --headless --path . --script tests/diplomacy_test.gd` for requests, troop movement, vision, trade, saves and ballots. The menu suite also clicks through the diplomacy controls.

The [ten-match balance report](BALANCE.md) includes the five map seeds, paired results and commands to replay either role with an automated player.


Run the interactive training checks after importing the project.

```sh
godot --headless --path . --script tests/tutorial_test.gd
godot --headless --path . --script tests/exercises_test.gd
godot --headless --path . --script tests/contact_test.gd
```
