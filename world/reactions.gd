extends RefCounted

# Combat channels 0–4 are the main gun, launcher, port wing, starboard wing
# and aft gun. Read the socket on launch, including for slow guided rounds.
const Fits = preload("res://world/loadouts.gd")
const MOUNTS = [0,1,8,9,10]
const LABEL = ["Main gun","Missiles","Left wing","Right wing","Rear gun"]
const PAIRS = [[0,1],[0,2],[0,3],[1,2],[1,3],[2,3]]
enum { BREACH, ARC, FLARE, TRANSFER, STASIS, SURGE }
const NAMES = ["Breach","Arc flash","Flare","Induction","Stasis","Surge"]
const EFFECT = [
	"+30% weapon damage to this target for 3s",
	"Lightning jumps to three nearby enemies",
	"Scatter ten burning fragments on impact",
	"Restore 10 shield, even under fire",
	"Slow hostile rounds in the field by 65% for 2s",
	"Store half a cell for your next charged shot"
]
const TINT = [Color("ffa16a"),Color("ff94df"),Color("ffe784"),Color("72d5ff"),Color("66fbdc"),Color("c6a1ff")]
const WINDOW = 1.65
const REARM = 1.4
const RADIUS = 211.0
var socket = [-1,-1,-1,-1,-1]
var enabled = false
var cooldown = 0.0
var counts = [0,0,0,0,0,0]
var bursts = []
var zones = []
var arcs = []

static func pair(a,b):
	if a<0 or b<0 or a==b:
		return -1
	return PAIRS.find([mini(a,b),maxi(a,b)])

static func read(parts):
	var colors = []
	for index in MOUNTS:
		var item = parts[index]
		colors.append(item.get("chip",-1) if item else -1)
	return colors

static func matches(colors,n):
	return PAIRS[n][0] in colors and PAIRS[n][1] in colors

func fit(parts):
	socket = read(parts)
	enabled = false
	for n in 6:
		if matches(socket,n):
			enabled = true
			break

func reset():
	counts.fill(0)
	bursts.clear()
	zones.clear()
	arcs.clear()
	cooldown = 0

func color(channel):
	return socket[channel] if channel in range(5) else -1

func expired(target,now):
	return target.get("link_until",0.0)<=now

func react(game,target,amount,channel,chip):
	if channel<0 or channel>4 or amount<=0:
		return amount
	var t = game.elapsed
	var grade = color(channel) if chip==-2 else chip
	if grade>=0 and cooldown<=0 and enabled:
		var marked = target.get("link_chip",-1)
		var n = pair(grade,marked)
		if n>=0 and not expired(target,t) and channel!=target.link_channel:
			trigger(game,target,n)
			target.link_until = 0.0
		else:
			target.link_chip = grade
			target.link_channel = channel
			target.link_until = t+WINDOW
	return amount*1.3 if target.get("breach",0.0)>t else amount

func trigger(game,target,n):
	cooldown = REARM
	counts[n] += 1
	var p = target.pos
	var tint = TINT[n]
	game.popup(p+Vector2(0,-44),NAMES[n].to_upper(),tint)
	game.burst(p,tint,11)
	bursts.append({"pos":p,"pair":n,"life":.42})
	match n:
		BREACH:
			target.breach = game.elapsed+3.0
		ARC:
			# Resolve chain damage on the next tick, outside the weapon's
			# collision loop. A bolt can never prime a second reaction.
			var origin = p
			var used = [target]
			for i in 3:
				var nearest = null
				var reach = 385*385
				for e in game.enemies:
					if e.hp<=0 or e.pos.y<80 or e.pos.y>850 or e in used:
						continue
					var distance = origin.distance_squared_to(e.pos)
					if distance<reach:
						nearest = e
						reach = distance
				if nearest==null:
					break
				used.append(nearest)
				arcs.append({"start":origin,"end":nearest.pos,"target":nearest,"power":game.stats[0]*2.35,"life":.29})
				origin = nearest.pos
		FLARE:
			for i in 10:
				var ray = Vector2.from_angle(i*TAU/10+game.elapsed)
				# Emit outside the struck hull so the ring can reach a group.
				game.shoot(p+ray*(target.radius+11),ray*625,game.stats[0]*1.2,false,false,"pellet",game.Logbook.POWERS)
		TRANSFER:
			if game.siege.sweep.jam<=0 and game.hive.corrosion<=0:
				game.restore_shield("Induction",minf(game.stats[4],game.shield+10))
		STASIS:
			zones.append({"pos":p,"life":2.0})
		SURGE:
			if game.charged.enabled(game):
				game.charged.reserve = minf(3,game.charged.reserve+.5)

func speed(p):
	for zone in zones:
		if p.distance_squared_to(zone.pos)<RADIUS*RADIUS:
			return .35
	return 1.0

func tick(game,dt):
	cooldown = maxf(0,cooldown-dt)
	for arc in arcs:
		var e = arc.target
		if e:
			arc.target = null
			if e.hp>0 and e in game.enemies:
				game.strike(e,arc.power,game.Logbook.POWERS)
	for group in [arcs,bursts,zones]:
		for i in range(group.size()-1,-1,-1):
			group[i].life -= dt
			if group[i].life<=0:
				group.remove_at(i)

func draw(c):
	for field in zones:
		var t = field.life
		var fade = minf(1,t*3)
		var p = field.pos
		var color = TINT[STASIS]
		c.draw_circle(p,RADIUS,Color(color,.09*fade))
		c.ring(p.x,p.y,RADIUS,Color(color,.64*fade),1.7)
		for i in 12:
			var a = i*TAU/12
			var dir = Vector2.from_angle(a)
			c.draw_line(p+dir*RADIUS,p+dir*(RADIUS-12),Color(color,.85*fade),3)
		if not c.options.values.reduced_motion:
			c.ring(p.x,p.y,RADIUS*(.92-.2*fposmod(t*2,1)),Color(color,.23*fade),2)
	for e in c.enemies:
		if e.pos.y<76 or e.pos.y>860:
			continue
		var p = e.pos
		var r = e.radius+10
		if e.get("breach",0.0)>c.elapsed:
			for i in 4:
				var a = TAU*i/4
				c.draw_arc(p,r,a+.34,a+1.22,10,TINT[BREACH],3,true)
		if not expired(e,c.elapsed) and cooldown<=0:
			var q = p+Vector2(r*.74,-r*.74)
			var color = Fits.COLOR[e.link_chip]
			c.draw_circle(q,10,c.INK)
			c.draw_circle(q,5,color)
			c.draw_arc(q,9,-PI*.5,TAU*(e.link_until-c.elapsed)/WINDOW-PI*.5,25,color,1.8,true)
	for arc in arcs:
		var points = PackedVector2Array([arc.start])
		var normal = arc.start.direction_to(arc.end).orthogonal()
		for i in range(1,9):
			points.append(arc.start.lerp(arc.end,i/9.0)+normal*sin(i*9.7)*14)
		points.append(arc.end)
		c.draw_polyline(points,Color(TINT[ARC],arc.life*2.3),7,true)
		c.draw_polyline(points,c.ICE,2,true)
	for burst in bursts:
		var pos = burst.pos
		var f = burst.life/.42
		var r = 45 if c.options.values.reduced_motion else 94-60*f
		for i in 2:
			var ink = Fits.COLOR[PAIRS[burst.pair][i]]
			c.draw_arc(pos,r,i*PI+.08,(i+1)*PI-.08,34,Color(ink,f),4,true)
