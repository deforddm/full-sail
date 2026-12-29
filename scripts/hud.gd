extends CanvasLayer
# The on-screen interface: status card, clock, key list, messages, goal banner,
# target prompt, and the big panel used by every menu.

signal menu_key(code: int)  # a menu row was clicked; main treats it like that key

const INK = Color(0.05, 0.08, 0.16, 0.8)
const INK_SOLID = Color(0.06, 0.09, 0.18, 0.97)
const GOLD = Color(0.99, 0.81, 0.3)
const CREAM = Color(1.0, 0.96, 0.86)
const SOFT = Color(0.78, 0.85, 0.95)
const RED = Color(0.96, 0.3, 0.32)
const GREEN = Color(0.5, 0.92, 0.55)
const TEAL = Color(0.35, 0.85, 0.9)


# Little pictures drawn by hand, so the game needs no image files.
class Icon extends Control:
	var kind: String = "coin"
	var count: int = 0
	var total: int = 0
	var beat: float = 0.0

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.5
		if kind == "coin":
			draw_circle(c, r * 0.92, Color(0.75, 0.52, 0.08))
			draw_circle(c, r * 0.76, Color(1.0, 0.82, 0.22))
			draw_circle(c + Vector2(-r * 0.25, -r * 0.28), r * 0.2, Color(1.0, 0.96, 0.7))
		elif kind == "chest":
			draw_rect(Rect2(c + Vector2(-r * 0.9, -r * 0.55), Vector2(r * 1.8, r * 1.3)), Color(0.55, 0.32, 0.14))
			draw_rect(Rect2(c + Vector2(-r * 0.9, -r * 0.55), Vector2(r * 1.8, r * 0.45)), Color(0.7, 0.43, 0.2))
			draw_rect(Rect2(c + Vector2(-r * 0.9, -r * 0.14), Vector2(r * 1.8, r * 0.16)), Color(1.0, 0.82, 0.22))
			draw_rect(Rect2(c + Vector2(-r * 0.18, -r * 0.24), Vector2(r * 0.36, r * 0.42)), Color(1.0, 0.82, 0.22))
		elif kind == "snack":
			var bone: Color = Color(0.98, 0.9, 0.72)
			draw_rect(Rect2(c + Vector2(-r * 0.55, -r * 0.2), Vector2(r * 1.1, r * 0.4)), bone)
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					draw_circle(c + Vector2(r * 0.6 * sx, r * 0.24 * sy), r * 0.28, bone)
		elif kind == "paw":
			var fur: Color = Color(0.92, 0.68, 0.38)
			draw_circle(c + Vector2(0, r * 0.3), r * 0.48, fur)
			for k in range(4):
				var a: float = PI * (1.12 + 0.25 * float(k))
				draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.72 + Vector2(0, r * 0.25), r * 0.21, fur)
		elif kind == "sun":
			var sun: Color = Color(1.0, 0.85, 0.25)
			for k in range(8):
				var a2: float = TAU * float(k) / 8.0
				draw_line(c + Vector2(cos(a2), sin(a2)) * r * 0.62, c + Vector2(cos(a2), sin(a2)) * r * 0.98, sun, 2.5)
			draw_circle(c, r * 0.5, sun)
		elif kind == "moon":
			draw_circle(c, r * 0.72, Color(0.9, 0.93, 1.0))
			draw_circle(c + Vector2(r * 0.34, -r * 0.2), r * 0.6, Color(0.07, 0.11, 0.22))
		elif kind == "hearts":
			for i in range(total):
				var hc: Vector2 = Vector2(14.0 + float(i) * 31.0, size.y * 0.5 + 1.0)
				var hr: float = 11.5
				if i < count and count == 1:
					hr += 2.6 * beat  # the last heart beats, so a low Max is easy to spot
				_heart(hc + Vector2(0, 1.5), hr + 1.5, Color(0.0, 0.0, 0.0, 0.45))
				if i < count:
					_heart(hc, hr, Color(0.97, 0.26, 0.32))
					draw_circle(hc + Vector2(-hr * 0.45, -hr * 0.4), hr * 0.17, Color(1.0, 0.75, 0.78))
				else:
					_heart(hc, hr, Color(0.25, 0.29, 0.4))
		elif kind == "snacks":
			for i in range(total):
				var sc: Vector2 = Vector2(9.0 + float(i) * 17.0, size.y * 0.5)
				var col: Color = Color(0.98, 0.86, 0.6) if i < count else Color(0.25, 0.29, 0.4)
				draw_rect(Rect2(sc + Vector2(-4.0, -2.2), Vector2(8.0, 4.4)), col)
				for sx2 in [-1.0, 1.0]:
					for sy2 in [-1.0, 1.0]:
						draw_circle(sc + Vector2(4.6 * sx2, 2.4 * sy2), 2.6, col)
		elif kind == "tick":
			draw_polyline(PackedVector2Array([c + Vector2(-r * 0.5, 0.0), c + Vector2(-r * 0.12, r * 0.4), c + Vector2(r * 0.55, -r * 0.42)]), Color(1.0, 1.0, 1.0), 2.4)
		elif kind == "aim":
			draw_arc(c, r * 0.62, 0.0, TAU, 28, Color(0.0, 0.0, 0.0, 0.55), 4.0)
			draw_arc(c, r * 0.62, 0.0, TAU, 28, Color(1.0, 1.0, 1.0, 0.95), 2.0)
			draw_circle(c, 2.2, Color(1.0, 1.0, 1.0, 0.95))

	func _heart(at: Vector2, r: float, col: Color) -> void:
		draw_circle(at + Vector2(-r * 0.48, -r * 0.25), r * 0.56, col)
		draw_circle(at + Vector2(r * 0.48, -r * 0.25), r * 0.56, col)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 1.0, 0.02 * r), at + Vector2(r * 1.0, 0.02 * r), at + Vector2(0, r * 1.05)]), col)


