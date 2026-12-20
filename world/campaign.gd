extends RefCounted

const Textures = preload("res://world/textures.gd")
const Challenge = preload("res://world/difficulty.gd")
const CHAPTERS = "res://assets/chapters.png"
const PORTRAITS = "res://assets/crew.png"
const CONVOY = "res://assets/convoy.png"
const CREW = ["Capt. Anya Jade","Chief Tomás Vega","Choir"]
const TITLES = ["Lifeboats","The firebreak","Silent city"]
const SPEAKER = [0,1,2]
const BRIEFING = [
	["Our own defense grid opened fire on the ferry.",
	 "I have six lifeboat signals over the river.",
	 "Get them back, then cover us past the Warden."],
	["The grid gets its power from a chain of reactors.",
	 "Pull the plug and I can slip the ferry through.",
	 "Watch the rocks. Choir seeded them with mines."],
	["I counted every seat aboard your ferry.",
	 "To protect this city, no one may leave it.",
	 "Turn back. I have already sealed the bridge."]
]
const TASKS = [["rescue","escort"],["sabotage","sweep"],["sweep","escort"]]
const ORDERS = {
	"rescue":"Pick up 4 lifeboats",
	"escort":"Guard the ferry",
	"sweep":"Shoot down 12 mines",
	"sabotage":"Destroy 5 generators"
}
const TARGET = {"rescue":4,"escort":1,"sweep":12,"sabotage":5}
const INTRO = [
	[0,"Kestrel, the ferry took a hit.","Follow those rescue beacons."],
	[1,"Three hundred people on board.","I need a gap in that grid."],
	[0,"We’re under the city now.","Get the ferry past the bridge."]
]
const AFTER = [
	[1,"I have a fix on the signal.","It’s coming from the foundry."],
	[0,"The grid just blinked.","Take out the Furnace. We’re going in."],
	[1,"The ferry is through!","One last problem above us."]
]
const THREAT = [
	[2,"Kestrel. These passengers","are under my protection."],
	[2,"The city will not survive","a second evacuation."],
	[2,"The last time I let them leave,","no one came home."]
]
const ENDINGS = [
	["Vega pulled a flight log from the grid.","The ferry is clear. Head for Ember Fault."],
	["Vega found an old evacuation order.","Choir has been following it for 81 years."],
	["The grid goes dark. From the bridge,","a child radios the first all-clear in 81 years."]
]
const LENGTH = 38.0
const LANE = [345,975,535,1190,242,807,660]
var active = false
var operation = ""
var sector = 0
var phase = 0
var time = 0.0
var deployed = 0
var patrols = 0
var marks = 0
var medals = 0
var achieved = 0
var ferry = Vector2.ZERO
var integrity = 100
var immunity = 0.0
var pods = []
var line = []
var hold = 0.0

static func unlocked(gear):
	for i in 3:
		if wins(gear,i)==0:
			return i
	return 3

static func wins(gear,i):
	var count = 0
	for mode in Challenge.NAMES.size():
		count += gear.records.get(Challenge.record("story-"+str(i),mode),{}).get("wins",0)
	return count

static func portrait(canvas,who,rect):
	var width = Textures.fetch(PORTRAITS).get_width()/3
	var src = Rect2(width*who+3,3,width-6,width-6)
	canvas.draw_texture_rect_region(Textures.fetch(PORTRAITS),rect,src)

func speak(dialogue):
	line = dialogue
	hold = 5.0

func begin(game,enabled):
	active = enabled
	sector = game.sector
	operation = ""
	medals = 0
	achieved = 0
	hold = 0
	pods.clear()
	if not enabled:
		return
	speak(INTRO[sector])
	# Reschedule the last two sections after the second operation.
	game.field.planes.resize(2)

func begin_operation(game):
	phase = 0 if game.wave==2 else 1
	operation = TASKS[sector][phase]
	game.field.operation_landscape(game.elapsed,phase)
	game.set_music()
	time = 0
	deployed = 0
	patrols = 0
	marks = 0
	integrity = 100
	immunity = 0
	hold = 0
	ferry = Vector2(720,990)
	game.shots.clear()
	game.beams.clear()
	game.pulse_charge = game.pulse_cost
	game.restore_shield("Mission resupply",game.stats[4])
	var hint = {"rescue":"Fly through the green rings","escort":"Blast incoming mines before impact",
		"sweep":"Follow the red beacons","sabotage":"Target the violet generators"}
	game.field.radio(hint[operation])
	game.sfx("alarm")

