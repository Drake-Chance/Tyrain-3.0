extends RefCounted

# A comparison is a refit of the whole ship, including any set bonus that
# would turn on or off. Keep each wing separate when checking mount power.
const Gear = preload("res://gear.gd")
const Powers = preload("res://world/set_powers.gd")

static func project(gear,item,destination):
	var parts = gear.equipped+gear.supports
	var port = Gear.Loadouts.MOUNTS.find(destination)
	if port<0 or not item or gear.mount_type(destination)!=item.slot:
		return {}
	var current = parts[port]
	var before = gear.stats_for(parts)
	var old_families = Gear.Bio.counts(parts)
	var power_before = Powers.full(parts)
	var chips_before = Gear.Loadouts.counts(parts)
	parts[port] = item
	var after = gear.stats_for(parts)
	var families = Gear.Bio.counts(parts)
	var changes = []
	for i in before.size():
		if before[i]!=after[i]:
			changes.append([i,before[i],after[i]])
	if item.slot>=8:
		var power = gear.power(current) if current else 0
		if gear.power(item)!=power:
			changes.push_front([item.slot,power,gear.power(item)])
	return {"old":current,"new":item,"before":before,"after":after,
		"power":[power_before,Powers.full(parts)],"chips":chip_changes(chips_before,Gear.Loadouts.counts(parts)),
		"changes":changes,"mount":port,"families":families,"was":old_families}

static func feature(preview):
	var part = preview.new
	if Gear.Foundry.fitted(part):
		return Gear.Foundry.EFFECT
	if part.has("signature"):
		return Gear.Signature.EFFECTS[part.signature]
	if part.has("relic"):
		return ["Dash fires guided rockets","Blasts scatter hot metal","Five crits restore wing charge",
			"Survive one lethal hit","Switch rear mode for a burst","Wing salvo repairs shields",
			"Collect a part to recharge Pulse","Every fourth volley arcs","Ten chained kills trigger overdrive",
			"Shield break clears nearby shots"][part.relic]
	if Gear.Bio.alien(part):
		if not part.has("vault"):
			match part.slot:
				6: return "Half dash cooldown    /    Dash leaves explosive spores"
				8: return "Pulse hatches a swarm of homing larvae"
				9: return "Pulse fires an explosive spore behind you"
		return Gear.Bio.describe(part)
	if part.has("affix"):
		return Gear.Affix.label(part)
	if part.slot in [0,1]:
		if part.slot==0 and Gear.rank(part)==0:
			return Gear.PATTERNS[part.model]+"    /    Evolves at Lv 4"
		return Gear.pattern(part)
	if part.tier==3:
		return Gear.PERKS[part.slot]
	var family = Gear.Bio.family(part)
	if family<0:
		if part.slot==8:
			return ["Twin bursts","Repair bolts","Arc fire"][part.model]
		return ["Twin bursts","Three-shot spread","Explosive spores"][part.model]
	var n = preview.families[family]
	var threshold = 3 if n<3 else 5
	return "%s    /    %d fitted    /    %s at %d"%[Gear.Bio.LINES[family],n,
		Gear.Bio.BONUSES[family][0 if threshold==3 else 1],threshold]

# Keep the three-chip bonus separate from the net stat change. A weapon
# can also carry a modifier for the very same stat.
static func chip_changes(before,after):
	var changes = []
	for n in [6,3]:
		for i in Gear.Loadouts.NAMES.size():
			if (before[i]>=n)==(after[i]>=n):
				continue
			var stat = Gear.Loadouts.BOOST[i]
			var bonus = "%d%s %s"%[Gear.Loadouts.EXTRA[i],Gear.UNITS[stat],Gear.STATS[stat].to_lower()]
			changes.append({"kind":i,"gain":after[i]>=n,"need":n,
				"title":Gear.Loadouts.NAMES[i]+" "+str(n),
				"benefit":Gear.Loadouts.SPECIALS[i] if n==6 else bonus})
	return changes

