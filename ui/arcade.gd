extends "res://combat_art.gd"

const Sector = preload("res://world/rogue_map.gd")
const Port = preload("res://world/rogue.gd")
const HUD = preload("res://ui/arcade_hud.gd")
const View = preload("res://ui/arcade_view.gd")
const CENTER = Vector2(720,454)
const SHORTCUTS = [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6]
const SERVICES = ["stash","shop","gamble","crew","jumps","map"]
var g
var gear
var run = preload("res://world/rogue_battle.gd").new()
var hud = HUD.new()
var ambience = preload("res://world/explore_audio.gd").new()
var lantern = preload("res://world/lantern.gd").new()
var brine = preload("res://world/brine.gd").new()
var radio = preload("res://ui/radio.gd").new()
var crew = preload("res://ui/crew_link.gd").new()
var transit = preload("res://ui/transit.gd").new()
var hero = preload("res://ui/arcade_ship.gd").new()
var camera = preload("res://ui/flight_camera.gd").new()
var helm = preload("res://ui/mouse_helm.gd").new()
var held = {}
var stick = Vector2.ZERO
var aim_stick = Vector2.ZERO
var trigger = false
var special_held = {}
var focus = false
var mouse = Vector2.ZERO
var track = -1
var anchor = {}
var waypoint
var recall = 0.0
var controller = false
var scan_interval = 0.0
var wallet = 0
var scrap_gain = 0
var scrap_timer = 0.0

func _ready():
	g = get_parent()
	init_art()
	options = g.options
	hero.options = options
	add_child(hero)
	add_child(hud)
	add_child(ambience)

func start():
	g.front.hide()
	g.release_controls()
	gear = g.gear
	hero.gear = gear
	if not gear.recovered.is_connected(receive):
		gear.recovered.connect(receive)
		gear.trained.connect(promote)
	controller = g.controls.pad
	anchor.clear()
	hud.chart.bearing.lead.clear()
	hud.chart.bearing.hunt.clear()
	show()
	arrive(0)
	transit.finish()
	if not gear.arcade.started:
		hud.open("intro")

func leave():
	if not visible:
		return
	stop()
	gear.recovered.disconnect(receive)
	gear.trained.disconnect(promote)
	ambience.stop()
	hide()
	g.dock = true
	g.refresh()
	g.choose_bay(0)
	g.refit.begin(g)
	g.persist()
	g.set_music()
	g.front.open(g.Frontend.Page.TITLE)

func receive(part,queued):
	if visible and run.map.area:
		hud.loot.receive(part,queued)
		ambience.reward(part)

func promote(part,old_level):
	if visible and run.map.area:
		hud.loot.promotion(part,old_level)

func stop():
	wallet = gear.scrap if gear else 0
	scrap_timer = 0.0
	hud.chart.bearing.cancel_intercept(self)
	helm.stop()
	g.feedback.reset()
	focus = false
	held.clear()
	stick = Vector2.ZERO
	aim_stick = Vector2.ZERO
	trigger = false
	recall = 0
	waypoint = null
	run.path.clear()

func pause():
	stop()
	if hud.panel=="":
		hud.open("pause")

func score(id):
	track = id
	g.music.cue(id,0 if g.muted or not g.music_on else options.values.music_level*.032)

func arrive(area,p=null):
	View.prepare(self,area)
	if area==Sector.SALT:
		Textures.request([brine.Art.Hive.Swarm])
	brine.arrive()
	hud.loot.clear()
	hud.flagship.reset()
	hud.wing_obscured = 0.0
	camera.clear()
	stop()
	var first = not gear.arcade.seen(area)
	transit.begin(run.map.area,area)
	hero.trail.clear()
	run.arrive(g,area,p)
	crew.contract(self)
	crew.opening = null
	hud.chart.reset()
	scan(true)
	hud.open("")
	score(Sector.MUSIC[area])
	ambience.enter(area)
	radio.arrive(self,first,lantern.arrive(self))
	crew.story.land(self)
	run.map.check_descent()
	run.convoy.deploy(run)
	g.persist()
	sync()

func scan(refresh_all=false):
	scan_interval = .1
	var gates = run.record.gates
	var fresh = gates.scan(run.map,run.pos,gear)
	if not fresh and not refresh_all:
		return
	for site in run.map.sites:
		if site.kind=="stargate":
			site.locked = gates.requirement(gear,site)!=""
			site.completed = gates.clear(gear,site)
	if fresh:
		var dest = fresh[0]
		ambience.discovery(dest.pos.x+offset().x)
		run.tell("Stargate found    /    "+dest.title+("    /    Locked" if dest.locked else "    /    Approach to inspect"))
		if not refresh_all:
			g.persist()

