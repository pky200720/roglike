extends CanvasLayer
## Pausable battlefield beneath a single always-active decision surface.
const Paper = preload("res://ui/paper.gd")
const B = preload("res://m2/build.gd")
const TINT := [Color("f3e8d2"),Color("95dec0"),Color("94cbff"),Color("dbb2ff")]
var top: Control
var label_hp: Label
var wave: Label
var purse: Label
var cd: Label
var tip: Label
var gear: Label
var panel: Control
var actions := []
var delay := 0.0
var focus: Button
var generation := 0
var game
var build
var ready_for_input := false
var previous := []
var mode := ""
@onready var room := get_parent()

func _ready() -> void:
	layer = 3
	process_mode = PROCESS_MODE_ALWAYS
	top = Control.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label_hp = Paper.label(top,"",Rect2(20,9,276,41),19,Paper.JADE)
	wave = Paper.label(top,"",Rect2(294,9,311,41),18,Paper.GOLD)
	purse = Paper.label(top,"",Rect2(608,9,223,41),17)
	cd = Paper.label(top,"",Rect2(828,9,168,41),17,Paper.JADE)
	Paper.button(top,"重试  R",Rect2(999,10,100,38),room.reset_room).focus_mode = Control.FOCUS_NONE
	Paper.button(top,"暂停  Esc",Rect2(1110,10,135,38),room.pause_room).focus_mode = Control.FOCUS_NONE
	tip = Paper.label(top,"",Rect2(65,65,1150,38),18,Paper.GOLD)
	gear = Paper.label(top,"",Rect2(10,661,1260,55),17,Paper.WHITE)

func names(slots: Dictionary) -> String:
	var result := PackedStringArray()
	for id in slots:
		result.append(build.catalog()[id][0]+(" ×%d"%slots[id] if slots[id]>1 else ""))
	return "白板" if result.is_empty() else "  ·  ".join(result)

func path_name() -> String:
	match build.path:
		"fan": return "财可通神"
		"ledger": return "生死账簿"
	return "算盘"

func deal_name() -> String:
	return {"legs":"双腿","life":"阳寿","":"未签约"}[build.deal]

func update_battle() -> void:
	var p = room.player
	var enemy = room.fight
	var cooldown := ceili(p.recharge*10)
	var flash: bool = room.clock<3.5 and game.links_note!=""
	var manual: bool = room.held or not p.stick.is_zero_approx()
	# A kill and a reinforcement can leave living unchanged on the same tick.
	var values := [p.hp,build.shield,build.coins,enemy.living,enemy.spawned,cooldown,p.dash_stock,p.tea,flash,manual,enemy.hint,room.clock<4,build.mileage>=180,build.heals_left]
	if values==previous:
		return
	previous = values
	label_hp.text = "生命 %d / %d    盾 %d / 24"%[p.hp,build.max_hp(),build.shield]
	label_hp.modulate = Color("ff967f") if p.hp<=25 else Color.WHITE
	wave.text = "第 %d / 5 波    敌 %d    %s %d 级"%[game.wave,enemy.living,path_name(),build.level]
	purse.text = "铜钱 %d    当票 %d"%[build.coins,game.tickets]
	cd.text = "双腿已当" if build.deal=="legs" else ("闪避就绪" if cooldown==0 else "闪避 %.1f 秒"%(cooldown/10.0))
	var automatic: bool = build.automatic()
	var mode_name := "手动" if not automatic else ("手动接管" if manual else "自动攻击")
	if p.tea:
		mode_name += " · 喝茶"
	gear.text = mode_name+"    ｜    "+names(build.slots)
	if build.combos:
		gear.text += "    ｜    "+"  ".join(build.combos)
	var attack_tip := "「自作主张」已装入    ·    松开左键自动攻击，按住接管" if automatic else "按住左键射击    ·    装入「自作主张」才能自动攻击"
	tip.text = [attack_tip if automatic else "WASD 移动    ·    鼠标瞄准，按住左键射击    ·    右键归珠",
		"引路幡锁定后向侧面移动    ·    空格闪避",
		"本波清场后可选择算盘进化方向",
		attack_tip,
		"最后一波    ·    先处理远程，留意脚下红圈"][game.wave-1]
	if game.wave==1 and enemy.hint:
		tip.text = "内圈扩满前离开红圈    ·    空格闪避，起步短暂无敌"
	if build.deal=="legs":
		tip.text = "双腿已当    ·    不能移动或闪避，射程 720，每两秒 +4 盾"
	elif build.deal=="life" and room.clock>=4:
		tip.text = "阳寿已当    ·    生命上限减半，伤害加成 +100%"
	if flash:
		tip.text = game.links_note
	if room.book.error:
		tip.text = "本次进度仅保留在当前程序内，写盘失败"

