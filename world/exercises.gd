extends "res://flight.gd"

# An independent pilot runs the actual combat systems. The only shared
# objects are the live input device and the output mixer.
enum { FRAGMENT, DRONE, LANE, RAZOR, ORE, HEART, CLAW, TIDE }
const TOPICS = ["Shield fragments","Emergency repair","Cutter patrol","Razor graft","Meteor belt","Glasswyrm","Empress","Solar tide"]
const Wyrm = preload("res://world/wyrm.gd")
const TIME = [10,10,15,15,26,int(Wyrm.TIME),36,31]
const TARGET = [2,1,2,3,4,3,1,2]
const ACE_OBJECTIVES = {
	LANE:"Evade three Ace cutter locks. Take no beam hits.",
	ORE:"Mine all seven bright cores. Every one counts.",
	HEART:"Overrun V. Destroy all three hearts, then the head.",
	CLAW:"Sever both claws before the Empress falls.",
	TIDE:"Dodge three narrow tides without taking a wall hit."
}
const OBJECTIVES = [
	"Fly over two loose blue fragments to rebuild your shield.",
	"Dash through the green repair ring before the drone escapes.",
	"Survive two cutter lanes without taking a beam hit.",
	"Dash through the pink rounds to return three thorns.",
	"Fire at glowing rocks or dash through them to mine four.",
	"Destroy all three green hearts before killing the head.",
	"Sever one claw. Aim for the green gland when it opens.",
	"Follow the green gap twice. Gold marks are optional."
]
# One missed opportunity, based on actions in the flight that just ended.
# Results stay live while the pilot borrows a practice ship.
const LESSON = Rect2(856,774,222,54)

static func suggest(g):
	if g.unlocked_ship>=0 or not g.recorder.session:
		return []
	if g.hive.active and g.hive.pincers.arms and g.hive.pincers.severed<2:
		return [CLAW,"Claws severed    %d / 2"%g.hive.pincers.severed]
	if g.wyrm.seen and g.wyrm.broken<3:
		return [HEART,"Hearts destroyed    %d / 3"%g.wyrm.broken]
	if g.tide.hits>0:
		return [TIDE,"Wall hits    %d"%g.tide.hits]
	if g.cutters.hits>0:
		return [LANE,"Beam hits    %d"%g.cutters.hits]
	if g.wear.courier.sent and not g.wear.courier.caught:
		return [DRONE,"Repair drone missed"]
	if g.meteor.sent>0 and g.meteor.ore<g.meteor.QUOTA:
		return [ORE,"Cores mined    %d / 4"%g.meteor.ore]
	if g.razor.quota>0 and g.razor.caught==0:
		return [RAZOR,"No rounds returned"]
	if g.fractures.sent>g.fractures.caught:
		return [FRAGMENT,"Recovered    %d / %d"%[g.fractures.caught,g.fractures.sent]]
	return []

const CLOSE = Rect2(1190,16,212,48)
const AGAIN = Rect2(490,507,214,59)
const NEXT = Rect2(720,507,231,59)
const SWITCH_SHIP = Rect2(477,592,486,51)
const SOURCES = ["Loaner","Equipped","Saved 1","Saved 2","Saved 3"]
var choices = []
var ace = []
var trophies = {}
var last_attempt = {}
var previous = {}
var source = 0
var kits = {}
var instructor
var task = 0
var result = ""
var passed = false
var next_event = 0.
var event_count = 0
var medals = []
var running = false

func _ready():
	instructor = get_parent().pilot
	tide.scheduled = false
	for i in TOPICS.size():
		choices.append(0)
		ace.append(false)
		medals.append(false)
	controls = instructor.controls
	init_art()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hide()

func persist():
	save_due = -1

func set_music():
	pass

func sfx(key,x=NAN,ratio=1.0):
	instructor.sfx(key,x,ratio)

# No normal waves, rewards, player records or changes to the real profile.
func dispatch():
	pass

func finish(_success):
	flying = false

