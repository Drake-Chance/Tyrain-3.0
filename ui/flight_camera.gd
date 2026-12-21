extends RefCounted

# A little space ahead of the bow, with a single damped impulse when a
# hit lands. The pilot, target indicators, beams, scenery and steering use
# the same world transform. Never disturb the pointer, HUD or collision math.
const LOOK = Vector2(42,27)
const IMPACT = .38
var shift = Vector2.ZERO
var lead = Vector2.ZERO
var impact = Vector2.ZERO
var left = 0.0
var hull = false
var tracked = null
var pressure = Vector2.ZERO
var tail = 0.0
var counters = 0
const BREAKUP = .34

func clear():
	lead = Vector2.ZERO
	shift = Vector2.ZERO
	impact = Vector2.ZERO
	left = 0
	tracked = null
	pressure = Vector2.ZERO
	tail = 0.0
	counters = 0

func recoil(pilot,source,large):
	# A single outgoing pulse from a collapsing installation. It does not
	# create a damage marker or move the aim point relative to the screen.
	var attenuation = 1-smoothstep(320,840,pilot.distance_to(source))
	pressure = source.direction_to(pilot)*(12 if large else 7)*attenuation
	tail = BREAKUP

func coast(a):
	var run = a.run
	var fight = run.tide
	if tracked and tracked.hp<=0:
		recoil(run.pos,tracked.pos,tracked.tide==3)
		a.g.feedback.play(a.g,"ace" if tracked.tide==3 else "demolition")
	if counters!=fight.counters:
		counters = fight.counters
		if not run.perfect_dash:
			a.g.feedback.play(a.g,"slip")
	tracked = fight.target if fight.active else null

func recent_hit(axis,broken):
	impact = axis.normalized()
	hull = broken
	left = IMPACT

func step(dt,speed,max_speed,reduced):
	left = maxf(0,left-dt)
	tail = maxf(0,tail-dt)
	if reduced:
		shift = Vector2.ZERO
		lead = Vector2.ZERO
		return
	var target = -(speed/maxf(1,max_speed)).limit_length(1)*LOOK
	lead = lead.lerp(target,1-exp(-dt*7.2))
	if lead.length_squared()<.0001:
		lead = Vector2.ZERO
	var age = IMPACT-left
	var travel = sin(age*36)*exp(-age*14)*(13 if hull else 6) if left>0 else 0.
	shift = lead+impact*travel
	if tail>0 and left<=0:
		var t = BREAKUP-tail
		shift += pressure*sin(t*35)*exp(-t*12)*(tail/BREAKUP)

func advance(a,dt,prior_shield,flash,perfect,ace):
	var run = a.run
	if not run.map.area:
		return
	if run.damage_flash>flash:
		var broken = run.shield<=0
		var event = "fracture" if broken and prior_shield>0 else "hit" if broken else "shield"
		a.g.feedback.play(a.g,event)
		recent_hit(run.impact_axis,broken)
	if run.perfect_dash and not perfect:
		a.g.feedback.play(a.g,"slip")
	if ace and run.pursuit.defeated:
		a.g.feedback.play(a.g,"ace")
	if run.map.area==a.Sector.SALT:
		coast(a)
	step(dt,run.speed,run.stats[6],a.options.values.reduced_motion)

func draw(h):
	if left<=0 or impact==Vector2.ZERO:
		return
	var a = h.a
	var center = a.run.pos+a.offset()
	var fade = smoothstep(0,.26,left)
	var alpha = fade*(.58 if a.options.values.low_flash else 1)
	var color = Color(h.RED if hull else h.AQUA,alpha)
	var normal = -impact
	var angle = normal.angle()
	var size = 59 if a.options.values.reduced_motion else 58+7*(1-left/IMPACT)
	h.draw_arc(center,size,angle-.48,angle+.48,24,Color(h.INK,.87*fade),5,true)
	h.draw_arc(center,size,angle-.48,angle+.48,24,color,2.8,true)
	var tick = center+normal*size
	h.draw_line(tick-normal*3,tick+normal*7,color,3,true)
	for dir in [-1,1]:
		var axis = normal.rotated(.54*dir)
		h.draw_line(center+axis*(size-2),center+axis*(size+4),color,1.6,true)
