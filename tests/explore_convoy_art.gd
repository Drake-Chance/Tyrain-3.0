extends SceneTree

const Art = preload("res://ui/convoy_art.gd")
const Craft = preload("res://ui/convoy_craft.gd")
const Signals = preload("res://ui/convoy_signals.gd")
const Canvas = preload("res://ui/canvas.gd")
const View = preload("res://ui/arcade_view.gd")
const Battle = preload("res://world/rogue_battle.gd")
const Sector = preload("res://world/rogue_map.gd")
const Gear = preload("res://gear.gd")
const Route = Craft.Route

var difficulty = 1
var gear = Gear.new()
var run = Battle.new()
var radio = {"left":0.0,"LINK":Rect2(24,580,462,98)}
var checks = 0
var failures = 0
var samples = 0

func offset():
	return Vector2.ZERO

func check(result,label):
	checks += 1
	if not result:
		failures += 1
		if failures<=6:
			push_error(label)

func fits(route):
	var words = Craft.status(route)
	var size = Canvas.SECTION_FONT.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,15)
	check(size.x<Art.PLATE.x-44,"Convoy prompt clipped: "+words)

func rear_opening(e):
	var bounds = run.map.bounds
	var region = Signals.sector(bounds,e)
	check(not Geometry2D.triangulate_polygon(region).is_empty(),"Unfillable rear cone at "+str(e.pos))
	for angle in [-1.14,-1.12,-.55,-.14,0,.22,.7,1.12,1.14]:
		var ray = -e.aim.rotated(angle)
		for r in [47,49,135,238,348,423,427]:
			var p = e.pos+ray*r
			if not bounds.grow(-1).has_point(p):
				continue
			var lit = Geometry2D.is_point_in_polygon(p,region)
			samples += 1
			if lit!=Route.in_cone(p,e):
				check(false,"Rear cone differs from damage test at %s near %s"%[p,e.pos])
				return
	check(true,"All sampled points match the open drive arc")

func wake(route):
	route.prime(run)
	var h = route.wake
	var points = Signals.wake_shape(h)
	for corner in points:
		check(run.map.bounds.grow(.1).has_point(corner),"Wake corner outside the patrol space")
	for fraction in [-.01,.03,.5,.94,1.01]:
		var center = h.pos.lerp(h.end,fraction)
		for offset in [-1.01,-.99,0,.99,1.01]:
			var p = center+h.axis.orthogonal()*offset*h.radius
			var expected = fraction>=0 and fraction<=1 and absf(offset)<1
			samples += 1
			if Geometry2D.is_point_in_polygon(p,points)!=expected:
				check(false,"Wake side or end cap misses at "+str(p))
				return
	check(true,"Wake matches the locked strip")
	route.wake = null

func labels():
	for boarded in [false,true]:
		for pan in [Vector2(-53,-40),Vector2(53,40)]:
			var hero = Vector2(720,454)+pan
			var pilot = Rect2(hero-Vector2(56,58),Vector2(112,116))
			for i in 48:
				var axis = Vector2.from_angle(i*TAU/48.0)
				var collision = ""
				for distance in [60,101,193,340,455,623]:
					var p = hero-axis.rotated(.86)*distance
					if not Art.PLAYFIELD.has_point(p):
						continue
					var rect = Art.plate(p,hero,axis,true,boarded)
					var clear = Art.PLAYFIELD.encloses(rect) and not rect.intersects(pilot)
					var closest = p.clamp(rect.position,rect.end)
					if not clear or closest.distance_to(p)<(144 if boarded else 76):
						collision = "Convoy plate overlaps hull or pilot at %s near %s"%[p,hero]
						break
				check(collision=="",collision)

func cache(route):
	var e = route.hauler
	e.pos = Vector2(800,420)
	e.aim = Vector2.RIGHT
	run.pos = Vector2(400,420)
	var site = {"kind":"cache","pos":Vector2(1020,349)}
	check(not View.site_rect(self,site).has_area(),"Cache covers convoy name")
	site.pos = Vector2(777,349)
	check(not View.site_rect(self,site).has_area(),"Cache covers cargo bay")
	site.pos = Vector2(240,545)
	radio.left = 1.0
	check(not View.site_rect(self,site).has_area(),"Cache clips through convoy broadcast")
	radio.left = 0.0
	check(View.site_rect(self,site).has_area(),"Cache label missing after convoy passes")
	route.claimed = true
	site.pos = Vector2(1020,349)
	check(View.site_rect(self,site).has_area(),"Cache label hidden by claimed convoy")

func patrol(zone):
	run.arrive(self,zone)
	var route = run.convoy
	var e = route.hauler
	fits(route)
	route.engage(run)
	for i in 32:
		route.travel = i*route.lap/32.0
		var pose = route.sample(route.travel)
		e.pos = pose[0]
		e.aim = pose[1]
		rear_opening(e)
		if route.hard:
			wake(route)
	route.exposed = true
	for index in 2:
		fits(route)
		var socket = Craft.socket(e.pos,e.aim,index)
		route.damage(run,route.drive_hp)
		var burst = run.sparks.back()
		check(burst.kind=="drive" and burst.pos.is_equal_approx(socket),"Drive explosion misses engine")
	route.distance = route.tether
	route.progress = .61
	fits(route)
	route.distance += 15
	fits(route)
	cache(route)

func _initialize():
	gear.initial(false)
	gear.arcade.enter(gear)
	gear.arcade.lantern.open(Sector.DRIFT)
	for path in Art.PATHS:
		check(ResourceLoader.exists(path),"Missing convoy sprite "+path)
	run.arrive(self,Sector.PORT)
	patrol(Sector.DRIFT)
	patrol(Sector.REACH)
	labels()
	print("Convoy art: %d checks, %d sampled points, %d failures"%[checks,samples,failures])
	quit(1 if failures else 0)
