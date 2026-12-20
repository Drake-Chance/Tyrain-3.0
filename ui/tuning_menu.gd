extends "res://ui/canvas.gd"

const Gear = preload("res://gear.gd")
const Tune = Gear.Tune
const ENTRY = Rect2(870,560,214,29)
const BACK = Rect2(60,785,193,60)
const RESET = Rect2(273,785,242,60)
const TRIAL = Rect2(539,785,236,60)
const APPLY = Rect2(1012,785,367,60)
const PORTS = Gear.Loadouts.MOUNTS
const STATS = ["Damage","Missile power","Critical chance","Fire rate","Shield","Hull","Speed","Pickup range"]
var game
var item
var address
var mount
var sources
var source
var target
var grade
var candidate
var before
var after
var armed = false
var resetting = false
var feedback = ""
var clock = 0.0

func _ready():
	game = get_parent()

func _process(dt):
	if visible:
		if not game.options.values.reduced_motion:
			clock += dt
		queue_redraw()

func open():
	game.held = -1
	game.confirm = false
	game.bulk = false
	game.toast_time = 0
	address = game.selected
	item = game.gear.at(address)
	if not item:
		game.message("Select a part first")
		return
	mount = PORTS.find(address if game.gear.mounted(address) else game.gear.destination(item))
	sources = Tune.sources(item)
	if item.has("tune"):
		source = item.tune.source
		target = item.tune.target
		grade = item.tune.grade
	else:
		source = sources[0]
		grade = 0
		target = next_stat(-1,1)
		if target==source and blocked()!="":
			target = next_stat(target,1)
	refresh()
	show()
	game.sfx("equip")

func next_stat(start,step):
	# Rows form two columns. Fall back to horizontal navigation when the
	# eligible stats in one column are exhausted.
	for i in 8:
		var n = posmod(start+step*(i+1),8)
		if n!=start and Tune.allowed(item,source,n):
			return n
	return next_stat(start,signi(step)) if absi(step)>1 else start

func refresh():
	armed = false
	resetting = false
	feedback = ""
	candidate = game.gear.equipped+game.gear.supports
	candidate[mount] = item
	before = game.gear.stats_for(candidate)
	candidate[mount] = Tune.preview(item,source,target,grade)
	after = game.gear.stats_for(candidate)

func blocked():
	return Tune.reason(game.gear,item,source,target,grade)

func select_source(n):
	if item.has("tune") and n!=source:
		feedback = "Restore first to change the other bonus"
		return
	source = n
	if not Tune.allowed(item,source,target):
		target = next_stat(target,1)
	refresh()
	game.sfx("tick")

func select_target(n):
	if not Tune.allowed(item,source,n):
		game.sfx("alarm")
		return
	target = n
	refresh()
	game.sfx("tick")

func select_grade(n):
	var min_grade = item.tune.grade if item.has("tune") else 0
	if n<min_grade or n>Gear.rank(item):
		feedback = "Requires level %d"%(n*3+1) if n>=min_grade else "Already above this grade"
		game.sfx("alarm")
		return
	grade = n
	refresh()
	game.sfx("tick")

func restore():
	if not item.has("tune"):
		return
	armed = false
	resetting = true
	feedback = ""
	var original = item.duplicate(true)
	original.erase("tune")
	candidate[mount] = original
	after = game.gear.stats_for(candidate)
	game.sfx("tick")

func apply():
	var gear = game.gear
	if not is_same(gear.at(address),item):
		hide()
		return
	if not resetting and blocked()!="":
		game.sfx("alarm")
		return
	if not armed and not resetting:
		armed = true
		feedback = ""
		game.sfx("tick")
		return
	var ok = Tune.restore(gear,item) if resetting else Tune.install(gear,item,source,target,grade)
	if not ok:
		game.sfx("alarm")
		return
	hide()
	game.update_gear()
	if game.save_due>0:
		return
	game.message("Original stats restored" if resetting else "Tuned and pinned    /    "+gear.title(item))
	game.sfx("up")

func trial():
	if game.flying or resetting or armed:
		return
	hide()
	game.drill.tuning = true
	game.drill.begin(game,0,0,game.gear.airframe,candidate)

func back():
	if armed or resetting:
		refresh()
	else:
		hide()
	game.sfx("tick")

func source_rect(i):
	return Rect2(507+i*232,209,223,78)

func target_rect(i):
	return Rect2(507+i%2*232,355+floori(i/2.0)*65,223,58)

func grade_rect(i):
	return Rect2(507+i*116,664,106,64)