func finish_operation(game):
	if operation=="escort" and integrity>0:
		marks = 1
	if marks>=TARGET[operation]:
		medals += 1
		achieved |= 1<<phase
		game.score += 3500
		game.gear.scrap += 90
		game.field.radio("Objective secured    /    +90 scrap    /    +3,500 points")
		game.sfx("up")
	else:
		game.field.radio("Objective missed    /    Regroup for the next wave")
	for enemy in game.enemies.duplicate():
		if enemy.kind in ["mine","node"]:
			game.enemies.erase(enemy)
	pods.clear()
	if phase==1:
		for i in 2:
			game.field.add_plane(game.elapsed+5,i)
	operation = ""
	game.start_wave(game.wave+1)
	game.set_music()
	if (achieved & (1<<phase))==0:
		speak([1,"We lost the window.","Keep going. I’ll call for backup."])
	elif phase==1:
		speak(AFTER[sector])
	else:
		speak([0,"Stay with me, Kestrel.","The interceptor is closing in."])
	game.persist()

func on_kill(enemy):
	if (operation=="sweep" and enemy.kind=="mine") or (operation=="sabotage" and enemy.kind=="node"):
		marks += 1

func on_victory(game):
	var total = game.gear.badges[sector] | achieved
	game.gear.badges[sector] = total
	game.gear.scrap += 200
	game.score += 5500
	game.debrief = "%d / 2 objectives    •    Chapter clear    +200 scrap"%medals


func tick(game,dt):
	if not active:
		return
	hold -= dt
	if operation=="":
		return
	time += dt
	immunity -= dt
	if patrols<6 and time>=2+patrols*5.4:
		var pattern = ["V","R","D","L","W","H"][patrols]
		for unit in game.Routes.formation(pattern,LANE[patrols],1 if patrols%2==0 else -1):
			game.spawn_enemy(unit[0],unit[1],unit[2],unit[3])
		patrols += 1
	match operation:
		"rescue":
			if deployed<6 and time>=1+deployed*5.45:
				pods.append(Vector2(LANE[deployed],36))
				deployed += 1
			for i in range(pods.size()-1,-1,-1):
				pods[i] += Vector2(sin(time*1.7+i)*30,128)*dt
				if pods[i].distance_to(game.pilot)<76:
					marks += 1
					game.sfx("loot")
					game.popup(game.pilot,"LIFEBOAT SAFE",game.GREEN)
					game.restore_shield("Mission resupply",minf(game.shield+18,game.stats[4]))
					pods.remove_at(i)
				elif pods[i].y>880:
					pods.remove_at(i)
		"escort":
			ferry = ferry.move_toward(Vector2(720+sin(time*.42)*376,563+sin(time)*42),dt*230)
			if integrity>0 and deployed<15 and time>=1.4+deployed*2.22:
				var mine = game.spawn_enemy("mine",LANE[deployed%7])
				mine.pursuit = true
				deployed += 1
		"sweep":
			if deployed<9 and time>=1+deployed*3.65:
				for d in [-1,1]:
					game.spawn_enemy("mine",clampf(LANE[deployed%7]+d*172,115,1325))
				deployed += 1
		"sabotage":
			if deployed<7 and time>=1+deployed*4.45:
				game.spawn_enemy("node",LANE[deployed])
				deployed += 1
	if time>=LENGTH:
		finish_operation(game)

func hazards(game,enemy,dt):
	if enemy.kind=="node":
		enemy.pos.y += dt*132
		enemy.tilt = time*.52
		if enemy.cd<=0 and enemy.pos.y>135 and enemy.pos.y<559:
			game.fan(enemy,9,enemy.age*.41,190,TAU/9,9)
			enemy.cd = 1.54
	elif enemy.get("pursuit",false) and integrity>0:
		enemy.pos = enemy.pos.move_toward(ferry,dt*(175+sector*20))
		enemy.tilt = time*.68
		if enemy.pos.distance_to(ferry)<58:
			game.enemies.erase(enemy)
			game.explode(enemy.pos,71)
			if immunity<=0:
				integrity = maxi(0,integrity-22)
				immunity = .54
				game.sfx("hit")
				if integrity==0:
					game.field.radio("Ferry diverted to emergency orbit")
	else:
		enemy.pos.y += dt*192
		enemy.pos.x = enemy.x+sin(enemy.age*1.57)*81
		enemy.tilt = time*.92

