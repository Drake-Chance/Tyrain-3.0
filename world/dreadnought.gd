extends RefCounted

# One high-altitude pass between the two terrain descents in open sectors.
# The ships, shots and ground targets all remain in the world coordinate system.
const ART = "res://assets/dreadnought.png"
const START = 62.0
const FINISH = 96.0
const SCALE = 1.12
const DOWN = 78.0
const SOCKETS = [Vector2(334,1032),Vector2(690,1032),Vector2(326,675),Vector2(698,675),Vector2(512,778)]
const NAMES = ["Iron courier","Ash runner","Silk barge"]
const PURPLE = Color("d48cff")
const LIME = Color("b8fa54")
const AMBER = Color("ffae4b")
const DEFAULTS = [0,1,9]
const CORE = 4
var sites = []
var enabled = false
var active = false
var side = -1
var zone = 0
var slot = -1
var chip = -1
var position = Vector2.ZERO
var prize = null
var model = 0
var missed = false
var loaded = false
var escaped = false
var guards = 0
var time = 0.0
var shots = 0
const AIM_TIME = .32
const LANE = 112.0

func deploy(game):
	enabled = not game.field.convoy.groups.is_empty()
	active = false
	side = -1
	guards = 0
	prize = null
	missed = false
	escaped = false
	loaded = false
	time = 0
	shots = 0
	sites.clear()
	if not enabled:
		return
	zone = game.sector
	chip = [2,0,1][zone]
	slot = -1
	var scale = [0.65,1.0,1.4,1.8][game.difficulty]*(1+.15*game.command.rank)
	for i in SOCKETS.size():
		var hp = roundi((345 if i==CORE else 292 if i>=2 else 142)*scale)
		sites.append({"freighter":i,"local":SOCKETS[i],"kind":"cargo","hp":hp,"max":hp,"flash":0.0,
			"pos":Vector2.ZERO,"radius":68 if i<2 else 54 if i==CORE else 43,
			"cd":1.25+.4*(i%2),"aim":0.0,"age":0.0,"objective":false})

func exposed(i):
	if i<2:
		return side<0 and sites[i].age>=AIM_TIME
	if i==CORE:
		return side>=0 and guards==0
	return side==1

func tick(game,dt):
	if not enabled or escaped:
		return
	time = game.elapsed-START
	if not loaded and time>=-6:
		loaded = true
		game.Textures.request([ART])
	if time<0:
		return
	if time>=FINISH-START:
		escaped = true
		active = false
		return
	var f = game.field
	if not active:
		active = true
		slot = game.gear.priority_slot if game.gear.priority_slot>=0 else DEFAULTS[zone]
		model = zone+3 if slot==0 and game.command.rank>0 else zone
		f.radio("%s approaching    /    Choose one bay"%NAMES[zone])
	if time>=5.0 and time-dt<5.0:
		f.radio("%s    /    Line up under a bay and fire"%game.gear.SLOTS[slot])
	position = Vector2(720-512*SCALE+143*sin(time*.22+zone*2.4),-1536*SCALE+time*DOWN)
	for target in sites:
		var i = target.freighter
		target.pos = position+target.local*SCALE
		target.flash -= dt
		if i<2 and side<0:
			var lined_up = absf(game.pilot.x-target.pos.x)<LANE and target.pos.y>=65
			target.age = minf(AIM_TIME,target.age+dt) if lined_up else 0.0
		if target.hp<=0 or not exposed(i) or target.pos.y<85 or target.pos.y>853:
			continue
		f.targets.append(target)
		if i>=2 and target.pos.y<=684:
			attack(game,target,dt)

	if not missed and not prize and (sites[0 if side<0 else CORE].pos.y>853):
		missed = true
		if side>=0:
			f.radio("Reactor out of reach    /    "+("Spore" if side else "Chip")+" retained")

