class_name SaveUI
extends VBoxContainer
## Save slots: autosave plus manual slots, load, export and delete.

var ui: UiLayer
var allow_save: bool = true


func setup(p_ui: UiLayer, p_allow_save: bool) -> SaveUI:
	ui = p_ui
	allow_save = p_allow_save
	add_theme_constant_override("separation", 8)
	_build()
	return self


func _build() -> void:
	UiKit.clear(self)
	add_child(UiKit.title("Save and load" if allow_save else "Load a career"))
	for slot in [SaveManager.AUTOSAVE] + SaveManager.MANUAL_SLOTS:
		var sl: String = str(slot)
		var info: Dictionary = SaveManager.slot_info(sl)
		var exists := bool(info.get("exists", false))
		var label := "Autosave" if sl == SaveManager.AUTOSAVE else sl.replace("_", " ").capitalize()
		var box := UiKit.inset()
		add_child(box)
		var row := UiKit.hbox(8)
		box.add_child(row)
		var v := UiKit.vbox(0)
		row.add_child(UiKit.grow(v))
		v.add_child(UiKit.bold(label, 19, UiKit.C_WARN if exists else UiKit.C_DIM))
		v.add_child(UiKit.label("%s, saved %s" % [info.get("summary", ""), str(info.get("saved_at", "")).replace("T", " ")] if exists else "Empty", 16, UiKit.C_TEXT if exists else UiKit.C_DIM))
		if allow_save and sl != SaveManager.AUTOSAVE and Game.state != null:
			row.add_child(UiKit.with_icon(UiKit.button("Save here", func(): _save(sl)), "save"))
		if exists:
			row.add_child(UiKit.with_icon(UiKit.button("Load", func(): _load(sl)), "play"))
			row.add_child(UiKit.quiet("Export", func(): _export(sl)))
			if sl != SaveManager.AUTOSAVE:
				row.add_child(UiKit.quiet("", func():
					ui.confirm("Delete this save?", "%s will be gone for good." % label, "Delete it", func():
						SaveManager.delete_slot(sl)
						_build()), "trash", "Delete"))
	if not OS.has_feature("web"):
		add_child(UiKit.label("Files live in " + ProjectSettings.globalize_path(SaveManager.save_dir()), 15, UiKit.C_DIM))


func _save(slot: String) -> void:
	if SaveManager.write_state(Game.state, slot):
		ui.toast("Saved to %s." % slot)
	_build()


func _load(slot: String) -> void:
	var res := Game.load_slot(slot)
	if not bool(res.get("ok", false)):
		ui.info("Couldn't load", str(res.get("reason", "Unknown error.")))
		return
	if bool(res.get("recovered", false)):
		push_warning("Loaded %s from backup." % slot)


func _export(slot: String) -> void:
	var path := SaveManager.export_slot(slot)
	ui.info("Exported", "Copied to:\n" + path if path != "" else "Export failed.")
