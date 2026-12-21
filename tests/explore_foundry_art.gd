extends "res://tests/expedition.gd"

const View = preload("res://ui/arcade_view.gd")
const Deck = View.Foundry
const Ash = Sector.Ash
const Steel = Deck.Span.Steel
const Galleries = Deck.Galleries
const Casting = Deck.Casting
const Gates = Deck.Gates
const Lift = View.Lift

func layout():
	var map = run.map
	var gates = Gates.hatches(map)
	check(gates.size()==11,"Three entries per route and two vertical galleries")
	var stage = {}
	for gate in gates:
		var crossing = gate.at
		var v = gate.axis
		var side = v.orthogonal()
		check(not stage.has(crossing),"Distinct lane lights")
		stage[crossing] = true
		check(crossing.x<Ash.CENTER.x,"No ghost doors in the casting bay")
		check(map.clear_ray(crossing-v*84,crossing+v*84,21),"The glowing threshold is open to flight")
		for n in [-1,1]:
			check(map.passable(crossing+side*n*(gate.gap-1)),"Every last pixel inside the opening is clear")
			check(not map.passable(crossing+side*n*(gate.gap+1)),"Lights touch a real bulkhead")
	var borders = Gates.border(map.bounds)
	check(borders.size()==4,"All four outer bulkheads")
	for b in borders:
		var aim = map.bounds.get_center().direction_to(b.get_center())
		check(not map.bounds.intersects(b),"Outer walls do not encroach on the flight corridor")
		check(map.passable(b.get_center()-aim*28),"Far side of the edge stripe is playable")
		for offset in [Vector2(720,454),-b.position,Vector2(1440,846)-b.end]:
			var rect = Rect2(b.position+offset,b.size)
			var crop = Gates.crop(rect)
			var expected = rect.intersection(Gates.FRAME)
			if expected.has_area():
				check(crop.grow(.1).encloses(expected),"Outer plating covers every visible segment")
			else:
				check(not crop.has_area(),"Hidden edge culls completely")
	for wall in map.walls:
		var rect = Rect2(wall.position+Vector2(442.67,765.82),wall.size)
		var cropped = Gates.crop(rect)
		if cropped.has_area():
			check(rect.grow(.01).encloses(cropped),"A fractional camera offset never extends a plate into an open hatch")
			check(cropped.grow(.01).encloses(rect.intersection(Gates.FRAME)),"Partial walls retain every visible plate")
	for plume in run.forge.plumes:
		var x = plume.pos.x
		check(x>Deck.Span.WEST and x<Deck.Span.WEST+Deck.Span.PITCH*Deck.Span.SECTIONS,"Nozzle bed crosses the service span")
		for p in [plume.a,plume.b]:
			var out = Vector2(0,signf(p.y))
			check(map.passable(p-out) and not map.passable(p+out),"Physical vent ends at the bulkhead")

func machinery():
	var art = Deck.ART
	for asset in art+View.FoundryArt.ART:
		check(ResourceLoader.exists(asset),"Missing foundry artwork "+asset)
	for region in [Steel.BRACE,Steel.KILN]:
		check(Rect2(Vector2.ZERO,Steel.ROCK_SIZE).encloses(region),"Smelter crop inside its atlas")
	for region in [Steel.SILL,Steel.TREAD,Steel.GRILL]:
		check(Rect2(Vector2.ZERO,Steel.DECK_SIZE).encloses(region),"Lifting plate inside deck atlas")
	var blade = Steel.disc(113)
	check(blade.get_surface_count()==1 and blade.surface_get_array_len(0)==57,"Cooling fan and hub are intact")
	var ring = Casting.race(Casting.EDGE-Casting.BAND-23,54,32,true)
	check(ring.get_surface_count()==1 and ring.surface_get_array_len(0)==384,"All 32 trusses form a complete race")
	var cycle = Galleries.CAR_COUNT*Galleries.CAR_PITCH
	for tick_at in [0.,2.4,38.07,208.]:
		for i in Galleries.CAR_COUNT:
			var p = Galleries.cart_x(i,tick_at)
			var next = Galleries.cart_x((i+1)%Galleries.CAR_COUNT,tick_at)
			check(is_equal_approx(fposmod(next-p,cycle),Galleries.CAR_PITCH),"Ore trays keep their spacing across the seam")
		check(is_equal_approx(Galleries.cart_x(0,tick_at),Galleries.cart_x(0,tick_at+cycle/Galleries.SPEED)),"The conveyor returns smoothly")

func press_release(p):
	click(p)
	var event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = p
	event.pressed = false
	game._input(event)

func use_lift(site):
	mode.transit.finish()
	check(Lift.handles(mode,site),"Both lift signs use the same physical model")
	var call = mode.radio.left
	mode.radio.left = 3
	for at in [Vector2(650,130),Vector2(770,750),Vector2(390,493),Vector2(1170,180),Vector2(716,334),Vector2(716,568)]:
		var label = Lift.site_rect(mode,at)
		check(label.position.y>=90 and label.end.y<=798,"Lift label moves away from the status bars")
		check(not label.grow(46).has_point(run.pos+mode.offset()),"Lift label yields to the player's hull")
		check(not label.intersects(mode.radio.LINK),"Lift label clears the radio")
	mode.radio.left = call
	run.pos = site.pos+Vector2(86,0)
	mode.sync()
	var p = site.pos+mode.offset()
	var plate = View.site_rect(mode,site)
	check(plate.size==Lift.BOX and not plate.has_point(p),"Service label separate from elevator cage")
	check(not plate.grow(42).has_point(run.pos+mode.offset()),"Label clear of nearby pilot")
	for inside in [Vector2(-64,-61),Vector2(65,62),Vector2(61,-48),Vector2(0,63)]:
		check(View.hit_site(mode,site,p+inside),"Click reaches the lift across its entire metal platform")
	for outside in [Vector2(65,-62),Vector2(-65,62),Vector2(0,68),Vector2(73,0)]:
		check(not View.hit_site(mode,site,p+outside),"Cage bevels and nearby flight space remain clear")
	press_release(plate.get_center())

func test():
	seed(769)
	path = "user://foundry-art-%d.json"%Time.get_ticks_usec()
	boot()
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	run.record.taken[Ash.WITNESS] = true
	mode.arrive(Sector.CINDER)
	var down = run.map.sites.filter(func(site):return site.id==Ash.LIFT_ID)[0]
	use_lift(down)
	check(run.map.area==Ash.ZONE,"Physical click on the discovery label descends")
	var up = run.map.sites.filter(func(site):return site.id=="7/exit")[0]
	var rect = View.site_rect(mode,up)
	check(not rect.intersects(mode.radio.LINK),"Return plate clears the arrival radio")
	check(rect.end.y<Ash.EXIT.y+mode.offset().y,"Foundry label prefers the upper side")
	layout()
	machinery()
	use_lift(up)
	check(run.map.area==Sector.CINDER and run.map.lift,"Click on the return label goes back to the same hold")
	mode.transit.finish()
	run.pos = Ash.LIFT+Vector2(87,0)
	mode.sync()
	press_release(Ash.LIFT+mode.offset()+Vector2(-62,-56))
	check(run.map.area==Ash.ZONE,"A second boarding can start at the corner of the platform")
	check(not run.record.taken.has(Ash.RECORDING),"Neither the artwork nor the return grants progress")
	game.free()
	DirAccess.remove_absolute(path)
	print("%d of %d Black Foundry art checks passed"%[checks-failures,checks])
	quit(int(failures>0))
