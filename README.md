# Four Realms: Hell Gate

An isometric 2.5D real-time strategy defence game, built with Godot 4.7.2.

## Getting started

Download and unzip the project archive from Releases, or clone this repository.
In the Godot project manager choose **Import**, select the unzipped `project.godot`,
press **F5**, then choose **Start match**.

Hold your keep and clear all 25 enemy waves within 20 minutes. The first wave arrives
after 36 seconds, then every 36 seconds after that. The tide lord leads the final wave
at minute 15. Enemies left on the field keep fighting; if time runs out before the field
is clear, you lose. The other three kingdoms are run by the computer.

The battlefield uses Godot 2D nodes with orthographic isometric sprites. Armies have
eight-direction idle, move, attack and death animations. Factions are identified by the
colour under each unit; health bars appear when a unit is wounded or selected. Three
building sets are drawn to grid size.

## Controls

**WASD** pan, **middle-drag** pan, **wheel** zoom. **Left-click** select or drag to
box-select, **Shift** add to selection, **right-click** move or engage. Soldiers attack
enemies in range automatically and resume their route when the enemy leaves range or
falls. While building, **left-click** places and **right-click** cancels. Walls can be
dragged out as a whole row; on release, legal and affordable sections are built.
**X** stops and holds, **Esc** clears the selection. **Space** pauses, **H** or **F**
returns to your keep, **G** looks at Hell, **B** civil, **N** military, **V** army,
**M** navy, **F5** and **F9** save and load in game.

[RULES.txt](RULES.txt) keeps the earlier hidden-traitor siege rules. A normal new match
uses the 25-wave defence rules. Old saves keep the rules they were played under.

## Game modes

- **25-wave defence** — the default. Hold your keep and clear all 25 waves in 20 minutes.
- **Traitor siege** — one of four kingdoms is secretly a traitor. The three loyal kingdoms
  must break Hell Gate and destroy Hell Keep; the traitor wins if two keeps fall or the
  doom clock runs out. This mode is still being balanced: the computer kingdoms do not yet
  coordinate the inner-ring ritual that drops Hell Keep's shield.
