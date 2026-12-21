extends "res://art.gd"

# Hull roll, engine wakes and barrels stay attached to the same equipment
# sockets used in the scrolling missions. The parent supplies the heading.
const Flight = preload("res://world/flight_fx.gd")
const Wire = preload("res://world/bellwire.gd")
const SCALE = .263
const WAKE_TIME = .16
var options
var gear
var power = 0.0
var trail = []

func _ready():
	init_art()

func lean(run):
	return 0.0 if options.values.reduced_motion else run.bank

func nozzle(run,side):
	var outlet = Hull.OUTLET[gear.airframe]
	var x = Airframe.project(outlet.x*side,outlet.z,Airframe.frame_index(lean(run)))
	return Vector2(x,outlet.y)*SCALE*Hull.SPAN[gear.airframe]

func opacity(scene,area):
	if area!=0:
		return 1.0
	# Port signage stays clickable at a fixed location. Dim the airframe
	# only where flying onto a berth would hide its name or shortcut.
	var port = scene.View.Port
	var bay = Rect2(scene.CENTER+port.WING_BAY.position,port.WING_BAY.size)
	var distance = clearance(bay)
	if scene.run.record.fallen:
		for i in scene.run.record.ROSTER.size():
			var plaque = port.Bays.plaque(scene.run.record,i)
			if plaque.has_area():
				plaque.position += scene.CENTER
				distance = minf(distance,clearance(plaque))
	if port.hovering(scene):
		distance = minf(distance,clearance(port.Bays.tooltip(bay)))
	for site in scene.run.map.sites:
		distance = minf(distance,clearance(scene.View.site_rect(scene,site)))
	return lerpf(.27,1.0,smoothstep(0,37,distance))

func clearance(rect):
	return position.distance_to(position.clamp(rect.position,rect.end))

func _process(_dt):
	if not gear or not is_visible_in_tree():
		trail.clear()
		return
	var scene = get_parent()
	var run = scene.run
	self_modulate.a = opacity(scene,run.map.area)
	if options.values.reduced_motion or scene.hud.panel!="" or run.blink>0 or run.speed.length_squared()<36:
		trail.clear()
		return
	# Sampled in world space so the two streams bend independently through
	# corners and have the same lifetime at 30, 60 and 144 fps.
	while trail and clock-trail.front().time>WAKE_TIME:
		trail.pop_front()
	if trail and clock-trail.back().time<.012:
		return
	var facing = Vector2.DOWN.rotated(rotation)
	var drift = facing*(201+maxf(0.0,facing.dot(run.speed)))
	var sockets = []
	for side in [-1,1]:
		sockets.append(run.pos+nozzle(run,side).rotated(rotation))
	trail.append({"time":clock,"sockets":sockets,"drift":drift})

func plumes(run):
	if trail.size()<2:
		return
	var tint = Hardware.exhaust(gear.equipped[6],gear.airframe)
	if run.systems.overdrive>0:
		tint = tint.lerp(ORANGE,.76)
	for i in 2:
		var stream = PackedVector2Array([nozzle(run,2*i-1)])
		var soft = PackedColorArray([Color(tint,.44)])
		var edge = PackedColorArray([Color(tint.lightened(.6),.88)])
		for j in range(trail.size()-1,-1,-1):
			var sample = trail[j]
			var age = clock-sample.time
			if age<=0:
				continue
			var point = (sample.sockets[i]+sample.drift*age-run.pos).rotated(-rotation)
			if point.distance_squared_to(stream[-1])>52*52:
				break
			var k = maxf(0,1-age/WAKE_TIME)
			stream.append(point)
			soft.append(Color(tint,k*.41))
			edge.append(Color(tint.lightened(.47),k*k*.8))
		if stream.size()>1:
			draw_polyline_colors(stream,soft,7,true)
			draw_polyline_colors(stream,edge,2.5,true)

func fire(run,kick):
	if run.recoil<=0:
		return
	var gun = gear.equipped[0]
	var color = Flight.GUN[gun.model] if gun else AQUA
	if gun and Hardware.Bio.alien(gun):
		color = Hardware.Bio.Strain.color(gun)
	var k = run.recoil*(.29 if options.values.low_flash else 1.0)
	for side in [-1,1]:
		var port = Hardware.port(gear.airframe,0,side,Airframe.frame_index(lean(run)))
		port.y -= Hardware.SIZES[0].y*.45
		var p = port*SCALE*Hull.SPAN[gear.airframe]+kick
		halo(p,11+21*k,Color(color,.76*k))
		draw_line(p,p+Vector2.UP*(4+15*k),Color(color,k),4,true)
		draw_line(p,p+Vector2.UP*(4+12*k),Color(ICE,k),1.5,true)

func shield(run):
	if run.invincible<=0:
		return
	var tint = GREEN if run.safe_entry else AQUA
	var opacity = .64 if run.safe_entry else .82
	if run.damage_flash>0:
		tint = RED if run.shield<=0 else AQUA
		var k = run.damage_flash*(.27 if options.values.low_flash else .86)
		halo(Vector2.ZERO,62,Color(tint,k))
		ring(0,0,46,Color(tint,.52*k),6)
	ring(0,0,49,Color(tint,opacity*.31),1)
	for i in 6:
		var a = i*TAU/6.0-rotation
		draw_arc(Vector2.ZERO,49,a-.33,a+.33,14,Color(tint,opacity),2,true)

func bellwire(run):
	var active = Wire.ready(get_parent().g,run)
	for i in 2:
		var part = gear.supports[i]
		if not Wire.Loot.fitted(part):
			continue
		var p = Wire.mount(run,i)
		if p==Vector2.ZERO:
			continue
		var k = .65 if options.values.reduced_motion or options.values.low_flash else .83+.17*sin(23*clock)
		for side in [-1,1]:
			var jet = p+Vector2(side*4.6,14)
			halo(jet,13,Color(Wire.Loot.TINT,k))
			draw_line(jet,jet+Vector2(0,8*k),Wire.Loot.TINT,2.3,true)
		Hardware.sprite(self,part,Rect2(p-Vector2.ONE*17,Vector2.ONE*34))
		if i==active:
			Wire.Art.glow(self,p,34,clock,options.values)

func _draw():
	if not gear:
		return
	var run = get_parent().run
	var kick = Vector2.ZERO if options.values.reduced_motion else Vector2.DOWN*(3*run.recoil)
	plumes(run)
	bellwire(run)
	ship(kick,SCALE,lean(run),power,gear.airframe,gear.equipped+gear.supports)
	fire(run,kick)
	if run.systems.overdrive>0 and run.map.area:
		for side in [-1,1]:
			var p = nozzle(run,side)+Vector2.DOWN*7
			halo(p,27,Color(ORANGE,.79))
			draw_line(p,p+Vector2.DOWN*17,Color("ffb76d"),2.8,true)
	if run.map.area:
		shield(run)
		# The combat center stays fixed through roll and recoil.
		draw_circle(Vector2.ZERO,5.4,Color("051121dd"),true,-1,true)
		ring(0,0,4.3,AQUA,1.55)
		draw_circle(Vector2.ZERO,1.7,ICE,true,-1,true)