func handle(event):
	if event is InputEventKey and event.pressed and not event.echo:
		var min_grade = item.tune.grade if item.has("tune") else 0
		var max_grade = Gear.rank(item)
		if event.keycode in [KEY_ESCAPE,KEY_V]:
			back()
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
			apply()
		elif not armed and not resetting:
			match event.keycode:
				KEY_TAB: select_source(sources[(sources.find(source)+1)%sources.size()])
				KEY_UP,KEY_DOWN: select_target(next_stat(target,2 if event.keycode==KEY_DOWN else -2))
				KEY_LEFT,KEY_RIGHT: select_target(next_stat(target,1 if event.keycode==KEY_RIGHT else -1))
				KEY_1,KEY_2,KEY_3,KEY_4: select_grade(event.keycode-KEY_1)
				KEY_PAGEUP: select_grade(grade-1 if grade>min_grade else max_grade)
				KEY_PAGEDOWN: select_grade(grade+1 if grade<max_grade else min_grade)
				KEY_DELETE: restore()
				KEY_R: trial()
	if event is not InputEventMouseButton or not event.pressed or event.button_index!=MOUSE_BUTTON_LEFT:
		return
	var p = event.position
	if BACK.has_point(p):
		back()
	elif APPLY.has_point(p):
		apply()
	elif not armed and not resetting:
		if RESET.has_point(p):
			restore()
		elif TRIAL.has_point(p):
			trial()
		for i in sources.size():
			if source_rect(i).has_point(p):
				select_source(sources[i])
		for i in 8:
			if target_rect(i).has_point(p):
				select_target(i)
		for i in 4:
			if grade_rect(i).has_point(p):
				select_grade(i)

func stat_label(i,amount):
	return "+%d%s  %s"%[amount,Gear.UNITS[i],STATS[i]]

func left_panel():
	var gear = game.gear
	var tint = Tune.COLORS[target] if not resetting else SILVER
	var stage = candidate[mount]
	frame(Rect2(60,134,383,621),PANEL,STEEL)
	caption(86,176,Gear.SLOTS[item.slot].to_upper()+"    /    LEVEL %d"%item.level,18,tint)
	label(85,218,gear.title(item),29,ICE,true)
	var center = Vector2(252,398)
	for r in [116,147]:
		ring(center.x,center.y,r,Color(tint,.18),1)
	for i in 48:
		var u = Vector2.from_angle(i*TAU/48)
		draw_line(center+u*140,center+u*147,Color(tint,.33),2)
	var model = gear.airframe
	var scale_factor = .73*minf(gear.Hull.SPAN[model],1.04)
	draw_texture_rect(Textures.fetch(gear.Hull.LIVERY[model]),Rect2(center-Vector2.ONE*168*scale_factor,Vector2.ONE*336*scale_factor),false,Hardware.skin(candidate))
	Hardware.paint(self,candidate,model,center,scale_factor,0,false,mount,clock)
	Hardware.core(self,gear.core,model,center,scale_factor,0)
	middle(251,578,"Equipped" if gear.mounted(address) else "Preview as equipped",16,SILVER,true)
	line(86,605,416,605,STEEL)
	icon(stage,Vector2(140,674),91)
	caption(205,642,"ORIGINAL" if resetting else "PREVIEW",17,tint)
	var values = gear.bonuses(stage)
	var n = 0
	for i in [stage.slot]+range(8):
		if values[i]==0:
			continue
		label(205,670+23*n,"+%d%s  %s"%[values[i],Gear.UNITS[i],Gear.STATS[i]],16,ICE if resetting or i!=target else tint,true)
		values[i] = 0
		n += 1