func item(text: String, box: Rect2, size := 18, color := Paper.WHITE, brush := false):
	return Paper.label(panel,text,box,size,color,brush)

func line(text: String, y: float, size := 18, color := Paper.WHITE):
	return item(text,Rect2(135,y,1010,35),size,color)

func stroke(y: float) -> void:
	var bar := ColorRect.new()
	bar.position = Vector2(164,y)
	bar.size = Vector2(952,1)
	bar.color = Color("48605e")
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(bar)

func button(title: String, box: Rect2, action: Callable, highlight := false, initial := false) -> Button:
	var btn := Paper.button(panel,title,box,perform.bind(generation,action),highlight)
	btn.disabled = true
	actions.append(btn)
	if initial or not focus:
		focus = btn
	return btn

func perform(token: int, action: Callable) -> void:
	if token!=generation or not ready_for_input:
		return
	ready_for_input = false
	for btn in actions:
		btn.disabled = true
	action.call()

func select(action: Callable) -> void:
	if action.call():
		room.transition()
	else:
		refresh()

func _input(event: InputEvent) -> void:
	# Never convert a queued dodge into a focused purchase or reward.
	if panel and event is InputEventKey and (event.physical_keycode==KEY_SPACE or event.keycode==KEY_SPACE):
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not panel or ready_for_input:
		return
	delay = maxf(0,delay-delta)
	panel.modulate.a = 1.0-delay*2.5
	if delay<=0:
		for btn in actions:
			btn.disabled = false
		ready_for_input = true
		if focus:
			focus.grab_focus()

func refresh() -> void:
	reset_surface()
	if top.visible:
		return
	show_choice()

func reset_surface() -> void:
	generation += 1
	actions.clear()
	focus = null
	previous.clear()
	if panel:
		remove_child(panel)
		panel.queue_free()
		panel = null
	game = room.game
	build = game.build
	mode = game.phase
	top.visible = mode=="fight"
	if top.visible:
		update_battle()
		return
	ready_for_input = false
	delay = 0.20

func equipment_line() -> String:
	return "%s %d 级    /    %d 槽    %s"%[path_name(),build.level,build.slots.size(),names(build.slots)]