func jump(area):
	if run.map.area!=0 or area not in range(1,Sector.NAMES.size()) or not gear.arcade.unlocked(area):
		return false
	if area==Sector.ASH and anchor.get("area")!=area:
		return false
	if area!=1 and not gear.arcade.seen(area):
		return false
	var p = anchor.pos if anchor.get("area")==area else null
	anchor.clear()
	g.sfx("dash")
	arrive(area,p)
	return true

func reveal_lift():
	if run.map.check_lift():
		ambience.discovery(Sector.Ash.LIFT.x+offset().x)
		run.tell("Freight lift found    /    Black Foundry    /    South hold")
		radio.freight_tag = true

func interact(s):
	if not s or run.pos.distance_to(s.pos)>Sector.RADIUS or not run.map.clear_ray(run.pos,s.pos):
		return
	stop()
	match s.kind:
		"stargate":
			g.trip.inspect(s)
		"service":
			hud.open(SERVICES[s.to])
		"cache":
			# An inspected gallery locker takes priority over random loot.
			var foundry_box = run.map.area==Sector.ASH and not run.record.taken.has(s.id)
			if foundry_box:
				hud.loot.clear()
			run.supply(g,s)
			if foundry_box:
				run.tell("Storm chip fitted to salvage    /    +21 scrap and repairs")
			reveal_lift()
		"witness":
			if run.rescue(g,s):
				reveal_lift()
				hud.open("witness")
		_:
			if not run.record.unlocked(s.to):
				run.tell("Recover both freighter logs" if s.to==4 else "Defeat Marshal Pell first")
				g.sfx("alarm")
				return
			var dest = s.to
			var from = run.map.area
			var point = null
			if from==Sector.ASH and dest==Sector.CINDER:
				point = Sector.Ash.LIFT+Vector2(0,162)
			elif from in [2,3,4,5,Sector.SALT] and dest<from and dest>0:
				var prior = Sector.new()
				prior.build(dest,run.record)
				for location in prior.sites:
					if location.to==from:
						point = location.pos+Vector2.DOWN*116
			g.sfx("dash")
			arrive(dest,point)

func offset():
	return CENTER if run.map.area==0 else CENTER-run.pos+camera.shift

func aim_point(p):
	return p-offset()

func point(p):
	if run.map.area==Sector.PORT and View.Port.focus(self,p):
		hud.open("crew")
		var fallen = View.Port.memorial(self,p)
		if fallen>=0:
			hud.selected = fallen
		return false
	for site in run.map.sites:
		if View.hit_site(self,site,p):
			if run.map.area==0:
				hud.open(SERVICES[site.to])
			elif run.pos.distance_to(site.pos)<=Sector.RADIUS:
				hud.chart.bearing.cancel_intercept(self)
				run.path.clear()
				waypoint = null
				helm.begin(self,site)
			else:
				navigate(site.pos,site)
				return true
			return false
	var dest = aim_point(p)
	# Starting a detour can point the ship backwards while we are still
	# distinguishing a press from a hold. Delay only obstructed clicks.
	if run.map.area and (not run.map.passable(dest,21) or not run.map.clear_ray(run.pos,dest,21)):
		hud.chart.bearing.cancel_intercept(self)
		run.path.clear()
		waypoint = null
		helm.begin(self)
		if helm.pressed:
			helm.detour = dest
		return false
	navigate(dest)
	return true

func navigate(p,site=null):
	hud.chart.bearing.cancel_intercept(self)
	helm.stop()
	run.path = run.map.route(run.pos,p)
	waypoint = site if run.path else null
	if not run.path:
		run.tell("Bridge sealed    /    Find the key" if run.map.seal and p.x>1200 else "No flight path")

func direction():
	var motion = Vector2.ZERO
	for key in held:
		match key:
			KEY_A,KEY_LEFT: motion.x -= 1
			KEY_D,KEY_RIGHT: motion.x += 1
			KEY_W,KEY_UP: motion.y -= 1
			KEY_S,KEY_DOWN: motion.y += 1
	if motion!=Vector2.ZERO:
		return motion.limit_length()
	return helm.command if helm.steering else tilt(stick)

func tilt(value):
	var dead = .10+.025*options.values.stick_deadzone
	return value.normalized()*clampf((value.length()-dead)/(1.0-dead),0,1)

func device(id=-1):
	var pad = id>=0
	if pad!=controller or (pad and id!=g.controls.device):
		helm.stop()
		g.feedback.reset()
		stick = Vector2.ZERO
		aim_stick = Vector2.ZERO
		trigger = false
		focus = false
		held.clear()
	controller = pad
	g.controls.pad = pad
	if pad:
		g.controls.device = id