func loadout(index):
	var stored = instructor.gear
	if index==1:
		return [stored.equipped+stored.supports,stored.airframe,stored.core]
	var slot = index-2
	return [stored.builds.slots[slot],stored.builds.frames[slot],stored.builds.cores[slot]]

func usable(id,index):
	if index==0:
		return true
	var kit = loadout(index)
	if kit[0].size()!=11:
		return false
	if id==RAZOR:
		return kit[0].any(func(item):return item and item.get("razor",false))
	if id==FRAGMENT:
		return instructor.gear.stats_for(kit[0],kit[1],kit[2])[4]>=32
	return true

func mode(id):
	if ACE_OBJECTIVES.has(id):
		ace[id] = not ace[id]
		instructor.sfx("equip")

func target():
	return [2,1,3,3,7,4,2,3][task] if ace[task] else TARGET[task]

func objective(id):
	return ACE_OBJECTIVES[id] if ace[id] else OBJECTIVES[id]

func key_for_run():
	return task+TOPICS.size()*int(ace[task])

func selected_ship(id):
	if not usable(id,choices[id]):
		choices[id] = 0
	return choices[id]

func next_ship(id):
	for offset in SOURCES.size():
		var index = (choices[id]+1+offset)%SOURCES.size()
		if usable(id,index):
			return index
	return 0

func cycle(id):
	choices[id] = next_ship(id)
	instructor.sfx("equip")

func fit_copy(kit):
	gear.equipped = kit[0].slice(0,8,1,true)
	gear.supports = kit[0].slice(8,11,1,true)
	gear.airframe = kit[1]
	gear.core = kit[2]

func begin(id):
	task = id
	result = ""
	passed = false
	next_event = .7
	event_count = 0
	running = true
	gear = Gear.new()
	gear.initial()
	sector = [0,0,0,2,1,0,0,0][id]
	options.values = instructor.options.values.duplicate()
	keys.codes = instructor.keys.codes.duplicate()
	options.values.difficulty = 3 if ace[id] else 2 if id==HEART else 1
	command.pending = 5 if ace[id] and id==HEART else 0
	options.values.auto_fire = id in [ORE,HEART,CLAW]
	source = selected_ship(id)
	if source:
		fit_copy(loadout(source))
	elif kits.has(id):
		fit_copy(kits[id])
	elif id==RAZOR:
		gear.equipped[6] = gear.graft(6)
		gear.equipped[6].level = 7
		gear.equipped[6].razor = true
	elif id in [HEART,CLAW,ORE]:
		for i in 11:
			var address = gear.builds.MOUNTS[i]
			var slot = gear.mount_type(address)
			var kit = gear.roll(slot,3,[1,1,1,1,1,1,1,1,0,1,0][i])
			kit.mods.clear()
			kit.base = roundi(gear.POWER[slot]*1.48)
			kit.level = 10
			gear.put(address,kit)
	if source==0 and not kits.has(id):
		kits[id] = [(gear.equipped+gear.supports).duplicate(true),gear.airframe,gear.core]
	# Use the regular chip rules for expert loaners so pilots can rehearse
	# activating the special they will earn on their own ship.
	if source==0 and ace[id] and id in [HEART,CLAW]:
		for i in 11:
			var part = gear.at(gear.builds.MOUNTS[i])
			part.chip = int((i<6)==(id==CLAW))
			if id==CLAW and i in [0,2,5]:
				part.mastery = 0
	hive.pending = id==CLAW
	launch()
	command.enabled = false
	cutters.wake = 999
	pilot = Vector2(720,669)
	if task==DRONE:
		shield = 0
		damage(stats[5]*.81,Vector2.LEFT)
		hull = minf(hull,stats[5]*.19)
	elif task==ORE:
		start_wave(6)
		leg_time = 2.2
	elif task==HEART:
		wave = 5
		wyrm.start(self)
	elif task==CLAW:
		hive.enter(self,4)
	charged.reserve = 3 if task in [HEART,CLAW,ORE] else 0
	field.targets.clear()
	field.planes.clear()
	field.alert = 0
	toast_time = 0
	show()
	queue_redraw()

