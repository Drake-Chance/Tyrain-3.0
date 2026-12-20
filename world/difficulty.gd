extends RefCounted

const NAMES = ["Cadet","Pilot","Veteran","Ace"]
const HULL = [.72,1.0,1.29,1.59]
const SPEED = [.80,1.0,1.14,1.27]
const DAMAGE = [.60,1.0,1.24,1.50]
const RATE = [.84,1.0,1.18,1.35]
const RECOVERY = [2.3,3.15,4.3,5.2]
const REGEN = [10.0,9.0,7.5,5.0]
const XP = [1.0,1.0,1.3,1.6]
const HINT = [
	"Cadet    /    Slower shots, 40% less incoming damage",
	"Pilot    /    Standard flight",
	"Veteran    /    Faster shots and tougher armor, 30% more item XP",
	"Ace    /    Full assault, 60% more item XP"
]

static func record(id,level):
	# Preserve the original pilot records. Story unlocks work across levels.
	return id if level==1 else NAMES[level].to_lower()+"-"+id