func power():
	if not run.map.area or hud.panel!="" or run.special.kind<0:
		return
	if run.special.activate(run,g):
		if run.special.active==1:
			crew.opening = null
		g.feedback.play(g,"nova")
	elif run.safe_entry:
		run.tell("Leave the landing zone to use this power")

# A trigger can also change tools inside Ship. Require a release when
# crossing a menu boundary so closing Ship never spends a ready power.
func observe_power(ev):
	if ev.axis!=JOY_AXIS_TRIGGER_LEFT:
		return false
	if ev.axis_value<.28:
		special_held.erase(ev.device)
	elif ev.axis_value>.65 and not special_held.has(ev.device):
		special_held[ev.device] = true
		return true
	return false

func analog(ev):
	if ev.axis==JOY_AXIS_TRIGGER_LEFT:
		if observe_power(ev) and hud.panel=="":
			device(ev.device)
			power()
		return
	if hud.panel!="" or ev.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y,JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y,JOY_AXIS_TRIGGER_RIGHT]:
		return
	if (not controller or ev.device!=g.controls.device) and absf(ev.axis_value)<.4:
		return
	device(ev.device)
	match ev.axis:
		JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y:
			stick[ev.axis] = ev.axis_value
		JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y:
			aim_stick[ev.axis-JOY_AXIS_RIGHT_X] = ev.axis_value
			focus = run.map.area!=0 and not tilt(aim_stick).is_zero_approx()
		JOY_AXIS_TRIGGER_RIGHT:
			if ev.axis_value>.55 or ev.axis_value<.3:
				trigger = ev.axis_value>.55

func aim_at():
	if not focus:
		return Vector2.ZERO
	if not controller:
		return mouse-run.pos-offset()
	# A circular stick reaches the full width of a widescreen playfield.
	# Aiming at an intact fixture gives a little leeway at full extension.
	var v = tilt(aim_stick)
	if v.is_zero_approx():
		return Vector2.ZERO
	var axis = v.normalized()
	var reach = 1.0/maxf(absf(axis.x)/658.0,absf(axis.y)/313.0)
	var cursor = axis*lerpf(49.0,reach,v.length())
	var intent = cursor
	var best = INF
	for part in run.scenery:
		if part.hp<=0:
			continue
		var relative = part.pos-run.pos
		var gap = relative.distance_to(intent)
		if gap<best and gap<part.radius+28 and run.map.clear_ray(run.pos,part.pos):
			best = gap
			cursor = relative
	mouse = CENTER+camera.shift+cursor
	return cursor

func handle(ev):
	if g.ship_ui.visible:
		g.ship_ui.handle(ev)
		return
	if ev is InputEventJoypadMotion:
		analog(ev)
		return
	if ev is InputEventMouseMotion:
		if controller and ev.relative.length_squared()<=2:
			return
		device()
		mouse = ev.position
		if helm.pressed:
			helm.update(self,0)
		if hud.panel=="map" and ev.relative.length_squared()>0:
			hud.chart.hover(mouse)
		return
	if ev is InputEventMouseButton:
		if ev.pressed:
			device()
		elif controller:
			return
		mouse = ev.position
		if ev.button_index==MOUSE_BUTTON_RIGHT:
			if ev.pressed and hud.panel=="map":
				hud.chart.right_click(hud,mouse)
				return
			focus = ev.pressed and hud.panel==""
		if ev.button_index==MOUSE_BUTTON_LEFT:
			if not ev.pressed:
				helm.release(self)
				return
			helm.stop()
			if not hud.click(mouse) and point(mouse):
				helm.begin(self)
		return
	var code = 0
	if ev is InputEventJoypadButton:
		if not ev.pressed and (not controller or ev.device!=g.controls.device):
			return
		device(ev.device)
		code = {JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,
			JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,
			JOY_BUTTON_START:KEY_ESCAPE,JOY_BUTTON_X:KEY_Q,JOY_BUTTON_Y:KEY_I,JOY_BUTTON_BACK:KEY_TAB,
			JOY_BUTTON_LEFT_STICK:KEY_C,JOY_BUTTON_RIGHT_STICK:KEY_O,
			JOY_BUTTON_LEFT_SHOULDER:KEY_T,JOY_BUTTON_RIGHT_SHOULDER:KEY_SHIFT}.get(ev.button_index,0)
	elif ev is InputEventKey and not ev.echo:
		if ev.pressed:
			device()
		elif controller:
			return
		code = ev.keycode
	else:
		return
	if not ev.pressed:
		held.erase(code)
		return
	if code in [KEY_F11,KEY_B,KEY_M]:
		var setting = {KEY_F11:"fullscreen",KEY_B:"music",KEY_M:"sound"}[code]
		g.set_option(setting,not options.values[setting])
		score(track)
		return
	if code==KEY_F and hud.panel=="":
		g.set_option("auto_fire",not options.values.auto_fire)
		run.tell("Automatic fire on" if options.values.auto_fire else "Automatic fire off    /    Hold Space or right mouse to shoot")
		return
	if hud.panel!="":
		hud.key(code)
		return
	held[code] = true
	if code in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT]:
		helm.stop()
	if run.map.area==0 and code in SHORTCUTS:
		hud.open(SERVICES[SHORTCUTS.find(code)])
		return
	match code:
		KEY_ESCAPE: pause()
		KEY_TAB,KEY_F1: hud.open("map")
		KEY_I,KEY_O: hud.inventory()
		KEY_C: run.toggle_guard(g)
		KEY_R: power()
		KEY_E,KEY_ENTER,KEY_KP_ENTER:
			var site = run.map.closest(run.pos)
			if site:
				interact(site)
			elif run.map.area==0:
				hud.open("jumps")
		KEY_Q:
			if run.charge<=0 and run.map.area:
				g.feedback.play(g,"nova")
				crew.opening = null
			run.pulse(g)
		KEY_SHIFT:
			if run.dash<=0:
				g.feedback.play(g,"dash")
			run.boost(g,direction())
		KEY_T:
			if run.map.area:
				recall = 1.35
			else:
				hud.open("jumps")

