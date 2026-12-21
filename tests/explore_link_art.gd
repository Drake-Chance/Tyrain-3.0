extends SceneTree

const Art = preload("res://ui/explore_fx_links.gd")
const Combat = preload("res://ui/explore_fx_combat.gd")
const SignalArt = Art.Signals
const Field = Art.Field
const Rules = Art.Rules
const Gear = preload("res://gear.gd")
const Sector = preload("res://world/rogue_map.gd")
const Battle = preload("res://world/rogue_battle.gd")
var checks = 0
var failures = 0

class Surface extends "res://art.gd":
	const View = preload("res://ui/arcade_view.gd")
	var options = {"values":{"low_flash":false,"reduced_motion":false}}
	var radio = {"left":0.}
	var focus = false
	var mouse = Vector2.ZERO
	var run
	var frames = 0
	var shards = 0

	func offset():
		return Vector2(720,454)-run.pos

	func ammo_color(_shot):
		return Color.WHITE

	func round_art(shot,_reduced,_quiet):
		shards += int(shot.fx=="needle")

	func _ready():
		init_art()

	func _draw():
		var d = offset()
		Art.floor_pass(self,d)
		Art.paint(self,d)
		shards = 0
		Combat.rounds(self,d)
		frames += 1

func _initialize():
	test.call_deferred()

func check(ok,message):
	checks += 1
	if not ok:
		failures += 1
		if failures<=5:
			push_error(message)

func battle(pair):
	var run = Battle.new()
	run.gear = Gear.new()
	run.gear.initial(false)
	for i in 2:
		run.gear.equipped[i].level = 4
		run.gear.equipped[i].chip = Rules.PAIRS[pair][i]
	run.record = run.gear.arcade
	run.map.build(Sector.DRIFT,run.record)
	run.hull = 94
	run.shield = 17
	run.refresh()
	for i in 4:
		run.spawn("link-%d"%i,Vector2(250+90*i,-91+34*i),3)
	return run

func hit(run,i):
	var e = run.enemies[0]
	var shot = run.links.arm({"pos":e.pos,"bad":false},i)
	run.links.react(run,null,shot,e,12.)

func labels():
	var hero = Vector2(720,454)
	var obstacles = [SignalArt.WING,SignalArt.COMMS,Rect2(373,87,694,98)]
	var visible = 0
	var tried = 0
	for x in range(55,1400,70):
		for y in range(131,760,50):
			var p = Vector2(x,y)
			for radius in [20,51,78]:
				tried += 1
				var r = SignalArt.label_rect(p,hero,radius,268,obstacles)
				if not r.has_area():
					continue
				visible += 1
				check(SignalArt.PLAY.encloses(r) and not SignalArt.RADAR.intersects(r),"Link stays clear of map and HUD")
				check(not r.grow(58).has_point(hero) and not r.grow(radius).has_point(p),"Caption leaves pilot and weapon target visible")
				check(not obstacles.any(func(area): return area.intersects(r)),"Caption avoids comms and crew")
	check(visible>tried*.94,"Link can be announced near all borders")
	check(SignalArt.effect({"pair":Rules.ARC,"count":0})=="No chain","No nonexistent chain jumps")
	check(SignalArt.effect({"pair":Rules.ARC,"count":1})=="1 jump","Single arc target")
	check(SignalArt.effect({"pair":Rules.TRANSFER,"amount":0.})=="Shield full","Capped shields")
	check(SignalArt.effect({"pair":Rules.TRANSFER,"amount":10.})=="+10 shield","Whole shield gain")
	check(SignalArt.effect({"pair":Rules.TRANSFER,"amount":2.25})=="+2.25 shield","Show the actual shield gain")
	check(SignalArt.effect({"pair":Rules.SURGE,"amount":0.,"offline":true})=="No cell bank","Unavailable reserve")
	check(SignalArt.effect({"pair":Rules.SURGE,"amount":.5,"offline":false})=="+0.5 cell","Half charge")

func footprints():
	var run = battle(Rules.STASIS)
	var clipped = 0
	for area in [Sector.DRIFT,Sector.CINDER,Sector.MERCY,Sector.ASH]:
		run.map.build(area,run.record)
		for center in [Vector2(-1060,-101),Vector2(-1210,-29),Vector2(-1762,235),Vector2(1042,0),
				Vector2(-1920,910),Vector2(1920,-910)]:
			if not run.map.passable(center,24):
				continue
			var art = Field.geometry(run.map,center)
			check(art.rim[0]==art.rim[-1],"Closed Stasis rim")
			check(Field.outlines.size()<=2,"Expired fields do not accumulate")
			run.links.zones = [{"pos":center,"life":1.}]
			for i in 60:
				for r in [81,156,205,217]:
					var offset = Vector2.from_angle((i+.5)*TAU/60.)*r
					var p = center+offset
					if not run.map.bounds.has_point(p):
						continue
					var slows = run.links.speed(run,p)<1
					clipped += int(r<211 and not slows)
					check(Geometry2D.is_point_in_polygon(offset,art.shape)==slows,"Stasis art matches projectile LOS on "+Sector.NAMES[area])
	check(clipped>0,"Samples include active bulkheads")