# A rounded bar that fills from the left.
class Meter extends Control:
	var value: float = 1.0
	var fill: Color = Color(0.5, 0.92, 0.55)
	var back: StyleBoxFlat
	var front: StyleBoxFlat

	func _draw() -> void:
		if back == null:
			back = StyleBoxFlat.new()
			back.bg_color = Color(0.0, 0.0, 0.0, 0.5)
			back.set_corner_radius_all(6)
			front = StyleBoxFlat.new()
			front.set_corner_radius_all(5)
		back.draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
		var w: float = (size.x - 4.0) * clampf(value, 0.0, 1.0)
		if w > 3.0:
			front.bg_color = fill
			front.draw(get_canvas_item(), Rect2(Vector2(2, 2), Vector2(w, size.y - 4.0)))


var root: Control
var font: Font
var bold: Font
# These plain labels are kept (hidden) because other scripts and the self-test read their text.
var stats_label: Label
var time_label: Label
var hint_label: Label
var target_label: Label
var message_label: Label
var keys_label: Label
var log_label: Label
var log_panel: PanelContainer
var radar: Control
var name_edit: LineEdit

var message_timer: float = 0.0
var message_age: float = 0.0
var message_queue: Array = []
var keep: Array = []  # important banners (treasure, badge, wish): never dropped, and they come back if cut short
var queue_messages: bool = true
const MESSAGE_MIN = 1.6
var message_min: float = 1.6  # how long the message on screen is safe from being replaced
var history: Array = []  # the last messages shown, for bug reports
var help_shown: bool = true
var full_keys: String = ""
var dog_name: String = "Biscuit"
var ship_name: String = "Marlin"

var card: PanelContainer
var card_title: Label
var hearts: Icon
var heart_clock: float = 0.0
var heart_logged: bool = false
var gold_label: Label
var gold_seen: int = -1
var gold_flash: float = 0.0
var gold_logged: bool = false
var found_label: Label
var found_icon: Icon
var snack_icons: Icon
var stat_row: HBoxContainer
var dog_row: HBoxContainer
var dog_label: Label
var dog_meter: Meter
var dog_hp_label: Label
var dog_status: Label
var extra_label: Label
var time_chip: PanelContainer
var time_icon: Icon
var time_text: Label
var keys_panel: PanelContainer
var keys_grid: GridContainer
var sea_view: bool = false  # at sea the chart panel is wide, so the message box stays narrow
var toast: PanelContainer
var toast_text: Label
var toast_style: StyleBoxFlat
var goal: PanelContainer
var boss_panel: PanelContainer
var boss_name: Label
var boss_meter: Meter
var boss_bar_time: float = 0.0
var goal_text: Label
var aim: Icon
var prompt: PanelContainer
var prompt_text: Label
var prompt_col: VBoxContainer
var shade: ColorRect
var menu_box: VBoxContainer
var menu_text: String = ""
var world_shown: bool = true
var row_re: RegEx
var price_re: RegEx
var last_status: String = ""


func _ready() -> void:
	layer = 5
	var sys: SystemFont = SystemFont.new()
	sys.font_names = PackedStringArray(["Segoe UI", "Trebuchet MS", "Verdana", "Arial"])
	sys.font_weight = 600
	font = sys
	var sys_bold: SystemFont = SystemFont.new()
	sys_bold.font_names = PackedStringArray(["Segoe UI", "Trebuchet MS", "Verdana", "Arial"])
	sys_bold.font_weight = 800
	bold = sys_bold
	row_re = RegEx.new()
	row_re.compile("^(>> )?\\[([^\\]]{0,6})\\]\\s*(.*)$")
	price_re = RegEx.new()
	price_re.compile("^(\\d+ gold)\\.?\\s*(.*)$")

	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(root, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0)
	var theme: Theme = Theme.new()
	theme.default_font = font
	theme.default_font_size = 17
	root.theme = theme
	add_child(root)

	for hidden_name in ["stats", "time", "hint", "target", "message", "keys", "log"]:
		var l: Label = Label.new()
		l.visible = false
		root.add_child(l)
		set(hidden_name + "_label", l)

	_build_status_card()
	_build_right_column()
	_build_centre()
	_build_menu()

	radar = Control.new()
	radar.set_script(load("res://scripts/radar.gd"))
	radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(radar, 0.0, 1.0, 0.0, 1.0, 18.0, -182.0, 182.0, -18.0)
	root.add_child(radar)
	root.move_child(radar, 0)

	name_edit = LineEdit.new()
	name_edit.max_length = 14
	name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_edit.add_theme_font_size_override("font_size", 26)
	name_edit.custom_minimum_size = Vector2(420, 54)
	name_edit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var edit_style: StyleBoxFlat = _style(Color(0.98, 0.95, 0.86), GOLD, 10, 3)
	name_edit.add_theme_stylebox_override("normal", edit_style)
	name_edit.add_theme_stylebox_override("focus", edit_style)
	name_edit.add_theme_color_override("font_color", Color(0.1, 0.1, 0.15))
	name_edit.add_theme_color_override("caret_color", Color(0.1, 0.1, 0.15))


# ---------------------------------------------------------------- building blocks

func _style(bg: Color, border: Color = Color(0, 0, 0, 0), radius: int = 12, border_width: int = 0, margin: float = 10.0) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	return s


func _panel(style: StyleBoxFlat) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", style)
	return p


