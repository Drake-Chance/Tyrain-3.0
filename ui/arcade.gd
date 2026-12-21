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
var hero = preload("res://ui/arcade_ship.gd").new()
var held = {}
var stick = Vector2.ZERO
var focus = false
var mouse = Vector2.ZERO
var track = -1
var anchor = {}
var waypoint
var recall = 0.0
var controller = false
var scan_interval = 0.0

func _ready():
	g = get_parent()
	init_art()
	options = g.options
	hero.options = options
	add_child(hero)
	add_child(hud)

func start():
	g.front.hide()
	g.release_controls()
	gear = g.gear
	hero.gear = gear
	controller = g.controls.pad
	anchor.clear()
	show()
	arrive(0)
	if not gear.arcade.started:
		hud.open("intro")

func leave():
	if not visible:
		return
	stop()
	hide()
	g.dock = true
	g.refresh()
	g.choose_bay(0)
	g.refit.begin(g)
	g.persist()
	g.set_music()
	g.front.open(g.Frontend.Page.TITLE)

func stop():
	focus = false
	held.clear()
	stick = Vector2.ZERO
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
	stop()
	run.arrive(g,area,p)
	scan(true)
	hud.open("")
	score(Sector.MUSIC[area])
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
		g.sfx("secret",dest.pos.x+offset().x)
		run.tell("Stargate found    /    "+dest.title+("    /    Locked" if dest.locked else "    /    Approach to inspect"))
		if not refresh_all:
			g.persist()

func jump(area):
	if run.map.area!=0 or area not in range(1,Sector.NAMES.size()) or not gear.arcade.unlocked(area):
		return false
	if area!=1 and not gear.arcade.seen(area):
		return false
	var p = anchor.pos if anchor.get("area")==area else null
	anchor.clear()
	g.sfx("dash")
	arrive(area,p)
	return true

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
			run.supply(g,s)
		"witness":
			if run.rescue(g,s):
				hud.open("witness")
		_:
			if not run.record.unlocked(s.to):
				run.tell("Recover both freighter logs" if s.to==4 else "Defeat Marshal Pell first")
				g.sfx("alarm")
				return
			var dest = s.to
			var from = run.map.area
			var point = null
			if from in [2,3,4,5] and dest<from and dest>0:
				var prior = Sector.new()
				prior.build(dest,run.record)
				for location in prior.sites:
					if location.to==from:
						point = location.pos+Vector2.DOWN*116
			g.sfx("dash")
			arrive(dest,point)

func offset():
	return CENTER if run.map.area==0 else CENTER-run.pos

func aim_point(p):
	return p-offset()

func point(p):
	for site in run.map.sites:
		if View.site_rect(self,site).has_point(p) or p.distance_to(site.pos+offset())<(76 if site.kind=="stargate" else 52):
			if run.map.area==0:
				hud.open(SERVICES[site.to])
			elif run.pos.distance_to(site.pos)<=Sector.RADIUS:
				interact(site)
			else:
				navigate(site.pos,site)
			return
	navigate(aim_point(p))

func navigate(p,site=null):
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
	return motion.limit_length() if motion!=Vector2.ZERO else stick

func handle(ev):
	if ev is InputEventJoypadMotion:
		if ev.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y] and hud.panel=="":
			stick[ev.axis] = ev.axis_value if absf(ev.axis_value)>.22 else 0.0
			if stick!=Vector2.ZERO:
				controller = true
		return
	if ev is InputEventMouseMotion:
		mouse = ev.position
		return
	if ev is InputEventMouseButton:
		mouse = ev.position
		if ev.button_index==MOUSE_BUTTON_RIGHT:
			focus = ev.pressed and hud.panel==""
		if ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT:
			controller = false
			if not hud.click(mouse):
				point(mouse)
		return
	var code = 0
	if ev is InputEventJoypadButton:
		controller = true
		code = {JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,
			JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,
			JOY_BUTTON_START:KEY_ESCAPE,JOY_BUTTON_X:KEY_Q,JOY_BUTTON_Y:KEY_I,JOY_BUTTON_BACK:KEY_TAB,
			JOY_BUTTON_LEFT_STICK:KEY_C,JOY_BUTTON_RIGHT_STICK:KEY_O,
			JOY_BUTTON_LEFT_SHOULDER:KEY_T,JOY_BUTTON_RIGHT_SHOULDER:KEY_SHIFT}.get(ev.button_index,0)
		if hud.panel=="stash" and ev.button_index==JOY_BUTTON_RIGHT_SHOULDER:
			code = KEY_X
	elif ev is InputEventKey and not ev.echo:
		controller = false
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
	if hud.panel!="":
		hud.key(code)
		return
	held[code] = true
	if run.map.area==0 and code in SHORTCUTS:
		hud.open(SERVICES[SHORTCUTS.find(code)])
		return
	match code:
		KEY_ESCAPE: pause()
		KEY_TAB,KEY_F1: hud.open("map")
		KEY_I: hud.open("stash")
		KEY_O:
			if run.map.area==0:
				g.trip.outfit()
			else:
				hud.open("stash")
		KEY_C: run.toggle_guard(g)
		KEY_E,KEY_ENTER,KEY_KP_ENTER:
			var site = run.map.closest(run.pos)
			if site:
				interact(site)
			elif run.map.area==0:
				hud.open("jumps")
		KEY_Q: run.pulse(g)
		KEY_SHIFT: run.boost(g,direction())
		KEY_T:
			if run.map.area:
				recall = 1.35
			else:
				hud.open("jumps")

func advance(dt):
	if hud.panel!="" or not visible:
		return
	var input = direction()
	if input!=Vector2.ZERO:
		waypoint = null
	var aim = mouse-run.pos-offset() if focus else Vector2.ZERO
	var health = run.shield+run.hull
	run.tick(g,dt,input,aim,options.values.auto_fire or focus or held.has(KEY_SPACE) or controller)
	scan_interval -= dt
	if run.map.area!=0 and scan_interval<=0:
		scan()
	if run.hull<=0:
		anchor.clear()
		arrive(0)
		hud.open("down")
	elif run.briefing>=0:
		hud.open("evidence")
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
	hero.power = 2.2 if run.blink>0 else 1.2 if run.speed!=Vector2.ZERO else .43
	hero.queue_redraw()
	hud.queue_redraw()
	queue_redraw()

func _draw():
	if gear:
		View.paint(self)