func leave():
	running = false
	flying = false
	release_controls()
	hide()
	instructor.sfx("tick")

func progress():
	match task:
		FRAGMENT: return fractures.caught
		DRONE: return int(wear.courier.caught)
		LANE: return cutters.bursts-int(cutters.active)
		TIDE: return tide.evaded
		RAZOR: return razor.caught
		ORE: return meteor.ore
		HEART: return wyrm.broken+int(ace[task] and wyrm.defeated and wyrm.broken==3)
	return hive.pincers.severed

func judge(ok,note):
	previous = last_attempt.get(key_for_run(),{})
	last_attempt[key_for_run()] = {"source":source,"progress":progress(),"elapsed":elapsed,"hull":maxi(0,hull),"passed":ok}
	passed = ok
	result = note
	if ok:
		medals[task] = true
		if ace[task]:
			trophies[task] = true
	release_controls()
	sfx("up" if ok else "tick")
	queue_redraw()

func advance(dt):
	if not running or result or controls.guide:
		return
	if elapsed>=next_event:
		match task:
			FRAGMENT:
				if event_count<2:
					damage(17)
				next_event += 2.94
			LANE:
				if event_count<target():
					cutters.target(self)
				next_event += 4.55 if ace[task] else 5.65
			TIDE:
				if event_count<target():
					tide.begin(self,event_count==0 and not ace[task],event_count)
					next_event += tide.warn+tide.walls.duration()+.85
			RAZOR:
				for i in range(-2,3):
					shoot(Vector2(clampf(pilot.x+i*83,61,1379),122),Vector2.DOWN*316,3,true,false,"shard")
				next_event += 2.8
			_:
				next_event = 999
		event_count += 1
	clock += dt
	step(dt)
	if task==TIDE and tide.hits:
		judge(false,"Keep the center of your ship inside the green gap.")
	elif task==LANE and cutters.hits:
		judge(false,"Leave the striped lane before the countdown ends.")
	elif progress()>=target():
		judge(true,"Objective complete")
	elif not flying or hull<=0:
		judge(false,"Hull lost. Try a different approach.")
	elif elapsed>=TIME[task] or (task==DRONE and wear.courier.sent and not wear.courier.active):
		judge(false,"Time expired. Try again.")
	elif task==HEART and not wyrm.active:
		judge(false,"Time expired. Destroy the head after the hearts." if wyrm.broken==3 else "Aim for the green hearts before the head.")
	elif task==ORE and ace[task] and meteor.sent>meteor.ore+meteor.bodies.filter(func(b):return b.core).size():
		judge(false,"A bright core escaped. Mine all seven.")
	elif task==ORE and not meteor.live and meteor.sent>0:
		judge(false,"The belt has passed.")
	queue_redraw()

func handle(ev):
	var tap = ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT
	var key = ev.keycode if ev is InputEventKey and ev.pressed and not ev.echo else 0
	if key in [KEY_ESCAPE,KEY_I] or (tap and CLOSE.has_point(ev.position)):
		leave()
		return
	if result:
		if (key==KEY_R or (tap and SWITCH_SHIP.has_point(ev.position))) and next_ship(task)!=source:
			cycle(task)
			begin(task)
		elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] or (tap and AGAIN.has_point(ev.position)):
			begin(task)
		elif key==KEY_TAB or (tap and NEXT.has_point(ev.position)):
			var menu = get_parent()
			menu.exercise_index = (task+1)%TOPICS.size()
			begin(menu.exercise_index)
		return
	if ev is InputEventMouseMotion and ev.relative.length_squared()>0:
		point_ship(ev.position)
	elif key==KEY_Q or (ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_RIGHT):
		pulse()
	elif key==KEY_SPACE or tap:
		charged.requested = true
	elif key in [KEY_Z,KEY_X]:
		support.command(self,0 if key==KEY_Z else 1)
	elif key==KEY_V or (ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_MIDDLE):
		support.command(self,2)
	elif key==KEY_E and special.kind>=0:
		special.activate(self)

