extends RefCounted

const NAMES = ["Cadet","Pilot","Veteran","Ace"]
const HULL = [.72,1.24,1.62,2.08]
const SPEED = [.80,1.09,1.22,1.39]
const DAMAGE = [.60,1.0,1.36,1.75]
const RATE = [.84,1.18,1.37,1.58]
const RECOVERY = [2.3,4.2,5.1,6.3]
const REGEN = [10.0,6.2,4.5,3.5]
const REPAIR = [1.0,1.0,.65,.42]
const REARM = [40,20,12,6]
const RESUPPLY = [20,8,4,0]
const XP = [1.0,1.0,1.3,1.6]
const HINT = [
	"Cadet    /    Slower shots, 40% less incoming damage",
	"Pilot    /    Crossfire and slower shield recharge",
	"Veteran    /    Lead shots, fewer repairs, 30% more item XP",
	"Ace    /    Pursuit fire and limited repairs, 60% more item XP"
]

static func record(id,level):
	# Preserve the original pilot records. Story unlocks work across levels.
	return id if level==1 else NAMES[level].to_lower()+"-"+id
