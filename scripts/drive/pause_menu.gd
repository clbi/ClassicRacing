class_name PauseMenu
extends Control
## Shown with Esc, or the start button on a controller.

signal resumed
signal restarted
signal left
signal settings_changed

var _panel: PanelContainer
var _settings: SettingsPanel
var _centre := CenterContainer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = MenuStyle.theme()
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.06, 0.06, 0.55)
	shade.set_anchors_preset(PRESET_FULL_RECT)
	add_child(shade)
	_centre.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_centre)
	_show_main()


func _show_main() -> void:
	if _settings != null:
		_settings.queue_free()
		_settings = null
	_panel = MenuStyle.panel()
	_panel.custom_minimum_size.x = 480
	_centre.add_child(_panel)
	var box := MenuStyle.column(_panel, 10)
	MenuStyle.label(box, "Paus", 28)
	MenuStyle.button(box, "Fortsätt", func() -> void: resumed.emit(), true).grab_focus()
	if not Rally.active:
		MenuStyle.button(box, "Starta om sträckan", func() -> void: restarted.emit())
	MenuStyle.button(box, "Inställningar", _show_settings)
	MenuStyle.button(box, "Avbryt rallyt" if Rally.active else "Till startmenyn", func() -> void: left.emit())
	var keys := MenuStyle.label(box, "\n".join([
		"Piltangenter eller W A S D kör, mellanslag är handbroms.",
		"Q och E växlar. R ställer bilen på vägen. C byter kamera.",
		"F11 byter helskärm." if Rally.active else "Backspace startar om sträckan. F11 byter helskärm.",
	]), 14, MenuStyle.MUTED)
	keys.custom_minimum_size.y = 70
	keys.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM


func _show_settings() -> void:
	_panel.queue_free()
	_settings = SettingsPanel.new()
	var level := GameSettings.graphics
	_settings.changed.connect(func() -> void: settings_changed.emit())
	_settings.closed.connect(func() -> void:
		# The stage plants its trees and grass for one level, so it has to be built again.
		if GameSettings.graphics != level:
			LoadingScreen.drive(get_tree())
		else:
			_show_main())
	_centre.add_child(_settings)
