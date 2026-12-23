extends "res://m2/overlay.gd"

const Icon = preload("res://m3/charm_icon.gd")
var pending_loss := ""
var managing := false
var kit_pick := ""
var belt := Control.new()
var belt_state := []
const TITLES := {"kit":"整理饰品","charm":"挑选饰品","talent":"掌柜能力","draw":"挑选算盘","redeem":"典当柜","style":"习得招式","legacy_style":"习得招式","forge":"铁匠铺","refine":"铁匠铺","smith_swap":"六槽已满","market":"夜市","tea":"茶棚","won":"收账归来","lost":"掌柜倒下了","abandoned":"提前收铺","quit":"放弃本局？","error":"存档未完成"}
var deposit := ""
var charm_pick := ""

var nearest := -1
var direction_hint: Label
var gate_buttons := []
var gate_view: Control
var return_hint := ""
var talent_label: Label
var boss_title: Label
var boss_bar: ProgressBar
var bamboo_progress := Vector2i(-1,-1)

func _ready() -> void:
	super._ready()
	belt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(belt)
	var injury := preload("res://ui/injury.gd").new()
	injury.player = room.player
	top.add_child(injury)
	var radar := preload("res://m3/radar.gd").new()
	radar.room = room
	top.add_child(radar)
	talent_label = Paper.label(top,"",Rect2(20,627,1240,34),16,Paper.JADE)
	boss_title = Paper.label(top,"",Rect2(380,57,520,32),19,Paper.GOLD)
	boss_bar = ProgressBar.new()
	boss_bar.position = Vector2(437,93)
	boss_bar.add_theme_font_size_override("font_size",1)
	boss_bar.size = Vector2(406,9)
	boss_bar.show_percentage = false
	boss_bar.add_theme_stylebox_override("background",Paper.box(Color("201b20"),Color("784b36"),1))
	boss_bar.add_theme_stylebox_override("fill",Paper.box(Color("f59148"),Paper.GOLD,1))
	top.add_child(boss_bar)
	for label in [label_hp,wave,purse,cd,gear,talent_label,boss_title]:
		label.add_theme_color_override("font_outline_color",Color("061922"))
		label.add_theme_constant_override("outline_size",5)
	tip.add_theme_color_override("font_outline_color",Color("08161d"))
	tip.add_theme_constant_override("outline_size",5)

func trait_title(id: String) -> String:
	return build.group_name(id)+" · "+build.catalog()[id][0]

func trait_detail(id: String) -> String:
	if id=="siphon" and not game.easy:
		return "每级回 2 血，冷却 2 秒，每房 5 次"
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
		item("紫品  旧档保留" if i==3 and grade==3 else captions[i],rect,17,tint if i==grade else tint.darkened(0.26))
	var extra := 0.12 if "haste" in game.opening.items else 0.0
	var label: String = B.GRADES[grade]+"品"+build.TOOL+"    "+build.summary(grade+1,extra)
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
	var target = room.fight.furnace if room.fight.furnace else room.fight.commander
	var visible_bar: bool = is_instance_valid(target) and (target.active or target==room.fight.furnace)
	var changed: bool = visible_bar and (not boss_bar.visible or boss_bar.value!=target.hp or boss_bar.max_value!=target.max_hp)
	boss_title.visible = visible_bar
	boss_bar.visible = visible_bar
	tip.visible = not visible_bar
	if changed:
		var title := "镇街统领    %d / %d    ·    避开落印，穿过弹隙"
		if room.fight.furnace:
			title = "锻炉    %d / %d    ·    拦下袭炉脚夫，守炉升紫"
		elif game.trial==game.Smith.ELITE:
			title = "精英枪兵    %d / %d    ·    击败升蓝"
		boss_title.text = title%[target.hp,target.max_hp] if target.active else "锻炉已毁    ·    清完余敌仍可精炼"
		boss_bar.max_value = target.max_hp
		boss_bar.value = target.hp
	# Refresh the counter even if no enemy died during this cast.
	var progress := Vector2i(build.charms.charge,room.weapon.bamboo_hits)
	if build.charms.BAMBOO in build.charms.worn and bamboo_progress!=progress:
		bamboo_progress = progress
		previous = []
	var old = previous
	super.update_battle()
	if previous==old:
		return
	update_belt()
	wave.text = "%d / %d  %s    敌 %d    %s"%[game.depth(),game.room_count(),game.place(),room.fight.enemies_left(),game.quality()+build.MODELS[build.model]]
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
	talent_label.text = talent_summary()
	if build.charms.worn:
		var charms = build.charms
		talent_label.text += "    饰品 %d/6"%charms.worn.size()
		if charms.BAMBOO in charms.worn:
			talent_label.text += "    竹节珠 %d/3  ·  追击威力 %d  ·  命中 %d 次"%[charms.charge,charms.power(),room.weapon.bamboo_hits]
		else:
			talent_label.text += "    饰品威力 %d"%charms.power()
	if build.rank("siphon") and build.heals_left>=0:
		talent_label.text += "    回春剩余 %d 次"%build.heals_left
	if build.dash_capacity()==2:
		var p = room.player
		cd.text = "闪避 %d/2"%p.dash_stock
		if p.dash_stock<2:
			cd.text += "   %.1f 秒"%(ceili(p.recharge*10)/10.0)

