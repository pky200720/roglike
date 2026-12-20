extends "res://m2/overlay.gd"

const TITLES := {"draw":"挑选算盘","redeem":"典当柜","style":"习得招式","legacy_style":"习得招式","forge":"铁匠铺","market":"夜市","tea":"茶棚","won":"收账归来","lost":"掌柜倒下了","abandoned":"提前收铺","quit":"放弃本局？","error":"存档未完成"}
var deposit := ""

var nearest := -1
var direction_hint: Label
var gate_buttons := []
var gate_view: Control
var return_hint := ""

func _ready() -> void:
	super._ready()
	var radar := preload("res://m3/radar.gd").new()
	radar.room = room
	top.add_child(radar)
	for label in [label_hp,wave,purse,cd,gear]:
		label.add_theme_color_override("font_outline_color",Color("061922"))
		label.add_theme_constant_override("outline_size",5)
	tip.add_theme_color_override("font_outline_color",Color("08161d"))
	tip.add_theme_constant_override("outline_size",5)

func trait_title(id: String) -> String:
	return build.group_name(id)+" · "+build.catalog()[id][0]

func trait_detail(id: String) -> String:
	return "每间铜钱房多得 5 铜钱" if id=="magnet" else super.trait_detail(id)

func opening_title(grade: int) -> void:
	var captions: Array = build.CAPTIONS
	for i in 4:
		var tint: Color = build.COLORS[i]
		var rect := Rect2(162+i*241,177,233,36)
		if i==grade:
			var bg := Panel.new()
			bg.position = rect.position
			bg.size = rect.size
			bg.add_theme_stylebox_override("panel",Paper.box(tint.darkened(0.76),tint,2))
			panel.add_child(bg)
		item(captions[i],rect,17,tint if i==grade else tint.darkened(0.26))
	var label: String = B.GRADES[grade]+"品"+build.TOOL+"    "+build.summary(grade+1)
	line(label,215,17,build.COLORS[grade])

func weapon_name() -> String:
	return game.quality()+build.MODELS[build.model]+build.TOOL+(" · "+path_name() if build.path!="" else "")

func equipment_line() -> String:
	if game.phase=="draw":
		var special := "    ·    %s「%s」"%[build.SPECIAL,build.SEALS[build.model]]
		return build.MODELS[build.model]+"    "+build.NOTES[build.model]+special+"    ·    款式随锻造保留"
	var traits := names(build.slots) if build.slots else "暂无特性"
	return "%s    /    %d 槽    %s"%[weapon_name(),build.slots.size(),traits]

func update_battle() -> void:
	var old = previous
	super.update_battle()
	if previous==old:
		return
	wave.text = "%d / 7  %s    敌 %d    %s"%[game.trail.size(),game.place(),room.fight.enemies_left(),game.quality()+build.MODELS[build.model]]
	wave.add_theme_color_override("font_color",build.COLORS[build.level-1])
	var promise: String = game.prize(game.trail.back())
	var bonus := "    ·    在场 %d"%room.fight.living
	tip.text = room.arena.NAMES[room.arena.shape]+"    ｜    清场所得    "+promise+bonus
	if game.wave==1 and room.fight.hint and room.clock<4:
		tip.text += "    ｜    红圈扩满前闪避"
	if build.deal=="legs":
		tip.text += "    ｜    双腿已当，点击房门通行"
	elif build.deal=="life":
		tip.text += "    ｜    阳寿已当，伤害 +100%"
	if not build.slots:
		gear.text = "手动    ｜    "+build.INPUT+"    ｜    暂无特性"
	if build.path!="":
		gear.text += "    ｜    "+path_name()
	if build.level>1:
		gear.text += "    ｜    "+build.FEATURES[build.level-1]
	if build.level==4:
		gear.text += "「"+build.SEALS[build.model]+"」"
	gear.add_theme_font_size_override("font_size",15 if gear.text.length()>76 else 17)

func reward_caption() -> String:
	return "%s清场    ·    选择一项武器特性    ·    仍为%s"%[game.place(),game.quality()+build.TOOL]

func reward_hint() -> String:
	return "装入或升级特性后开门"

