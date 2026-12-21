extends SceneTree

# The survey is shared with the tactical map, ambient mixer and GPU.
# Exercise the actual raster and bridge geometry without loading a save.
const Sea = preload("res://ui/salt_sea.gd")
const View = preload("res://ui/arcade_view.gd")
const Works = preload("res://ui/salt_works.gd")
const Record = preload("res://world/rogue.gd")
const Coast = Sea.Coast
const Tide = Sea.Tide

var run = {"record":Record.new(),"pos":Vector2.ZERO}
var drift = Vector2.ZERO
var checks = 0
var failures = 0

func offset():
	return drift

func check(ok,label):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func depth_chart():
	var grid = Sea.GRID
	var image = Sea.depth()
	var step = Tide.BOUNDS.size/Vector2(grid)
	check(image.get_size()==grid,"Depth field has the dimensions expected by the renderer")
	check(image.get_format()==Image.FORMAT_R8,"Depth uses a single byte per texel")
	var samples = 0
	var errors = 0
	for y in grid.y:
		for x in range(y%7,grid.x,7):
			var center = Tide.BOUNDS.position+(Vector2(x,y)+Vector2(.5,.5))*step
			var above = image.get_pixel(x,y).r>.5
			if above!=Coast.land(center):
				errors += 1
			samples += 1
	check(errors==0,"Rendered and audible coast disagree at %d/%d samples"%[errors,samples])
	for p in Tide.SITES+Tide.CACHES+[Tide.EXIT,Tide.NEST]:
		var cell = Vector2i((p-Tide.BOUNDS.position)/step)
		check(Coast.land(p) and image.get_pixelv(cell).r>.5,"Missing island below "+str(p))
	check(not Coast.land(Tide.DREDGE),"Dredge is afloat")
	check(not Coast.land(Vector2(-2872,0)),"Suspension bridge crosses the strait")
	for i in 24:
		var p = Tide.DREDGE+Vector2.from_angle(TAU*i/24.0)*455
		var cell = Vector2i((p-Tide.BOUNDS.position)/step)
		check(image.get_pixelv(cell).r<.1,"Deep basin extends beyond the firing envelope at "+str(p))
	print("Coast survey: %d depth samples"%samples)

func infrastructure():
	var works = Works.new()
	works.prepare()
	var roads = Coast.roads()
	check(roads.size()==works.lines.size(),"Every road receives a span")
	var served = {}
	for i in roads.size():
		var path = roads[i]
		var line = works.lines[i]
		var sum = 0.
		for j in path.size():
			var p = path[j]
			if j>0:
				sum += path[j-1].distance_to(p)
			check(line.region.has_point(p),"Bridge was culled at "+str(p))
			check(line.curve.sample_baked(sum).distance_to(p)<1.0,"Freight leaves its lane at "+str(p))
			served[p] = true
		check(absf(sum-line.length)<1.,"Traffic reaches the end of route %d"%i)
	for p in Tide.SITES+Tide.CACHES+[Tide.EXIT]:
		check(served.has(p),"No overland connection to "+str(p))
	check(works.pipes.size()==Tide.SITES.size(),"Each pump has attached battery lines")
	var first = works.apron
	works.prepare()
	check(is_same(first,works.apron) and roads.size()==works.lines.size(),"Return trip reuses baked works")
	var globe = Sea.Descent.hemisphere()
	check(is_same(globe,Sea.Descent.hemisphere()),"Flight and jump preview share a globe")
	for path in Works.ART+View.TideArt.ART+[Sea.GREEN,Sea.ROCK,Sea.Descent.REEF,View.ATLAS]:
		check(ResourceLoader.exists(path),"Missing coastal art "+path)

func approach():
	var site = {"kind":"descent","pos":Tide.DESCENT}
	for relative in [Vector2(240,0),Vector2(30,112),Vector2(0,-298),Vector2(0,299)]:
		run.pos = Tide.DESCENT+relative
		drift = Vector2(720,454)-run.pos
		var label = View.site_rect(self,site)
		check(label.size==Vector2(234,56),"Descent title retains two lines")
		check(not label.grow(44).has_point(run.pos+drift),"Title covers the descending ship")
	var gate = {"kind":"gate","pos":Vector2(0,-740)}
	run.record.escort = 0
	for p in [Vector2(220,32),Vector2(205,90),Vector2(1300,110)]:
		drift = p-gate.pos
		run.pos = Vector2(720,454)-drift
		var plate = View.site_rect(self,gate)
		check(not plate.intersects(Rect2(25,108,235,99)),"Route clips through wing status")
		check(not plate.intersects(Rect2(1152,105,264,134)),"Route clips through radar")

func _initialize():
	depth_chart()
	infrastructure()
	approach()
	print("%d of %d coast checks passed"%[checks-failures,checks])
	quit(int(failures>0))
