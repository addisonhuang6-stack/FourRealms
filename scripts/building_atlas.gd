extends PanelContainer
## Compare the exact battlefield textures, including buildings from siege saves.
const Space = preload("res://scripts/unit_space.gd")
const GROUPS := {
	"Fortifications": ["keep", "wall", "corner", "gate", "tower"],
	"Military": ["barracks", "range", "stable", "smith", "siege"],
	"Town": ["house", "farm", "store", "market", "dock", "district"],
	"Mining": ["gold", "silver"],
	"Hell & roads": ["hell", "road"],
}
const NAMES := {"hell":"Hell Gate", "road":"Roads"}
const HOUSES := [
	["europe", "Europe", "Frankish  ·  Byzantine", Color("87b1de")],
	["islam", "Islamic", "Arab  ·  Persian", Color("64c9ae")],
	["east", "East Asia", "Sengoku  ·  Ming", Color("ec9379")],
]
var hud
var tiers := HBoxContainer.new()
var tier := 0
var gate_face := 5
var rotate: Button
var notice: Label
var title: Label
var plot: Label
var list := VBoxContainer.new()
var tableau := HBoxContainer.new()
var tabs := HBoxContainer.new()
var section := 0
var page := 0
var content:=HBoxContainer.new()
var roster:=GridContainer.new()

func setup(ui) -> void:
	hud = ui
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -625
	offset_right = 625
	offset_top = -306
	offset_bottom = 306
	z_index = 12
	add_theme_stylebox_override("panel", hud.style(Color("171e25"), 26))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	add_child(box)
	var top := HBoxContainer.new()
	top.add_child(hud.label("Field Atlas", 29, hud.GOLD))
	notice = hud.label("2:1   /   Isometric", 14, hud.MUTED)
	notice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(notice)
	top.add_child(tiers)
	tier = hud.host.game.tech_tier[0]
	for i in range(5):
		var unlock: String = "Start" if i == 0 else hud.host.Catalog.BUILDINGS[hud.host.Catalog.TECH_PATH[i-1]].name
		var b: Button = hud.button("T%d  %s" % [i,unlock],choose_tier.bind(i))
		b.add_theme_font_size_override("font_size",13)
		b.tooltip_text = hud.host.Catalog.RAMPART_NAMES[i]
		tiers.add_child(b)
	rotate = hud.button("Rotate",func():
		gate_face = (gate_face+1)%8
		choose_page(page)
	)
	rotate.tooltip_text = "Turn all three gates by 45 degrees."
	tiers.add_child(rotate)
	var back: Button = hud.button("Back   Esc", close)
	back.custom_minimum_size.x = 132
	top.add_child(back)
	box.add_child(top)
	for i in range(GROUPS.size()):
		var tab: Button = hud.button(GROUPS.keys()[i], choose_group.bind(i))
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(tab)
	var units:Button=hud.button("Units",choose_group.bind(GROUPS.size()))
	units.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tabs.add_child(units)
	box.add_child(tabs)
	roster.columns=4
	roster.size_flags_vertical=Control.SIZE_EXPAND_FILL
	roster.add_theme_constant_override("h_separation",9)
	roster.add_theme_constant_override("v_separation",6)
	box.add_child(roster)
	content.add_theme_constant_override("separation", 18)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(content)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 192
	content.add_child(side)
	title = hud.label("", 22)
	plot = hud.label("", 14, hud.TEAL)
	side.add_child(title)
	side.add_child(plot)
	side.add_child(HSeparator.new())
	side.add_child(list)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(spacer)
	side.add_child(hud.wrapped_label("Use the arrow keys to browse buildings.", 14, hud.MUTED))
	tableau.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(tableau)
	choose_group(0)

func close() -> void:
	hide()
	hud.overlay.show()

func _input(event: InputEvent) -> void:
	if not visible or hud.command_panel.visible or not event is InputEventKey or not event.pressed: return
	match event.keycode:
		KEY_ESCAPE: close()
		KEY_LEFT: choose_group(posmod(section - 1, tabs.get_child_count()))
		KEY_RIGHT: choose_group((section + 1) % tabs.get_child_count())
		KEY_UP:
			if content.visible:choose_page(posmod(page - 1, list.get_child_count()))
		KEY_DOWN:
			if content.visible:choose_page((page + 1) % list.get_child_count())
		_: return
	get_viewport().set_input_as_handled()

func choose_group(index: int) -> void:
	section = index
	for b in tabs.get_children(): b.modulate = hud.GOLD if b.get_index() == index else Color.WHITE
	roster.visible=index==GROUPS.size()
	content.visible=not roster.visible
	if roster.visible:
		tiers.hide()
		notice.text = "2:1   /   Isometric"
		show_roster()
		return
	hud._empty(list)
	var entries: Array = GROUPS[GROUPS.keys()[index]]
	for i in range(entries.size()):
		var proto: String = entries[i]
		var text: String = NAMES[proto] if NAMES.has(proto) else hud.host.Catalog.BUILDINGS[proto]["name"]
		var item: Button = hud.button(text, choose_page.bind(i))
		item.custom_minimum_size.y = 43
		list.add_child(item)
	choose_page(0)