func _text(font_size: int, color: Color = CREAM, heavy: bool = false) -> Label:
	var l: Label = Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.75))
	l.add_theme_constant_override("outline_size", 3)
	if heavy:
		l.add_theme_font_override("font", bold)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _icon(kind: String, w: float, h: float) -> Icon:
	var i: Icon = Icon.new()
	i.kind = kind
	i.custom_minimum_size = Vector2(w, h)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return i


func _column(al: float, at: float, ol: float, ot: float, o_r: float, ob: float) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 8)
	_place(v, al, at, al, at, ol, ot, o_r, ob)
	root.add_child(v)
	return v


# Sets a label's text and makes it just wide enough, wrapping only past max_width.
func _fit(l: Label, text: String, font_size: int, max_width: float) -> void:
	l.text = text
	var f: Font = bold if l.has_theme_font_override("font") else font
	var w: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 8.0
	if w > max_width:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = max_width
	else:
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.custom_minimum_size.x = 0.0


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


func _build_status_card() -> void:
	var col: VBoxContainer = _column(0.0, 0.0, 16.0, 14.0, 366.0, 14.0)
	card = _panel(_style(INK, Color(GOLD.r, GOLD.g, GOLD.b, 0.55), 14, 2, 12.0))
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	card.custom_minimum_size.x = 300.0
	col.add_child(card)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	card.add_child(v)
	card_title = _text(21, GOLD, true)
	v.add_child(card_title)
	hearts = _icon("hearts", 100.0, 28.0)
	hearts.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(hearts)
	stat_row = HBoxContainer.new()
	stat_row.add_theme_constant_override("separation", 6)
	v.add_child(stat_row)
	stat_row.add_child(_icon("coin", 22.0, 22.0))
	gold_label = _text(19, CREAM, true)
	stat_row.add_child(gold_label)
	var gap: Control = Control.new()
	gap.custom_minimum_size.x = 10.0
	stat_row.add_child(gap)
	found_icon = _icon("chest", 24.0, 22.0)
	stat_row.add_child(found_icon)
	found_label = _text(19, CREAM, true)
	stat_row.add_child(found_label)
	var gap2: Control = Control.new()
	gap2.custom_minimum_size.x = 10.0
	stat_row.add_child(gap2)
	snack_icons = _icon("snacks", 60.0, 22.0)
	stat_row.add_child(snack_icons)
	dog_row = HBoxContainer.new()
	dog_row.add_theme_constant_override("separation", 6)
	v.add_child(dog_row)
	dog_row.add_child(_icon("paw", 22.0, 22.0))
	dog_label = _text(17, CREAM, true)
	dog_row.add_child(dog_label)
	dog_meter = Meter.new()
	dog_meter.custom_minimum_size = Vector2(70.0, 14.0)
	dog_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dog_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dog_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dog_row.add_child(dog_meter)
	dog_hp_label = _text(15, SOFT)
	dog_row.add_child(dog_hp_label)
	dog_status = _text(15, SOFT)
	dog_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dog_status.custom_minimum_size.x = 296.0
	v.add_child(dog_status)
	extra_label = _text(14, SOFT)
	extra_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	extra_label.custom_minimum_size.x = 296.0
	v.add_child(extra_label)


func _build_right_column() -> void:
	var col: VBoxContainer = _column(1.0, 0.0, -356.0, 14.0, -16.0, 14.0)
	time_chip = _panel(_style(INK, Color(GOLD.r, GOLD.g, GOLD.b, 0.55), 18, 2, 7.0))
	time_chip.size_flags_horizontal = Control.SIZE_SHRINK_END
	col.add_child(time_chip)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	time_chip.add_child(h)
	time_icon = _icon("sun", 26.0, 26.0)
	h.add_child(time_icon)
	time_text = _text(18, CREAM, true)
	h.add_child(time_text)
	var pad: Control = Control.new()
	pad.custom_minimum_size.x = 4.0
	h.add_child(pad)
	keys_panel = _panel(_style(Color(INK.r, INK.g, INK.b, 0.66), Color(1, 1, 1, 0.12), 12, 1, 9.0))
	keys_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	col.add_child(keys_panel)
	keys_grid = GridContainer.new()
	keys_grid.columns = 2
	keys_grid.add_theme_constant_override("h_separation", 9)
	keys_grid.add_theme_constant_override("v_separation", 3)
	keys_panel.add_child(keys_grid)


