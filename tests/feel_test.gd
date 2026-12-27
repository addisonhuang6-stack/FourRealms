extends SceneTree

var checks := 0
var failed := 0

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("FAIL: " + message)

func _initialize() -> void:
	var hud_script = load("res://scripts/game_hud.gd")
	var sprite_script = load("res://scripts/battle_sprite.gd")
	expect(hud_script != null, "The interface script parses")
	expect(sprite_script != null, "The sprite script parses")
	var image := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var texture := ImageTexture.create_from_image(image)
	var art := {
		"size": 96,
		"scale": 4.0,
		"clips": {"idle": [0, 6], "walk": [6, 6], "attack": [12, 6], "death": [18, 6]},
		"bounds": [],
	}
	for i in range(8):
		art["bounds"].append([30, 30, 60, 60])
	var farmer = sprite_script.new()
	root.add_child(farmer)
	farmer.setup({"kind": "actor", "owner": 0, "proto": "peasant", "hp": 40}, texture, art)
	expect(farmer.art["clips"].has("work"), "A peasant gains a hoeing clip")
	expect(not art["clips"].has("work"), "The shared militia sheet is left unchanged")
	farmer.farming = true
	farmer.walking = false
	farmer.advance(0.05)
	expect(farmer.clip == "work", "A peasant on a farm plays the hoeing clip")
	farmer.walking = true
	farmer.advance(0.05)
	expect(farmer.clip == "walk", "Walking to the farm uses the walk clip")
	var soldier = sprite_script.new()
	root.add_child(soldier)
	soldier.setup({"kind": "actor", "owner": 0, "proto": "militia", "hp": 45}, texture, art)
	soldier.farming = true
	soldier.advance(0.05)
	expect(soldier.clip == "idle", "Soldiers do not hoe")
	print("FEEL_TEST checks=", checks, " failed=", failed)
	quit(1 if failed else 0)
