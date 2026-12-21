extends RefCounted

# A short status line inside the existing wing display keeps promotions
# visible even when a rescue, commander or distress call owns the radio.
const Roster = preload("res://ui/crew_roster.gd")
const Radio = preload("res://ui/radio.gd")
var story = preload("res://ui/crew_story.gd").new()
var pilot = -1
var grade = -1
var banner = ""
var left = 0.0
var opening
var instructed = [false,false,false]
const ADVICE = [
	"Gold marks on a shot? Dash through it. I’ll rake their flank.",
	"Dash through the shot between the gold marks. I’ll patch you up.",
	"Dash into the shot between the gold marks. I’ve got the whole line."
]

func contract(a):
	var state = a.run.record
	var index = state.escort if state.enlisted() else -1
	if index!=pilot:
		pilot = index
		grade = state.service.rank(index)
		left = 0
		banner = ""
		opening = null

func promotion(a):
	var logbook = a.run.record.service
	grade = logbook.rank(pilot)
	banner = "Rank up   /   "+logbook.GRADES[grade]
	left = 4.8
	a.ambience.promoted(pilot,grade)

func returned(a,relay):
	contract(a)
	opening = null
	if relay.credited and pilot>=0 and relay.pilot==pilot:
		if relay.promoted:
			promotion(a)
		else:
			banner = "Gate victory    +%d XP"%a.run.record.service.GATE_XP
			left = 3.6

func advance(a,dt):
	contract(a)
	var run = a.run
	left = maxf(0.0,left-dt)
	if run.map.area==0:
		story.answer(a)
		return
	if pilot<0:
		return
	if run.record.service.rank(pilot)>grade:
		promotion(a)
	opening = incoming(run)
	if run.formation.count:
		instructed[pilot] = true
	if opening and not instructed[pilot] and a.radio.left<=0 and run.map.area==a.Sector.DRIFT and not run.pursuit.active and not run.convoy.active:
		instructed[pilot] = true
		a.radio.speak(a,Radio.ROOK+pilot,ADVICE[pilot])

# Mark a single approaching round, never a charge or a projectile behind
# cover. The mark doesn't steer the ship, alter timing, or award the dodge.
static func ready(run):
	# Mirror will turn the incoming shot before the pilot can dodge it.
	if run.special.active==1:
		return false
	if run.map.area==0 or run.hull<=0 or run.guard or run.safe_entry or run.dash>0 or run.formation.cooldown>0 or not run.record.enlisted():
		return false
	var traits = run.systems.mastery.traits
	return traits.strains.shells.is_empty() and traits.signatures.screens.max()<=0

static func incoming(run):
	if not ready(run):
		return null
	var target
	var best = INF
	for b in run.rounds:
		if not b.bad or not b.has("v") or b.get("age",0.0)>3.4:
			continue
		var rel = b.pos-run.pos
		var d2 = rel.length_squared()
		if d2>295*295 or d2<50*50:
			continue
		var speed = b.v.length()
		if speed<70:
			continue
		var approach = -b.v.dot(rel)/speed
		if approach<0 or d2-approach*approach>20*20:
			continue
		speed *= run.links.speed(run,b.pos)
		var time = approach/speed
		if time<.07 or time>.78 or time>=best or approach>run.DASH_RANGE+speed*.134:
			continue
		if not run.map.clear_ray(run.pos,b.pos,18):
			continue
		target = b
		best = time
	return target

func mark(h):
	var run = h.a.run
	if not opening or not ready(run):
		return
	var p = opening.pos+h.a.offset()
	var v = (opening.pos-run.pos).normalized()
	brackets(h,p,v,h.GOLD)

static func brackets(h,p,v,ink):
	var side = v.orthogonal()
	for sign in [-1,1]:
		var tip = p+side*16*sign
		var points = PackedVector2Array([tip-v*9+side*7*sign,tip,tip+v*9+side*7*sign])
		h.draw_polyline(points,h.INK,6,true)
		h.draw_polyline(points,ink,3,true)
		h.draw_circle(tip,1.75,h.ICE)

func ability(run):
	var state = run.record
	var i = state.escort
	if i<0:
		return ""
	if left>0 and i==pilot:
		return banner
	if run.guard:
		if run.wing_hp<state.ROSTER[i][3]:
			return "Pulse to repair" if run.charge<=0 else "Repair pulse   %.1f s"%(ceilf(run.charge*10)*.1)
		if run.wing.distance_to(run.pos)>=98:
			return "Regrouping"
		return "Shield link" if run.shield>0 else "Shields down"
	var title = state.service.SKILLS[i]
	if run.formation.clock>0:
		return title.to_upper()+"    /    ACTIVE"
	if run.formation.cooldown>0:
		return title+"    %.1f s"%(ceilf(run.formation.cooldown*10)*.1)
	return title+"    /    Ready"

func draw(h,y):
	var a = h.a
	var run = a.run
	var state = run.record
	var i = state.escort
	var tint = Roster.Art.COLORS[i]
	var rank = state.service.rank(i)
	var data = state.ROSTER[i]
	mark(h)
	var hull = run.wing_hp/float(data[3])
	var warn = hull<=.4
	var active = run.formation.clock>0 and not run.guard
	var impact = clampf(left-3.65,0,1)
	var ink = h.RED if warn else Roster.RANK_COLOR if left>0 else tint
	var idle = not active and impact<=0
	var edge = h.RED if warn else h.LINE if idle else ink
	h.frame(Rect2(25,y,235,99),Color("02121ef5") if idle else Color("112b38ed"),edge)
	h.box(25,y,3,99,ink)
	h.label(39,y+24,data[0],18,ink,true)
	Roster.badge(h,Vector2(183,y+18),rank,ink)
	h.right(243,y+24,str(ceili(run.wing_hp)),17,h.RED if warn else h.ICE,true)
	h.meter(40,y+34,201,hull,h.RED if warn else h.GREEN,5)
	var waiting = run.formation.cooldown>0 and left<=0 and not run.guard and not active
	h.label(39,y+61,ability(run),16,h.SILVER if waiting else ink,true)
	if waiting:
		h.meter(40,y+68,201,1.0-run.formation.cooldown/run.formation.period,tint,2)
	else:
		h.line(40,y+68,241,y+68,h.LINE)
	h.label(39,y+89,("In cover" if run.guard else "On attack")+("   /   Switch [LS]" if a.controller else "   /   Switch [C]"),16,h.AQUA)
