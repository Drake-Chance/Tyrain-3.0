extends RefCounted

const Textures = preload("res://world/textures.gd")
const ART = "res://assets/traffic.png"
const AMMO = ["tracer","flak","shard"]
const SCALE = Vector2(1440.0/941,2560.0/1672)
const CARGO = Color("ffcf50")
const GUARD = Color("ff6864")
const SAFE = Color("b4f65f")
const TITLES = ["River patrol","Fuel convoy","Express freight"]
# Coordinates on the three surface paintings. Paths stop short of the docks
# and overpasses. Each vehicle samples the same curve at a different distance.
const PATHS = [
	[[719,1672],[544,1629],[472,1587],[445,1532],[421,1478],[361,1437],[284,1394],[246,1354],[273,1321],[343,1306],[407,1284],[452,1250],[500,1194],[537,1138],[511,1083],[429,1040],[346,1019],[278,978],[263,946],[308,909],[389,869],[451,817]],
	[[464,711],[478,681],[458,643],[426,603],[449,565],[503,529],[487,496],[407,461],[369,426],[372,388],[393,354],[423,313],[479,268],[495,222],[484,176],[440,135],[409,95],[347,58],[325,-10],[325,-125]],
	[[1030,786],[928,786],[902,778],[893,755],[858,710],[852,664],[824,635],[781,629],[754,608],[747,577],[711,548],[672,524],[606,511],[471,511],[252,511],[188,511],[170,494],[166,461],[113,447],[51,441],[-62,448]],
	[[164,454],[169,486],[192,510],[362,511],[656,511],[705,517],[745,554],[760,603],[787,628],[826,635],[856,661],[860,708],[892,745]],
	[[-175,1296],[3,1295],[108,1287],[194,1274],[277,1249],[337,1218],[410,1168],[483,1112],[556,1074],[636,1047],[728,1033],[810,1035],[936,1056],[1120,1099]],
	[[1120,135],[932,138],[783,146],[654,174],[539,219],[463,253],[362,280],[227,289],[139,276],[54,244],[-10,204],[-172,99]]
]
const SPEED = [67,45,79,79,153,150]
const DELAY = [-.84,13.3,13.31,15.6,6.7,19.85]

var zone = 0
const REWARD = [6,3,2]
var groups = []
var secured = 0

func reset():
	groups.clear()
	secured = 0

func deploy(game):
	if game.vault.active>=0 or game.secret or game.story.active or game.siege.active>=0 or game.hive.active or game.frontier.active>=0 or game.school.active or game.drill.active:
		return
	zone = game.sector
	Textures.request([ART])
	for i in game.field.planes.size():
		var plane = game.field.planes[i]
		var route = 2*zone+(i%2)
		var path = Curve2D.new()
		for pair in PATHS[route]:
			path.add_point(Vector2(pair[0],pair[1]))
		var speed = plane.get("speed",game.field.SPEED)
		var start = -(plane.base+game.field.HEIGHT)/speed+DELAY[route]
		groups.append({"route":route,"path":path,"start":start,"guards":2,"lost":false,"won":false,"called":false})
		for n in 3:
			var cargo = n==1
			var hp = roundi(((123 if cargo else 69)+zone*16)*(1+game.command.rank*.24))
			plane.sites.append({"kind":"truck" if cargo else "escort","convoy":i,"offset":(2-n)*78.0,
				"local":Vector2.ZERO,"pos":Vector2(-1000,-1000),"max":hp,"hp":hp,"objective":false,
				"age":0.0,"flash":0.0,"cd":1.32+n*.55,"radius":35 if cargo else 29,"aim":0.0,"angle":0.0})

func locate(site,plane,clock):
	if site.hp<=0:
		return true
	var group = groups[site.convoy]
	var curve = group.path
	var distance = (clock-group.start)*SPEED[group.route]+site.offset
	if distance<0:
		return false
	if distance>curve.get_baked_length():
		group.lost = not group.won
		return false
	var p = curve.sample_baked(distance,true)
	var tangent = curve.sample_baked(distance+17,true)-curve.sample_baked(distance-17,true)
	if plane.flip:
		p.x = 941-p.x
		tangent.x *= -1
	site.local = p*SCALE
	if plane.y+site.local.y>884 and not group.won:
		group.lost = true
	site.angle = Vector2.UP.angle_to(tangent)
	return true

func tick(game,unit,dt):
	var group = groups[unit.convoy]
	if not group.called and unit.pos.x>0 and unit.pos.x<1440:
		group.called = true
		if game.field.alert<=0:
			game.field.radio(TITLES[zone]+"    /    Hit both red escorts before the gold freighter")
	if unit.kind=="truck" or game.difficulty==0 or unit.pos.y>638:
		return
	unit.cd -= dt
	if unit.cd>.6:
		unit.aim = Vector2.DOWN.angle_to(unit.pos.direction_to(game.pilot))
	if unit.cd<=0:
		for i in range(-1,2):
			var v = Vector2.DOWN.rotated(unit.aim+i*.18)*(269+zone*21)
			game.shoot(unit.pos,v,9+zone*2,true,false,AMMO[zone])
		unit.cd = 2.74
		game.sfx("turret")