func choose_tier(index: int) -> void:
	tier = index
	choose_page(page)

func choose_page(index: int) -> void:
	page = index
	for b in list.get_children(): b.modulate = hud.TEAL if b.get_index() == index else Color.WHITE
	hud._empty(tableau)
	var proto: String = GROUPS[GROUPS.keys()[section]][page]
	tiers.visible = proto in ["wall","corner","gate"]
	rotate.visible = proto == "gate"
	notice.text = hud.host.Catalog.RAMPART_NAMES[tier] if tiers.visible else "2:1   /   Isometric"
	for i in range(5): tiers.get_child(i).modulate = hud.GOLD if i == tier else Color.WHITE
	title.text = list.get_child(index).text
	plot.text = "Shared designs"
	if proto == "hell":
		display("hell-keep", "Hell Keep", "5 × 5 tiles", hud.RED)
		display("hell-gate", "Hell Gate", "2 × 2 tiles", hud.RED)
	elif proto == "road":
		for part in ["straight","corner","cross"]:
			display("road-" + part, part.capitalize(), "1 × 1 tile", hud.GOLD)
	else:
		var dims: Array = hud.host.artwork[hud.host._structure_key(proto,"europe")]["footprint"]
		plot.text = "2 × 2 hall in a 9 × 9 district" if proto=="district" else "%d × %d footprint" % dims
		if tiers.visible:
			var hp: float = hud.host.Catalog.BUILDINGS[proto].hp * hud.host.Catalog.RAMPART_BONUS[tier]
			if tier >= 2: hp *= 1.2
			plot.text = "1 × 1   ·   %d base HP" % roundi(hp)
		for group in HOUSES:
			var key: String = hud.host._structure_key(proto,group[0],tier,gate_face if proto=="gate" else -1)
			display(key, group[1], group[2], group[3])

func display(key: String, caption: String, description: String, accent: Color) -> void:
	var plate := PanelContainer.new()
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg: StyleBoxFlat = hud.style(Color("252f35"), 16)
	bg.border_color = accent.darkened(.38)
	bg.border_width_top = 3
	plate.add_theme_stylebox_override("panel", bg)
	tableau.add_child(plate)
	var box := VBoxContainer.new()
	plate.add_child(box)
	var art := TextureRect.new()
	art.texture = hud.host._sprite(key)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(art)
	var region: Label = hud.label(caption, 23, accent)
	region.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(region)
	var subtitle: Label = hud.label(description, 15, hud.MUTED)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(subtitle)

func show_roster()->void:
	hud._empty(roster)
	var c=hud.host.Catalog
	for proto in c.UNIT_ORDER:
		var unit:Dictionary=c.UNITS[proto]
		if "hell" in unit.tags or "navy" in unit.tags:continue
		var frame:=PanelContainer.new()
		frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		frame.size_flags_vertical=Control.SIZE_EXPAND_FILL
		var skin:StyleBoxFlat=hud.skin.plate(6,1)
		skin.bg_color=hud.skin.face.lerp(hud.skin.base,.47)
		frame.add_theme_stylebox_override("panel",skin)
		roster.add_child(frame)
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",9)
		frame.add_child(row)
		var portrait:=TextureRect.new()
		portrait.custom_minimum_size.x=86
		portrait.texture=hud.card_icon(proto,false)
		portrait.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(portrait)
		var info:=VBoxContainer.new()
		info.alignment=BoxContainer.ALIGNMENT_CENTER
		info.add_theme_constant_override("separation",2)
		row.add_child(info)
		var country:String=c.KINGDOM_NAME.get(unit.kingdom,"Common")
		var facility:String=c.BUILDINGS[hud.host.game.training_site(proto)].name
		if proto=="silver": facility="Barracks · T2"
		info.add_child(hud.label(unit.name,17,hud.skin.gold))
		info.add_child(hud.label(country+" · "+facility,13,hud.skin.accent))
		var data:="Gathers and builds" if proto=="peasant" else "%d HP  ·  %d ATK  ·  %.1fs"%[unit.hp,unit.damage,unit.period]
		info.add_child(hud.label(data,12,hud.INK))
		if proto!="peasant":
			var reach:="%.2f tiles past the body"%float(Space.EXTENSION.get(proto,.17)) if Space.melee(proto) else "%s tiles"%unit.reach
			frame.tooltip_text="%s · attacks every %.1f seconds before upgrades"%[reach,unit.period]
