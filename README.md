# Four Realms: Hell Gate

An angled 2.5D real-time defense game, made with Godot 4.7.2.

## Start

Download and unzip the project from Releases, or clone this repository. In the Godot project manager choose Import, select the unpacked `project.godot`, press **F5**, then choose **Start defense**.

Hold your keep and clear all 25 enemy waves within 20 minutes. The first wave arrives after 36 seconds, and a new wave arrives every 36 seconds. The Tidelord leads the last wave at 15 minutes. Enemies left on the field keep fighting, and you lose if they are still there when time runs out. The other three kingdoms are controlled by the computer.

You start with two peasants. They work farms and mines on their own. The three stocks you manage are gold, silver, and food. Food is grown on farms, spent to raise peasants and soldiers, and eaten each minute. See [ECONOMY.md](ECONOMY.md).

The field uses Godot 2D nodes and flat isometric art. Armies have eight-direction idle, move, attack, and death clips. A kingdom is known by the color under its feet. A health bar shows when a unit is hurt or selected. The three building sets are drawn to the grid.

## Controls

Pan with WASD, drag with the middle mouse button, and zoom with the wheel. Left-click selects, and dragging a box selects several. Shift adds to the selection. Right-click moves or attacks. Soldiers automatically attack enemies in range, then resume their route when the enemy leaves range or falls. While building, left-click places and right-click cancels. Drag with the left button to place a run of wall, and release to build the stretches you can afford. X holds position. Esc clears the selection. Space pauses. H or F returns to your keep. G looks at the Hell city. B is town, N is forts, V is army, and M is navy. F5 saves and F9 loads.

[RULES.txt](RULES.txt) keeps the earlier traitor-siege rules. A normal new match uses the 25-wave defense rules. An old save keeps the rules it was played with.