func attack(game,target,dt):
	if game.difficulty==0 and game.command.rank==0:
		return
	target.cd -= dt*game.Challenge.RATE[game.difficulty]
	if target.cd>.56:
		target.aim = Vector2.DOWN.angle_to(target.pos.direction_to(game.pilot))
	if target.cd>0:
		return
	var pos = target.pos
	var n = 2 if target.freighter==CORE else 1
	for i in range(-n,n+1):
		var v = Vector2.DOWN.rotated(target.aim+i*.29)*(225+25*zone)
		game.shoot(pos,v,10+2*zone,true,false,["flak","tracer","shard"][zone])
	shots += 1
	game.sfx("turret",pos.x,.83)
	target.cd = 2.32

func down(game,target):
	var i = target.freighter
	if i<2:
		side = i
		# Close the opposite hatch immediately, including later shots of
		# a single scatter volley already being processed this frame.
		sites[1-i].hp = 0
		game.popup(target.pos,"BAY OPEN",LIME if side else PURPLE)
		if side==0:
			game.bank_chip(chip)
			game.field.radio("%s chip secured    /    Break the reactor for a socketed epic"%game.gear.builds.NAMES[chip])
		else:
			guards = 2
			sites[CORE].max = roundi(sites[CORE].max*2.15)
			sites[CORE].hp = sites[CORE].max
			game.recover_spores(1)
			game.field.radio("Spore secured    /    Destroy both turrets to expose the reactor")
	elif i<CORE:
		guards -= 1
		if guards==0:
			game.field.radio("Reactor exposed    /    Destroy it to recover a living part")
	elif i==CORE:
		var gear = game.gear
		if side==0:
			prize = gear.Affix.mark(gear.roll(slot,2,model))
			prize.chip = chip
		else:
			prize = gear.graft(slot)
		prize.level = mini(10,4+game.difficulty+game.command.rank)
		prize.locked = true
		game.score += 7500
		game.recorder.collect(gear,prize,gear.collect(prize))
		game.loot_count += 1
		game.sfx("up")
		var pending = gear.locate(prize)<0
		game.field.radio("%s    /    Lv %d   %s    +7500"%["Delivery queued" if pending else "Recovered",prize.level,gear.title(prize)])

func point(x,y):
	return position+Vector2(x,y)*SCALE

func bar(game,site,color,width):
	var p = site.pos
	var y = p.y+site.radius+12
	game.box(p.x-width*.5-3,y-3,width+6,11,game.INK)
	game.meter(p.x-width*.5,y,width,float(site.hp)/site.max,color,5)

func bay(game,index):
	var site = sites[index]
	var p = site.pos
	var hue = PURPLE if index==0 else LIME
	var r = Rect2(p-Vector2(94,89),Vector2(188,178))
	if side>=0:
		if side==index:
			game.frame(r,Color("090d16e2"),hue)
			for i in 5:
				game.box(p.x-76,p.y-72+i*30,152,21,Color("1c2f41"))
			game.draw_site(site,game.field)
		else:
			game.draw_rect(r,Color("0007107d"))
			for k in [-1,1]:
				game.draw_line(p+Vector2(68,68*k),p-Vector2(68,68*k),Color("0b1014bc"),13,true)
		return
	game.frame(r,Color(game.INK,.69),hue)
	if exposed(index):
		game.draw_rect(r.grow(6),Color(hue,.9),false,3)
		game.draw_colored_polygon(PackedVector2Array([p+Vector2(-17,105),p+Vector2(17,105),p+Vector2(0,119)]),hue)
	for sx in [-1,1]:
		for sy in [-1,1]:
			var pos = p+Vector2(91*sx,86*sy)
			game.draw_polyline(PackedVector2Array([pos-Vector2(sx*22,0),pos,pos-Vector2(0,sy*22)]),hue,5,true)
	game.halo(p,95,Color(hue,.45 if site.flash>0 else .24))
	var item = {"slot":slot,"model":model}
	if index:
		item.model = game.Gear.Bio.MODELS[slot]
		item.living = true
	game.icon(item,p+Vector2(0,-27),82)
	if index==0:
		game.Gear.Loadouts.icon(game,chip,p+Vector2(48,-39),34)
	game.middle(p.x,p.y+29,game.gear.title(item),18,game.ICE,true)
	game.cut_panel(Rect2(p.x-88,p.y+38,176,32),game.INK,5)
	game.middle(p.x,p.y+60,"EPIC    /    1 TARGET" if not index else "LIVING    /    3 TARGETS",15,hue,true)
	if exposed(index) or site.hp<site.max:
		bar(game,site,hue,157)
	else:
		game.meter(p.x-78,p.y+80,156,site.age/AIM_TIME,hue,5)