func _draw():
	if not running:
		return
	battlefield()
	if tide.active:
		tide.hud(self)
	box(0,0,1440,80,INK)
	label(36,34,TOPICS[task],22,ICE,true)
	label(36,60,("ACE   /   %02d" if ace[task] else "PRACTICE   /   %02d")%[task+1],15,ORANGE if ace[task] else AQUA,true)
	label(315,35,objective(task),20,ICE,true)
	label(315,61,"Time   %02d s"%ceili(maxf(0,TIME[task]-elapsed)),17,ORANGE,true)
	label(486,61,"Progress   %d / %d"%[progress(),target()],17,GREEN,true)
	label(687,61,"Hull   %d     Shield   %d"%[maxi(0,hull),shield],17,SILVER,true)
	button(CLOSE,"Exit   [Start]" if controls.pad else "Exit   [Esc]")
	box(0,849,1440,51,INK)
	label(37,881,SOURCES[source].to_upper()+"   /   "+Hull.NAMES[gear.airframe],17,DIM,true)
	if special.kind>=0:
		var key = "Y" if controls.pad else keys.name(10)
		var state = "%d s"%ceili(special.cooldown) if special.cooldown>0 else "["+key+"]"
		right(1162,61,gear.builds.SPECIALS[special.kind]+"   "+state,16,AQUA,true)
	var dash_key = "LT" if controls.pad else keys.name(5)
	var pulse_key = "X" if controls.pad else keys.name(6)
	var fire_key = "A" if controls.pad else keys.name(4)
	label(322,881,"Dash   [%s]    %s"%[dash_key,"READY" if dash<=0 else "%.1f s"%dash],18,AQUA if dash<=0 else DIM,true)
	label(663,881,"Pulse   [%s]    %s"%[pulse_key,"READY" if pulse_charge>=pulse_cost else "RECHARGING"],18,GREEN if pulse_charge>=pulse_cost else DIM,true)
	if task in [HEART,CLAW,ORE]:
		right(1402,881,"Charged shot   [%s]    ×%d"%[fire_key,charged.reserve],18,ORANGE,true)
	else:
		right(1402,881,"Move   /   Left stick" if controls.pad else "Move   /   Mouse or arrows" if options.values.mouse else "Move   /   Arrow keys",17,SILVER)
	if result:
		box(0,80,1440,769,Color("030819a1"))
		var tint = GREEN if passed else ORANGE
		frame(Rect2(356,238,728,444),INK,tint)
		middle(720,284,("ACE    /    " if ace[task] else "")+TOPICS[task].to_upper()+"    /    %d OF %d"%[progress(),target()],18,tint,true)
		middle(720,335,result,23,ICE,true)
		for i in 2:
			var attempt = [last_attempt[key_for_run()],previous][i]
			var y = 395+i*51
			if attempt.is_empty():
				middle(720,y,"Try another ship to compare attempts.",18,SILVER)
				break
			var text_color = ICE if i==0 else SILVER
			label(414,y,("Now" if i==0 else "Last")+"    /    "+SOURCES[attempt.source],19,text_color,true)
			right(713,y,"%d / %d"%[attempt.progress,target()],19,GREEN if attempt.passed else ORANGE,true)
			right(850,y,"%.2f s"%attempt.elapsed,19,text_color,true)
			right(1025,y,"%d hull"%attempt.hull,19,text_color,true)
		if task==TIDE:
			middle(720,482,"Centered turns   %d / %d    •    Perfect tides   %d"%[tide.centered,tide.turns,tide.perfect],17,tide.GOLD,true)
		if next_ship(task)!=source:
			var other = SOURCES[next_ship(task)]
			button(SWITCH_SHIP,"Fly again    /    "+other+("    [Y]" if controls.pad else "    [R]"))
		else:
			middle(720,625,"Cleared this session    %d / %d"%[medals.count(true),TOPICS.size()],18,SILVER)
		button(AGAIN,"Retry   [A]" if controls.pad else "Retry   [Enter]",true)
		button(NEXT,"Next   [RB]" if controls.pad else "Next   [Tab]")