# Show one running total beside the wallet. Loot, shots and critical hits
# stay legible when a whole squadron goes down together.
func earnings(dt):
	scrap_timer = maxf(0,scrap_timer-dt)
	if gear.scrap>wallet:
		scrap_gain = gear.scrap-wallet+(scrap_gain if scrap_timer>0 else 0)
		scrap_timer = 1.65
	elif gear.scrap<wallet:
		scrap_timer = 0
	wallet = gear.scrap

func advance(dt):
	if not visible:
		return
	if hud.panel!="":
		if hud.panel=="evidence" and hud.flagship.finale>0:
			hud.flagship.celebrate(self,dt)
		return
	transit.advance(dt)
	hud.loot.advance(self,dt)
	helm.update(self,dt)
	var input = direction()
	if input!=Vector2.ZERO:
		waypoint = null
	var aim = aim_at()
	var health = run.shield+run.hull
	var shield = run.shield
	var flash = run.damage_flash
	var perfect = run.perfect_dash
	var ace = run.pursuit.active
	var pilot = run.record.escort if run.record.enlisted() else -1
	hud.chart.bearing.advance(self,input)
	run.tick(g,dt,input,aim,options.values.auto_fire or focus or held.has(KEY_SPACE) or trigger)
	earnings(dt)
	if run.map.area==Sector.SALT:
		brine.advance(self,dt)
	camera.advance(self,dt,shield,flash,perfect,ace)
	hud.flagship.advance(self,dt)
	if controller and focus:
		mouse = CENTER+camera.shift+aim
	radio.advance(self,dt,pilot)
	if run.map.area==Sector.ASH:
		hud.clear_wire(dt)
	crew.advance(self,dt)
	if run.hull>0:
		radio.call_in(self,lantern.advance(self,dt))
	scan_interval -= dt
	if run.map.area!=0 and scan_interval<=0:
		scan()
	# The last volley can destroy both ships. The log has already been
	# recovered, so read it before the tow back to Breakwater.
	if run.briefing>=0:
		if run.hull<=0:
			anchor.clear()
		hud.open("evidence")
		hud.flagship.victory(self)
	elif run.hull<=0:
		anchor.clear()
		arrive(0)
		hud.open("down")
	elif recall>0:
		recall -= dt
		if health>run.shield+run.hull:
			recall = 0
			run.tell("Recall interrupted by incoming fire")
		elif recall<=0:
			anchor = {"area":run.map.area,"pos":run.pos}
			arrive(0)
			run.tell("Return to your beacon from Waypoints")
	elif waypoint and run.pos.distance_to(waypoint.pos)<65:
		interact(waypoint)
	if run.map.inside():
		var next = 4 if run.enemies.any(func(e):return e.boss and e.engaged) else Sector.MUSIC[run.map.area]
		if track!=next:
			score(next)

func sync():
	clock = g.clock
	hero.clock = clock
	hero.position = run.pos+offset()
	hero.rotation = Vector2.UP.angle_to(run.heading)
	hero.scale = Vector2.ONE*transit.scale_for(self)
	hero.power = 2.2 if run.blink>0 else 1.2 if run.speed!=Vector2.ZERO else .43
	hero.queue_redraw()
	hud.queue_redraw()
	queue_redraw()

func _draw():
	if gear:
		View.paint(self)
		transit.paint(self)
