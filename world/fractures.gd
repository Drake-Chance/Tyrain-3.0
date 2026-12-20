extends RefCounted

# A missing fragment removes recharge space. The hit already spent that
# shield, so the fragment can never remove more than the hit itself did.
const TIME = 5.2
const LOCK = [0.0,.72,.85,.92]
const SHARD = Color("4defff")
const EDGE = Color("9cfaef")
const LOCKED = Color("ef995d")
var active = false
var pieces = []
var lost = 0
var sent = 0
var caught = 0
var recovered = 0

func begin(g):
	active = g.difficulty>0 and not g.story.active and not g.school.active and not g.drill.active and not g.secret and not g.gauntlet.active and g.siege.active<0 and not g.hive.active and g.vault.active<0
	sent = 0
	caught = 0
	recovered = 0
	rebuild()

func rebuild():
	lost = 0
	pieces.clear()

func held(g):
	return mini(lost,floori(g.stats[4]*LOCK[g.difficulty]))

func cap(g):
	return g.stats[4]-held(g)

func detach(g,paid):
	if not active or paid<1:
		return
	var value = mini(floori(paid),floori(g.stats[4]*LOCK[g.difficulty])-lost)
	if value<=0:
		return
	lost += value
	var offset = Vector2(218+(sent%3)*48,-166 if g.pilot.y>410 else 150)
	if g.pilot.x>1070 or (g.pilot.x>=370 and sent%2==1):
		offset.x *= -1
	var landing = (g.pilot+offset).clamp(Vector2(45,133),Vector2(1395,772))
	pieces.append({"start":g.pilot,"landing":landing,"pos":g.pilot,"time":0.0,"value":value,"sign":signf(offset.x)})
	sent += 1
	if sent==1:
		pieces.back().hint = true

func reach(g):
	return clampf(g.stats[7]*.255,34,172)

func tick(g,dt):
	if pieces.is_empty():
		return
	for i in range(pieces.size()-1,-1,-1):
		var bit = pieces[i]
		bit.time += dt
		if bit.time>=TIME:
			pieces.remove_at(i)
			continue
		if bit.time<.42:
			var k = bit.time/.42
			bit.pos = bit.landing if g.options.values.reduced_motion else bit.start.lerp(bit.landing,1.0-pow(1-k,2))+Vector2(0,-65*sin(k*PI))
			continue
		bit.pos = bit.landing+Vector2(0,(bit.time-.42)*13)
		if g.special.active==3 or bit.pos.distance_squared_to(g.pilot)<=pow(reach(g),2):
			var prior = g.shield
			lost -= bit.value
			g.shield = minf(cap(g),prior+bit.value*.5)
			recovered += bit.value
			caught += 1
			pieces.remove_at(i)
			g.popup(g.pilot,"+%d CAPACITY"%bit.value,SHARD)
			g.sfx("reform",g.pilot.x)

func draw(g):
	for bit in pieces:
		var t = bit.time
		var p = bit.pos
		var span = 20.0 if g.options.values.reduced_motion else 20+sin(t*4)*1.6
		g.halo(p,46,Color(SHARD,.55))
		g.draw_circle(p,span,Color("071932e8"))
		g.draw_arc(p,span,-PI*.5,TAU*(1-t/TIME)-PI*.5,30,SHARD if t<TIME-1.2 else LOCKED,2.6,true)
		g.draw_set_transform(p)
		g.poly([-12,-10,0,-15,12,-10,10,4,0,15,-10,4],Color("256985"))
		g.poly([-10,-9,0,-13,10,-9,0,-2],EDGE)
		g.poly([-9,-7,0,-2,0,12,-8,4],SHARD)
		g.poly([9,-7,0,-2,0,12,8,4],Color("287fff"))
		g.draw_set_transform(Vector2.ZERO)
		if bit.has("hint") and t>=.42:
			var x = clampf(p.x,155,1285)
			var y = p.y+48 if p.y<160 else p.y-35
			g.frame(Rect2(x-134,y-19,268,26),Color("04152bee"),Color(SHARD,.52))
			g.middle(x,y,"Catch to restore %d shield capacity"%bit.value,15,SHARD,true)
		if t>=.42 and not g.options.values.reduced_motion:
			var distance = p.distance_to(g.pilot)
			if distance<reach(g)+80:
				g.draw_dashed_line(g.pilot,p,Color(SHARD,.52),1.5,6)

func meter(g):
	if lost>0:
		var x = 270-169.0*held(g)/maxi(1,g.stats[4])
		g.box(x,47,270-x,10,Color("57312a"))
		for sector in range(ceili(x)+3,268,6):
			g.line(sector-2,56,sector+2,48,LOCKED,1.75)
		g.box(x,45,2,14,LOCKED)
		g.label(285,58,"%d / %d"%[ceili(g.shield),cap(g)],14,LOCKED)
	else:
		g.label(285,58,"%d / %d"%[ceili(g.shield),g.stats[4]],14)
