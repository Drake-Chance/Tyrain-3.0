extends RefCounted

const Emblem = preload("res://ui/explore_fx_gate.gd")
const Gear = preload("res://gear.gd")
const PREV = Rect2(688,456,53,55)
const NEXT = Rect2(1230,456,53,55)
const FRAME = Rect2(157,215,499,325)
const NAMES = {"sector":"Blockade","story":"Ferry escort","frontier":"Frontier","vault":"Deep vault",
	"hunt":"Carrier hunt","hive":"The Hive","gauntlet":"Flagship gauntlet","secret":"Covert strike"}

static func click(h,p):
	if PREV.has_point(p) or NEXT.has_point(p):
		h.a.g.trip.adjust(-1 if PREV.has_point(p) else 1)
	elif h.EXTRA.has_point(p):
		h.a.g.trip.train()
	elif h.OTHER.has_point(p):
		h.a.g.trip.outfit()
	elif h.GO.has_point(p):
		if not track(h):
			h.confirm()
	elif h.CLOSE.has_point(p):
		h.open("")

static func track(h):
	var a = h.a
	var site = a.g.trip.site
	var nav = h.chart.bearing
	if not site or a.run.record.gates.requirement(a.gear,site)=="":
		return false
	if nav.lead.id==site.id:
		nav.lead.clear()
		a.run.tell("Gate lead cleared")
	elif nav.lead.start(a,site):
		nav.hunt.clear()
		nav.tracked = ""
		nav.course = ""
		a.run.tell(nav.lead.hint(a))
	else:
		return false
	a.g.sfx("equip")
	h.open("")
	return true

static func clue(a,site):
	match site.route:
		"story":
			if site.index==1:
				return "Rescue the lifeboats and protect Jade's ferry in Picket Drift."
			return "Get Jade's ferry out of Picket Drift, then shut down the defense grid aboard Cinder Maru."
		"frontier":
			if site.index==3:
				return "After Iona, clear Red Mesa on Cinder Maru or Nacre on Blue Mercy. Both gates are in the northeast holds."
			return "Look east of Lifeboats in Picket Drift. Defeat Whitecap to open the next two gates."
		"vault":
			if a.gear.maps[site.index]:
				var goal = ["Destroy all six listening posts, two beyond quota.",
					"Ignite all six fuel depots, one beyond quota.","Silence all six gun batteries."][site.index]
				return goal+" Enter the gold ring within ten seconds."
	var lane = "just left of center" if site.index==1 else "on the far left"
	return "20 seconds in, shoot the gold dish "+lane+". You keep the chart even if you crash."

static func reward(site,t):
	# Use a visual descriptor. Previewing a find must never advance the
	# player's loot rolls, mark a blueprint seen or award the item.
	var i = site.index
	var description = site.reward
	var item = {"tier":3}
	var hint = ""
	if site.route=="sector" and t.rank:
		item.merge({"signature":i,"slot":Gear.Signature.SLOTS[i],"model":Gear.Signature.MODELS[i]})
		description = Gear.Signature.NAMES[i]+" + "+str(t.g.Commanders.payout(t.rank))+" scrap"
		hint = "Defeat two commanders and win for the weapon."
	elif site.route in ["hive","gauntlet"]:
		var n = t.sample
		item.merge({"slot":n,"model":Gear.Bio.MODELS[n],"living":true})
		if site.route=="gauntlet":
			item.crown = true
		description = ("Crowned " if item.has("crown") else "")+Gear.Bio.NAMES[n]
		hint = Gear.Bio.EFFECT[n]
	elif site.route=="vault":
		var n = Gear.Affix.SLOTS[i]
		item.merge({"slot":n,"model":Gear.Bio.MODELS[n],"living":true,"affix":Gear.Affix.TRAITS[i]})
		hint = Gear.Bio.EFFECT[n]
	else:
		var n = i
		if site.route=="secret": n += 7
		if site.route=="frontier": n += 3
		if site.route=="hunt":
			n = Gear.Bio.PARENTS[i]
			item.living = true
		item.merge({"relic":n,"slot":Gear.Relics.SLOTS[n],"model":Gear.Relics.MODELS[n]})
		hint = " ".join(Gear.Relics.RULES[n])
	return [item,description,hint]

static func preview(h,site,tint):
	var g = h.a.g
	var r = FRAME
	var i = site.index
	match site.route:
		"frontier": h.draw_texture_rect_region(h.Textures.fetch(g.Frontier.MAPS[i]),r,Rect2(0,558,941,613))
		"vault": g.Vault.backdrop(h,i,r,366,330)
		"hive": h.draw_texture_rect_region(h.Textures.fetch(g.Hive.Terrain),r,Rect2(0,470,1024,667))
		"secret": h.draw_texture_rect_region(h.Textures.fetch(g.TERRAIN[site.sector]),r,Rect2(0,558,941,613))
		_:
			h.sector_image(site.sector,r)
			if site.route=="hunt":
				g.Siege.sprite(h,i,Vector2(406,348),.24)
	h.draw_rect(r,tint,false,1.5)
	h.box(157,478,499,62,Color("030d1aed"))
	Emblem.diamond(h,Vector2(193,509),10,tint)
	h.caption(226,517,NAMES[site.route].to_upper(),21,tint)
	h.right(634,516,site.duration,19,h.ICE,true)