func _build_centre() -> void:
	var top: VBoxContainer = _column(0.5, 0.0, -330.0, 16.0, 330.0, 16.0)
	toast_style = _style(INK, TEAL, 14, 2, 11.0)
	toast = _panel(toast_style)
	toast.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	top.add_child(toast)
	toast_text = _text(21, CREAM, true)
	toast_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_child(toast_text)
	toast.visible = false

	var bottom: VBoxContainer = VBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.alignment = BoxContainer.ALIGNMENT_END
	_place(bottom, 0.5, 1.0, 0.5, 1.0, -420.0, -230.0, 420.0, -20.0)
	root.add_child(bottom)
	# A boss's name and health, shown while the fight is on
	boss_panel = _panel(_style(INK, Color(0.95, 0.35, 0.3, 0.7), 14, 2, 9.0))
	boss_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bottom.add_child(boss_panel)
	var bh: HBoxContainer = HBoxContainer.new()
	bh.add_theme_constant_override("separation", 12)
	boss_panel.add_child(bh)
	boss_name = _text(18, CREAM, true)
	bh.add_child(boss_name)
	boss_meter = Meter.new()
	boss_meter.custom_minimum_size = Vector2(360.0, 18.0)
	boss_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boss_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bh.add_child(boss_meter)
	boss_panel.visible = false
	goal = _panel(_style(INK, Color(GOLD.r, GOLD.g, GOLD.b, 0.55), 14, 2, 11.0))
	goal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bottom.add_child(goal)
	var gh: HBoxContainer = HBoxContainer.new()
	gh.add_theme_constant_override("separation", 10)
	goal.add_child(gh)
	var tag: PanelContainer = _panel(_style(GOLD, Color(0, 0, 0, 0), 8, 0, 4.0))
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gh.add_child(tag)
	var tag_text: Label = Label.new()
	tag_text.text = " GOAL "
	tag_text.add_theme_font_override("font", bold)
	tag_text.add_theme_font_size_override("font_size", 14)
	tag_text.add_theme_color_override("font_color", Color(0.12, 0.1, 0.05))
	tag.add_child(tag_text)
	goal_text = _text(19, CREAM)
	gh.add_child(goal_text)
	goal.visible = false

	aim = _icon("aim", 30.0, 30.0)
	_place(aim, 0.5, 0.5, 0.5, 0.5, -15.0, -15.0, 15.0, 15.0)
	root.add_child(aim)
	prompt_col = _column(0.5, 0.5, -380.0, 30.0, 380.0, 30.0)
	prompt = _panel(_style(INK, Color(0, 0, 0, 0), 16, 0, 7.0))
	prompt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	prompt_col.add_child(prompt)
	prompt_text = _text(19, GOLD, true)
	prompt_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_child(prompt_text)
	prompt.visible = false


func _build_menu() -> void:
	shade = ColorRect.new()
	shade.color = Color(0.0, 0.02, 0.06, 0.5)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_place(shade, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0)
	root.add_child(shade)
	shade.visible = false
	log_panel = PanelContainer.new()
	log_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	log_panel.add_theme_stylebox_override("panel", _style(INK_SOLID, GOLD, 20, 3, 22.0))
	_place(log_panel, 0.5, 0.0, 0.5, 1.0, -450.0, 22.0, 450.0, -22.0)
	root.add_child(log_panel)
	menu_box = VBoxContainer.new()
	menu_box.alignment = BoxContainer.ALIGNMENT_CENTER
	menu_box.add_theme_constant_override("separation", 3)
	log_panel.add_child(menu_box)
	log_panel.visible = false


# ---------------------------------------------------------------- names

# Swap in the names Max picked for his dog and ship.
func n(text: String) -> String:
	if dog_name == "Biscuit" and ship_name == "Marlin":
		return text
	var out: String = text.replace("Biscuit", "\u0001")
	out = out.replace("THE MARLIN", "THE " + ship_name.to_upper()).replace("Marlin", ship_name)
	return out.replace("\u0001", dog_name)


# Shows the big panel with a box to type in (a name, or a bug report).
func ask_text(text: String, current: String, max_length: int) -> void:
	show_menu(text)
	name_edit.max_length = max_length
	name_edit.custom_minimum_size.x = 420.0 if max_length <= 20 else 780.0
	name_edit.add_theme_font_size_override("font_size", 26 if max_length <= 20 else 19)
	name_edit.text = current
	if name_edit.get_parent() == null:
		menu_box.add_child(name_edit)
		menu_box.move_child(name_edit, mini(2, menu_box.get_child_count() - 1))
	name_edit.visible = true
	name_edit.grab_focus()
	name_edit.edit()
	name_edit.select_all()


func ask_name(current: String) -> void:
	ask_text(menu_text, current, 14)


func stop_asking() -> void:
	name_edit.release_focus()
	name_edit.visible = false
	if name_edit.get_parent() != null:
		name_edit.get_parent().remove_child(name_edit)


# ---------------------------------------------------------------- every frame

# Show a boss's health at the bottom of the screen. It hides by itself a few seconds after the last blow.
func boss_bar(title: String, part: float) -> void:
	boss_name.text = n(title)
	boss_meter.value = clampf(part, 0.0, 1.0)
	boss_meter.fill = Color(0.95, 0.3, 0.25).lerp(Color(0.4, 0.88, 0.4), smoothstep(0.25, 0.75, part))
	boss_meter.queue_redraw()
	boss_panel.visible = part > 0.0
	boss_bar_time = 12.0


func _process(delta: float) -> void:
	if hearts != null and hearts.visible and hearts.count == 1 and hearts.total > 1:
		heart_clock += delta
		var ph: float = fmod(heart_clock, 0.9)
		hearts.beat = maxf(0.0, 1.0 - ph * 5.0) + 0.6 * maxf(0.0, 1.0 - absf(ph - 0.28) * 7.0)
		hearts.queue_redraw()
		if not heart_logged:
			heart_logged = true
			print("HEARTS last heart beats")
	elif hearts != null and hearts.beat != 0.0:
		hearts.beat = 0.0
		hearts.queue_redraw()
	if gold_flash > 0.0:
		gold_flash = maxf(0.0, gold_flash - delta * 1.6)
		gold_label.pivot_offset = Vector2(0.0, gold_label.size.y * 0.5)  # grow away from the coin
		gold_label.scale = Vector2.ONE * (1.0 + 0.35 * gold_flash)
		gold_label.modulate = Color(1.0, 1.0, 1.0).lerp(Color(1.0, 0.9, 0.3), gold_flash)
	if boss_bar_time > 0.0:
		boss_bar_time -= delta
		if boss_bar_time <= 0.0:
			boss_panel.visible = false
	message_age += delta
	if message_timer > 0.0:
		message_timer -= delta
		if message_timer <= 0.0:
			message_label.text = ""
			toast.visible = false
		else:
			# Slide in at the start, fade away at the end
			toast.modulate.a = clampf(minf(message_age / 0.15, message_timer / 0.35), 0.0, 1.0)
	# Show the next waiting message once the current one has had its moment
	if message_queue.size() > 0 and (message_timer <= 0.0 or message_age >= message_min):
		var next: Array = message_queue.pop_front()
		_show_message(next[0], next[1])
		if next.size() > 2:
			message_min = float(next[2])


