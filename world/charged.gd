extends RefCounted

# A charge belongs to the flight, not the button or the fitted gun. Refit
# keeps the current reserve, including fractional progress toward the next cell.
const NAMES = ["Plasma spear","Crossfire","Flechette fan","Cascade","Broadside","Drone swarm"]
const COLORS = [Color("65e8ff"),Color("ffca5f"),Color("ff915c"),Color("d29aff"),Color("ff7666"),Color("85ffb1")]
const SFX = ["plasma","plasma","hail","fork","plasma","swarm"]
const SCALE = [0.0,2.35,5.3,9.5]
const MAXIMUM = 3
var reserve = 0.0
var traces = []
var flash = 0.0
var last = -1
var paid = 0
var hurt = 0.0
var hinted = false
var requested = false

func reset():
	reserve = 0
	traces.clear()
	flash = 0
	hurt = 0
	paid = 0
	last = -1
	hinted = false
	requested = false

func enabled(game):
	return game.gear.equipped[0]!=null and not game.school.active and not (game.drill.active and game.drill.part and game.drill.part.slot!=0)

func lose():
	if reserve>=1:
		reserve -= 1
		hurt = .34

func tick(game,dt):
	flash -= dt
	hurt -= dt
	for t in traces.duplicate():
		t.life -= dt
		if t.life<=0:
			traces.erase(t)
	var pressed = requested
	requested = false
	if not enabled(game):
		return
	var gun = game.gear.equipped[0]
	var old = reserve
	var speed = 1.4 if game.mastery.branch[3]==0 else 1.0
	reserve = minf(MAXIMUM,reserve+dt*speed/(2.6-.23*game.gear.rank(gun)))
	# One nominal charge interval can accumulate to 0.9999999999999999.
	# Snap the floating-point tail so the meter and trigger agree.
	if absf(roundf(reserve)-reserve)<1e-9:
		reserve = roundf(reserve)
	if pressed and reserve>=1:
		unleash(game)
	elif old<MAXIMUM and reserve==MAXIMUM:
		game.sfx("primed")
		if not hinted and not game.drill.active and game.field.alert<=0 and game.toast_time<=0:
			var input = "A or RT" if game.controls.pad else "Click or tap "+game.keys.name(4)
			game.message(input+"    /    "+NAMES[gun.model]+" ready")
			hinted = true

func unleash(game):
	var gun = game.gear.equipped[0]
	paid = floori(reserve)
	reserve -= paid
	game.strains.charge(game,paid)
	if paid==MAXIMUM:
		game.set_power.activate(game)
	last = gun.model
	var damage = game.stats[0]*SCALE[paid]
	if game.mastery.branch[0]==1:
		damage *= 1.50
	if game.mastery.branch[4]==0 and game.siege.sweep.jam<=0 and game.hive.corrosion<=0:
		game.restore_shield("Rebound mastery",minf(game.stats[4],game.shield+8*paid))
	var muzzle = game.muzzle(0,-38)
	flash = .3
	game.sfx(SFX[last])
	game.burst(muzzle,COLORS[last],6+3*paid)
	match last:
		0:
			lance(game,muzzle,Vector2(muzzle.x,80),damage*1.14,13+9*paid)
		1:
			for side in [-1,1]:
				var joint = game.flight_fx.mount(game,0,side)
				var end = Vector2(muzzle.x-side*minf(108,(joint.y-80)*.153),80)
				lance(game,joint,end,damage*.78,8+paid*4)
		2:
			var count = 5+paid*4
			for i in count:
				var side = i-count/2
				var angle = side*(.80+.10*paid)/(count-1)
				var origin = muzzle+Vector2(2.3*side,absf(side)*3)
				game.shoot(origin,Vector2.UP.rotated(angle)*(1170-absf(side)*21),damage*2.8/count,false,false,"slug")
				game.shots.back().charged = last
		3:
			cascade(game,muzzle,damage)
		4:
			for i in range(-paid,paid+1):
				var barrel = muzzle+Vector2(i*74,absf(i)*9)
				lance(game,barrel,Vector2(barrel.x,80),damage*(.92 if i==0 else .48),6)
		5:
			for side in [-1,1]:
				var origin = game.arsenal.drone_pos(game,side)
				for n in paid+1:
					var angle = (.34+n*.42)*side
					game.shoot(origin,Vector2.UP.rotated(angle)*812,damage*.46/(paid+1),false,true,"rocket")
					game.shots.back().charged = last

