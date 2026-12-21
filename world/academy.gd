extends RefCounted

const MAP = preload("res://assets/academy.png")
const Gear = preload("res://gear.gd")
const Story = preload("res://world/campaign.gd")
const Routes = preload("res://routes.gd")
const CARD = Rect2(1031,689,341,105)
const PAUSE = Rect2(1217,17,181,46)
const LEAVE = Rect2(433,542,244,59)
const CONTINUE = Rect2(700,542,315,59)
const GATES = [Vector2(346,496),Vector2(1010,324),Vector2(459,686),Vector2(1164,614)]
const TITLES = ["Flight controls","Dash","Ground fire","Pulse","Sidekick command","Intercept"]
const HEIGHTS = [-1538,-1340,-1020,-735,-450,0]
const TINT = Color("64ffca")
var active = false
var report = false
var stage = 0
var count = 0
var elapsed = 0.0
var age = 0.0
var step_time = 0.0
var delay = 0.0
var gate = 0
var boosted = false
var profile
var previous_sector = 0
var land = {}
var issued = false
var waves = 0
var kills = 0

func card(c):
	var pilot = c.pilot
	var cleared = pilot.gear.records.has("school")
	var over = CARD.has_point(c.get_local_mouse_position())
	c.cut_panel(CARD,Color("103452fa") if over else Color("061326f3"),11)
	c.box(1031,704,4,75,c.ORANGE if over else TINT)
	c.draw_texture_rect_region(MAP,Rect2(1049,702,81,78),Rect2(37,29,345,333))
	c.caption(1147,725,"CERTIFIED" if cleared else "NEW PILOTS",17,TINT)
	c.label(1146,753,"Flight school",23,c.ICE,true)
	c.caption(1147,777,"START  [Y]    /    1–2 MIN" if pilot.controls.pad else "START  [T]    /    1–2 MIN",16,c.SILVER)
	c.chevron(Vector2(1342,741),c.ICE)

func begin(game):
	if game.flying or active or report:
		return
	game.persist()
	profile = game.gear
	previous_sector = game.sector
	game.gear = Gear.new()
	game.gear.initial()
	game.sector = 0
	game.pending_secret = false
	game.pending_story = false
	game.frontier.pending = -1
	game.front.hide()
	active = true
	issued = false
	game.launch()
	game.field.planes.clear()
	game.field.targets.clear()
	land = {"base":-1660.0,"y":-1660.0,"speed":0,"sites":[]}
	game.field.planes.append(land)
	game.toast_time = 0
	game.held = -1
	elapsed = 0
	gate = 0
	start_lesson(game,0)

func start_lesson(game,index):
	stage = index
	age = 0
	delay = 0
	count = 0
	step_time = 0
	waves = 0
	boosted = false
	game.hull = game.stats[5]
	game.shield = game.stats[4]
	game.dash = 0.0
	game.pulse_charge = game.pulse_cost
	game.support.charge.fill(1.0)
	if stage==2:
		for p in [Vector2(329,1612),Vector2(1084,1272)]:
			game.field.add_site(land,p,"cache")
			land.sites.back().objective = true
	if stage==5:
		game.shots.clear()
		game.enemies.clear()
		kills = game.kills

func stop(game,passed):
	if not active:
		return
	game.release_controls()
	game.gear = profile
	profile = null
	game.sector = previous_sector
	game.flying = false
	game.dock = true
	game.save_due = -1
	game.toast_time = 0
	game.refresh()
	game.set_music()
	game.choose_bay(0)
	active = false
	report = passed
	if passed:
		var record = game.gear.records.get("school",{"wins":0,"score":0})
		issued = record.wins==0
		if issued:
			game.gear.scrap += 90
		record.wins += 1
		record.score = maxi(record.score,game.kills-kills)
		game.gear.records["school"] = record
		game.persist()
		game.sfx("up")
	elif game.trip.active():
		game.trip.resume()
	else:
		game.front.open(game.Frontend.Page.TITLE)

