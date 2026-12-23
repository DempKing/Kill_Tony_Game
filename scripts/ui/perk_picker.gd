class_name PerkPicker
extends VBoxContainer
## Shows the three perks on offer for an unspent level as cards. Emits `taken`
## after one is kept.

signal taken(id: String)


func setup() -> PerkPicker:
	add_theme_constant_override("separation", 8)
	_build()
	return self


func _build() -> void:
	UiKit.clear(self)
	var s: GameState = Game.state
	var db: ContentDB = Game.db
	var ids := PerkRules.offer(s, db)
	if ids.is_empty():
		return
	var left := PerkRules.points(s, db)
	add_child(UiKit.heading("Pick a perk to keep" + ("  (%d to choose)" % left if left > 1 else "")))
	var row := UiKit.hbox(12)
	add_child(row)
	for id in ids:
		row.add_child(perk_card(db.perks[id], func(): _take(str(id))))


static func perk_card(p: Dictionary, cb: Callable = Callable()) -> Control:
	var b := Button.new()
	b.theme_type_variation = "SelectedButton"
	b.custom_minimum_size = Vector2(0, GameSettings.font_size(116))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = not cb.is_valid()
	if cb.is_valid():
		b.pressed.connect(cb)
	else:
		b.focus_mode = Control.FOCUS_NONE
	var v := UiKit.vbox(4)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 14
	v.offset_right = -14
	v.offset_top = 10
	v.offset_bottom = -8
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var h := UiKit.hbox(8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(UiKit.icon_rect(str(p.get("icon", "star")), 24, UiKit.C_ACCENT))
	h.add_child(UiKit.bold(str(p["name"]), 20))
	v.add_child(h)
	var d := UiKit.label(str(p["desc"]), 17, UiKit.C_TEXT)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(d)
	return b


func _take(id: String) -> void:
	if PerkRules.take(Game.state, Game.db, id):
		Sfx.play("level_up")
		SaveManager.autosave()
		Game.notify()
		_build()
		taken.emit(id)