func talent_summary() -> String:
	var labels := []
	for id in build.talents:
		var text: String = build.Traits.NAMES[id]
		if build.Traits.frozen(id,build.deal):
			text += "（停用）"
		elif id=="wrist":
			text += " +%d%%"%roundi(build.speed_bonus()*100)
		elif id=="pace" and mode=="fight" and build.mileage>=180:
			text += "（就绪）"
		labels.append(text)
	return "    ·    ".join(labels)

func confirm_trade() -> void:
	super.confirm_trade()
	var stopped := []
	for id in build.talents:
		if game.pending=="legs" and build.Traits.frozen(id,"legs"):
			stopped.append(build.Traits.NAMES[id])
	if stopped:
		line("签约后「"+"、".join(stopped)+"」本局停用",375,19,Paper.GOLD)

func reward_caption() -> String:
	return "%s清场    ·    选择一项武器特性    ·    仍为%s"%[game.place(),game.quality()+build.TOOL]

func reward_hint() -> String:
	return "装入或升级特性后开门"

func refresh() -> void:
	if room.game.phase!="doors":
		managing = false
	if room.game.phase!="charm":
		pending_loss = ""
		charm_pick = ""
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
	elif managing:
		mode = "kit"
	elif mode=="fight":
		return
	elif mode in ["reward","replace"] and game.kind()=="forge":
		mode = "refine" if mode=="reward" else "smith_swap"
	elif mode not in TITLES and mode not in ["home","ready","doors"]:
		show_choice()
		return
	top.hide()
	ready_for_input = false
	delay = 0.20
	if mode in ["home","ready","doors"]:
		if mode!="doors":
			home()
		else:
			doors()
		return
	panel = Paper.veil(self,Rect2(116,68,1048,584))
	item("抽取"+build.TOOL+" · "+build.MODELS[build.model] if mode=="draw" else TITLES[mode],Rect2(155,89,360,63),34,Paper.GOLD,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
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
				button("带上白板",Rect2(510,438,260,56),select.bind(game.equip_draw),true,true)
			else:
				opening(build.TOOL,build.GUIDE,game.equip_draw)
		"kit": kit_panel()
		"charm": charm_cards()
		"talent":
			line(game.place()+"清场    ·    选一项带到本局结束    ·    不占武器槽",182,19,Paper.JADE)
			for i in game.choices.size():
				var id: String = game.choices[i]
				var group: String = "通用" if id in build.Traits.CORE else ("行动" if id in build.Traits.MOTION else build.TOOL+"专属")
				card(160+i*326,308,group+" · "+build.Traits.NAMES[id],build.Traits.DESCRIPTIONS[id],"习得"+build.Traits.NAMES[id],game.choose_talent.bind(id))
			line("已习得    "+talent_summary() if build.talents else "本局最多习得三项掌柜能力",460,17,Paper.JADE)
		"redeem": cabinet()
		"style","legacy_style":
			line("选一项招式改变攻击方式    ·    品质仍为"+game.quality(),182,19,Paper.JADE)
			style_cards()
			line("旧局还有一项待领特性" if mode=="legacy_style" else "招式不占特性槽    ·    选定后开门",465,17)
		"forge": smith()
		"refine": refinement()
		"smith_swap": swap()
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
	line(equipment_line(),543,17)
	if mode=="kit":
		return
	if mode in ["won","lost","abandoned","quit"]:
		line("当票和柜中词条可带到下局    ·    铜钱和饰品仅本局有效" if game.route_version==game.Route.CURRENT else "当票和柜中词条可带到下局    ·    铜钱和契约仅本局有效",588,16,Paper.JADE)
	elif mode=="smith_swap":
		line("Esc 取消替换    ·    确认后生效",588,16,Paper.JADE)
	elif mode=="charm":
		button("返回选择" if charm_pick!="" else "保存并返回标题",Rect2(475,582,330,42),preview_charm.bind("") if charm_pick!="" else room.pause_screen.back)
	else:
		item("Esc 返回标题，保留当前进度",Rect2(310,582,650,38),17,Paper.JADE)
		button("放弃本局",Rect2(977,582,130,38),room.ask_abandon)

func preview_charm(id: String) -> void:
	charm_pick = id
	pending_loss = ""
	refresh()

func ask_loss(id: String) -> void:
	pending_loss = id
	refresh()

func charm_cards() -> void:
	var c = build.charms
	var boss: bool = game.kind()=="guard"
	if charm_pick=="":
		var lead := "统领与守军已清    ·    确认后领当票 ×2，收铺结算" if boss else "百宝摊清场    ·    选一件佩戴或存入备用"
		if game.choices.size()<3:
			lead = "已排除佩戴和备用的物品    ·    剩余 %d 件可选"%game.choices.size()
		line(lead,172,18,Paper.JADE)
		for i in game.choices.size():
			var id: String = game.choices[i]
			var x: int = 486+i*326-(game.choices.size()-1)*163
			var tint := Icon.tint(id)
			var grade := "蓝品" if boss else ("绿品" if id>="E034" else "白品")
			var box := Panel.new()
			box.position = Vector2(x,218)
			box.size = Vector2(308,210)
			box.add_theme_stylebox_override("panel",Paper.box(Color("192f34"),tint))
			panel.add_child(box)
			Icon.add(panel,id,Vector2(x+59,261),64)
			item(grade+"   "+c.NAMES[id],Rect2(x+99,238,190,46),22,tint)
			item(c.DETAILS[id],Rect2(x+4,294,300,60),17)
			button("查看"+c.NAMES[id],Rect2(x+24,366,260,44),preview_charm.bind(id))
		var names_list: Array = c.worn.map(func(id): return c.NAMES[id])
		var extra: Array = c.spare.map(func(id): return c.NAMES[id])
		line("佩戴 %d/6   "%c.worn.size()+"  ".join(names_list)+"      ｜      备用 %d/2   "%extra.size()+"  ".join(extra),441,17)
	else:
		Icon.add(panel,charm_pick,Vector2(311,226),80)
		item(c.NAMES[charm_pick],Rect2(368,196,185,65),29,Icon.tint(charm_pick),true)
		item(c.DETAILS[charm_pick],Rect2(545,183,460,86),19)
		if pending_loss!="":
			var drop: bool = pending_loss==charm_pick
			var into := "wear" if pending_loss in c.worn else "spare"
			var note := "领取后直接舍弃，保留本次威力增长" if drop else "原物将移除    ·    新物放入"+("佩戴栏" if into=="wear" else "备用栏")
			line("舍弃「"+c.NAMES[pending_loss]+"」？",289,24,Paper.GOLD)
			line(note,332,18)
			button("再想想",Rect2(350,402,270,48),ask_loss.bind(""),false,true)
			button("确认舍弃",Rect2(660,402,270,48),select.bind(game.choose_charm.bind(charm_pick,"" if drop else pending_loss,"discard" if drop else into)),true)
		else:
			var full: bool = c.worn.size()==c.CAPACITY
			var packed: bool = c.spare.size()==c.RESERVE
			var note := "佩戴即生效，备用可在选门时换上" if not full else ("两栏已满，选择要替换的物品" if packed else "替换后，原物将自动移入备用栏")
			line(note,266,17,Paper.JADE)
			if full:
				for i in c.worn.size():
					var out: String = c.worn[i]
					var action := ask_loss.bind(out) if packed else select.bind(game.choose_charm.bind(charm_pick,out))
					button("替换"+c.NAMES[out],Rect2(217+i%3*287,309+floori(i/3.0)*51,272,43),action)
			else:
				button("确认领取并收铺" if boss else "确认佩戴",Rect2(475,326,330,54),select.bind(game.choose_charm.bind(charm_pick)),true,true)
			if not packed:
				button("放入备用",Rect2(345,423,276,41),select.bind(game.choose_charm.bind(charm_pick,"","spare")))
			else:
				for i in c.spare.size():
					var id: String = c.spare[i]
					button("换下备用 · "+c.NAMES[id],Rect2(217+i*287,423,272,41),ask_loss.bind(id))
			button("领取后舍弃",Rect2(791 if packed else 659,423,272,41),ask_loss.bind(charm_pick))
	line("已领 %d 件    ·    饰品威力 %d → %d    ·    只增强饰品伤害，武器主击不变"%[c.receipts.size(),c.power(),c.power()+2],483,17,Paper.JADE)

func _input(event: InputEvent) -> void:
	super._input(event)
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_I and ready_for_input and mode in ["doors","kit"]:
		get_viewport().set_input_as_handled()
		toggle_kit()

func toggle_kit() -> void:
	if game.phase!="doors" or room.confirm_quit or room.saving_failed or not build.charms.receipts:
		return
	managing = not managing
	kit_pick = ""
	get_tree().paused = managing
	room.player.active = false
	refresh()

func move_charm(id: String) -> void:
	var c = build.charms
	if kit_pick=="" or id!="" and (kit_pick in c.worn)==(id in c.worn):
		kit_pick = id if kit_pick!=id else ""
		refresh()
		return
	if game.change_kit(kit_pick,id):
		kit_pick = ""
		room.transition()
	else:
		refresh()

func kit_panel() -> void:
	var c = build.charms
	item("佩戴    %d / 6"%c.worn.size(),Rect2(170,177,658,40),20,Paper.JADE)
	item("备用    %d / 2"%c.spare.size(),Rect2(891,177,210,40),20,Paper.JADE)
	for i in 8:
		var wear := i<6
		var slots: Array = c.worn if wear else c.spare
		var index := i if wear else i-6
		var id: String = slots[index] if index<slots.size() else ""
		var x := 170+i%3*224 if wear else 891
		var y := 229+floori(i/3.0)*100 if wear else 229+index*100
		var title := "空位" if id=="" else str(c.NAMES[id])
		if kit_pick!="" and (kit_pick in c.worn)!=wear:
			title = "互换 · "+title if id!="" else ("戴到这里" if wear else "移到这里")
		var btn := button(title,Rect2(x,y,210,82),move_charm.bind(id),id!="" and kit_pick==id)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		for state in ["normal","hover","pressed","disabled"]:
			var style := btn.get_theme_stylebox(state).duplicate() as StyleBox
			style.content_margin_left = 72
			btn.add_theme_stylebox_override(state,style)
		btn.add_theme_font_size_override("font_size",17)
		btn.add_theme_color_override("font_color",Icon.tint(id))
		if id!="":
			btn.tooltip_text = c.DETAILS[id]
		Icon.add(panel,id,Vector2(x+40,y+41),52)
	if kit_pick!="":
		item(c.NAMES[kit_pick],Rect2(219,436,222,66),25,Icon.tint(kit_pick),true)
		item(c.DETAILS[kit_pick],Rect2(420,428,537,80),18)
	else:
		line("先选一件，再点另一栏的物品或空位    ·    卸下会清空该件蓄积",435,18,Paper.WHITE)
		line("饰品威力 %d    ·    备用不生效    ·    换装即时保存，不增加领取次数"%c.power(),475,17,Paper.JADE)
	button("完成换装",Rect2(475,582,330,42),toggle_kit,true,true)

func update_belt() -> void:
	var c = build.charms
	if belt_state==c.worn:
		return
	belt_state = c.worn.duplicate()
	for node in belt.get_children():
		belt.remove_child(node)
		node.queue_free()
	belt.visible = not c.worn.is_empty()
	gear.position.x = 377 if belt.visible else 10
	gear.size.x = 890 if belt.visible else 1260
	gear.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if belt.visible else TextServer.AUTOWRAP_OFF
	if not belt.visible:
		return
	for i in 6:
		var id: String = c.worn[i] if i<c.worn.size() else ""
		var slot := Panel.new()
		slot.position = Vector2(20+i*58,659)
		slot.size = Vector2(52,52)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_theme_stylebox_override("panel",Paper.box(Color("10252beb"),Icon.tint(id) if id!="" else Color("465b59")))
		belt.add_child(slot)
		Icon.add(slot,id,Vector2(26,26),48)

func style_cards() -> void:
	card(164,462,"财可通神",build.technique(),"选清群招式",game.select_style.bind("fan"))
	card(654,462,"生死账簿","连续三次命中同一敌人，追加 200% 伤害","选追单招式",game.select_style.bind("ledger"))

func smith() -> void:
	var method: String = game.smith_offer(game.trail.back())
	var tier: int = build.level
	line("本房只能选一项    ·    升品保留特性与招式    ·    挑战中倒下会结束本局",180,18,Paper.JADE)
	for i in 2:
		var shape := Panel.new()
		shape.position = Vector2(167+i*482,231)
		shape.size = Vector2(464,266)
		var tint := Paper.JADE if i==0 else Paper.GOLD
		shape.add_theme_stylebox_override("panel",Paper.box(Color("193339"),tint.darkened(0.38),2))
		panel.add_child(shape)
	var owned: Array = game.refinable()
	item("精炼特性",Rect2(167,248,464,45),25,Paper.JADE)
	item("选择一项已有特性，提升 1 级" if owned else "没有可升级的特性，改从三项新特性中选一项",Rect2(167,309,464,36),18)
	item("无需再战    ·    保留"+game.quality()+build.TOOL,Rect2(167,355,464,36),17,Paper.JADE)
	button("稳定精炼",Rect2(249,418,300,54),select.bind(game.forge.bind(false)),false,true)
	if method=="":
		item("护炉升紫",Rect2(649,248,464,45),25,Paper.GOLD)
		item("第 8 房起，守住锻炉可升紫品" if game.room_count()>=8 else "本局为七站旧路线，无法护炉升紫",Rect2(649,309,464,36),18)
		item("本房可选精炼",Rect2(649,410,464,54),19,Paper.JADE)
		return
	var action := "确认锻造"
	var goal := "直接升品，无需额外战斗"
	if method==game.Smith.ELITE:
		action = "挑战精英"
		goal = "再击败一名精英枪兵即可升品"
	elif method==game.Smith.KILN:
		action = "开始护炉"
		goal = "守炉击退 %d 敌    ·    炉毁后清场仍可精炼"%game.Smith.DEFEND_COUNT
	item(game.quality()+"  →  "+B.GRADES[tier]+"品",Rect2(649,248,464,45),25,build.COLORS[tier])
	item(goal,Rect2(649,309,464,36),18)
	item("基础威力 %d → %d    ·    %s"%[build.POWER[tier-1],build.POWER[tier],build.FEATURES[tier]],Rect2(649,355,464,36),16,Paper.GOLD)
	button(action,Rect2(731,418,300,54),select.bind(game.forge),true)

func refinement() -> void:
	var broken: bool = game.graph[game.trail.back()].smith_path=="broken"
	var title := "炉火已熄，清场成功    ·    保底精炼" if broken else "稳定精炼"
	var existing: bool = not game.refinable().is_empty()
	line(title+"    ·    保留"+game.quality()+build.TOOL,181,20,Paper.JADE)
	line("选择一项特性升 1 级" if existing else "没有可升级的特性，选择一项新特性",222,17)
	var count: int = game.choices.size()
	for i in count:
		var id: String = game.choices[i]
		var cols := mini(3,count if i<3 else count-3)
		var x := 640-cols*158+(i%3)*316
		var y := (269 if count>3 else 313)+(119 if i>=3 else 0)
		var label: String = build.catalog()[id][0]
		if existing:
			label += "    %d → %d 级"%[build.rank(id),build.rank(id)+1]
		else:
			label = ("装入" if build.has_room(id) else "预览替换")+" · "+label
		button(label,Rect2(x+12,y,292,52),select.bind(game.choose.bind(id)))
		item(trait_detail(id),Rect2(x+1,y+55,314,46),15,Paper.JADE)

func home() -> void:
	panel = Control.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	item("永  安  当  铺",Rect2(460,87,360,60),36,Paper.GOLD,true)
	line("常夜    /    第 %d 次开铺    /    当票 %d"%[room.book.profile.last+1,game.tickets],189,20)
	var slot: String = room.book.profile.cabinet
	line("典当柜    ·    "+("空" if slot=="" else build.catalog()[slot][0]+"    出门前可赎回"),234,18,Paper.JADE)
	var equipped: bool = mode=="ready"
	var chosen: bool = equipped or game.model_chosen
	for x in [121,866]:
		var surface := Panel.new()
		surface.position = Vector2(x+4,185)
		surface.size = Vector2(284,346)
		surface.add_theme_stylebox_override("panel",Paper.box(Color("11292e"),Paper.GOLD))
		panel.add_child(surface)
	item("兵 器 架",Rect2(125,196,284,36),24,Paper.GOLD,true)
	if equipped:
		item(build.TOOL+"  ·  "+build.MODELS[build.model],Rect2(133,250,268,42),22,build.COLORS[build.level-1])
		item(build.NOTES[build.model],Rect2(131,298,272,33),15,Paper.JADE)
		item("本局已装备",Rect2(125,357,284,40),18)
		button("放弃本局",Rect2(162,439,210,44),room.ask_abandon)
	else:
		weapon_group(preload("res://m3/abacus.gd"),234)
		weapon_group(preload("res://m4/brick.gd"),393)
	item("夜 行 难 度",Rect2(870,203,284,36),24,Paper.GOLD,true)
	button("‹      轻松      ›" if game.easy else "‹      普通      ›",Rect2(893,250,238,48),toggle_difficulty)
	item("守关前战斗清场回复 10 生命" if game.easy else "清场后不额外恢复生命",Rect2(870,304,284,34),16,Paper.JADE)
	item("武 器 品 质",Rect2(870,357,284,36),24,Paper.GOLD,true)
	if equipped:
		item(game.quality(),Rect2(870,405,284,46),22,build.COLORS[build.level-1])
		item(build.SEALS[build.model] if build.level==4 else build.FEATURES[build.level-1],Rect2(870,465,284,35),16,Paper.JADE)
	elif chosen:
		button("抽取武器",Rect2(893,405,238,48),room.draw_weapon)
		item("首次免费 · 最高蓝品",Rect2(870,465,284,35),16,Paper.JADE)
	else:
		item("默认白板",Rect2(870,403,284,46),21)
		item("选定初始武器后可抽取",Rect2(870,465,284,35),16,Paper.JADE)
	if chosen:
		line(weapon_name() if equipped else build.MODELS[build.model]+"    ·    白板",269,24,build.COLORS[build.level-1])
		line(names(build.slots) if equipped else build.NOTES[build.model],305,16,Paper.JADE)
		line("已装备，出门不会再次抽取" if equipped else "直接出门使用白板，赠一次特性重掷",458,16)
		button("开门收账    E",Rect2(500,554,280,60),room.launch,true,true)
		line("掌柜能力在武馆、镖局和演武场清场后获得    ·    Esc 返回标题",656,17,Paper.JADE)
	else:
		line("先选择初始武器",269,24,Paper.GOLD)
		line("点击左侧兵器架上的款式",305,16,Paper.JADE)
		line("选好武器即可出门，打通武馆可学掌柜能力",551,17)
		line("WASD 走动    ·    算盘与板砖的进度独立    ·    Esc 返回标题",666,17,Paper.JADE)

func weapon_group(family, y: int) -> void:
	var other = room.other_book()
	var locked: bool = family.TOOL!=build.TOOL and (other.blocked or not other.saved.is_empty())
	item(family.TOOL+("  ·  请从标题继续" if locked else ""),Rect2(125,y,284,29),17,Paper.JADE)
	for i in family.MODELS.size():
		var id: String = family.MODELS.keys()[i]
		var rect := Rect2(146,y+32+i*42,242,36)
		var caption: String = family.MODELS[id]+"    ·    "+family.LABELS[i].strip_edges()
		if locked:
			item(caption,rect,16,Color("8a9a9c"))
		else:
			var picked: bool = game.model_chosen and id==build.model
			button(caption,rect,room.choose_weapon.bind(id),picked)

func toggle_difficulty() -> void:
	game.easy = not game.easy
	if mode=="ready":
		room.transition()
	else:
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
		note += "  "+room.arena.NAMES[node.layout]+"  敌%d"%game.Route.enemy_count(id,node)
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

func charm_receipt() -> String:
	var c = build.charms
	var reward: Dictionary = c.receipts.back()
	var state := "已佩戴" if reward.id in c.worn else ("已备用" if reward.id in c.spare else "已舍弃")
	return "%s「%s」    ·    饰品威力 %d，主击不变    ·    当票 +1"%[state,c.NAMES[reward.id],c.power()]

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
	var summary := "第 %d / %d 房    ·    挑选下一间房"%[game.depth()+1,game.room_count()]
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
			var size_note := "%s    %d × %d    敌 %d"%[room.arena.NAMES[node.layout],bounds.x,bounds.y,game.Route.enemy_count(id,node)]
			item(size_note,Rect2(x-150,228,300,34),17,tint)
		else:
			item("双腿或阳寿 · 可拒签" if node.kind=="pawn" else "无需战斗",Rect2(x-150,228,300,34),17,tint)
	var receipt := "门上标注本房报酬    ·    完成战斗或交互后领取"
	if game.trail:
		match game.kind():
			"charm": receipt = charm_receipt()
			"coins": receipt = "铜钱 +%d 已入账    ·    当票 +1"%game.income()
			"talent": receipt = "已习得「"+build.Traits.NAMES[build.talents.back()]+"」    ·    当票 +1"
			"trait": receipt = "已领取武器特性    ·    当票 +1"
			"style": receipt = "已习得「"+path_name()+"」    ·    当票 +1"
			"forge": receipt = game.graph[game.trail.back()].get("smith_result","锻造完成")+"    ·    当票 +1"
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
		line("清空战斗房另得 1 张当票    ·    "+"Esc 返回标题，选项保留" if game.depth()+1<game.room_count() else "最后一战    ·    击败镇街统领和全部守军",572,16)
		line("当前"+game.quality()+"    "+build.summary(build.level),604,16,TINT[build.level-1])
		line(equipment_line(),668,17)
	if build.charms.receipts:
		button("整理饰品  I",Rect2(436,9,160,36),toggle_kit)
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
	if game.phase=="won" and game.route_version==game.Route.CURRENT:
		line("统领掉落「"+build.charms.NAMES[build.charms.receipts.back().id]+"」    ·    本局领取 %d 件饰品"%build.charms.receipts.size(),209,16,Paper.JADE)
	var choices: Array = game.keepable()
	line(("选一条通用词条寄存，保留一级" if choices else "本局没有可寄存的词条")+"    /    柜内"+("空" if slot=="" else "「"+build.catalog()[slot][0]+"」"),239,19,Paper.GOLD)
	for i in choices.size():
		var id: String = choices[i]
		button(build.catalog()[id][0],Rect2(224+i%3*285,302+floori(i/3.0)*67,258,49),choose_deposit.bind(id))
	button("保留原柜，回到当铺" if slot!="" else "直接回到当铺",Rect2(483,450,314,55),select.bind(game.settle.bind("")),true,true)

func choose_deposit(id: String) -> void:
	deposit = id
	refresh()
