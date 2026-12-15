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
var message_age: float = 0.0
var message_queue: Array = []
var queue_messages: bool = true
const MESSAGE_MIN = 1.6
var help_shown: bool = true
var full_keys: String = ""
var dog_name: String = "Biscuit"
var ship_name: String = "Marlin"
var name_edit: LineEdit
var radar: Control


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

	message_label = _label(26, HORIZONTAL_ALIGNMENT_CENTER)
	_place(message_label, 0.22, 0.0, 0.78, 0.0, 0.0, 96.0, 0.0, 190.0)
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.7))

	hint_label = _label(24, HORIZONTAL_ALIGNMENT_CENTER)
	_place(hint_label, 0.16, 1.0, 0.84, 1.0, 0.0, -130.0, 0.0, -30.0)
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	log_panel = PanelContainer.new()
	log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(log_panel, 0.2, 0.03, 0.8, 0.97, 0.0, 0.0, 0.0, 0.0)
	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.1, 0.07, 0.04, 0.97)
	panel_style.border_color = Color(0.95, 0.8, 0.3)
	panel_style.set_border_width_all(4)
	panel_style.set_corner_radius_all(12)
	panel_style.set_content_margin_all(18.0)
	log_panel.add_theme_stylebox_override("panel", panel_style)
	root.add_child(log_panel)
	log_label = Label.new()
	log_label.add_theme_font_size_override("font_size", 17)
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	log_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	log_panel.add_child(log_label)
	log_panel.visible = false

	radar = Control.new()
	radar.set_script(load("res://scripts/radar.gd"))
	radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(radar, 0.0, 1.0, 0.0, 1.0, 16.0, -176.0, 176.0, -16.0)
	root.add_child(radar)

	name_edit = LineEdit.new()
	name_edit.max_length = 14
	name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_edit.add_theme_font_size_override("font_size", 30)
	_place(name_edit, 0.35, 0.62, 0.65, 0.62, 0.0, 0.0, 0.0, 56.0)
	root.add_child(name_edit)
	name_edit.visible = false


# Swap in the names Max picked for his dog and ship.
func n(text: String) -> String:
	if dog_name == "Biscuit" and ship_name == "Marlin":
		return text
	var out: String = text.replace("Biscuit", "\u0001")
	out = out.replace("THE MARLIN", "THE " + ship_name.to_upper()).replace("Marlin", ship_name)
	return out.replace("\u0001", dog_name)


func ask_name(current: String) -> void:
	name_edit.text = current
	name_edit.visible = true
	name_edit.grab_focus()
	name_edit.edit()
	name_edit.select_all()


func stop_asking() -> void:
	name_edit.release_focus()
	name_edit.visible = false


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
	message_age += delta
	if message_timer > 0.0:
		message_timer -= delta
		if message_timer <= 0.0:
			message_label.text = ""
	# Show the next waiting message once the current one has had its moment
	if message_queue.size() > 0 and (message_timer <= 0.0 or message_age >= message_min):
		var next: Array = message_queue.pop_front()
		_show_message(next[0], next[1])


var message_min: float = 1.6  # how long the message on screen is safe from being replaced


func set_stats(text: String) -> void:
	stats_label.text = n(text)


func set_time(text: String) -> void:
	time_label.text = n(text)


func set_hint(text: String) -> void:
	hint_label.text = n(text)


func set_target(text: String) -> void:
	target_label.text = n(text)


# Messages that arrive on top of each other wait their turn, so none is missed.
func message(text: String, seconds: float = 3.0) -> void:
	var shown: String = n(text)
	if queue_messages and message_timer > 0.0:
		if message_label.text == shown:
			message_timer = maxf(message_timer, seconds)
			return
		if message_age < message_min or message_queue.size() > 0:
			for row in message_queue:
				if row[0] == shown:
					return
			if message_queue.size() < 4:
				message_queue.append([shown, seconds])
				return
	_show_message(shown, seconds)


# For things Max must see this instant, like getting hurt: jumps the queue.
func message_now(text: String, seconds: float = 3.0) -> void:
	if message_timer > 0.0 and message_label.text != n(text) and message_queue.size() < 4:
		message_queue.push_front([message_label.text, maxf(1.6, message_timer)])
	_show_message(n(text), seconds)


# A big moment: stays up for at least hold seconds before the next message may replace it.
func message_hold(text: String, seconds: float, hold: float) -> void:
	message_now(text, seconds)
	message_min = hold


func _show_message(shown: String, seconds: float) -> void:
	message_min = MESSAGE_MIN
	message_label.text = shown
	message_timer = seconds
	message_age = 0.0


func set_log(text: String) -> void:
	log_label.text = n(text)


func show_menu(text: String) -> void:
	log_label.text = n(text)
	log_panel.visible = true
	_set_world_text_visible(false)


func hide_menu() -> void:
	log_panel.visible = false
	_set_world_text_visible(true)


func _set_world_text_visible(shown: bool) -> void:
	hint_label.visible = shown
	stats_label.visible = shown
	time_label.visible = shown
	keys_label.visible = shown
	target_label.visible = shown
	cross_label.visible = shown
	message_label.visible = shown
	radar.visible = shown


func set_keys(text: String) -> void:
	full_keys = text
	_refresh_keys()


func set_help(shown: bool) -> void:
	help_shown = shown
	_refresh_keys()


func _refresh_keys() -> void:
	if help_shown:
		keys_label.text = n(full_keys) + "\nH  hide this list"
	else:
		keys_label.text = "H  show the controls"


func toggle_log() -> void:
	log_panel.visible = not log_panel.visible
	_set_world_text_visible(not log_panel.visible)


# At sea the prompt sits lower, below the chart list on the left.
func set_target_low(low: bool) -> void:
	target_label.offset_top = 150.0 if low else 30.0
	target_label.offset_bottom = 190.0 if low else 70.0