func handle(game,event):
	var key = event.keycode if event is InputEventKey and event.pressed and not event.echo else 0
	var click = event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT
	var back = key==KEY_ESCAPE or (click and LEAVE.has_point(event.position))
	var go = key in [KEY_ENTER,KEY_KP_ENTER,KEY_I] or (click and CONTINUE.has_point(event.position))
	if report:
		if go or back:
			report = false
			if back and game.trip.active():
				game.trip.resume()
			elif back:
				game.front.open(game.Frontend.Page.TITLE)
			else:
				game.ship_ui.start("school")
			game.sfx("equip")
		return true
	if game.dock:
		if back:
			stop(game,false)
		elif go:
			game.change_view()
		return true
	if key in [KEY_ESCAPE,KEY_I,KEY_ENTER,KEY_KP_ENTER] or (click and PAUSE.has_point(event.position)):
		game.change_view()
		return true
	return false

func finish_lesson(game):
	delay = 1.54
	# Let the command salvo reach its targets before resetting the range.
	if stage!=4:
		game.shots.clear()
		game.enemies.clear()
	game.sfx("up")
	game.burst(game.pilot,TINT,15)

func wing(game,type,x):
	for group in Routes.formation(type,x,1):
		game.spawn_enemy(group[0],group[1],group[2],group[3])

func tick(game,dt):
	elapsed += dt
	age += dt
	step_time -= dt
	var speed = 22 if stage==5 else 102
	land.base = move_toward(land.base,HEIGHTS[stage],dt*speed)
	game.field.tick(game,dt)
	if delay>0:
		delay -= dt
		if delay<=0:
			if stage==5:
				stop(game,true)
			else:
				start_lesson(game,stage+1)
		return
	match stage:
		0,1:
			if stage==1 and game.burst_time>0:
				boosted = true
			if game.pilot.distance_to(GATES[gate])<59 and (stage==0 or boosted):
				game.burst(GATES[gate],TINT)
				if gate==2 or gate==3:
					finish_lesson(game)
				else:
					game.sfx("tick")
				if gate<3:
					gate += 1
		2:
			if game.field.broken>=2:
				finish_lesson(game)
		3:
			if game.pulse_time>0:
				finish_lesson(game)
			elif step_time<=0:
				step_time = 1.4
				for j in 13:
					game.shoot(Vector2(125+j*98,87),Vector2.DOWN.rotated(sin(age+j)*.14)*181,4,true,false,"shard")
		4:
			if game.support.charge[0]<1:
				finish_lesson(game)
			elif step_time<=0:
				wing(game,"H",clampf(game.pilot.x,375,1065))
				step_time = 4.85
		5:
			count = game.kills-kills
			if age>21.0 and count>=4:
				finish_lesson(game)
			elif step_time<=0:
				wing(game,["V","L","W","R","H"][waves%5],[719,454,723,987,863][waves%5])
				step_time = 4.6
				waves += 1

func instruction(game):
	if delay>0:
		return ["Nice turn. Now let’s open the throttle.","Good. You’re safe for a moment during a dash.","That’s how you recover parts from the ground.","All clear. Twelve kills recharge the pulse.","That wing can protect your flank.","The channel is clear. Welcome aboard."][stage]
	var pad = game.controls.pad
	match stage:
		0:
			var steer = "Left stick" if pad else "Mouse or "+game.keys.movement() if game.options.values.mouse else game.keys.movement()+" or arrows"
			return "%s   /   Fly into the green rings   %d of 3"%[steer,gate]
		1:
			if boosted:
				return "Fly into the last green ring."
			if game.pilot.distance_to(GATES[3])<95:
				return "Move away. Dash back with "+("B." if pad else game.keys.name(5)+".")
			return ("B while moving" if pad else "Hold "+game.keys.name(5)+" while moving")+"   /   Dash, then reach the ring."
		2:
			var trigger = "Line up below both crates" if game.auto_fire else "Hold A below both crates" if pad else "Hold "+game.keys.name(4)+" below both crates"
			return "%s   /   Destroyed  %d of 2"%[trigger,game.field.broken]
		3:
			return ("X" if pad else "Right-click or "+game.keys.name(6))+"   /   Clear the incoming shots with a pulse."
		4:
			return ("LB" if pad else game.keys.name(7)+" or the Comet button")+"   /   Launch your left wing’s missiles."
		_:
			var remaining = max(0,ceili(21-age))
			return "Clear 4 hostiles   /   %d of 4     •     %ds left"%[mini(count,4),remaining] if remaining else "Stay on target   /   %d more to clear"%(4-count)

