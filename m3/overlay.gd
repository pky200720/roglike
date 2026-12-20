extends "res://m2/overlay.gd"

const TITLES := {"draw":"挑选算盘","redeem":"典当柜","doors":"挑一扇门","market":"夜市","tea":"茶棚","won":"收账归来","lost":"掌柜倒下了","abandoned":"提前收铺","quit":"放弃本局？","error":"存档未完成"}
var deposit := ""

func update_battle() -> void:
	var old = previous
	super.update_battle()
	if previous==old:
		return
	wave.text = "%d / 7  %s    敌 %d    %s %d级"%[game.trail.size(),game.place(),room.fight.living,path_name(),build.level]
	if game.wave==3 and not game.links_note:
		tip.text = "清空这间房，选择算盘进化方向"
	if game.wave==5 and build.deal=="":
		tip.text = "守关战    ·    击败守军后收铺" if game.trail.size()==7 else "最后一间选赏房    ·    再往前就是守关战"

func reward_caption() -> String:
	return "%s结清    ·    铜钱 +%d    ·    当票 +1    ·    %s升至 %d 级"%[game.place(),game.income(),path_name(),build.level]

func reward_hint() -> String:
	return "选赏后决定是否典当" if game.wave==3 else "选赏后挑门前进"

func refresh() -> void:
	if room.game.phase not in ["won","lost"]:
		deposit = ""
	reset_surface()
	if room.book.blocked or room.saving_failed:
		mode = "error"
	elif room.confirm_quit:
		mode = "quit"
	elif mode=="fight":
		return
	elif mode not in TITLES and mode!="home":
		show_choice()
		return
	top.hide()
	ready_for_input = false
	delay = 0.20
	if mode=="home":
		home()
		return
	panel = Paper.veil(self,Rect2(116,68,1048,584))
	item(TITLES[mode],Rect2(155,89,320,63),38,Paper.GOLD,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if mode!="error":
		var summary := "%s    /    生命 %d / %d    盾 %d    /    铜钱 %d    当票 %d"%["轻松" if game.easy else "普通",game.hp,build.max_hp(),build.shield,build.coins,game.tickets]
		item(summary,Rect2(440,102,673,38),18,Paper.JADE).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stroke(165)
	match mode:
		"draw":
			if game.plain:
				line("白板算盘    ·    无初始词条",238,28,Paper.GOLD)
				line("奖励可重掷一次。按住左键手动连射，装备「自作主张」才可自动攻击。",320,19)
				button("带上白板",Rect2(510,438,260,56),select.bind(game.take_opening),true,true)
			else:
				opening()
		"redeem": cabinet()
		"doors": doors()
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
				line("请检查 user://m3/ 内的两代记录。",323,18,Paper.JADE)
				button("返回标题",Rect2(510,442,260,54),room.pause_screen.back)
			else:
				line("进度尚未写入。请检查磁盘空间和写入权限后重试。",270,20)
				button("重试保存",Rect2(510,442,260,54),room.transition,true)
	if mode=="error":
		return
	stroke(532)
	line("%s %d 级    /    %d 槽    %s"%[path_name(),build.level,build.slots.size(),names(build.slots)],543,17)
	if mode in ["won","lost","abandoned","quit"]:
		line("当票和柜中词条可带到下局    ·    铜钱和契约仅本局有效",588,16,Paper.JADE)
	else:
		item("Esc 返回标题，保留当前进度",Rect2(310,582,650,38),17,Paper.JADE)
		button("放弃本局",Rect2(977,582,130,38),room.ask_abandon)

func home() -> void:
	panel = Control.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	item("永  安  当  铺",Rect2(460,87,360,60),36,Paper.GOLD,true)
	line("常夜    /    第 %d 次开铺    /    当票 %d"%[room.book.profile.last+1,game.tickets],189,20)
	var slot: String = room.book.profile.cabinet
	line("典当柜    ·    "+("空" if slot=="" else B.AFFIX[slot][0]+"    出门前可赎回"),234,18,Paper.JADE)
	for x in [121,866]:
		var surface := Panel.new()
		surface.position = Vector2(x+4,258)
		surface.size = Vector2(284,194)
		surface.add_theme_stylebox_override("panel",Paper.box(Color("11292e"),Paper.GOLD))
		panel.add_child(surface)
	item("兵 器 架",Rect2(125,274,284,40),24,Paper.GOLD,true)
	item("白板起手，获一次重掷" if game.plain else "随机品质，可拆取词条",Rect2(125,391,284,40),17,Paper.JADE)
	item("夜 行 难 度",Rect2(870,274,284,40),24,Paper.GOLD,true)
	item("每间选赏房额外回复 10 生命" if game.easy else "清场后不额外恢复生命",Rect2(870,391,284,40),16,Paper.JADE)
	button("‹    白板算盘    ›" if game.plain else "‹    抽取算盘    ›",Rect2(148,327,238,50),configure.bind(true))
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
		line("可赎回    ·    "+B.AFFIX[slot][0]+"    /    一级",222,27,Paper.GOLD)
		line(B.AFFIX[slot][2],284,19)
		if game.tickets>=3 and build.eligible(slot):
			line("赎回后移出典当柜，"+("同名词条升一级" if build.rank(slot) else "装入本局一个槽位"),345,18,Paper.JADE)
			button("赎回并出门    −3 当票",Rect2(677,430,296,55),select.bind(game.depart.bind(true,slot)),true)
		else:
			line("当票不足 3 张，保留柜中词条" if game.tickets<3 else "同名词条已满级，保留柜中词条",345,18,Paper.JADE)
	button("直接去南街",Rect2(314 if actions else 499,430,282,55),select.bind(game.depart.bind(false,slot)),not actions,true)

func doors() -> void:
	var next: Array = game.graph[game.trail.back()].doors
	line("已过 %d / 7    ·    "%game.trail.size()+"  →  ".join(game.trail.map(func(id): return game.graph[id].place)),185,18,Paper.JADE)
	var detail := {"脚夫巷":"全是近战脚夫","引幡街":"两名远程引路幡","夜市":"花铜钱治疗、升级或刷新货架","茶棚":"免费回复 12 生命，获得 4 护盾","闭市守军":"最后一战    ·    通关额外得 2 当票"}
	for i in next.size():
		var id: String = next[i]
		var place: String = game.graph[id].place
		var elite: bool = place in game.Route.ELITES
		var desc: String = detail.get(place,"精英敌人    ·    25 铜钱" if elite else "普通敌人    ·    15 铜钱")
		if game.trail.size()==1:
			desc += "    ·    15 铜钱"
		var door := "正门" if next.size()==1 else ("左门" if i==0 else "右门")
		card(410 if next.size()==1 else 164+i*490,460,place,desc,"走"+door,game.enter.bind(id))
	line("本房已经结清，选择下一处落脚点。",463,17)

func market() -> void:
	var id: String = game.stock
	var can_refresh: bool = build.slots.keys().any(func(k): return k!=id and build.eligible(k))
	line("用本局铜钱补给    ·    不买也可离开",184,18,Paper.JADE)
	offer(160,"气血散","恢复 20 生命","heal",12,game.hp<build.max_hp())
	offer(486,"词条升级" if id=="" else B.AFFIX[id][0],"暂无可升级词条" if id=="" else "升至 %d 级"%(build.rank(id)+1),"upgrade",20,id!="")
	offer(812,"换一件货","换另一项升级" if can_refresh else "没有其他可升级词条","refresh",8,can_refresh)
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
		line("寄存一级「"+B.AFFIX[deposit][0]+"」"+("，覆盖「"+B.AFFIX[slot][0]+"」" if slot!="" else ""),282,24,Paper.GOLD)
		button("再想想",Rect2(352,405,260,53),choose_deposit.bind(""),false,true)
		button("确认寄存并回铺",Rect2(665,405,260,53),select.bind(game.settle.bind(deposit)),true)
		return
	var choices: Array = game.keepable()
	line(("选一条通用词条寄存，保留一级" if choices else "本局没有可寄存的词条")+"    /    柜内"+("空" if slot=="" else "「"+B.AFFIX[slot][0]+"」"),239,19,Paper.GOLD)
	for i in choices.size():
		var id: String = choices[i]
		button(B.AFFIX[id][0],Rect2(224+i%3*285,302+floori(i/3.0)*67,258,49),choose_deposit.bind(id))
	button("保留原柜，回到当铺" if slot!="" else "直接回到当铺",Rect2(483,450,314,55),select.bind(game.settle.bind("")),true,true)

func choose_deposit(id: String) -> void:
	deposit = id
	refresh()