func down(game,site):
	var group = groups[site.convoy]
	if site.kind=="escort":
		group.guards -= 1
		return
	if group.guards==0:
		secured += 1
		group.won = true
		game.recover_spores(1)
		game.score += 2750
		game.sfx("up")
		game.popup(site.pos,"+1 SPORE   %d / 4"%secured,SAFE)
		if secured==1 and game.field.alert<=0:
			game.field.radio("One shipment secured    /    Take all four for a living part")
		if secured==4:
			var graft = game.gear.graft(REWARD[zone])
			game.gear.add_xp(graft,320)
			game.recorder.collect(game.gear,graft,game.gear.collect(graft))
			game.loot_count += 1
			game.field.radio("Four intact shipments    /    "+game.gear.title(graft)+" recovered")
		return
	group.lost = true
	game.popup(site.pos,"CARGO BURNED",CARGO)
	# Shooting from the middle out sacrifices the sample for a blast that
	# clears the escorts and damages aircraft directly above the freighter.
	game.explode(site.pos,199,site,true)
	for target in game.field.targets.duplicate():
		if target.get("convoy",-1)==site.convoy and target.kind=="escort":
			game.field.strike(game,target,target.max,game.Logbook.SURFACE)
	for target in game.enemies.duplicate():
		if target.pos.distance_to(site.pos)<240:
			game.strike(target,205,game.Logbook.SURFACE)

const SPRITES = [
	Rect2(171,2,192,503),Rect2(640,7,256,492),Rect2(1182,2,192,504),
	Rect2(171,514,192,502),Rect2(612,516,312,483),Rect2(1142,514,272,502)
]

func draw(game,site,clock):
	var cargo = site.kind=="truck"
	var guards = groups[site.convoy].guards
	var color = (SAFE if guards==0 else CARGO) if cargo else GUARD
	var source = SPRITES[zone if cargo else zone+3]
	var size = source.size*(100.0 if cargo else 79.0)/source.size.y
	var dest = Rect2(-size*.5,size)
	var p = site.pos
	var atlas = Textures.fetch(ART)
	game.draw_set_transform(p+Vector2(5,8),site.angle)
	game.draw_texture_rect_region(atlas,dest,source,Color("010611bd"))
	game.draw_set_transform(p,site.angle)
	var bottom = size.y*.5
	for signum in [-1,1]:
		if zone==0:
			for i in 16:
				var phase = fposmod(clock*1.6+i/16.0,1)
				var wave = Vector2(signum*(11+phase*32+sin(i*2.71)*3),bottom*.42+phase*79)
				game.draw_circle(wave,2+phase*4,Color("a2fff3",.69*(1-phase)))
				game.halo(wave,18,Color("a7f8ff",.38*(1-phase)))
		elif zone==1:
			for i in 5:
				var phase = fposmod(clock*2.6+i/5.0,1)
				game.halo(Vector2(signum*14,bottom+phase*29),13+phase*5,Color("e8af76",.51*(1-phase)))
		else:
			var tail = Vector2(signum*10,bottom-6)
			game.halo(tail,28,Color("f279ff"))
			game.draw_line(tail,tail+Vector2(0,24+sin(clock*24)*4),Color("e591ffaf"),3.0,true)
	game.draw_texture_rect_region(atlas,dest,source,Color(2.3,2.3,2.3) if site.flash>0 and not game.options.values.low_flash else Color.WHITE)
	var width = 31 if cargo else 28
	for d in [-1,1]:
		var tip = Vector2(d*width,0)
		var arrow = PackedVector2Array([tip+Vector2(9*d,-10),tip,tip+Vector2(9*d,10)])
		game.draw_polyline(arrow,game.INK,6,true)
		game.draw_polyline(arrow,color,3,true)
	if cargo:
		for j in 2:
			var mark = Vector2(0,4+j*13)
			game.draw_circle(mark,6,game.INK)
			game.draw_circle(mark,4,GUARD if j<guards else SAFE)
	game.draw_set_transform(Vector2.ZERO)
	if not cargo and site.cd<=.6 and p.y<=638:
		var dir = Vector2.DOWN.rotated(site.aim)
		game.draw_line(p,p+dir*122,Color(GUARD,.8),2,true)
		game.halo(p,28,GUARD)
	if site.hp<site.max:
		game.meter(p.x-29,p.y+size.y*.54,58,float(site.hp)/site.max,color,4)

func hud(game):
	if not groups[0].called:
		return
	for i in 4:
		var group = groups[i]
		var c = SAFE if group.won else GUARD if group.lost else CARGO if group.called else game.DIM
		var center = Vector2(491+i*21,69)
		var points = PackedVector2Array([center+Vector2.LEFT*6,center+Vector2.UP*6,center+Vector2.RIGHT*6,center+Vector2.DOWN*6])
		if group.won or group.lost or group.called:
			game.draw_colored_polygon(points,c)
		else:
			points.append(points[0])
			game.draw_polyline(points,c,1.6,true)
	var reward = game.Gear.Bio.NAMES[REWARD[zone]]
	game.middle(734,74,"SHIPMENTS    %d / 4      •      %s"%[secured,reward.to_upper()],14,SAFE if secured==4 else CARGO,true)