func impact(game,target,amount,p,dir):
	if target.kind=="rival":
		amount = game.rivals.adjust(game,target,amount,p.x,dir,false)
	game.arsenal.apply_hit(game,target,amount,game.Logbook.GUN)
	game.impacts.impact(p,dir,true)
	game.burst(p,COLORS[last],4)

func lance(game,a,b,damage,width):
	if a.y<=b.y:
		return
	line(a,b,width,false)
	for target in game.enemies+game.field.targets:
		if target.hp<=0 or target.pos.y<b.y or target.pos.y>a.y:
			continue
		var point = a.lerp(b,(target.pos.y-a.y)/(b.y-a.y))
		if point.distance_to(target.pos)<target.radius+width:
			impact(game,target,damage,point,a.direction_to(b))

func cascade(game,origin,damage):
	var available = game.enemies+game.field.targets
	var point = origin
	for hop in 1+2*paid:
		var reach = (480+100*paid) if hop==0 else 280+42*paid
		var next = null
		for target in available:
			if target.hp<=0 or target.pos.y<80 or target.pos.y>848 or (game.vault.seals and is_same(target,game.vault.core)):
				continue
			var distance = target.pos.distance_to(point)
			if distance<reach:
				reach = distance
				next = target
		if not next:
			if hop==0:
				line(origin,origin-Vector2(0,138),9,true)
			break
		available.erase(next)
		var final = next.pos
		if next.kind=="rival":
			final = game.rivals.point(next)
		line(point,final,14-hop,true)
		impact(game,next,damage*pow(.82,hop),final,point.direction_to(final))
		point = final

func line(a,b,width,zigzag):
	var path = PackedVector2Array([a])
	if zigzag:
		var normal = a.direction_to(b).orthogonal()
		for i in range(1,15):
			path.append(a.lerp(b,i/15.0)+normal*12*sin(i*7.93+a.x))
	path.append(b)
	traces.append({"points":path,"size":float(width),"life":.26,"color":COLORS[last]})

func paint(game):
	for ray in traces:
		var fraction = ray.life/.26
		var w = ray.size*sqrt(fraction)
		var color = ray.color
		var path = ray.points
		if not game.options.values.low_flash:
			game.draw_polyline(path,Color(color,fraction*.22),w*2.8,true)
			game.halo(path[0],88*fraction,color)
		game.draw_polyline(path,Color(color,fraction*.8),w*1.16,true)
		game.draw_polyline(path,Color(game.ICE,fraction),w*.35,true)
		if path.size()==2:
			var normal = path[0].direction_to(path[1]).orthogonal()
			for side in [-1,1]:
				var offset = normal*side*(1.28-fraction*.45)*ray.size
				game.draw_line(path[0]+offset,path[1]+offset,Color(color,fraction),2,true)

func meter(game,range_mode=false):
	if not enabled(game):
		return
	var tint = COLORS[game.gear.equipped[0].model]
	var x = 34 if range_mode else 37
	var y = 115 if range_mode else 74
	if range_mode:
		game.cut_panel(Rect2(x-8,y-21,354,31),game.INK)
	var input = "A / RT" if game.controls.pad else "LMB"
	var shade = game.RED if hurt>0 else tint if reserve>=1 else game.DIM
	if game.set_power.kind>=0 and reserve>=MAXIMUM:
		shade = game.Sets.COLORS[game.set_power.kind]
		game.label(x,y,game.Sets.NAMES[game.set_power.kind].to_upper(),10,shade,true)
	else:
		game.label(x,y,"CHARGE",12,shade,true)
	for i in 3:
		var start = x+64+i*58
		game.meter(start,y-8,53,clampf(reserve-i,0,1),shade if reserve>=i+1 else tint.darkened(.35),6)
	game.label(x+248,y,input+"    ×"+str(floori(reserve)),12,shade,true)
	if flash>0:
		game.box(x+64,y-11,169,2,Color(COLORS[last],flash/.3))
