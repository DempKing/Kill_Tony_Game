class_name BucketReveal
extends VBoxContainer
## The bucket pull. Names come out one slip at a time; the player can take it
## slowly or have the rest pulled quickly. The order was decided and saved
## before this opens.

signal pulled(is_player: bool)
signal done(selected: bool)

var _names: Array = []
var _me: String = ""
var _beats: Array = []
var _i: int = -1
var _seed: int = 0
var _count: Label
var _slip: PanelContainer
var _name: Label
var _beat: Label
var _past: HFlowContainer
var _row: HBoxContainer


func setup(names: Array, stage_name: String, beats: Array, seed_value: int) -> BucketReveal:
	_names = names
	_me = stage_name
	_beats = beats
	_seed = seed_value
	add_theme_constant_override("separation", 12)
	_count = UiKit.title("", 28)
	add_child(_count)
	_past = HFlowContainer.new()
	_past.add_theme_constant_override("h_separation", 6)
	_past.add_theme_constant_override("v_separation", 6)
	add_child(_past)
	_slip = UiKit.paper()
	add_child(_slip)
	_name = UiKit.hand("", 48, UiKit.C_INK, false)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slip.add_child(_name)
	_beat = UiKit.label("", 20)
	add_child(_beat)
	_row = UiKit.hbox(10)
	add_child(_row)
	_next()
	return self


func _next() -> void:
	if _i >= 0:
		_past.add_child(UiKit.chip(str(_names[_i]), UiKit.C_DIM))
	_i += 1
	if _i >= _names.size():
		done.emit(false)
		return
	var n: String = str(_names[_i])
	var mine := n == "__player__"
	_count.text = "Name %d of %d" % [_i + 1, _names.size()]
	_name.text = _me if mine else n
	_name.add_theme_color_override("font_color", UiKit.C_RED if mine else UiKit.C_INK)
	_beat.text = "Your handwriting. Your name. Every head turns." if mine else (str(_beats[absi(hash("%d:%d" % [_seed, _i])) % _beats.size()]) if not _beats.is_empty() else "")
	UiKit.clear(_row)
	if mine:
		_row.add_child(UiKit.primary("That's me", func(): done.emit(true)))
	elif _i >= _names.size() - 1:
		_beat.text += "\n\nThat was the last name."
		_row.add_child(UiKit.primary("Not tonight", func(): _next()))
	else:
		_row.add_child(UiKit.primary("Pull the next name", func(): _next()))
		_row.add_child(UiKit.quiet("Pull the rest quickly", func(): _hurry()))
	UiKit.focus_first(_row)
	_unfold.call_deferred(mine)


func _unfold(mine: bool) -> void:
	Sfx.play("sting" if mine else "paper")
	pulled.emit(mine)
	if GameSettings.reduced_motion() or not is_inside_tree():
		return
	_slip.pivot_offset = Vector2(_slip.size.x * 0.5, 0)
	_slip.scale = Vector2(1, 0.05)
	var tw := _slip.create_tween()
	tw.tween_property(_slip, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _hurry() -> void:
	UiKit.clear(_row)
	while is_inside_tree() and _i < _names.size() - 1 and str(_names[_i]) != "__player__":
		_next()
		if str(_names[_i]) != "__player__" and _i < _names.size() - 1:
			UiKit.clear(_row)
			await get_tree().create_timer(0.45).timeout
