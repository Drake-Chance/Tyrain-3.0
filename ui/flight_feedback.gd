extends RefCounted

# Play short, distinct envelopes. The strong motor is reserved for broken
# shields, impact with the hull and the leading edge of a pulse.
const EVENTS = {
	"dash": [.55,.13,.086,1],
	"nova": [.3,.68,.15,2],
	"slip": [.97,.23,.11,4],
	"shield": [.45,.07,.066,2],
	"fracture": [.85,.92,.17,5],
	"hit": [.38,.77,.136,4],
	"demolition": [.43,.57,.144,2],
	"ace": [.59,.94,.205,3]
}
var device = -1
var priority = 0
var until = 0

static func envelope(event,level):
	var pattern = EVENTS[event]
	var power = clampf(level*.1,0,1)
	return Vector3(pattern[0]*power,pattern[1]*power,pattern[2])

func reset():
	if device>=0 and Time.get_ticks_msec()<until and device in Input.get_connected_joypads():
		Input.stop_joy_vibration(device)
	device = -1
	priority = 0
	until = 0

func play(game,event):
	var pad = game.controls
	var strength = game.options.values.vibration
	if not strength or not pad or not pad.pad or pad.device<0 or game.closing:
		return
	var now = Time.get_ticks_msec()
	var rank = EVENTS[event][3]
	if pad.device==device and now<until and rank<priority:
		return
	if pad.device not in Input.get_connected_joypads():
		return
	if device!=pad.device:
		reset()
	var vector = envelope(event,strength)
	device = pad.device
	until = now+roundi(vector.z*1000)
	priority = rank
	Input.start_joy_vibration(device,vector.x,vector.y,vector.z)
