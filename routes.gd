extends RefCounted

# Each character dispatches one formation. The last group of wave 3 guards a repair gate.
const NAMES = ["The Rift", "Ember Fault", "Neon Reach"]
const BRIEF = [
	["Find the missing relay in the shipyard.", "Break the Warden’s blockade."],
	["Follow the foundry convoy upriver.", "Shut down the Furnace at the caldera."],
	["Cross the sky bridge to the summit.", "Take out the Archon above the city."]
]
const BOSSES = ["Warden", "Furnace", "Archon"]
const ELITES = ["Longbow", "Hammerhead", "Nightjar"]
const COLORS = [Color("50d4ff"), Color("ff9c54"), Color("68f4c9")]
const LEGS = [
	["Outer orbit", "Broken relay", "Shipyard", "Debris field", "Blockade", "Inner ring"],
	["Ash clouds", "Lava delta", "The forge", "Fault line", "Smelter", "Caldera"],
	["City limits", "Power grid", "High towers", "Expressway", "Sky bridge", "The summit"]
]
# V is a wedge, L/R are crossing files, W is a wall, D is a dive wing,
# H escorts a heavy, X is a pincer, S is a rail battery, A is the midboss.
const WAVES = [
	["VLRVWLRH", "LDVRXHWD", "WHLRSVHA", "XDLWSRHD", "HSRWDLXS", "XSHDLWHX"],
	["DLHDRVWX", "VSDHXLDR", "DXWHSXDA", "RHDXSDHL", "HDLHRSXD", "DSWXHDSH"],
	["LSRVXSWH", "XSWLHRSD", "SHDXSLRA", "WSXSHDXR", "RLXDSHWS", "SXHDXSWH"]
]
const INTERVALS = [3.8, 4.1, 4.4]
const BOSS_WAVE = 7

static func duration(sector):
	return WAVES[sector][0].length() * INTERVALS[sector]

static func formation(code, lane, mirror):
	var group = []
	match code:
		"V":
			for i in range(-2,3):
				group.append(["dart",lane+92*i,-abs(i)*53,mirror])
		"L","R":
			var side = 1 if code=="L" else -1
			for i in 5:
				group.append(["weaver",720-side*540,-i*81,side])
		"W":
			for i in 7:
				group.append(["dart",174+i*182,-(i%2)*58,mirror])
		"D":
			for i in 4:
				group.append(["dive",720+mirror*(i-1.5)*265,-i*98,mirror])
		"H":
			group.append(["heavy",lane,0,mirror])
			for i in [-1,1]:
				group.append(["dart",lane+i*118,-32,mirror])
				group.append(["dart",lane+i*195,-125,mirror])
		"X":
			for side in [-1,1]:
				for i in 3:
					group.append(["weaver",720-side*530,-i*104,side])
		"S":
			for side in [-1,1]:
				group.append(["rail",720+side*405,0,side])
				group.append(["dive",720+side*125,-150,side])
		"A":
			group.append(["ace",720,0,mirror])
	return group