static func breakpoint_note(preview):
	var notes = []
	if preview.power[0]!=preview.power[1]:
		if preview.power[0]>=0:
			notes.append("Lose "+Powers.NAMES[preview.power[0]])
		if preview.power[1]>=0:
			notes.append("Gain "+Powers.NAMES[preview.power[1]])
	for chip in preview.chips:
		notes.append(("Gain " if chip.gain else "Lose ")+(chip.benefit if chip.need==6 else chip.title))
	for i in preview.families.size():
		for n in ([2,4] if i==3 else [3,5]):
			if (preview.families[i]>=n)!=(preview.was[i]>=n):
				notes.append(("Gain " if preview.families[i]>=n else "Lose ")+Gear.Bio.LINES[i]+" "+str(n))
	if notes.size()>=3:
		return "   ".join(notes).replace("Gain ","+").replace("Lose ","−")
	if notes.size()==1 and preview.chips and preview.chips[0].need==3:
		var chip = preview.chips[0]
		return notes[0]+("    /    +" if chip.gain else "    /    −")+chip.benefit
	return "    /    ".join(notes)

static func table(c,preview,x,y,width,columns,rows,spacing=29):
	if preview.changes.is_empty():
		c.label(x,y,"Same ship stats",17,c.SILVER)
		return
	for i in preview.changes.size():
		var change = preview.changes[i]
		var stat = change[0]
		var diff = change[2]-change[1]
		var pos = x+(i/rows)*width
		var row = y+(i%rows)*spacing
		var color = c.GREEN if diff>0 else c.RED
		var suffix = Gear.UNITS[stat]
		if columns==1 or width>=320:
			c.label(pos,row,Gear.STATS[stat],17,c.SILVER)
			c.right(pos+width-165,row,str(change[1])+suffix,17,c.SILVER)
			c.chevron(Vector2(pos+width-143,row-6),c.STEEL,.72)
			c.right(pos+width-76,row,str(change[2])+suffix,17,c.ICE,true)
		else:
			c.label(pos,row,Gear.STATS[stat],16,c.SILVER)
		c.right(pos+width-12,row,"%+d"%diff+suffix,17,color,true)

static func market(h,item):
	var gear = h.a.gear
	var preview = project(gear,item,h.destination(item))
	var color = Color(gear.COLORS[item.tier])
	var x = 876
	h.frame(Rect2(x,213,407,426),Color("0c1d2f"),h.LINE)
	h.frame(Rect2(x+14,230,80,80),h.INK,color)
	h.icon(item,Vector2(x+54,270),74)
	h.caption(x+111,251,"%s    /    LEVEL %d"%[gear.RARITY[item.tier].to_upper(),item.level],17,color)
	h.label(x+110,287,gear.title(item),23,h.ICE,true)
	h.line(x+16,329,x+392,329,h.LINE)
	var opposite = "Empty" if not preview.old else gear.title(preview.old)
	if item.slot==8:
		opposite = ("Right" if h.right_wing else "Left")+"   /   "+opposite
	h.caption(x+19,358,"REPLACES     "+opposite.to_upper(),18,h.AQUA)
	var count = preview.changes.size()
	var note = breakpoint_note(preview)
	var spacing = 26 if count<=8 else 24
	if note:
		spacing = mini(spacing,168/maxi(1,count-1))
	table(h,preview,x+20,396,382,1,9,spacing)
	if count<=7 or note:
		var hint = feature(preview)
		var size = 17
		while size>13 and h.font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>375:
			size -= 1
		h.label(x+19,615,hint,size,h.GOLD)
		if note:
			size = 17
			while size>13 and h.bold.get_string_size(note,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>375:
				size -= 1
			h.label(x+19,587,note,size,h.AQUA,true)

static func chip_note(gear,part,current):
	var chips = Gear.Loadouts
	var i = part.chip
	var count = chips.counts(gear.equipped+gear.supports)[i]
	var fitted = count if current and current.get("chip",-1)==i else count+1
	var detail
	if fitted<=3:
		var stat = chips.BOOST[i]
		detail = "+%d%s %s at 3"%[chips.EXTRA[i],gear.UNITS[stat],gear.STATS[stat].to_lower()]
	else:
		detail = "%s in gates at 6"%chips.SPECIALS[i]
	var tally = "%d → %d"%[count,fitted] if count!=fitted else str(count)
	return "%s    %s    /    %s"%[chips.NAMES[i],tally,detail]