# ---------------------------------------------------------------- status

# Everything in the top left card. Keys: mode, title, hearts, max_hearts, gold, found,
# total, snacks, max_snacks, dog, dog_hp, dog_max, dog_status, lines (Array), chart.
func set_status(d: Dictionary) -> void:
	var stamp: String = str(d)
	if stamp == last_status:
		return
	last_status = stamp
	var island: bool = str(d.get("mode", "island")) == "island"
	card_title.text = n(str(d.get("title", "")))
	var gold_now: int = int(d.get("gold", 0))
	if gold_seen >= 0 and gold_now > gold_seen:
		gold_flash = 1.0
		if not gold_logged:
			gold_logged = true
			print("GOLD counter flashes, ", gold_seen, " to ", gold_now)
	gold_seen = gold_now
	gold_label.text = str(gold_now)
	hearts.visible = island
	found_icon.visible = island
	found_label.visible = island
	snack_icons.visible = island
	dog_row.visible = island
	dog_status.visible = island
	var plain: String = card_title.text + "\nGold: " + gold_label.text
	if island:
		hearts.count = int(d.get("hearts", 0))
		hearts.total = int(d.get("max_hearts", 3))
		hearts.custom_minimum_size.x = 31.0 * float(hearts.total) + 4.0
		hearts.queue_redraw()
		found_label.text = str(d.get("found", 0)) + " / " + str(d.get("total", 0))
		snack_icons.count = int(d.get("snacks", 0))
		snack_icons.total = int(d.get("max_snacks", 3))
		snack_icons.custom_minimum_size.x = 17.0 * float(snack_icons.total) + 4.0
		snack_icons.queue_redraw()
		dog_label.text = n(str(d.get("dog", "Biscuit")))
		var hp: int = int(d.get("dog_hp", 0))
		var hp_max: int = maxi(1, int(d.get("dog_max", 1)))
		dog_meter.value = float(hp) / float(hp_max)
		dog_meter.fill = GREEN if hp * 3 > hp_max else RED
		if hp * 3 <= hp_max * 2 and hp * 3 > hp_max:
			dog_meter.fill = Color(1.0, 0.8, 0.3)
		dog_meter.queue_redraw()
		dog_hp_label.text = str(hp) + "/" + str(hp_max)
		dog_status.text = n(str(d.get("dog_status", "")))
		dog_status.add_theme_color_override("font_color", RED if dog_status.text.contains("under attack") or dog_status.text.contains("worn out") else SOFT)
		plain += "\nTreasure: " + found_label.text + "\nHearts: " + str(hearts.count) + "\nSnacks: " + str(snack_icons.count) + "\n" + dog_label.text + ": " + dog_status.text
	var extra: String = ""
	for line in d.get("lines", []):
		if extra != "":
			extra += "\n"
		extra += str(line)
	sea_view = not island
	extra_label.custom_minimum_size.x = 296.0 if island else 430.0
	extra_label.add_theme_font_size_override("font_size", 14 if island else 15)
	extra_label.text = n(extra)
	extra_label.visible = extra != ""
	stats_label.text = plain + "\n" + extra_label.text


func set_stats(text: String) -> void:
	stats_label.text = n(text)


func set_time(text: String) -> void:
	var shown: String = n(text).replace("  -  ", "  ·  ")
	if time_label.text == shown:
		return
	time_label.text = shown
	time_text.text = shown
	var want: String = "moon" if shown.contains("Night") else "sun"
	if time_icon.kind != want:
		time_icon.kind = want
		time_icon.queue_redraw()


func set_hint(text: String) -> void:
	var shown: String = n(text)
	if hint_label.text == shown:
		return
	hint_label.text = shown
	_fit(goal_text, shown, 19, 700.0)
	goal.visible = shown != "" and world_shown


func set_target(text: String) -> void:
	var shown: String = n(text)
	if target_label.text == shown:
		return
	target_label.text = shown
	_fit(prompt_text, shown, 19, 700.0)
	prompt.visible = shown != "" and world_shown


# At sea the prompt sits lower, below the chart list on the left.
func set_target_low(low: bool) -> void:
	prompt_col.offset_top = 150.0 if low else 30.0
	prompt_col.offset_bottom = 150.0 if low else 30.0


# ---------------------------------------------------------------- messages

# Messages that arrive on top of each other wait their turn, so none is missed.
func message(text: String, seconds: float = 3.0, important: bool = false) -> void:
	var shown: String = n(text)
	if important and not keep.has(shown):
		keep.append(shown)  # remembered, so it comes back if something urgent cuts it short
		if keep.size() > 12:
			keep.pop_front()
	if queue_messages and message_timer > 0.0:
		if message_label.text == shown:
			message_timer = maxf(message_timer, seconds)
			return
		if message_age < message_min or message_queue.size() > 0:
			for row in message_queue:
				if row[0] == shown:
					return
			# news that must not be lost, like a treasure coming aboard, may wait even in a full queue
			if important and message_queue.size() < 8:
				# it goes ahead of the routine lines that are waiting, behind any earlier treasure news
				var ahead: int = 0
				while ahead < message_queue.size() and (keep.has(str(message_queue[ahead][0])) or message_queue[ahead].size() > 2):
					ahead += 1
				message_queue.insert(ahead, [shown, seconds])
			elif message_queue.size() < 4:
				message_queue.append([shown, seconds])
			# with the queue full an ordinary message is dropped: it must not wipe out the banner on screen
			return
	_show_message(shown, seconds)


