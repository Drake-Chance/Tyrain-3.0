extends RefCounted

const Forge = preload("res://ui/foundry_map.gd")
const Loot = preload("res://world/foundry_loot.gd")
const Chips = preload("res://world/loadouts.gd")
const Ash = Forge.Ash
const ATTACK = ["STAMP    /    SHATTER","VOLLEY    /    CROSSCUT"]
const COUNTER = [
	"Strafe out of the charge lane. Slip between the flak rounds as they spread.",
	"Move across the line of fire. Save room to dodge a second volley."]
const WIRE = "Dash across the live wire to stun both presses and expose their hulls."
const REEL = "Dash through the sweeping wire or stay within 115 m of the press."
const SHORT = "Wire shorted. Fire now for extra damage while both presses are stunned."
const EXPOSED = "The coil is down. Keep firing while the press is vulnerable."

static func detail(run,item):
	match item.kind:
		"lift":
			return "Optional hold beneath Cinder Maru. Take the lift down."
		"exit":
			return "Return to Cinder Maru. Disabled presses stay offline."
		"cache":
			return "Gear with a Storm chip, 21 scrap and up to 25 hull."
	if run.forge.stun>0:
		return "Fire now for 50% more damage."
	if run.forge.solo>=0:
		return "Destroy the last press to recover the recorder."
	return "Approach firing range. Dash through the live wire."

# Keep the reward preview deterministic and use the actual item level and
# inventory art. A return trip cannot pay out a second time on this warrant.
static func reward(h,at_locker):
	var done = Ash.won(h.a.run.record)
	var part = Loot.reward(h.a.gear)
	var tint = Forge.READY if done else Loot.TINT
	h.frame(Rect2(902,494,378,120),Color("101e30"),h.LINE)
	var tag = "PRESS REWARD" if at_locker else "LEGENDARY SIDEKICK"
	h.caption(917,522,"RECOVERED" if done else tag,17,tint)
	if not done:
		h.right(1264,522,"+180 SCRAP",17,h.GOLD,true)
	h.icon(part,Vector2(947,568),57)
	Chips.icon(h,part.chip,Vector2(967,587),23)
	h.label(989,561,Loot.NAME,22,h.ICE,true)
	if not done:
		h.right(1264,561,"LV %d"%part.level,17,h.SILVER,true)
	h.label(989,588,"Dash can shock three enemies.",16,h.SILVER)
	if h.a.run.map.area==Ash.ZONE:
		var n = part.chip
		var k = Chips.BOOST[n]
		var text = "3 %s chips    /    +%d%s %s"%[Chips.NAMES[n],Chips.EXTRA[n],h.a.gear.UNITS[k],h.a.gear.STATS[k].to_lower()]
		Chips.icon(h,n,Vector2(916,644),25)
		h.label(940,650,text,18,Chips.COLOR[n],true)

static func portrait(h,tag,title,status,ink,i=-1,part=null):
	var p = Vector2(1218,274)
	h.draw_circle(p,60,Color(ink,.08),true,-1,true)
	for j in 4:
		var angle = PI*.5*j
		h.draw_arc(p,60,angle-.52,angle+.52,18,Color(ink,.7),1.8,true)
	if part:
		h.icon(part,p,85)
		Chips.icon(h,part.chip,p+Vector2(32,32),32)
	elif i<0:
		for k in 2:
			Forge.Art.model(h,p+Vector2(2*k-1,2*k-1)*23,33,k)
	else:
		Forge.Art.model(h,p,46,i)
	h.caption(902,237,tag,18,ink)
	h.label(902,277,title,27,h.ICE,true)
	h.label(902,310,status,18,h.SILVER)
	h.line(902,342,1280,342,h.LINE)

static func paragraph(h,text,y):
	var lines = h.Radio.wrap_lines(h,text,378,18)
	for i in lines.size():
		h.label(902,y+i*23,lines[i],18,h.ICE)

static func press(h,e):
	var i = e.press
	var forge = h.a.run.forge
	var ink = Forge.Art.COLORS[i]
	var status = "Hull    %d%%"%ceili(e.hp*100.0/e.max)
	var tag = "ENRAGED" if forge.solo>=0 else "MINISTRY PRESS"
	if forge.solo>=0:
		status += "    /    Coil    %d%%"%ceili(forge.coil*100.0/forge.capacity)
	portrait(h,tag,Ash.PAIR[i],status,ink,i)
	h.caption(902,371,ATTACK[i]+("    /    REEL" if forge.coil>0 else ""),17,ink)
	paragraph(h,COUNTER[i],396)
	var move = SHORT if forge.stun>0 else WIRE
	if forge.solo>=0:
		move = REEL if forge.coil>0 else EXPOSED
	paragraph(h,move,451)

static func locker(h,site):
	var gear = h.a.gear
	var part = Ash.crate(gear,site.id)
	var name = gear.NAMES[part.slot][part.model]
	var status = "LV %d    /    %s %s"%[part.level,gear.RARITY[part.tier],gear.SLOTS[part.slot].to_lower()]
	var ink = Chips.COLOR[part.chip]
	portrait(h,site.title.to_upper(),name,status,ink,-1,part)
	h.caption(902,372,Chips.NAMES[part.chip].to_upper()+" CHIP INSTALLED",17,ink)
	paragraph(h,"Equip the shield from the north gallery, the gun from the south and Bellwire to boost your fire rate.",400)

static func routes(h,site):
	var state = h.a.run.record
	var lift = site and site.kind=="lift"
	var cleared = Ash.won(state)
	var tag = "OPTIONAL HOLD" if lift else "SECOND RECORDER"
	var status = "Recorder secured" if cleared else "Defeat Hammer and Anvil"
	if not cleared:
		for i in 2:
			if state.taken.has(Ash.id(i)):
				status = "Defeat "+Ash.PAIR[1-i]
	var title = "Black Foundry"
	var ink = Forge.READY if cleared else Forge.GOLD
	var north = state.taken.has(Ash.NORTH)
	var south = state.taken.has(Ash.SOUTH)
	portrait(h,tag,title,status,ink)
	if cleared:
		h.caption(902,372,"LOCKERS OPENED    %d / 2"%(int(north)+int(south)),17,Forge.READY)
		var hint = "The lift still runs. Any remaining supplies are in the side galleries." if lift else "Take the west lift back to Cinder Maru, or recall to port to leave a return beacon."
		paragraph(h,hint,400)
	else:
		h.caption(902,374,"SMELTER    /    DIRECT",17,Forge.HOT)
		paragraph(h,"Dash past hot vents or wait for a gap.",400)
		h.caption(902,438,"GALLERIES    /    DETOUR",17,Forge.COOL)
		var hint = "Fight patrols for gear and repairs."
		if north or south:
			hint = "Both lockers are open." if north and south else "Loot the %s locker."%("south" if north else "north")
		paragraph(h,hint,464)

static func card(h,site):
	if not site and h.a.run.forge.active:
		site = Forge.objective(h.a.run,h.chart.bearing.suggested)
	if site and site.get("press",-1)>=0:
		press(h,site)
	elif site and site.kind=="cache":
		locker(h,site)
	else:
		routes(h,site)
	reward(h,site and site.kind=="cache")