func sockets():
	var run = battle(Rules.ARC)
	var links = run.links
	var e = run.enemies[0]
	hit(run,1)
	check(SignalArt.primed(links,e) and SignalArt.partner(links,e)==0,"Late missile can prime before a closer gun")
	links.socket[3] = 3
	check(SignalArt.partner(links,e)==-2,"More than one available partner leaves an open slot")
	links.cooldown = .2
	check(not SignalArt.primed(links,e),"No prompt while rearming")
	links.cooldown = 0
	links.enabled = false
	check(not SignalArt.primed(links,e),"No prompt after disarming a pair")
	links.enabled = true
	hit(run,0)
	check(SignalArt.order(links.bursts[0])==[2,0],"First hit appears first in the result")
	check(not SignalArt.primed(links,e),"Completed link consumed the primer")
	links.tick(run,null,2.)
	hit(run,0)
	links.tick(run,null,Rules.WINDOW)
	check(not SignalArt.primed(links,e),"The last socket prompt expires at the contact deadline")

func overlaps(c):
	var run = battle(Rules.FLARE)
	c.run = run
	var e = run.enemies[0]
	e.pos = Vector2(142,-132)
	run.map.site("stargate","Lifeboats",Vector2(120,-85))
	var site = run.map.sites.back()
	var plate = c.View.site_rect(c,site)
	hit(run,1)
	hit(run,0)
	var b = run.links.bursts[0]
	var size = 208
	var first = SignalArt.place(c,c.offset(),b,size)
	check(first.has_area() and not first.intersects(plate),"Link beside a gate leaves the destination name uncluttered")
	run.pos.y -= 163
	var next = SignalArt.place(c,c.offset(),b,size)
	check(next.position-first.position==Vector2(0,163),"Caption stays on the same side as a pilot dashes past")
	run.pos = Vector2.ZERO
	run.map.sites.clear()
	run.enemies.resize(1)
	e.press = 0
	e.radius = 59
	e.pos = Vector2(208,-24)
	b = b.duplicate()
	b.pos = e.pos
	b.radius = e.radius
	var plate_for_press = SignalArt.place(c,c.offset(),b,size)
	check(plate_for_press.has_area() and not plate_for_press.grow(192).has_point(b.pos+c.offset()),"Press sweep arrows remain visible")
	c.mouse = plate_for_press.get_center()
	c.focus = true
	var free = SignalArt.place(c,c.offset(),b,size)
	check(free.has_area() and not free.grow(20).has_point(c.mouse),"Focus reticle can pass a caption")
	c.focus = false

func draw_surface(c):
	var before = c.frames
	c.queue_redraw()
	await process_frame
	await process_frame
	check(c.frames>before,"The real draw pass ran")

func test():
	seed(78)
	labels()
	footprints()
	sockets()
	var surface = Surface.new()
	root.add_child(surface)
	overlaps(surface)
	for n in Rules.PAIRS.size():
		var run = battle(n)
		surface.run = run
		var links = run.links
		var e = run.enemies[0]
		hit(run,0)
		check(SignalArt.partner(links,e)==Rules.PAIRS[n][1],"Prime identifies the other socket")
		await draw_surface(surface)
		hit(run,1)
		check(links.bursts.size()==1 and links.bursts[0].pair==n,"Real reaction for "+Rules.NAMES[n])
		if not links.bursts:
			continue
		if n==Rules.STASIS:
			run.fire(e.pos+Vector2(12,0),Vector2.LEFT,240,2,"tracer",true)
		if n==Rules.ARC:
			var bolt = links.arcs[0]
			var points = Art.arc_points(bolt.start,bolt.end,0.,true)
			check(points[0]==bolt.start and points[-1]==bolt.end,"Arc endpoints at both impacts")
			check(points==Art.arc_points(bolt.start,bolt.end,.17,true),"No jitter with reduced motion")
		for step in [.11,.31,.46]:
			links.tick(run,null,step)
			var state = [links.time,links.bursts,links.arcs,links.zones,run.rounds,run.enemies]
			var original = state.duplicate(true)
			for still in [false,true]:
				surface.options.values.reduced_motion = still
				surface.options.values.low_flash = still
				await draw_surface(surface)
			check(state==original and links.time==state[0],"Animation cannot change combat data or timers")
		if n==Rules.FLARE:
			check(surface.shards==10 and run.rounds[0].fx=="pellet","Only the rendered copy receives the burning needle art")
		links.tick(run,null,3.)
		check(links.expired(e) and not links.breached(e) and not links.bursts and not links.zones,"End of all timed cues")
	surface.free()
	print("%d of %d Explore link art checks passed"%[checks-failures,checks])
	quit(int(failures>0))
