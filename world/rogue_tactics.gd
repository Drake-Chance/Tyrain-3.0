extends RefCounted

# Each encounter has a repeated, learnable attack order. Below half hull a
# named ship changes its opening and adds a faster response to the rotation.
const OFFICERS = ["","Interceptor","Gunner","Marksman","Vanguard","Admiral"]
const BOSSES = ["","","Warden","Director","","Chancellor"]
const ORDERS = {
	"Interceptor":[["Guard fan","Broadside","Rush"],["Rush","Guard fan","Flak ring"]],
	"Gunner":[["Guard fan","Flak ring","Lances"],["Broadside","Barrage","Lances"]],
	"Marksman":[["Lances","Broadside","Guard fan"],["Crossfire","Lances","Rush"]],
	"Vanguard":[["Rush","Guard fan","Broadside"],["Lances","Rush","Barrage"]],
	"Admiral":[["Crossfire","Guard fan","Lances"],["Barrage","Flak ring","Rush"]],
	"Jailer":[["Guard fan","Broadside"],["Flak ring","Rush"]],
	"Warden":[["Flak ring","Broadside","Barrage","Lances"],["Rush","Flak ring","Lances","Broadside","Barrage"]],
	"Director":[["Lances","Broadside","Crossfire","Guard fan"],["Crossfire","Lances","Barrage","Broadside"]],
	"Chancellor":[["Crossfire","Barrage","Flak ring","Lances","Broadside"],["Lances","Crossfire","Rush","Barrage","Flak ring"]]
}
const WINDUP = {"Guard fan":.42,"Flak ring":.56,"Rush":.61,"Barrage":.6,
	"Broadside":.48,"Crossfire":.51,"Lances":.3,"Volley":.26}
const DELAY = [1.22,1.49,1.28,1.76,2.54]
const RANGE = [184,232,219,268,288,243]
const SPEED = [170,147,202,94,108,131]
const RUSH_RANGE = 284.0
const RUSH_TIME = .36

static func style(area,jailer,boss):
	return "Jailer" if jailer else BOSSES[area] if boss else OFFICERS[area]

static func next(e):
	if e.elite:
		var orders = ORDERS[e.style][int(e.enraged)]
		return orders[e.phase%orders.size()]
	return ["Volley","Guard fan","Rush","Guard fan","Lances"][e["class"]]

static func fan(e,dir,n,spacing):
	for i in n:
		e.rays.append(dir.rotated((i-(n-1)*.5)*spacing))

static func arm(e,power,action=""):
	e.rays.clear()
	e.hint = action if action else next(e)
	e.duration = WINDUP[e.hint]
	e.windup = e.duration
	e.power = power
	var wide = e.boss and e.enraged
	match e.hint:
		"Rush":
			e.rays.append(e.aim)
			e.power *= 1.4
		"Lances":
			fan(e,e.aim,3 if wide else 1,.46)
			e.power *= 1.8 if e.elite else 1.5
		"Flak ring":
			var count = 18 if wide else 14 if e.boss else 10
			for i in count:
				e.rays.append(e.aim.rotated((i+.5*(e.phase%2))*TAU/count))
		"Broadside":
			# A narrow channel straight through, flanked by two wings.
			for side in [-1,1]:
				fan(e,e.aim.rotated(side*.49),5 if wide else 4,.155)
		"Crossfire":
			for i in 4:
				fan(e,e.aim.rotated(i*PI*.5),5 if wide else 3,.19)
		"Barrage":
			fan(e,e.aim,9 if wide else 7,.21)
		"Guard fan":
			fan(e,e.aim,3 if e.kind=="weaver" else 7 if e.enraged else 5,.17)
		_:
			e.rays.append(e.aim)

static func clear(e):
	e.windup = 0
	e.rays.clear()
	e.hint = ""

static func wait_time(e,rate):
	if not e.elite:
		return DELAY[e["class"]]/rate
	var base = .98 if e.boss else 1.28
	if e.enraged:
		base *= .79
	return (base+(.43 if e.hint=="Lances" else 0.0))/rate

static func motion(e,p,dist):
	var offset = RANGE[e["class"]]
	var dir = e.pos.direction_to(p) if dist>.001 else -e.aim
	var forward = clampf((dist-offset)/74,-1,1)
	var drift = sin(e.age*1.75+e.home.x)*(.96 if e.kind=="weaver" else .52)
	return dir*forward+dir.orthogonal()*drift