func choices():
	var pad = game.controls.pad
	var pointer = get_local_mouse_position()
	frame(Rect2(477,134,515,621),PANEL,STEEL)
	caption(507,180,"01    BONUS TO REPLACE",20,ICE)
	right(961,180,"Fixed" if item.has("tune") else ("Y" if pad else "Tab") if sources.size()==2 else "One slot",15,SILVER)
	for i in sources.size():
		var r = source_rect(i)
		var n = sources[i]
		var active = n==source
		var actual = item.tune.target if active and item.has("tune") else n
		var tint = Tune.COLORS[actual] if actual>=0 else AQUA
		var title = "Empty bonus slot" if actual<0 else stat_label(actual,game.gear.bonuses(item)[actual])
		frame(r,Color(tint,.12) if active else INK,tint if active else SILVER if r.has_point(pointer) else STEEL)
		caption(r.position.x+14,237,"REPLACE" if active else "KEEP",16,tint if active else SILVER)
		label(r.position.x+14,266,title,16,ICE,true)
	caption(507,332,"02    NEW BONUS",20,ICE)
	right(961,331,"D-pad" if pad else "Arrows",15,SILVER)
	for i in 8:
		var r = target_rect(i)
		var active = target==i and not resetting
		var valid = Tune.allowed(item,source,i)
		var tint = Tune.COLORS[i]
		frame(r,Color(tint,.17) if active else INK,tint if active else SILVER if valid and r.has_point(pointer) else LINE)
		if active:
			box(r.position.x,r.position.y,4,r.size.y,tint)
		label(r.position.x+12,r.position.y+35,STATS[i],16,ICE if valid else STEEL,true)
		var value = "+%d%s"%[Tune.amount(Gear.POWER,i,grade),Gear.UNITS[i]]
		right(r.end.x-15,r.position.y+35,value if valid else "—",17,tint if valid else STEEL,true)
	caption(507,642,"03    GRADE",20,ICE)
	right(961,642,"LB / RB" if pad else "1–4",15,SILVER)
	for i in 4:
		var r = grade_rect(i)
		var active = grade==i and not resetting
		var unlocked = i<=Gear.rank(item) and (not item.has("tune") or item.tune.grade<=i)
		frame(r,Color(AQUA,.12) if active else INK,AQUA if active else SILVER if unlocked and r.has_point(pointer) else LINE)
		middle(r.get_center().x,690,"0%d"%(i+1),18,AQUA if active else ICE if unlocked else DIM,true)
		middle(r.get_center().x,713,"Lv %d"%(1+3*i),14,SILVER if unlocked else STEEL)

func totals():
	frame(Rect2(1025,134,354,621),PANEL,STEEL)
	caption(1051,180,"SHIP STATS",21,ICE)
	caption(1208,213,"NOW",15,SILVER)
	caption(1296,213,"AFTER",15,SILVER)
	for i in 8:
		var y = 252+i*42
		var delta = after[i]-before[i]
		var tint = SILVER if delta==0 else GREEN if delta>0 else RED
		if delta!=0:
			box(1040,y-27,322,38,Color(tint,.08))
		label(1050,y,STATS[i],17,ICE if delta else SILVER)
		right(1247,y,str(before[i])+Gear.UNITS[i],17,SILVER)
		chevron(Vector2(1272,y-6),tint,.60)
		right(1348,y,str(after[i])+Gear.UNITS[i],18,tint,true)
	line(1051,582,1353,582,STEEL)
	caption(1051,621,"RESTORE" if resetting else "COST",18,ORANGE)
	var cost = Tune.price(item,grade)
	right(1352,621,"Free" if resetting else "%d scrap   /   %d spores"%cost,17,ICE,true)
	var note = ["Restores the original roll.","Spent materials are not refunded.","The item stays pinned."] if resetting else ["Tuning pins this part.","One bonus per part can be tuned.","Restore to change the other one."]
	for i in note.size():
		label(1051,659+27*i,note[i],16,SILVER)

func _draw():
	var pad = game.controls.pad
	box(0,0,1440,900,INK)
	draw_texture_rect(Textures.fetch(game.WORLDS[game.sector]),Rect2(0,-300,1440,2160),false,Color("56749c63"))
	box(0,0,1440,900,Color("03112099"))
	caption(62,49,"SHIP OUTFITTING     /     WORKBENCH",18,ORANGE)
	label(58,101,"Tune equipment",42,ICE,true)
	right(1379,89,"%d scrap     /     %d spores"%[game.gear.scrap,game.gear.spores],20,ICE,true)
	left_panel()
	choices()
	totals()
	var reason = blocked()
	var confirm = armed or resetting
	var back_label = "Cancel" if confirm else "Back"
	button(BACK,back_label+("    [B]" if pad else "    [Esc]"))
	button(RESET,"Restore   [Start]" if pad else "Restore   [Delete]",false,not item.has("tune") or confirm)
	button(TRIAL,"Land to test" if game.flying else "Test   [X]" if pad else "Test flight    [R]",false,game.flying or confirm)
	var action = "Restore original stats?" if resetting else "Confirm purchase" if armed else "Tune part"
	button(APPLY,action+("    [A]" if pad else "    [Enter]"),true,reason!="" and not resetting)
	if not confirm and (feedback!="" or reason!=""):
		right(1378,877,feedback if feedback else reason,16,ORANGE,true)
	elif armed:
		right(1378,877,"Confirm to spend the materials shown above",16,ORANGE,true)