func refresh() -> void:
	if room.game.phase not in ["won","lost"]:
		deposit = ""
	gate_buttons.clear()
	return_hint = ""
	nearest = -1
	reset_surface()
	if room.book.blocked or room.saving_failed:
		mode = "error"
	elif room.confirm_quit:
		mode = "quit"
	elif mode=="fight":
		return
	elif mode not in TITLES and mode not in ["home","doors"]:
		show_choice()
		return
	top.hide()
	ready_for_input = false
	delay = 0.20
	if mode in ["home","doors"]:
		if mode=="home":
			home()
		else:
			doors()
		return
	panel = Paper.veil(self,Rect2(116,68,1048,584))
	item("挑选"+build.TOOL if mode=="draw" else TITLES[mode],Rect2(155,89,320,63),38,Paper.GOLD,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if mode!="error":
		var summary := "%s    /    生命 %d / %d    盾 %d    /    铜钱 %d    当票 %d"%["轻松" if game.easy else "普通",game.hp,build.max_hp(),build.shield,build.coins,game.tickets]
		item(summary,Rect2(440,102,673,38),18,Paper.JADE).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stroke(165)
	match mode:
		"draw":
			if game.plain:
				opening_title(0)
				line("白板起手，特性房可重掷一次",277,23,Paper.GOLD)
				line(build.GUIDE,331,19)
				button("带上白板",Rect2(510,438,260,56),select.bind(game.take_opening),true,true)
			else:
				opening(build.TOOL,build.GUIDE)
			for i in build.MODELS.size():
				var id: String = build.MODELS.keys()[i]
				var chosen: bool = build.model==id
				var title: String = ("已选  " if chosen else "")+build.MODELS[id]+build.LABELS[i]
				button(title,Rect2(634+(i-build.MODELS.size()*0.5)*216,539,204,38),select.bind(game.choose_model.bind(id)),chosen)
		"redeem": cabinet()
		"style","legacy_style":
			line("选一项招式改变攻击方式    ·    品质仍为"+game.quality(),182,19,Paper.JADE)
			style_cards()
			line("旧局还有一项待领特性" if mode=="legacy_style" else "招式不占特性槽    ·    选定后开门",465,17)
		"forge": smith()
		"market": market()
		"tea":
			line("掌柜，喝盏热茶再走。",247,30,Paper.GOLD)
			line("恢复 12 生命，获得 4 护盾    ·    不花铜钱",318,20)
			button("喝茶上路",Rect2(495,425,290,54),select.bind(game.leave_stop),true,true)
		"won","lost","abandoned": settlement()
		"quit":
			line("结束这局，保留已结清的当票。铜钱和装备清空，不能寄存词条。",270,20)
			button("继续本局",Rect2(368,403,244,55),room.answer_abandon.bind(false),false,true)
			button("确认放弃",Rect2(668,403,244,55),room.answer_abandon.bind(true),true)
		"error":
			if room.book.blocked:
				line("没有可读的完整存档，或存档版本较新。已保留原文件。",269,21)
				line("请检查 "+room.book.root+" 内的两代记录。",323,18,Paper.JADE)
				button("返回标题",Rect2(510,442,260,54),room.pause_screen.back)
			else:
				line("进度尚未写入。请检查磁盘空间和写入权限后重试。",270,20)
				button("重试保存",Rect2(510,442,260,54),room.transition,true)
	if mode=="error":
		return
	stroke(532)
	line(equipment_line(),543 if mode!="draw" else 582,17)
	if mode in ["won","lost","abandoned","quit"]:
		line("当票和柜中词条可带到下局    ·    铜钱和契约仅本局有效",588,16,Paper.JADE)
	else:
		if mode!="draw":
			item("Esc 返回标题，保留当前进度",Rect2(310,582,650,38),17,Paper.JADE)
		button("放弃本局",Rect2(977,582,130,38),room.ask_abandon)

func style_cards() -> void:
	card(164,462,"财可通神",build.technique(),"选清群招式",game.select_style.bind("fan"))
	card(654,462,"生死账簿","连续三次命中同一敌人，追加 200% 伤害","选追单招式",game.select_style.bind("ledger"))

func smith() -> void:
	var odds: Array = game.forge_odds()
	var tier: int = build.level
	line("锻造只改变品质，保留全部武器特性与招式。",183,19,Paper.JADE)
	for i in 3:
		var x := 173+i*316
		var index := clampi(tier-i,0,3)
		var name: String = ["升品","不变","降品"][i]
		item("%s    %d%%"%[name,odds[i]],Rect2(x,235,302,47),25,Paper.GOLD)
		item(B.GRADES[index]+"品"+build.TOOL if odds[i]>0 else "已是最低品质",Rect2(x,287,302,46),22,TINT[index])
		if odds[i]>0:
			item("基础威力 %d    ·    间隔 %.2f 秒"%[build.POWER[index],build.PERIOD[index]],Rect2(x,337,302,34),16)
			item(build.FEATURES[index],Rect2(x,373,302,36),16,Paper.JADE)
	button("不锻造，保留原品",Rect2(339,442,275,54),select.bind(game.forge.bind(false)),false,true)
	button("确认锻造",Rect2(667,442,275,54),select.bind(game.forge),true)

func home() -> void:
	panel = Control.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	item("永  安  当  铺",Rect2(460,87,360,60),36,Paper.GOLD,true)
	line("常夜    /    第 %d 次开铺    /    当票 %d"%[room.book.profile.last+1,game.tickets],189,20)
	var slot: String = room.book.profile.cabinet
	line("典当柜    ·    "+("空" if slot=="" else build.catalog()[slot][0]+"    出门前可赎回"),234,18,Paper.JADE)
	for x in [121,866]:
		var surface := Panel.new()
		surface.position = Vector2(x+4,258)
		surface.size = Vector2(284,194)
		surface.add_theme_stylebox_override("panel",Paper.box(Color("11292e"),Paper.GOLD))
		panel.add_child(surface)
	item("兵 器 架",Rect2(125,274,284,40),24,Paper.GOLD,true)
	item("白品起手，获一次重掷" if game.plain else "随机品质，可拆取特性",Rect2(125,391,284,40),17,Paper.JADE)
	item("夜 行 难 度",Rect2(870,274,284,40),24,Paper.GOLD,true)
	item("守关前战斗清场回复 10 生命" if game.easy else "清场后不额外恢复生命",Rect2(870,391,284,40),16,Paper.JADE)
	button("‹    "+("白板" if game.plain else "抽取")+build.TOOL+"    ›",Rect2(148,327,238,50),configure.bind(true))
	button("‹      轻松      ›" if game.easy else "‹      普通      ›",Rect2(893,327,238,50),configure.bind(false))
	button("开门收账    E",Rect2(510,543,260,56),room.launch,true,true)
	line("WASD 走动    ·    点击两侧切换配置    ·    Esc 返回标题",666,17,Paper.JADE)

func configure(weapon: bool) -> void:
	if weapon:
		game.plain = not game.plain
	else:
		game.easy = not game.easy
	refresh()

func cabinet() -> void:
	var slot: String = room.book.profile.cabinet
	if slot=="":
		line("柜里还没有寄存的词条",242,26,Paper.GOLD)
		line("通关或倒下后，可从已装备的通用词条中寄存一条。",308,20)
	else:
		line("可赎回    ·    "+build.catalog()[slot][0]+"    /    一级",222,27,Paper.GOLD)
		line(trait_detail(slot),284,19)
		if game.tickets>=3 and build.eligible(slot):
			line("赎回后移出典当柜，"+("同名词条升一级" if build.rank(slot) else "装入本局一个槽位"),345,18,Paper.JADE)
			button("赎回并选门    −3 当票",Rect2(677,430,296,55),select.bind(game.depart.bind(true,slot)),true)
		else:
			line("当票不足 3 张，保留柜中词条" if game.tickets<3 else "同名词条已满级，保留柜中词条",345,18,Paper.JADE)
	button("直接选门",Rect2(314 if actions else 499,430,282,55),select.bind(game.depart.bind(false,slot)),not actions,true)

func field_door(id: String, tint: Color, tag: String) -> void:
	var node: Dictionary = game.graph[id]
	var btn := button(game.prize(id),Rect2(0,0,208,38),select.bind(game.enter.bind(id)))
	btn.add_theme_color_override("font_color",tint)
	btn.add_theme_stylebox_override("normal",Paper.box(Paper.NIGHT,tint,2))
	gate_buttons.append(btn)
	var note: String = node.place+"  ·  "+tag
	if node.kind not in ["tea","market","pawn"]:
		var bounds: Vector2 = room.arena.SIZES[node.layout]
		note += "  "+room.arena.NAMES[node.layout]+"  敌%d"%game.Route.ENEMIES[game.trail.size()]
		btn.tooltip_text = "%s   %d × %d"%[note,bounds.x,bounds.y]
	elif node.kind=="pawn":
		note += "  可拒签"
	var portal := button("",Rect2(0,0,204,125),select.bind(game.enter.bind(id)))
	portal.reparent(btn,false)
	portal.position = Vector2(2,37)
	portal.focus_mode = Control.FOCUS_NONE
	for state in ["normal","disabled","pressed","hover"]:
		portal.add_theme_stylebox_override(state,Paper.box(Color("ffd5821a") if state=="hover" else Color.TRANSPARENT,Color.TRANSPARENT,0))
	var sign := Panel.new()
	sign.position = Vector2(2,37)
	sign.size = Vector2(204,27)
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.add_theme_stylebox_override("panel",Paper.box(Color("1c363b"),tint,1))
	btn.add_child(sign)
	btn.reparent(gate_view,false)
	Paper.label(sign,note,Rect2(0,0,204,27),14,Paper.WHITE)

func doors() -> void:
	panel = Control.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var field: bool = room.arena.visible
	if field:
		gate_view = Control.new()
		gate_view.position = Vector2(0,54)
		gate_view.size = Vector2(1280,556)
		gate_view.clip_contents = true
		gate_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(gate_view)
		for rect in [Rect2(0,0,1280,54),Rect2(0,610,1280,110)]:
			var strip := ColorRect.new()
			strip.color = Color("091a21ec")
			strip.position = rect.position
			strip.size = rect.size
			strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			panel.add_child(strip)
	var ids: Array = game.exits()
	var summary := "第 %d / 7 站    ·    挑选下一间房"%[game.trail.size()+1]
	item(summary,Rect2(22,5,430,42),19,Paper.GOLD)
	item("生命 %d / %d    盾 %d    铜钱 %d    当票 %d"%[game.hp,build.max_hp(),build.shield,build.coins,game.tickets],Rect2(525,5,552,42),18)
	for i in ids.size():
		var id: String = ids[i]
		var node: Dictionary = game.graph[id]
		var x: float = room.decor.center(i)
		var tint := Color(room.decor.TINT[node.kind])
		var key := "正门" if ids.size()==1 else ("中门" if i==1 and ids.size()==3 else ("左门" if i==0 else "右门"))
		var tag := "精英" if node.place in game.Route.ELITES else "战斗"
		if node.kind in ["tea","market","pawn"]:
			tag = "典当" if node.kind=="pawn" else "歇脚"
		elif node.kind=="guard":
			tag = "决战"
		if field:
			field_door(id,tint,tag)
			continue
		var btn := button(game.prize(id),Rect2(x-153,56,306,48),select.bind(game.enter.bind(id)))
		btn.add_theme_color_override("font_color",tint)
		btn.add_theme_stylebox_override("normal",Paper.box(Paper.NIGHT,tint,2))
		gate_buttons.append(btn)
		var detail: String = key+"  ·  "+node.place+"  /  "+tag
		var portal := button("",Rect2(x-150,104,300,160),select.bind(game.enter.bind(id)))
		portal.focus_mode = Control.FOCUS_NONE
		for state in ["normal","disabled","pressed","hover"]:
			portal.add_theme_stylebox_override(state,Paper.box(Color("ffd58213") if state=="hover" else Color.TRANSPARENT,Color.TRANSPARENT,0))
		item(detail,Rect2(x-150,195,300,38),18,Paper.WHITE)
		if node.kind not in ["tea","market","pawn"]:
			var bounds: Vector2 = room.arena.SIZES[node.layout]
			var size_note := "%s    %d × %d    敌 %d"%[room.arena.NAMES[node.layout],bounds.x,bounds.y,game.Route.ENEMIES[game.trail.size()]]
			item(size_note,Rect2(x-150,228,300,34),17,tint)
		else:
			item("双腿或阳寿 · 可拒签" if node.kind=="pawn" else "无需战斗",Rect2(x-150,228,300,34),17,tint)
	var receipt := "门上标注本房报酬    ·    完成战斗或交互后领取"
	if game.trail:
		match game.kind():
			"coins": receipt = "铜钱 +%d 已入账    ·    当票 +1"%game.income()
			"trait": receipt = "已领取武器特性    ·    当票 +1"
			"style": receipt = "已习得「"+path_name()+"」    ·    当票 +1"
			"forge": receipt = game.graph[game.trail.back()].get("smith_result","锻造完成")+"    ·    特性保留    ·    当票 +1"
			"pawn": receipt = "已典当"+deal_name() if build.deal!="" else "未签契约，保留原有能力"
			"market": receipt = "夜市交易已结清"
			"tea": receipt = "休息完毕    ·    生命和护盾已补充"
	if field:
		line(receipt,613,17,Paper.GOLD)
		direction_hint = line("",645,18,Paper.JADE)
		line(equipment_line(),679,16)
	else:
		line(receipt,279,18,Paper.GOLD)
		direction_hint = line("",527,19,Paper.JADE)
		line("清空战斗房另得 1 张当票    ·    "+"Esc 返回标题，选项保留" if game.trail.size()<6 else "最后一战    ·    击败守军收铺",572,16)
		line("当前"+game.quality()+"    "+build.summary(build.level),604,16,TINT[build.level-1])
		line(equipment_line(),668,17)
	button("放弃本局",Rect2(1090,9,140,36),room.ask_abandon)
	mark_nearby()

func mark_nearby() -> void:
	if gate_buttons.is_empty():
		return
	var p: Vector2 = room.player.position
	var near := -1
	var hint := ""
	if room.arena.visible:
		var distance := 104.0
		var screen: Rect2 = room.arena.view()
		var on_screen := false
		for i in room.decor.steps.size():
			var step: Vector2 = room.decor.steps[i]
			gate_buttons[i].position = step-screen.position-Vector2(104,164)-gate_view.position
			on_screen = on_screen or gate_view.get_global_rect().has_point(step-screen.position-Vector2(0,56))
			var gap := p.distance_to(step)
			if gap<distance and build.deal!="legs" and room.arena.clear_line(p,step,10):
				distance = gap
				near = i
		if not on_screen and room.decor.steps:
			var toward: Vector2 = room.decor.steps[0].lerp(room.decor.steps[-1],0.5)-p
			var arrow: String = ["→","↘","↓","↙","←","↖","↑","↗"][posmod(roundi(toward.angle()*4/PI),8)]
			hint = "房门方向    "+arrow
	elif p.y<259 and build.deal!="legs":
		for i in gate_buttons.size():
			if absf(p.x-room.decor.center(i))<136:
				near = i
	if near!=nearest or direction_hint.text=="" or return_hint!=hint:
		return_hint = hint
		nearest = near
		if near>=0:
			direction_hint.text = "按 E 进入    ·    "+gate_buttons[near].text
			if ready_for_input:
				gate_buttons[near].grab_focus()
		elif hint!="":
			direction_hint.text = hint
		else:
			direction_hint.text = "双腿已当    ·    点击房门选路" if build.deal=="legs" else "点击房门，或走到门前按 E 进入"

func enter_nearby() -> void:
	if nearest>=0 and ready_for_input:
		gate_buttons[nearest].pressed.emit()

func market() -> void:
	line("只售补给    ·    武器升级和特性请选对应战斗房",184,18,Paper.JADE)
	offer(160,"气血散","恢复 20 生命","heal",12,game.hp<build.max_hp())
	offer(486,"护心符","获得 8 护盾，最多 24","shield",12,build.shield<24)
	offer(812,"重掷签","特性三选一时重掷一次","reroll",20,build.rerolls==0)
	button("离开夜市",Rect2(510,457,260,53),select.bind(game.leave_stop),true,true)

func offer(x: int, title: String, note: String, id: String, cost: int, available: bool) -> void:
	item(title,Rect2(x,252,308,44),24,Paper.GOLD)
	item(note,Rect2(x,306,308,38),18)
	if available and build.coins>=cost:
		button("花 %d 铜钱"%cost,Rect2(x+26,360,256,49),select.bind(game.buy.bind(id)))
	else:
		item("铜钱不足" if available else "暂不可用",Rect2(x,360,308,49),18,Paper.JADE)

func settlement() -> void:
	var slot: String = room.book.profile.cabinet
	line("本局获得 %d 当票    ·    击破 %d    ·    出手 %d    ·    战斗 %.1f 秒"%[game.earned,game.kills,game.shots,game.time],184,19,Paper.JADE)
	if deposit!="":
		line("寄存一级「"+build.catalog()[deposit][0]+"」"+("，覆盖「"+build.catalog()[slot][0]+"」" if slot!="" else ""),282,24,Paper.GOLD)
		button("再想想",Rect2(352,405,260,53),choose_deposit.bind(""),false,true)
		button("确认寄存并回铺",Rect2(665,405,260,53),select.bind(game.settle.bind(deposit)),true)
		return
	var choices: Array = game.keepable()
	line(("选一条通用词条寄存，保留一级" if choices else "本局没有可寄存的词条")+"    /    柜内"+("空" if slot=="" else "「"+build.catalog()[slot][0]+"」"),239,19,Paper.GOLD)
	for i in choices.size():
		var id: String = choices[i]
		button(build.catalog()[id][0],Rect2(224+i%3*285,302+floori(i/3.0)*67,258,49),choose_deposit.bind(id))
	button("保留原柜，回到当铺" if slot!="" else "直接回到当铺",Rect2(483,450,314,55),select.bind(game.settle.bind("")),true,true)

func choose_deposit(id: String) -> void:
	deposit = id
	refresh()
