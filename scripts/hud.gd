extends CanvasLayer
# On-screen text: stats, time of day, hints, target prompt, treasure log.

var root: Control
var stats_label: Label
var time_label: Label
var hint_label: Label
var target_label: Label
var message_label: Label
var cross_label: Label
var keys_label: Label
var log_panel: PanelContainer
var log_label: Label
var message_timer: float = 0.0


func _ready() -> void:
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(root, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0)
	add_child(root)

	stats_label = _label(24, HORIZONTAL_ALIGNMENT_LEFT)
	_place(stats_label, 0.0, 0.0, 0.5, 0.0, 20.0, 16.0, 0.0, 200.0)

	time_label = _label(26, HORIZONTAL_ALIGNMENT_RIGHT)
	_place(time_label, 0.5, 0.0, 1.0, 0.0, 0.0, 16.0, -20.0, 60.0)

	keys_label = _label(16, HORIZONTAL_ALIGNMENT_RIGHT)
	_place(keys_label, 0.5, 0.0, 1.0, 0.0, 0.0, 60.0, -20.0, 260.0)
	keys_label.text = "W A S D  move\nMouse  look\nSpace  jump\nShift  sprint\nLeft-click  send Biscuit\nRight-click  throw clacker\nQ  whistle Biscuit back\nF  toss a snack\nE  use the ship (at Ship Cargo)\nTab  treasure log\nEsc  free the mouse"

	cross_label = _label(28, HORIZONTAL_ALIGNMENT_CENTER)
	_place(cross_label, 0.0, 0.5, 1.0, 0.5, 0.0, -22.0, 0.0, 22.0)
	cross_label.text = "+"

	target_label = _label(22, HORIZONTAL_ALIGNMENT_CENTER)
	_place(target_label, 0.0, 0.5, 1.0, 0.5, 0.0, 30.0, 0.0, 70.0)
	target_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3))

	message_label = _label(30, HORIZONTAL_ALIGNMENT_CENTER)
	_place(message_label, 0.0, 0.0, 1.0, 0.0, 0.0, 110.0, 0.0, 170.0)
	message_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.7))

	hint_label = _label(24, HORIZONTAL_ALIGNMENT_CENTER)
	_place(hint_label, 0.1, 1.0, 0.9, 1.0, 0.0, -130.0, 0.0, -30.0)
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	log_panel = PanelContainer.new()
	log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(log_panel, 0.3, 0.2, 0.7, 0.8, 0.0, 0.0, 0.0, 0.0)
	root.add_child(log_panel)
	log_label = Label.new()
	log_label.add_theme_font_size_override("font_size", 22)
	log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	log_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	log_panel.add_child(log_label)
	log_panel.visible = false


func _label(font_size: int, align: HorizontalAlignment) -> Label:
	var l: Label = Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)
	return l


func _place(c: Control, al: float, at: float, ar: float, ab: float,
		ol: float, ot: float, o_r: float, ob: float) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = o_r
	c.offset_bottom = ob


func _process(delta: float) -> void:
	if message_timer > 0.0:
		message_timer -= delta
		if message_timer <= 0.0:
			message_label.text = ""


func set_stats(text: String) -> void:
	stats_label.text = text


func set_time(text: String) -> void:
	time_label.text = text


func set_hint(text: String) -> void:
	hint_label.text = text


func set_target(text: String) -> void:
	target_label.text = text


func message(text: String, seconds: float = 3.0) -> void:
	message_label.text = text
	message_timer = seconds


func set_log(text: String) -> void:
	log_label.text = text


func show_menu(text: String) -> void:
	log_label.text = text
	log_panel.visible = true


func hide_menu() -> void:
	log_panel.visible = false


func set_keys(text: String) -> void:
	keys_label.text = text


func toggle_log() -> void:
	log_panel.visible = not log_panel.visible
