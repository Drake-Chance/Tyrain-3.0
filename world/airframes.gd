extends RefCounted

const Challenge = preload("res://world/difficulty.gd")
const NAMES = ["Kestrel","Shrike","Bastille","Oriel"]
const TYPES = ["Patrol fighter","Interceptor","Gunship","Survey craft"]
const LIVERY = [preload("res://assets/kestrel.png"),preload("res://assets/shrike.png"),preload("res://assets/bastille.png"),preload("res://assets/oriel.png")]
const COLORS = [Color("ffa34b"),Color("dd99ff"),Color("ffca44"),Color("53f6cf")]
const PLUME = [Color("1f81ff"),Color("d12cff"),Color("ff941f"),Color("19e4bd")]
# Project the engine nozzles at their true width and depth when rolling.
const OUTLET = [Vector3(23,146,6),Vector3(22,139,1),Vector3(63,121,3),Vector3(49,70,8)]
const SPAN = [1.0,.92,1.09,1.0]
const COMBAT = [Vector2.ONE,Vector2(.78,1),Vector2(1.23,1.08),Vector2(1.11,.90)]
const OFFSETS = [[0,0,0,0,0,0,0,0],[0,0,8,0,0,-28,78,0],[0,15,0,0,0,62,-62,0],[0,0,0,0,37,-18,0,70]]
const DASH = [2.4,1.5,2.4,2.4]
const PULSE = [12,12,12,8]
const LOCK = ["Issued at launch","Graduate flight school or clear The Rift","Win a secret mission or clear Lifeboats","Clear the story or defeat Sundown"]
const FEATS = [
	["Standard airframe","Balanced handling with a compact core.","All eleven equipment mounts available."],
	["Quick burn","Dash again after 1.5 seconds.","A narrow core slips between projectiles."],
	["Heavy salvo","Every third missile volley adds two rockets.","Heavier armor, wider core and slower handling."],
	["Resonance","Eight kills recharge your pulse.","A wide, shallow core favors sideways dodges."]
]

static func unlocked(gear,index):
	if index==0:
		return true
	if index==1 and gear.records.get("school",{}).get("wins",0)>0:
		return true
	for mode in 4:
		var routes = [[],["0"],["story-0","secret-0","secret-1","secret-2"],["story-2","frontier-3"]]
		for route in routes[index]:
			if gear.records.get(Challenge.record(route,mode),{}).get("wins",0)>0:
				return true
	return false

static func hit(index,offset,radius):
	return (offset/COMBAT[index]).length_squared()<radius*radius

static func valid(index):
	return typeof(index) in [TYPE_FLOAT,TYPE_INT] and index==int(index) and index>=0 and index<NAMES.size()