static func draw(h):
	var a = h.a
	var t = a.g.trip
	var s = t.site
	var registry = a.run.record.gates
	var lead = h.chart.bearing.lead
	var step = lead.destination(a)
	var locked = registry.requirement(a.gear,s)!=""
	var won = registry.clear(a.gear,s,t.rank)
	var tint = Emblem.CORAL if locked else h.GREEN if won else Emblem.GOLD
	var pad = a.controller
	h.box(0,0,1440,900,Color("020710ba"))
	h.frame(h.FULL,Color("081322fc"),h.STEEL)
	h.box(111,86,7,99,tint)
	h.caption(157,125,"STARGATE    /    "+a.Sector.NAMES[s.area].to_upper(),19,tint)
	h.label(155,171,s.title,39,h.ICE,true)
	h.right(1098,149,("LOCKED" if locked else "CLEARED" if won else "OPEN")+"     /     "+a.g.Challenge.NAMES[a.g.difficulty].to_upper(),18,tint,true)
	h.button(h.CLOSE,"Back    [B]" if pad else "Back    [Esc]")
	h.line(156,191,1285,191,h.STEEL)
	preview(h,s,tint)
	var plan = "FLIGHT PLAN"
	if step and step.id==s.id and lead.id!=s.id:
		plan = "LEAD FOR    /    "+registry.get_site(lead.id).title.to_upper()
	h.caption(688,233,plan,18,h.AQUA)
	h.label(687,269,s.brief,20,h.ICE,true)
	h.label(687,301,registry.trail(a.gear,s),17,tint if locked else h.SILVER)
	var loot = reward(s,t)
	var color = Gear.Bio.BIO if loot[0].get("living",false) else h.GOLD
	h.frame(Rect2(688,324,596,110),Color("101e30"),h.LINE)
	h.icon(loot[0],Vector2(740,379),76)
	h.caption(791,352,"ON VICTORY    /    "+Gear.SLOTS[loot[0].slot].to_upper(),16,color)
	h.label(790,383,loot[1],22,h.ICE,true)
	var size = 16
	while size>12 and h.font.get_string_size(loot[2],HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>478:
		size -= 1
	h.label(790,414,loot[2],size,h.SILVER)
	if s.route in ["sector","hive","gauntlet"]:
		h.button(PREV,"‹")
		h.button(NEXT,"›")
		var choice = a.g.Commanders.LEVELS[t.rank] if s.route=="sector" else Gear.SLOTS[t.sample]
		h.middle(985,482,choice,20,h.ICE,true)
		var type = "Patrol strength" if s.route=="sector" else "Reward mount"
		h.middle(985,506,type+("    /    D-pad" if pad else "    /    Left & right"),15,h.SILVER)
	else:
		h.caption(689,477,"TARGET",17,h.SILVER)
		h.label(688,512,s.objective,22,h.ICE,true)
	h.line(157,562,1283,562,h.STEEL)
	var action = "Cross gate    [A]" if pad else "Cross gate    [Enter]"
	if locked:
		var tracking = lead.id==s.id
		h.caption(158,597,"HOW TO UNLOCK",19,h.AQUA)
		h.label(158,630,clue(a,s),18,h.ICE)
		var guide = "Follow the gold arrow to each stop and back, even across sectors."
		if tracking:
			guide = "Following this lead. You can also stop tracking it on the map."
		h.label(158,662,guide,18,h.SILVER)
		action = ("Stop tracking" if tracking else "Track lead")+("    [Y]" if pad else "    [L]")
	else:
		h.caption(158,597,"THROUGH THE GATE",19,h.AQUA)
		var steer = "Left stick to steer     /     X to pulse     /     B to dash     /     Start to refit" if pad else "Mouse or "+a.g.keys.movement()+" to steer     /     Right-click to pulse     /     "+a.g.keys.name(5)+" to dash     /     I to refit"
		h.label(158,630,"Forward flight is automatic.   "+steer,18,h.ICE)
		var hint = "Return here after the flight with your loot and experience."
		var state = a.run.record
		if state.enlisted():
			var name = state.ROSTER[state.escort][0]
			if a.run.guard:
				hint = name+" stays safe in cover. Switch to attack in free flight for gate support."
			else:
				hint = name+" holds the gate. Dash through fire or skim shots to call for "+state.service.SKILLS[state.escort]+"."
		h.label(158,662,hint,18,h.SILVER)
	h.button(h.EXTRA,"Flight school   /   1–2 min"+("    [X]" if pad else "    [F2]"))
	h.button(h.OTHER,"Outfit ship    [RS]" if pad else "Outfit ship    [O]")
	h.button(h.GO,action,true)
