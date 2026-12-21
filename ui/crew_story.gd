extends RefCounted

# Remember what happened out on a sortie. Let the first free channel in
# the harbor carry one personal reply. Never queue chatter into a firefight.
const Radio = preload("res://ui/radio.gd")
const CINDER = [
	"That order used your call sign. Whoever read it didn’t breathe once.",
	"Your hands were on a stretcher when that order came through.",
	"I bolted that recorder to the Maru. Someone replaced the seal."
]
const MERCY = [
	"Third name on that list. My sister. They told me she was gone.",
	"I know those names. I signed half the discharge papers myself.",
	"We welded bunks into a cargo hold for people they called dead."
]
const TRUTH = [
	"I’m taking a day off. Promised my sister a ride around the bay.",
	"The wards are calling families. For once, I have good news.",
	"They’re playing your recording on every shift down at the docks."
]
const VIGIL = [
	"Rook left his lucky coin on the dash. I put it by his light.",
	"Kit’s little supply ship came in. We’re naming the clinic for her.",
	"Nox made us promise to light the bay. Said he hated flying home dark."
]
const FIRST_GATE = [
	"I could see your trail through the gate all the way from here.",
	"I kept the medical channel open. It went quiet when you came home.",
	"Felt that last blast through the gate. Rattled every rivet in my seat."
]
const SHORE = [
	"The hatchling followed my ship right into the bay. Can we keep it?",
	"That little thing has two hearts. Hand me the scanner again.",
	"The hatchling’s asleep in the engine room. Likes the heat."
]
const TAPE = [
	"I heard my sister on Jade’s tape. You were cutting her family free.",
	"That’s my saw on the tape. Wish I’d kept the old thing.",
	"The clocks on those boxes agree to the second. That’s your alibi."
]
var seen = -1
var fallen = 0
var wins = [0,0,0]
var pending = ""
var speaker = -1

static func history(state):
	var code = int(state.evidence(0))+2*int(state.evidence(1))+4*int(state.evidence(2))
	if state.taken.has("6/dredge"):
		code |= 8
	if state.taken.has(Radio.Ash.RECORDING):
		code |= 16
	return code

func land(a):
	var state = a.run.record
	pending = ""
	if a.run.map.area!=0:
		return
	var now = history(state)
	var new_losses = state.fallen & ~fallen
	var gained = now & ~seen
	var pilot = state.escort
	if seen!=-1:
		if new_losses:
			speaker = Radio.VEGA
			for i in VIGIL.size():
				if new_losses & (1<<i):
					pending = VIGIL[i]
					break
		elif state.enlisted():
			speaker = Radio.ROOK+pilot
			if gained & 4:
				pending = TRUTH[pilot]
			elif gained & 16:
				pending = TAPE[pilot]
			elif gained & 2:
				pending = MERCY[pilot]
			elif gained & 1:
				pending = CINDER[pilot]
			elif gained & 8:
				pending = SHORE[pilot]
			elif not wins[pilot] and state.service.flights[pilot]>0:
				pending = FIRST_GATE[pilot]
	seen = now
	fallen = state.fallen
	wins = state.service.flights.duplicate()
	answer(a)

func answer(a):
	if not pending or a.radio.left>0 or a.run.map.area!=0:
		return
	if speaker<Radio.ROOK or (a.run.record.enlisted() and speaker==Radio.ROOK+a.run.record.escort):
		a.radio.speak(a,speaker,pending)
	pending = ""
