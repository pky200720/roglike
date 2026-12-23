extends RefCounted

const GOLD := Color("ebc88b")
const WHITE := Color("f6ead1")
const JADE := Color("a3dcd0")
const NIGHT := Color("10252b")
const RUST := Color("a83927")
static var regular: SystemFont
static var brush: SystemFont
static var disk: GradientTexture2D

# A shared alpha mask lets the compatibility renderer batch small round details.
static func dot(canvas: CanvasItem, pos: Vector2, radius: float, color: Color) -> void:
	if disk==null:
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0,0.94,1.0])
		ramp.colors = PackedColorArray([Color.WHITE,Color.WHITE,Color(1,1,1,0)])
		disk = GradientTexture2D.new()
		disk.width = 64
		disk.height = 64
		disk.fill = GradientTexture2D.FILL_RADIAL
		disk.fill_from = Vector2(0.5,0.5)
		disk.fill_to = Vector2(1,0.5)
		disk.gradient = ramp
	var size := Vector2.ONE*radius
	canvas.draw_texture_rect(disk,Rect2(pos-size,size*2),false,color)

static func font(calligraphy := false) -> SystemFont:
	if not regular:
		regular = SystemFont.new()
		regular.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","SimHei"])
		brush = SystemFont.new()
		brush.font_names = PackedStringArray(["KaiTi","STKaiti","SimSun","Microsoft YaHei"])
	return brush if calligraphy else regular

static func box(bg: Color, edge: Color, width := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(width)
	s.set_corner_radius_all(3)
	return s

static func label(parent: Node, words: String, rect: Rect2, size := 18, color := WHITE, calligraphy := false) -> Label:
	var l := Label.new()
	l.text = words
	l.position = rect.position
	l.size = rect.size
	l.add_theme_font_override("font", font(calligraphy))
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

static func button(parent: Node, words: String, rect: Rect2, action: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = words
	b.position = rect.position
	b.size = rect.size
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",font())
	b.add_theme_font_size_override("font_size",20 if rect.size.y>42 else 16)
	b.add_theme_stylebox_override("normal",box(RUST if primary else NIGHT, GOLD if primary else Color("577075")))
	b.add_theme_stylebox_override("hover",box(Color("c74c30") if primary else Color("24454a"),GOLD))
	b.add_theme_stylebox_override("pressed",box(Color("733123"),WHITE,2))
	b.add_theme_stylebox_override("focus",box(Color.TRANSPARENT, GOLD,2))
	b.add_theme_color_override("font_color",WHITE)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

static func veil(parent: Node, panel_rect: Rect2) -> ColorRect:
	var shade := ColorRect.new()
	shade.size = Vector2(1280,720)
	shade.color = Color("031116bd")
	parent.add_child(shade)
	var panel := Panel.new()
	panel.position = panel_rect.position
	panel.size = panel_rect.size
	panel.add_theme_stylebox_override("panel",box(Color("132c31"),GOLD,2))
	shade.add_child(panel)
	return shade
