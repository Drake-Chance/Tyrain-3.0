extends SceneTree

const Record = preload("res://world/rogue.gd")
const Sector = preload("res://world/rogue_map.gd")
const Fields = preload("res://world/bridge_fields.gd")
const Signals = preload("res://ui/bridge_signals.gd")
const Art = preload("res://ui/bridge_art.gd")
const Craft = preload("res://ui/bridge_craft.gd")
const Masks = preload("res://ui/explore_fx_props.gd")

var checks = 0
var failures = 0
var samples = 0
var masks = Masks.new()
var map = Sector.new()

func check(works,label):
	checks += 1
	if not works:
		failures += 1
		if failures<=5:
			push_error(label)

func build(area):
	masks.reset()
	var record = Record.new()
	record.taken["%d/officer"%area] = true
	map.build(area,record)

func models():
	for area in [Sector.CINDER,Sector.MERCY,Sector.COURT]:
		var tiles = [Vector2i(0,Art.FRAME[area]),Art.PART[area],Art.CORE[area]]
		for tile in tiles:
			var atlas = Art.SHEETS[tile.x]
			check(ResourceLoader.exists(atlas) and atlas in Art.paths(area),"Missing asset "+atlas)
			var extent = Vector2(1536,1024)
			var crop = Art.source(tile,extent)
			check(Rect2(Vector2.ZERO,extent).encloses(crop) and crop.has_area(),"Invalid flagship atlas cell")
	for metal in [Art.Metal.press(),Art.Metal.diadem()]:
		check(metal.get_surface_count()==1 and metal.get_aabb().size.x>125,"Armor mesh geometry")

func sample(h,local,lit):
	var p = h.pos+local
	if not map.passable(p):
		return
	var collision = Fields.touches({"pos":p,"map":map},h)
	samples += 1
	check(collision==lit,"%s at %s, visual=%s collision=%s"%[h.kind,p,lit,collision])

func lane(h):
	var shape = Signals.strip(h)
	var walls = Signals.sight(masks,map,h.pos,Fields.REACH+20)
	var clipped = Geometry2D.intersect_polygons(shape,walls)
	for side in [-1,1]:
		for offset in [0,14,h.radius-1,h.radius+1]:
			for distance in [85,99,101,123,161,200,319,412,533,697]:
				var local = h.axis*distance+h.axis.orthogonal()*offset*side
				var lit = clipped.any(func(region): return Geometry2D.is_point_in_polygon(local,region))
				sample(h,local,lit)

func projectors():
	# Sweep the bridge, the open hatch and the safe eye. The 99 px
	# sample is beside the round opening where it meets each flat rail.
	for area in [Sector.CINDER,Sector.MERCY,Sector.COURT]:
		build(area)
		var point = Vector2(1593,0)
		var boss = {"pos":point,"aim":Vector2.LEFT,"enraged":true,"phase":1,"duration":.91,"power":44}
		var run = {"map":map,"pos":point+Vector2(-316,30),"record":{"cycle":0}}
		var scene = {"boss":boss,"fields":[]}
		match area:
			Sector.CINDER: Fields.press(run,scene)
			Sector.MERCY: Fields.scalpel(run,scene)
			Sector.COURT: Fields.sweep(run,scene)
		for h in scene.fields:
			lane(h)
			if h.kind=="sweep":
				for i in 16:
					h.axis = h.first.rotated(h.turn*i/15.0)
					h.end = Fields.tip(map,h)
					lane(h)

func imprints():
	build(Sector.COURT)
	for kind in ["pool","echo"]:
		var h = Fields.mark(kind,Vector2(1260,121),Vector2.LEFT,82 if kind=="echo" else 103,1,.19,20)
		var shape = Signals.sight(masks,map,h.pos,h.radius)
		for i in 24:
			for radius in [29,57,h.radius-1,h.radius+1]:
				var local = Vector2.from_angle(i*TAU/24)*radius
				sample(h,local,Geometry2D.is_point_in_polygon(local,shape))
	check(masks.fields.size()==2,"Separate masks at one location")

func bars():
	for hero in [Vector2(667,414),Vector2(720,454),Vector2(773,494)]:
		var pilot = Rect2(hero-Vector2(54,55),Vector2(108,110))
		for y in range(160,802,35):
			for x in range(150,1290,70):
				var bar = Craft.meter_pos(Vector2(x,y),hero)
				check(not pilot.intersects(Rect2(bar-Vector2(56,5),Vector2(112,10))),"Local health obscures pilot")

func _initialize():
	models()
	projectors()
	imprints()
	bars()
	print("Flagship art: %d checks including %d hazard samples, %d failures"%[checks,samples,failures])
	quit(1 if failures else 0)