func show_choice() -> void:
	panel = Paper.veil(self,Rect2(116,68,1048,584))
	var titles := {"draw":"开铺抽取","reward":"清场选赏","replace":"六槽已满","evolve":"算盘进化","contract":"能力典当","sign":"落印确认","won":"五波尽破","lost":"掌柜倒下了"}
	item(titles[mode],Rect2(155,89,300,63),39,Paper.GOLD,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var summary := "常夜    /    生命 %d / %d    盾 %d    /    铜钱 %d    当票 %d"%[game.hp,build.max_hp(),build.shield,build.coins,game.tickets]
	item(summary,Rect2(450,102,663,38),18,Paper.JADE).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stroke(165)
	match mode:
		"draw": opening()
		"reward": rewards()
		"evolve": branch()
		"replace": swap()
		"contract": trade()
		"sign": confirm_trade()
		"won","lost": result()
	stroke(538)
	var footer := equipment_line()
	line(footer,548,17,Paper.WHITE)
	var hint := "Esc 返回标题并保留选择    ·    选择期间战斗暂停"
	if build.combos:
		hint = "已点亮    "+"    /    ".join(build.combos)
	elif build.rank("split") and build.rank("echo"):
		hint = "账簿线索    /    还缺一声炸响"
	if mode in ["won","lost"]:
		hint = "当票仅在本次运行内结转    ·    铜钱、契约和装备于收铺时清空"
		if game.links_note!="" and mode=="won":
			hint = game.links_note
	elif mode=="draw":
		hint = "白 50%      绿 30%      蓝 15%      紫 5%        /        Esc 返回标题"
	elif mode in ["sign","replace"]:
		hint = "Esc 取消    ·    确认后生效"
	if room.book.error:
		hint = "写盘失败，当前进度仅保留在本次运行内"
	line(hint,591,16,Paper.JADE)

func trait_detail(id: String) -> String:
	return build.catalog()[id][2]

func opening_title(grade: int) -> void:
	line("今夜得了一把  ·  "+B.GRADES[grade]+"品算盘",190,27,TINT[grade])

func opening(tool_name := "算盘", guide := "按住左键射击。只有装入「自作主张」才会自动攻击。", equip := Callable()) -> void:
	var in_shop := equip.is_valid()
	if not in_shop:
		equip = game.take_opening
	var grade: int = game.opening.grade
	opening_title(grade)
	var items: Array = game.opening.items
	if items.is_empty():
		line("白板没有初始词条，选定后送一次清场奖励重掷。",270,21)
		line(guide,321,18,Paper.JADE)
	else:
		for i in items.size():
			var key: String = items[i]
			var x := 640.0+(i-(items.size()-1)*0.5)*313.0
			item(build.catalog()[key][0],Rect2(x-150,245,300,44),23,TINT[grade])
			item(trait_detail(key),Rect2(x-154,295,308,39),16)
			if items.size()>1:
				button("只拆下这一条",Rect2(x-96,352,192,40),select.bind(equip.bind(key)))
		if items.size()>1:
			line("拆下单条装到白板会销毁其余词条",399,15,Paper.GOLD)
	var label := "装备这把"+tool_name if in_shop else "带上"+tool_name+"出门"
	button(label,Rect2(364,452,248,56),select.bind(equip),true,true)
	if not game.paid and game.tickets>=2:
		button("再抽一次    −2 当票",Rect2(654,452,265,56),select.bind(game.redraw))
	else:
		item("已再抽一次" if game.paid else "再抽需 2 张当票",Rect2(636,456,250,48),17,Color("a2b7b4"))

func card(x: float, width: float, title: String, detail: String, name: String, action: Callable) -> void:
	var shape := Panel.new()
	shape.position = Vector2(x,236)
	shape.size = Vector2(width,201)
	shape.add_theme_stylebox_override("panel",Paper.box(Color("1a373b"),Color("426163")))
	panel.add_child(shape)
	item(title,Rect2(x,254,width,44),23,Paper.GOLD)
	item(detail,Rect2(x+4,297,width-8,48),16)
	button(name,Rect2(x+24,365,width-48,48),select.bind(action))

func reward_caption() -> String:
	return "第 %d 波结清    ·    铜钱共 15    ·    当票 +1    ·    %s升至 %d 级"%[game.wave,path_name(),build.level]

func reward_hint() -> String:
	return "领完即收铺" if game.wave==5 else "选择后继续"

func trait_title(id: String) -> String:
	return build.catalog()[id][0]

func rewards() -> void:
	line(reward_caption(),180,19,Paper.JADE)
	for i in 3:
		var id: String = game.choices[i]
		var info: Array = build.catalog().get(id,B.EXTRA.get(id,[]))
		var title: String = info[0]
		var action := "领取"
		if id in build.catalog():
			title = trait_title(id)+"   %d / %d"%[build.rank(id)+1,info[1]]
			if not build.has_room(id):
				action = "预览替换"
			elif build.rank(id):
				action = "升级"
			else:
				action = "装入"
		var detail: String = trait_detail(id) if id in build.catalog() else info[-1]
		if id in build.catalog() and build.has_room(id) and not build.rank(id):
			var diff: Dictionary = build.preview(id,"")
			if diff.new:
				detail += "\n可点亮 · "+"、".join(diff.new)
		card(160+i*326,308,title,detail,action,game.choose.bind(id))
	if build.rerolls:
		button("重掷这三项    × 1",Rect2(500,461,280,49),select.bind(game.reroll))
	else:
		line("三选一    /    "+reward_hint(),462,17,Paper.JADE)

func branch() -> void:
	line("四级    ·    选择算盘的进化方向",181,19,Paper.JADE)
	card(164,462,"财可通神","每次扇射三枚，各 55% 伤害，左右偏转 18°","选清群路线",game.evolve.bind("fan"))
	card(654,462,"生死账簿","连续三次命中同一敌人，追加 200% 伤害","选追单路线",game.evolve.bind("ledger"))
	line("进化不占槽位    ·    选定后再领取奖励",464,17)

func swap() -> void:
	line("装入「"+build.catalog()[game.pending][0]+"」    ·    选一条替换，原等级将丢失",181,20,Paper.GOLD)
	for i in 6:
		var id: String = build.slots.keys()[i]
		var diff: Dictionary = build.preview(game.pending,id)
		var change := "联动不变"
		if diff.lost or diff.new:
			change = ("失去 "+"、".join(diff.lost) if diff.lost else "")+("  点亮 "+"、".join(diff.new) if diff.new else "")
		if id=="seek":
			change = "恢复手动攻击"+("  ·  "+change if diff.new else "")
		var x := 162+(i%3)*326
		var y := 231+floori(i/3.0)*109
		button("换下 %s ×%d"%[build.catalog()[id][0],build.rank(id)],Rect2(x,y,303,48),select.bind(game.replace.bind(id)))
		item(change,Rect2(x-5,y+50,313,35),15,Paper.GOLD)
	button("取消替换",Rect2(524,468,232,47),select.bind(game.replace.bind("")),false,true)

func trade() -> void:
	line("可当掉一种本事，换来剩余战斗的优势。契约只持续到本局结束。",181,19,Paper.JADE)
	if "legs" in game.contracts:
		card(164,462,"当掉双腿","不能移动或闪避，射程翻倍，每 2 秒 +4 盾","查看双腿契约",game.offer.bind("legs"))
	else:
		item("余下场地不适合定点战斗",Rect2(164,288,462,70),19)
	card(654,462,"当掉阳寿","生命上限减半，伤害加成 +100%","查看阳寿契约",game.offer.bind("life"))
	button("不签，照常出门",Rect2(510,463,260,49),select.bind(game.offer.bind("")),false,true)

func legs_hint() -> String:
	return "不能移动、不能闪避，仍可瞄准和归珠"

func confirm_trade() -> void:
	var legs: bool = game.pending=="legs"
	line("典当双腿" if legs else "典当阳寿",205,29,Paper.GOLD)
	line(legs_hint() if legs else "当前生命 %d / 100  →  %d / 50"%[game.hp,mini(game.hp,50)],276,22)
	line("射程 360 → 720    ·    每 2 秒 +4 护盾，上限 24" if legs else "伤害加成 +100%，与磨刃加成相加",332,19,Paper.JADE)
	button("再想想",Rect2(364,432,250,54),select.bind(game.sign.bind(false)),false,true)
	button("确认落印",Rect2(665,432,250,54),select.bind(game.sign.bind(true)),true)

func result() -> void:
	line("%s    ·    第 %d 波    ·    战斗 %.1f 秒    ·    本局获得 %d 张当票"%[deal_name(),game.wave,game.time,game.earned],197,22,Paper.GOLD)
	line("击破 %d    /    出手 %d    /    命中 %d    /    损失生命 %d"%[game.kills,game.shots,game.hits,game.damage],268,19)
	line("全程无伤" if game.first_hurt<0 else "首次受伤 %.1f 秒"%game.first_hurt,315,18,Paper.JADE)
	line(("发现联动    "+"   ".join(build.found)) if build.found else "线索    /    快手与回春能让多余的治疗变成护盾",370,17)
	button("再开一局",Rect2(364,446,250,55),room.new_game,true,true)
	button("返回标题",Rect2(665,446,250,55),room.pause_screen.back)