# For things Max must see this instant, like getting hurt: jumps the queue.
func message_now(text: String, seconds: float = 3.0) -> void:
	if message_timer > 0.0 and message_label.text != n(text) and not message_label.text.begins_with("Ouch!") and (message_age < 2.2 or message_min - message_age > 1.5 or (message_age < 3.5 and keep.has(message_label.text))):
		# the banner it interrupts has not had its time yet: it comes back next, with what is left of its hold.
		# (An "Ouch!" banner never comes back: its heart count would be out of date.)
		# With the queue full the last ordinary one makes room.
		message_queue.push_front([message_label.text, maxf(2.5, message_timer), maxf(MESSAGE_MIN, message_min - message_age)])
		if message_queue.size() > 8:
			message_queue.pop_back()
	_show_message(n(text), seconds)


# A big moment: stays up for at least hold seconds before the next message may replace it.
func message_hold(text: String, seconds: float, hold: float) -> void:
	message_now(text, seconds)
	message_min = hold


# Drops waiting banners that are out of date (any that contain one of the words).
func forget(words: Array) -> void:
	var rows: Array = []
	for row in message_queue:
		var stale: bool = false
		for w in words:
			if str(row[0]).contains(str(w)):
				stale = true
		if not stale:
			rows.append(row)
	message_queue = rows


# Takes the place of the message on screen, which is now out of date and must not come back.
func message_swap(text: String, seconds: float, hold: float) -> void:
	if message_timer > 0.0 and message_age < 3.5 and keep.has(message_label.text) and message_label.text != n(text):
		message_queue.push_front([message_label.text, maxf(3.0, message_timer)])  # treasure, badge or wish news is not swapped away unread
	_show_message(n(text), seconds)
	message_min = hold


func _show_message(shown: String, seconds: float) -> void:
	# treasure, badge and wish news stays long enough to be read before an ordinary line may take its place
	message_min = 3.5 if keep.has(shown) else MESSAGE_MIN
	message_label.text = shown
	message_timer = seconds
	message_age = 0.0
	history.append(shown)
	if history.size() > 16:
		history.pop_front()
	# The border colour says what kind of news it is
	var edge: Color = TEAL
	if shown.begins_with("Ouch") or shown.begins_with("Hot!") or shown.contains("knocked out") or shown.contains("under attack"):
		edge = RED
	elif shown.contains("VICTORY") or shown.contains("gold") or shown.contains("BADGE") or shown.contains("EARNED") or shown.contains("!  +"):
		edge = GOLD
	toast_style.border_color = edge
	_fit(toast_text, shown, 21, 340.0 if sea_view else 620.0)
	toast.visible = shown != "" and world_shown
	toast.modulate.a = 0.0


# ---------------------------------------------------------------- the big panel

func set_log(text: String) -> void:
	var shown: String = n(text)
	if log_label.text == shown:
		return
	log_label.text = shown
	if log_panel.visible and name_edit.get_parent() == null:
		log_panel.visible = false
		_render_menu(shown)
		log_panel.visible = true


func show_menu(text: String) -> void:
	log_label.text = n(text)
	menu_text = text
	# Rebuilding the rows inside a panel that is already showing left it blank and far too tall
	# (pressing G, V or 0 in the main menu), so it is always rebuilt hidden, like a fresh open.
	log_panel.visible = false
	_render_menu(log_label.text)
	log_panel.visible = true
	shade.visible = true
	# The title screen lets the island show through; other menus stay solid for reading
	var is_title: bool = text.begins_with("F U L L")
	shade.color = Color(0.0, 0.02, 0.06, 0.12 if is_title else 0.5)
	log_panel.add_theme_stylebox_override("panel", _style(Color(INK_SOLID.r, INK_SOLID.g, INK_SOLID.b, 0.8) if is_title else INK_SOLID, GOLD, 20, 3, 22.0))
	_set_world_text_visible(false)
	_free_mouse(true)


func hide_menu() -> void:
	log_panel.visible = false
	shade.visible = false
	_set_world_text_visible(true)
	_free_mouse(false)


func toggle_log() -> void:
	if log_panel.visible:
		hide_menu()
	else:
		show_menu(log_label.text)