func draw(game):
	game.draw_texture_rect(MAP,Rect2(0,floor(land.y),1440,2560),false,Color(.56,.66,.72))
	for site in land.sites:
		game.draw_site(site,game.field)
		if site.hp>0 and site.pos.y>105:
			var point = Vector2(site.pos.x,755)
			game.draw_dashed_line(site.pos+Vector2.DOWN*72,point,Color(TINT,.67),2,11)
			game.ring(point.x,point.y,32,TINT,2)
	if stage<2 and delay<=0:
		var p = GATES[gate]
		var phase = 0.0 if game.options.values.reduced_motion else fposmod(age,1.4)/1.4
		game.draw_dashed_line(game.pilot,p,Color(TINT,.63),2.5,16)
		game.halo(p,108,Color(TINT,.36))
		game.ring(p.x,p.y,59,game.INK,9)
		game.ring(p.x,p.y,59,TINT,5)
		game.ring(p.x,p.y,60+phase*35,Color(TINT,1-phase),2)
		game.middle(p.x,p.y+9,gate+1,24,game.ICE,true)

func hud(game):
	game.box(0,0,1440,81,game.INK)
	game.caption(39,34,"BREAKWATER    /    FLIGHT SCHOOL",18,game.ORANGE)
	for i in 6:
		game.box(41+i*46,49,38,5,TINT if i<stage or (i==stage and delay>0) else game.ORANGE if stage==i else game.STEEL)
	Story.portrait(game,0,Rect2(341,7,67,67))
	game.caption(430,32,"CAPT. JADE     /     0%d    %s"%[stage+1,TITLES[stage].to_upper()],18,TINT)
	game.label(430,61,instruction(game),20,game.ICE,true)
	game.button(PAUSE,"Pause  [Start]" if game.controls.pad else "Pause  [Esc]")
	game.box(0,854,1440,46,game.INK)
	game.caption(40,884,"LOANER     /     AUTO REPAIR",17,game.SILVER)
	game.meter(284,871,111,game.shield/maxf(1,game.stats[4]),game.AQUA,9)
	game.support.hud(game)
	game.caption(1042,882,"PULSE",16,game.ICE)
	game.meter(1106,871,90,game.pulse_charge/float(game.pulse_cost),TINT,9)
	game.caption(1222,882,"DASH",16,game.ICE)
	game.meter(1284,871,107,1-game.dash/2.4,game.AQUA,9)
	if game.dock:
		panel(game,false)

func panel(game,complete):
	if complete:
		game.draw_texture_rect(MAP,Rect2(0,-25,1440,2560),false)
	game.box(0,0,1440,900,Color("031220ae"))
	game.frame(Rect2(381,269,678,373),Color("081422fa"),game.STEEL)
	game.box(381,269,678,4,TINT)
	game.caption(432,334,"BREAKWATER     /     FLIGHT SCHOOL",19,TINT)
	game.label(430,402,"Pilot certified" if complete else "Training paused",41,game.ICE,true)
	if complete:
		game.label(432,453,"Course complete    /    %d kills     •     %02d:%02d"%[game.kills-kills,int(elapsed)/60,int(elapsed)%60],19,game.SILVER)
		game.label(432,487,"First clear   +90 scrap    /    Shrike ready in Ship." if issued else "Time to take your own ship for a spin.",18,TINT,true)
	else:
		game.label(432,453,"Your fitted ship is unchanged.",19,game.SILVER)
		game.label(432,487,"Leaving resets this run. Resume to keep practicing.",18,game.SILVER)
	var pad = game.controls.pad
	var destination = "Back to gate" if game.trip.active() else "Title"
	game.button(LEAVE,(destination if complete else "Leave school")+("   [B]" if pad else "   [Esc]"))
	game.button(CONTINUE,("Ship" if complete else "Resume")+("   [A]" if pad else "   [Enter]"),true)