func reactor(game):
	var site = sites[CORE]
	var p = site.pos
	if site.hp<=0:
		game.draw_site(site,game.field)
		return
	var locked = not exposed(CORE)
	var color = AMBER if locked else PURPLE if side==0 else LIME
	if guards>0:
		for i in [2,3]:
			var guard = sites[i]
			if guard.hp>0:
				game.draw_line(p,guard.pos,Color(game.INK,.72),11,true)
				game.draw_dashed_line(p,guard.pos,AMBER,3,16,true,true)
	game.draw_circle(p,61,Color(game.INK,.70))
	var heat = 1.0 if site.flash>0 else .6 if site.cd<.58 else .29
	game.halo(p,110,Color(color,heat))
	for i in 6:
		var offset = 0.0 if game.options.values.reduced_motion else time*.67
		var angle = offset+i*TAU/6
		game.draw_arc(p,60,angle,angle+.82,12,color,4,true)
	if locked:
		game.box(p.x-16,p.y-3,32,25,AMBER)
		game.draw_arc(p-Vector2(0,4),11,PI,TAU,16,AMBER,5,true)
		game.box(p.x-2,p.y+5,4,10,game.INK)
	else:
		game.draw_circle(p,18,color)
		game.draw_circle(p,9,game.ICE)
		if site.cd<=.56 and p.y<=684:
			var direction = Vector2.DOWN.rotated(site.aim)
			for i in range(-2,3):
				var ray = direction.rotated(i*.29)
				game.draw_line(p+ray*29,p+ray*85,game.RED,3,true)
		game.cut_panel(Rect2(p.x-66,p.y-105,132,31),game.INK,5)
		game.middle(p.x,p.y-83,"REACTOR",16,color,true)
		bar(game,site,color,145)

func hud(game):
	var line = ""
	var color = AMBER
	if side<0:
		line = "HOLD POSITION UNDER ONE BAY"
	else:
		color = PURPLE if side==0 else LIME
		line = "REACTOR EXPOSED" if guards==0 else "DESTROY %d TURRETS"%guards if guards>1 else "DESTROY LAST TURRET"
	var site = sites[0 if side<0 else CORE]
	var seconds = maxi(1,ceili((853-site.pos.y)/DOWN))
	game.middle(690,74,"%s    /    %s    •    %ds"%[game.gear.SLOTS[slot].to_upper(),line,seconds],14,color,true)

func draw(game):
	if not active:
		return
	var body = game.Textures.fetch(ART)
	var r = Rect2(position,Vector2(1024,1536)*SCALE)
	game.draw_texture_rect(body,Rect2(r.position+Vector2(28,45),r.size),false,Color("000819c9"))
	var tint = [Color("b8cdec"),Color("efb9a4"),Color("cab3eb")][zone]
	game.draw_texture_rect(body,r,false,tint.darkened(.22))
	var accent = game.Routes.COLORS[zone]
	for i in 3:
		var jet = point(354+158*i,29)
		game.halo(jet,97,Color(accent,.59))
		game.draw_line(jet-Vector2(0,107),jet,Color(accent,.42),52,true)
		game.draw_line(jet-Vector2(0,66),jet,Color(game.ICE,.72),18,true)
	for i in 2:
		if sites[i].pos.y>=-110 and sites[i].pos.y<=993:
			bay(game,i)
	if sites[CORE].pos.y>=-108 and sites[CORE].pos.y<=1004:
		reactor(game)
	if side==1:
		for i in [2,3]:
			var site = sites[i]
			if site.pos.y>=-96 and site.pos.y<=966:
				var shown = site.duplicate()
				shown.kind = "gun"
				game.draw_site(shown,game.field)