# Menus can be clicked, so the pointer shows while one is open.
func _free_mouse(free: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if free else Input.MOUSE_MODE_CAPTURED


func _set_world_text_visible(shown: bool) -> void:
	world_shown = shown
	card.visible = shown
	time_chip.visible = shown
	keys_panel.visible = shown
	aim.visible = shown
	radar.visible = shown
	goal.visible = shown and hint_label.text != ""
	prompt.visible = shown and target_label.text != ""
	toast.visible = shown and message_timer > 0.0 and message_label.text != ""


# How tall a line of menu text will be at full size, to see whether everything fits.
func _line_height(line: String) -> float:
	var clean: String = line.strip_edges()
	if clean == "":
		return 9.0
	var m: RegExMatch = row_re.search(line)
	if m != null:
		if m.get_string(2) == "X" or m.get_string(2).strip_edges() == "":
			return 25.0 * ceilf(float(clean.length()) / 96.0)
		return 41.0 + 22.0 * floorf(float(clean.length()) / 86.0)
	return 28.0 * ceilf(float(clean.length()) / 92.0)


func _key_code(key: String) -> int:
	var k: String = key.strip_edges().to_upper()
	if k.length() == 1:
		var u: int = k.unicode_at(0)
		if (u >= 48 and u <= 57) or (u >= 65 and u <= 90):
			return u
	if k == "F2":
		return KEY_F2
	if k == "F11":
		return KEY_F11
	if k == "+":
		return KEY_EQUAL
	if k == "-":
		return KEY_MINUS
	return 0


# Turns plain menu text into a laid-out panel: a title, key rows that can be clicked,
# tick-box rows for badges and treasure, and ordinary lines.
func _render_menu(text: String) -> void:
	if name_edit != null and name_edit.get_parent() == menu_box:
		menu_box.remove_child(name_edit)
	for c in menu_box.get_children():
		menu_box.remove_child(c)
		c.queue_free()
	var lines: PackedStringArray = text.split("\n")
	while lines.size() > 0 and lines[lines.size() - 1].strip_edges() == "":
		lines.remove_at(lines.size() - 1)
	if lines.size() == 0:
		return
	var total: float = 78.0
	var ticks: int = 0
	var longest_tick: int = 0
	for i in range(1, lines.size()):
		total += _line_height(lines[i])
		var m0: RegExMatch = row_re.search(lines[i])
		if m0 != null and (m0.get_string(2) == "X" or m0.get_string(2).strip_edges() == ""):
			ticks += 1
			longest_tick = maxi(longest_tick, lines[i].length())
	# Long lists of short tick-box lines go in two columns
	var two_cols: bool = ticks >= 9 and longest_tick <= 78
	if two_cols:
		total -= float(ticks / 2) * 25.0
	var k: float = clampf(600.0 / total, 0.54, 1.0)
	var fs: int = int(round(18.0 * k))
	# Title, with any note in brackets underneath
	var title: String = lines[0].strip_edges()
	var note: String = ""
	var cut: int = title.find("     ")
	if cut > 0:
		note = title.substr(cut).strip_edges()
		title = title.substr(0, cut).strip_edges()
		if note.begins_with("(") and note.ends_with(")"):
			note = note.substr(1, note.length() - 2)
	var title_size: int = int(round(32.0 * maxf(k, 0.8)))
	if title.begins_with("F U L L"):
		title_size = 60  # the game's name on the title screen
	var title_label: Label = _text(title_size, GOLD, true)
	title_label.add_theme_constant_override("outline_size", 12 if title_size >= 60 else 6)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.text = title
	menu_box.add_child(title_label)
	if note != "":
		var note_label: Label = _text(maxi(12, fs - 3), SOFT)
		note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note_label.text = note
		menu_box.add_child(note_label)
	var rule: ColorRect = ColorRect.new()
	rule.color = Color(GOLD.r, GOLD.g, GOLD.b, 0.6)
	rule.custom_minimum_size = Vector2(0, 2)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_box.add_child(rule)
	var grid: GridContainer = null
	for i in range(1, lines.size()):
		var line: String = lines[i]
		var clean: String = line.strip_edges()
		var m: RegExMatch = row_re.search(line)
		var is_tick: bool = m != null and (m.get_string(2) == "X" or m.get_string(2).strip_edges() == "")
		if two_cols and is_tick:
			if grid == null:
				grid = GridContainer.new()
				grid.columns = 2
				grid.add_theme_constant_override("h_separation", 14)
				grid.add_theme_constant_override("v_separation", 2)
				menu_box.add_child(grid)
			grid.add_child(_tick_row(m.get_string(2) == "X", m.get_string(3), maxi(11, fs - 3), 400.0))
			continue
		grid = null
		if clean == "":
			var space: Control = Control.new()
			space.custom_minimum_size = Vector2(0, 7.0 * k)
			space.mouse_filter = Control.MOUSE_FILTER_IGNORE
			menu_box.add_child(space)
		elif is_tick:
			menu_box.add_child(_tick_row(m.get_string(2) == "X", m.get_string(3), fs - 1, 820.0))
		elif m != null:
			menu_box.add_child(_key_row(m.get_string(2), m.get_string(3), m.get_string(1) != "", fs))
		elif clean.begins_with("Press E"):
			menu_box.add_child(_big_button(clean, fs))
		else:
			var para: Label = _text(fs, CREAM)
			if clean.begins_with("Gold: "):
				para = _text(fs + 2, GOLD, true)
			elif clean.begins_with("(") or clean.begins_with("Gamepad") or clean.begins_with("Already aboard") or clean.begins_with("Version"):
				para = _text(maxi(11, fs - 3), SOFT)
			para.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			para.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			para.custom_minimum_size.x = 820.0
			para.text = clean
			menu_box.add_child(para)


func _keycap(key: String, fs: int) -> PanelContainer:
	var cap: PanelContainer = _panel(_style(Color(0.96, 0.93, 0.84), Color(0.55, 0.5, 0.4), 6, 2, 2.0))
	cap.custom_minimum_size = Vector2(float(fs) * 1.9, float(fs) * 1.5)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l: Label = Label.new()
	l.text = key.strip_edges()
	l.add_theme_font_override("font", bold)
	l.add_theme_font_size_override("font_size", maxi(10, fs - 2))
	l.add_theme_color_override("font_color", Color(0.12, 0.12, 0.18))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_child(l)
	return cap


func _key_row(key: String, body: String, selected: bool, fs: int) -> PanelContainer:
	var idle: StyleBoxFlat = _style(Color(1.0, 1.0, 1.0, 0.06), Color(0, 0, 0, 0), 9, 0, 4.0)
	if selected:
		idle = _style(Color(GOLD.r, GOLD.g, GOLD.b, 0.28), GOLD, 9, 2, 4.0)
	var row: PanelContainer = _panel(idle)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(h)
	h.add_child(_keycap(key, fs))
	# "Name  -  25 gold.  What it does" becomes a name, a note and a price tag
	var name_part: String = body
	var rest: String = ""
	var price: String = ""
	var dash: int = body.find("  -  ")
	if dash > 0:
		name_part = body.substr(0, dash).strip_edges()
		rest = body.substr(dash + 5).strip_edges()
		var pm: RegExMatch = price_re.search(rest)
		if pm != null:
			price = pm.get_string(1)
			rest = pm.get_string(2)
	var name_label: Label = _text(fs, CREAM, true)
	name_label.text = name_part
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if rest == "":
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	h.add_child(name_label)
	if rest != "":
		var done: bool = rest.contains("BOUGHT") or rest.contains("HIRED")
		var rest_label: Label = _text(maxi(11, fs - 3), GREEN if done else SOFT, done)
		rest_label.text = rest
		rest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rest_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rest_label.custom_minimum_size.x = 320.0  # a wrapping label with no width asks for a huge height
		rest_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(rest_label)
	if price != "":
		var tag: PanelContainer = _panel(_style(Color(0.2, 0.15, 0.02, 0.9), GOLD, 9, 1, 4.0))
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var th: HBoxContainer = HBoxContainer.new()
		th.add_theme_constant_override("separation", 5)
		tag.add_child(th)
		th.add_child(_icon("coin", float(fs), float(fs)))
		var price_label: Label = _text(maxi(11, fs - 2), GOLD, true)
		price_label.text = price.replace(" gold", "")
		th.add_child(price_label)
		h.add_child(tag)
	var code: int = _key_code(key)
	if code != 0:
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.gui_input.connect(_on_row_input.bind(code))
		if not selected:
			var hover: StyleBoxFlat = _style(Color(GOLD.r, GOLD.g, GOLD.b, 0.2), Color(GOLD.r, GOLD.g, GOLD.b, 0.7), 9, 1, 4.0)
			row.mouse_entered.connect(_on_row_hover.bind(row, hover))
			row.mouse_exited.connect(_on_row_hover.bind(row, idle))
	return row


func _tick_row(done: bool, body: String, fs: int, width: float) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: PanelContainer = _panel(_style(Color(0.2, 0.75, 0.35) if done else Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.35), 5, 1, 0.0))
	box.custom_minimum_size = Vector2(float(fs) * 1.15, float(fs) * 1.15)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if done:
		box.add_child(_icon("tick", float(fs), float(fs)))
	h.add_child(box)
	var l: Label = _text(fs, CREAM if done else SOFT)
	l.text = body.strip_edges()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width - float(fs) * 1.15 - 12.0
	h.add_child(l)
	return h