func weather(game):
	if operation=="" or game.options.values.reduced_motion:
		return
	var fade = clampf(minf(time,LENGTH-time)*.3,0,1)
	match sector:
		0:
			# Scattered cloud banks drift across the channel.
			for i in 7:
				var pos = Vector2((i*739)%1440,fposmod(i*431+time*134,1760)-400)
				for j in 5:
					var offset = Vector2(65*j,51*sin(i*41+j*3))
					game.halo(pos+offset,165+j*11,Color("cff3ff",.061*fade))
		1:
			for i in 90:
				var x = fposmod(i*427+time*31+sin(i+time)*22,1440)
				var y = fposmod(i*145+time*(142+i%71),900)
				game.draw_circle(Vector2(x,y),.65+.35*(i%5),Color(game.ICE,.61*fade))
				if i%7==0:
					game.halo(Vector2(x,y),9,Color(game.ICE,.38*fade))
		2:
			for i in 147:
				var x = fposmod(i*617-time*61,1440)
				var y = fposmod(i*117+time*(492+i%3*44),940)-20
				game.line(x,y,x-1-i%3,y+16+9*(i%4),Color(game.AQUA,.21*fade),1)

func draw(game):
	weather(game)
	for pod in pods:
		var wave = 0 if game.options.values.reduced_motion else 5*sin(time*6)
		game.halo(pod,74,Color(game.GREEN,.68))
		game.ring(pod.x,pod.y,44+wave,game.GREEN,2.5)
		game.draw_texture_rect_region(Textures.fetch(CONVOY),Rect2(pod-Vector2(25,28),Vector2(50,56)),Rect2(782,130,317,349))
	if operation!="escort" or integrity<=0:
		return
	var r = Rect2(ferry-Vector2(48,82),Vector2(96,164))
	var c = game.GREEN if integrity>30 else game.ORANGE
	var distance = ((ferry-game.pilot)*Vector2(1.6,1)).length()
	var visibility = .33+.67*smoothstep(78.0,150.0,distance)
	for x in [-33,0,33]:
		game.halo(ferry+Vector2(x,75),32,Color(game.AQUA,.75*visibility))
	game.draw_texture_rect_region(Textures.fetch(CONVOY),r,Rect2(135,0,367,627),Color(Color.WHITE,visibility))
	if immunity>0:
		game.ring(ferry.x,ferry.y,86,Color(game.ORANGE,immunity*1.8),3)
	game.meter(ferry.x-42,ferry.y-97,84,integrity*.01,c,7)

func hazard_art(game,e):
	var node = e.kind=="node"
	var tint = Color("ff5cfa") if node else game.RED
	var src = Rect2(630,618,624,573) if node else Rect2(21,631,593,617)
	var dest = Rect2(-64,-47,128,117) if node else Rect2(-35,-36,70,72)
	var angle = 0 if game.options.values.reduced_motion else e.tilt
	game.draw_set_transform(e.pos+Vector2(8,12),angle)
	game.draw_texture_rect_region(Textures.fetch(CONVOY),dest,src,Color("0004158f"))
	game.draw_set_transform(e.pos,angle)
	game.halo(Vector2.ZERO,86 if node else 48,Color(tint,.56))
	game.draw_texture_rect_region(Textures.fetch(CONVOY),dest,src,Color(2,2,2) if e.flash>0 and not game.options.values.low_flash else Color.WHITE)
	game.draw_set_transform(Vector2.ZERO)
	if node:
		game.meter(e.pos.x-42,e.pos.y-70,84,float(e.hp)/e.max,tint,6)
	elif operation=="sweep":
		game.ring(e.pos.x,e.pos.y,40,Color(tint,.8),2)

func hud(game):
	if operation!="":
		var done = marks>=TARGET[operation]
		var value = "%d secured"%marks if done else "%d / %d"%[marks,TARGET[operation]]
		if operation=="escort":
			value = "%d%% hull"%integrity if integrity>0 else "Diverted"
		var color = game.GREEN if done else game.Field.AMBER
		game.middle(684,32,"%s    •    %s    •    %ds"%[ORDERS[operation],value,ceili(LENGTH-time)],18,color,true)
		game.meter(460,46,448,time/LENGTH,color,7)
	elif hold>0 and not line.is_empty():
		portrait(game,line[0],Rect2(450,7,66,66))
		game.caption(530,21,CREW[line[0]].to_upper(),16,game.ORANGE)
		game.label(530,44,line[1],17,game.ICE,true)
		game.label(530,66,line[2],17,game.ICE,true)
		if game.wave==game.Routes.BOSS_WAVE:
			for enemy in game.enemies:
				if enemy.boss:
					game.meter(460,76,448,float(enemy.hp)/enemy.max,game.RED,3)
