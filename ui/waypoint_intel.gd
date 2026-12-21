extends RefCounted

const Sector = preload("res://world/rogue_map.gd")
const Ash = Sector.Ash
const Tide = Sector.Tide
const Coast = preload("res://ui/brine_hud.gd")
const Plan = preload("res://ui/foundry_map.gd")
const DECK = Rect2(734,222,548,263)
const REPORT = Rect2(732,600,553,76)
var walls = []

static func departure(state):
	if state.evidence(2):
		return Sector.DRIFT
	if state.unlocked(Sector.REACH):
		if state.unlocked(Sector.COURT) and state.seen(Sector.COURT):
			return Sector.COURT
		return Sector.REACH if state.seen(Sector.REACH) else Sector.DRIFT
	for i in [Sector.CINDER,Sector.MERCY]:
		if state.seen(i) and not state.taken.has("%d/boss"%i):
			return i
	return Sector.DRIFT

static func orders(state):
	if not state.seen(Sector.DRIFT):
		return "Launch into Picket Drift"
	if state.evidence(2):
		return "Review your case file"
	if state.unlocked(Sector.COURT):
		return "Board High Court"
	if state.unlocked(Sector.REACH):
		return "Hunt Marshal Pell" if state.seen(Sector.REACH) else "Find the north gate in Picket Drift"
	if state.evidence(0):
		return "Recover the log on Blue Mercy"
	if state.evidence(1):
		return "Recover the log on Cinder Maru"
	return "Recover both flight logs"

# Start with the next useful action at this particular destination.
# The investigation and the Foundry rescue can be completed in either order.
static func briefing(state,zone):
	match zone:
		Sector.ASH:
			return ["Return to your beacon below Cinder Maru.","Launching elsewhere clears the beacon."]
		Sector.SALT:
			return Coast.waypoint(state)
		Sector.DRIFT:
			if Tide.available(state) and not state.seen(Tide.ZONE):
				return ["Saltglass is open northeast of the Rift.","Descend to the coast to hunt Dredge Nine."]
			if state.evidence(2):
				return ["The Lantern broadcast is out.","Follow gold stargates to more flights."]
			if state.unlocked(Sector.REACH):
				return ["Both flight logs secured.","Take the north gate into Crown Reach."]
			if state.evidence(0):
				return ["One flight log still missing.","Board Blue Mercy to the northeast."]
			if state.evidence(1):
				return ["One flight log still missing.","Board Cinder Maru to the northwest."]
			return ["Gold stargates lead to combat flights.","Board the derelicts to the northwest and northeast."]
		Sector.REACH:
			if not state.unlocked(zone):
				return ["The Ministry has closed the north gate.","Recover both freighter logs to cross."]
			if state.evidence(2):
				return ["The Ministry fleet has scattered.","Check the chart for surviving patrols."]
			if state.unlocked(Sector.COURT):
				return ["Marshal Pell’s ship is down.","Board High Court to broadcast the evidence."]
			return ["Marshal Pell guards the Court approach.","Destroy his gunship for docking clearance."]
	if state.taken.has("%d/boss"%zone):
		if not state.taken.has("%d/witness"%zone):
			return ["Evidence secured. A witness is still aboard.","Defeat the jailer and open the detention pod."]
		return ["The witness is safe at Breakwater.","Search the holds for cargo and stargates."]
	if state.taken.has("%d/officer"%zone):
		return ["Bridge key secured. Head east.","Defeat "+Sector.BOSSES[zone]+" on the bridge."]
	if zone==Sector.CINDER:
		return ["Ministry customs have the bridge key.","Check the north holds for Major Locke."]
	if zone==Sector.MERCY:
		return ["Inspect the south wards. Inspector Gray","is destroying the last witness records."]
	if not state.unlocked(Sector.COURT):
		return ["The Ministry has sealed High Court.","Defeat Marshal Pell in Crown Reach."]
	return ["Colonel Pryce holds the transmitter key.","Intercept him in the northeast hold."]

static func path_hint(state,zone):
	match zone:
		Sector.CINDER: return "Launch into Picket Drift and board the northwest freighter."
		Sector.MERCY: return "Launch into Picket Drift and board the northeast freighter."
		Sector.REACH:
			return "Use the north gate in Picket Drift." if state.unlocked(zone) else "Recover the logs aboard Cinder Maru and Blue Mercy."
		Sector.COURT:
			return "Board High Court from Crown Reach." if state.unlocked(zone) else "Defeat Marshal Pell in Crown Reach."
	return "Visit a destination in flight to unlock its waypoint."

static func recorder(h,state,zone):
	var recovered = state.taken.has(Ash.RECORDING)
	var tint = h.GREEN if recovered else h.GOLD
	h.frame(REPORT,Color("0a1b2d"),Color(tint,.45))
	for i in 12:
		var height = [3,7,5,15,11,20,13,8,14,4,8,3][i]
		h.box(748+i*4,638-height,2,height*2,tint)
	var label = "JADE    /    LANTERN SIX    /    03:12:09" if recovered else "BLACK FOUNDRY    /    SECOND RECORDER"
	var text = "“We’re cutting a family out of Lantern Six.”" if recovered else "Take the freight lift in the south hold."
	if zone==Sector.ASH and not recovered:
		text = "Destroy the presses in the eastern casting bay."
		for i in 2:
			if state.taken.has(Ash.id(i)):
				text = "Only %s remains in the casting bay."%Ash.PAIR[1-i]
	h.caption(813,628,label,17,tint)
	h.label(813,655,text,18,h.ICE,true)

func beacon(h,state):
	# Preview the exact recall position on the same deck layout as Tab.
	# No live timers or guessed enemy positions while the pilot is away.
	if walls.is_empty():
		var map = Sector.new()
		Ash.layout(map)
		walls = map.walls
	Plan.draw_layout(h,walls,DECK,true)
	Plan.lift(h,Plan.project(DECK,Ash.EXIT),12,true)
	for i in 2:
		if not state.taken.has([Ash.NORTH,Ash.SOUTH][i]):
			Plan.locker(h,Plan.project(DECK,Ash.CACHE[i]),9)
	var p = Plan.project(DECK,h.a.anchor.pos)
	h.draw_circle(p,10,h.INK)
	h.draw_circle(p,6,h.GOLD)
	var phase = 0.0 if h.a.options.values.reduced_motion else sin(h.a.clock*4)
	h.ring(p.x,p.y,15+phase*2,h.GOLD,2)
	var title = "RECORDER SECURED" if Ash.won(state) else "CASTING BAY"
	var x = Plan.project(DECK,Ash.CENTER)
	if absf(p.y-x.y)<36:
		x.y += 43 if p.y<x.y else -43
	h.box(x.x-81,x.y-16,162,32,h.INK)
	h.middle(x.x,x.y+5,title,14,h.GREEN if Ash.won(state) else h.SILVER,true)