func _big_button(text: String, fs: int) -> PanelContainer:
	var idle: StyleBoxFlat = _style(GOLD, Color(1.0, 0.95, 0.7), 14, 3, 10.0)
	var b: PanelContainer = _panel(idle)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var l: Label = Label.new()
	l.text = "   " + text + "   "
	l.add_theme_font_override("font", bold)
	l.add_theme_font_size_override("font_size", fs + 6)
	l.add_theme_color_override("font_color", Color(0.14, 0.1, 0.03))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.gui_input.connect(_on_row_input.bind(KEY_E))
	var hover: StyleBoxFlat = _style(Color(1.0, 0.9, 0.5), Color(1.0, 1.0, 1.0), 14, 3, 10.0)
	b.mouse_entered.connect(_on_row_hover.bind(b, hover))
	b.mouse_exited.connect(_on_row_hover.bind(b, idle))
	return b


func _on_row_input(event: InputEvent, code: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		menu_key.emit(code)


func _on_row_hover(row: PanelContainer, style: StyleBoxFlat) -> void:
	if is_instance_valid(row):
		row.add_theme_stylebox_override("panel", style)


# ---------------------------------------------------------------- key list

func set_keys(text: String) -> void:
	full_keys = text
	_refresh_keys()


func set_help(shown: bool) -> void:
	help_shown = shown
	_refresh_keys()


func _refresh_keys() -> void:
	for c in keys_grid.get_children():
		keys_grid.remove_child(c)
		c.queue_free()
	var rows: Array = []
	var foot: String = ""
	if help_shown:
		keys_label.text = n(full_keys) + "\nF3  take a photo\nF2  report a bug\nH  hide this list"
		for line in keys_label.text.split("\n"):
			var cut: int = line.find("  ")
			if cut > 0:
				rows.append([line.substr(0, cut).strip_edges(), line.substr(cut).strip_edges()])
			elif line.strip_edges() != "":
				foot = line.strip_edges()
	else:
		keys_label.text = "H  show the controls"
		rows.append(["H", "show the controls"])
	for row in rows:
		var cap: PanelContainer = _panel(_style(Color(0.96, 0.93, 0.84, 0.95), Color(0.55, 0.5, 0.4), 5, 1, 1.0))
		cap.size_flags_horizontal = Control.SIZE_SHRINK_END
		var k: Label = Label.new()
		k.text = " " + str(row[0]) + " "
		k.add_theme_font_override("font", bold)
		k.add_theme_font_size_override("font_size", 12)
		k.add_theme_color_override("font_color", Color(0.12, 0.12, 0.18))
		k.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap.add_child(k)
		keys_grid.add_child(cap)
		var what: Label = _text(13, CREAM)
		what.text = str(row[1])
		keys_grid.add_child(what)
	if foot != "":
		keys_grid.add_child(Control.new())
		var ver: Label = _text(11, SOFT)
		ver.text = foot
		keys_grid.add_child(ver)
