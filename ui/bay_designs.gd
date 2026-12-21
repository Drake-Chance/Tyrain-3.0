extends RefCounted

# Fixed blueprints and the selected living item's own strain share the
# Craft catalogue. Buying a part and changing an existing copy are separate
# rows. Only Parts can install the result.
const Gear = preload("res://gear.gd")
const Bio = Gear.Bio
const Strain = Bio.Strain
const Fit = preload("res://ui/fit_preview.gd")
const PORTS = Gear.Loadouts.MOUNTS
const RECIPE_START = {0:0,1:6,8:9,9:12}
var choices = []
var slot = 0
var grow = 0
var owned = null
var address = -1
var strain = 0
var current = 0
var preview = {}
var changes = []

func enter(h,c,index=-1,sound=false):
	c.mount = h.port
	slot = h.gear.mount_type(h.port)
	grow = Gear.NAMES[slot].size()
	choices.clear()
	for model in grow+1:
		choices.append(h.g.yard.blueprint(slot,model))
	var item = h.item()
	owned = item if Bio.alien(item) else null
	address = h.source if h.picked() else h.port
	if owned:
		choices.append(owned)
	current = Strain.id(owned)
	if index<0:
		index = grow+1 if owned else item.model if item else 0
	select(h,c,index,sound)

func evolving(c):
	return c.row==grow+1

func select(h,c,index,sound=true):
	c.row = posmod(index,choices.size())
	strain = current
	refresh(h,c,sound)

func set_strain(h,c,n):
	strain = posmod(n,Strain.NAMES.size())
	refresh(h,c,true)

func refresh(h,c,sound):
	h.cancel()
	c.proposal = choices[c.row].duplicate(true)
	if evolving(c):
		Strain.change(c.proposal,strain)
	c.project(h)
	preview = Fit.project(h.gear,c.proposal,c.mount)
	if evolving(c):
		# Isolate this strain's impact even when previewing a spare. A swap
		# would otherwise hide it behind unrelated level and chip changes.
		var base = h.candidate.duplicate()
		base[PORTS.find(c.mount)] = owned
		var before = h.gear.stats_for(base)
		changes.clear()
		for i in before.size():
			if before[i]!=preview.after[i]:
				changes.append([i,before[i],preview.after[i]])
	if sound:
		h.g.sfx("tick")

func price(h,c):
	if evolving(c):
		return [0,Strain.COST if strain else 0]
	if c.row==grow:
		return [h.g.yard.CULTURE,h.g.yard.SPORES]
	return [h.g.yard.PRICE,0]

func cost(h,c):
	var fee = price(h,c)
	var text = "%d scrap"%fee[0] if fee[0] else ""
	if fee[1]:
		text += (" + " if text else "")+("%d spore"%fee[1])+("s" if fee[1]!=1 else "")
	return text if text else "Free"

func unchanged(h,c):
	if c.mount!=h.port:
		return false
	return not evolving(c) or (is_same(h.gear.at(address),owned) and is_same(h.item(),owned) and Strain.id(owned)==current)

func problem(h,c):
	if h.g.flying or h.field():
		return "Finish the gate flight to use Designs."
	if evolving(c):
		if current==strain:
			return "Choose a different strain to evolve this copy."
	elif h.gear.free_slot()<0:
		return "Free a slot in Cargo or Stash before building."
	var fee = price(h,c)
	var missing = fee[1]-h.gear.spores
	if missing>0:
		return "Win flights to earn %d more spore%s."%[missing,"s" if missing!=1 else ""]
	if h.gear.scrap<fee[0]:
		return "Earn %d more scrap."%(fee[0]-h.gear.scrap)
	return ""

func request(c):
	return "design/%d/%d/%d/%d/%d"%[address,c.mount,c.row,current,strain]

func build(h,c):
	if not unchanged(h,c):
		enter(h,c)
		h.notice("Selection changed. Review this part before spending.",false)
		return
	var reason = problem(h,c)
	if reason:
		h.notice(reason,false)
		return
	var title = h.gear.title(c.proposal)
	var action = "Grow" if c.row==grow else "Build"
	var message = "%s %s for %s?"%[action,title,cost(h,c)]
	if evolving(c):
		message = "Change %s to %s for %s?"%[title,Strain.NAMES[strain],cost(h,c).to_lower()]
	if not h.ask(request(c),message+"   Confirm to apply."):
		return
	var fee = price(h,c)
	h.gear.scrap -= fee[0]
	h.gear.spores -= fee[1]
	if evolving(c):
		# Loadouts hold references. Mutation of the real copy preserves its
		# address, pins, traits, chip, mastery and every saved build.
		Strain.change(owned,strain)
		current = strain
		refresh(h,c,false)
		h.changed("%s now has the %s strain."%[title,Strain.NAMES[strain]])
		c.project(h)
		return
	var destination = h.gear.free_slot()
	h.gear.put(destination,c.proposal.duplicate(true))
	h.inspect(destination,c.mount)
	h.switch("parts")
	var bay = "Cargo" if destination<Gear.CAPACITY else "Stash"
	h.changed("%s ready in %s. Equip to fit it."%[title,bay])

func entry(i):
	var spacing = 424/choices.size()
	return Rect2(548,286+i*spacing,362,spacing-5)

func option(i):
	return Rect2(956+i*150,434,141,47)

func click(h,c,p):
	for i in choices.size():
		if entry(i).has_point(p):
			select(h,c,i)
			return true
	if evolving(c):
		for i in 3:
			if option(i).has_point(p):
				set_strain(h,c,i)
				return true
	if c.BUILD.has_point(p):
		build(h,c)
		return true
	return false

func key(h,c,code):
	match code:
		KEY_UP,KEY_DOWN:
			select(h,c,c.row+(-1 if code==KEY_UP else 1))
		KEY_LEFT,KEY_RIGHT:
			var step = -1 if code==KEY_LEFT else 1
			if evolving(c):
				set_strain(h,c,strain+step)
			else:
				select(h,c,c.row+step)
		KEY_ENTER,KEY_KP_ENTER:
			build(h,c)
		_:
			return false
	return true

func description(part):
	var result = Bio.describe(part)
	if result:
		return result
	return Gear.RECIPES[RECIPE_START[slot]+part.model][3]

func ink(item):
	var family = Bio.family(item)
	return Strain.color(item) if Bio.alien(item) else Bio.COLORS[family] if family>=0 else Color(Gear.COLORS[item.tier])

func location():
	return "Fitted" if address in PORTS else "Cargo %02d"%(address+1) if address<Gear.CAPACITY else "Stash %02d"%(address-Gear.RESERVE+1)

func catalogue(h,c):
	h.caption(556,270,h.NAMES[PORTS.find(c.mount)].to_upper(),17,h.AQUA)
	h.right(901,270,"D-pad up / down" if h.pad else "Up / down",16,h.SILVER)
	for i in choices.size():
		var part = choices[i]
		var r = entry(i)
		var selected = c.row==i
		var hover = not h.pad and r.has_point(h.mouse)
		var tint = ink(part)
		h.frame(r,h.PANEL.lerp(tint,.13 if selected else .06 if hover else .0),tint if selected else h.SILVER if hover else h.LINE)
		if selected:
			h.box(r.position.x,r.position.y,4,r.size.y,tint)
		var y = r.get_center().y
		var big = r.size.y>=70
		var tag = "Evolve" if i>grow else "Grow" if i==grow else "Build"
		h.icon(part,Vector2(585,y),minf(51 if Strain.id(part) else 63,r.size.y-3))
		h.fit_text(623,y-5 if big else y+7,h.gear.title(part),189,19,h.ICE,true)
		h.right(893,y-5 if big else y+6,tag,16,tint,true)
		if big:
			var note = description(part) if i<=grow else location()+"    /    "+Strain.NAMES[current]+"    /    Lv %d"%part.level
			h.fit_text(623,y+20,note,271,16,h.SILVER)
	h.line(556,719,901,719,h.LINE)
	h.fit_text(556,747,"Designs have fixed bonuses.",345,17,h.ICE,true)
	var help = "Choose a living part in Parts to evolve it." if not owned else "Evolve changes only the copy in "+location()+"." if h.picked() else "Evolve changes the fitted copy."
	h.fit_text(556,775,help,345,16,h.SILVER)

func fixed(h,c):
	var part = c.proposal
	var tint = ink(part)
	var family = Bio.family(part)
	var role = Bio.LINES[family] if family>=0 else Gear.RECIPES[RECIPE_START[slot]+part.model][2]
	c.hero(h,tint,role+"   /   Level 1")
	h.fit_text(957,395,description(part),438,18,h.ICE,true)
	var extra = []
	for key in part.mods:
		var id = int(key)
		extra.append("+%d%s %s"%[part.mods[key],Gear.UNITS[id],Gear.STATS[id].to_lower()])
	h.fit_text(957,424,"Fixed bonuses    /    "+"    ".join(extra),438,17,tint)
	var note = "Choose Weapons or Support for random bonuses."
	if family==3:
		note = "Grows pinned with the Native strain."
	elif family>=0:
		var n = preview.families[family]
		note = "%s  ×%d    /    %s at 3    /    %s at 5"%[role,n,Bio.BONUSES[family][0],Bio.BONUSES[family][1]]
	h.fit_text(957,453,note,438,16,h.SILVER)
	h.line(957,470,1396,470,h.LINE)
	h.caption(957,498,"IF FITTED",16,h.SILVER)
	h.right(1396,498,"Replacing "+h.gear.title(preview.old) if preview.old else "Empty mount",16,h.SILVER)
	stat_table(h,preview.changes,528,5)
	var effect = Fit.breakpoint_note(preview)
	if not effect and family==3:
		effect = "Brood  ×%d    /    Two parts hatch a swarm every 8 kills."%preview.families[family]
	h.fit_text(957,662,effect,438,16,tint,true)

func evolution(h,c):
	var tint = Strain.TINT[strain]
	c.hero(h,tint,location()+"   /   Level %d"%owned.level)
	h.fit_text(957,392,description(owned),438,17,h.ICE,true)
	h.caption(957,421,"STRAIN",16,h.SILVER)
	h.right(1396,421,"D-pad left / right" if h.pad else "Left / right",16,h.SILVER)
	for i in 3:
		var r = option(i)
		var color = Strain.TINT[i]
		var hover = not h.pad and r.has_point(h.mouse)
		h.frame(r,h.PANEL.lerp(color,.14 if i==strain else .05),color if i==strain else h.SILVER if hover else h.LINE)
		if i==strain:
			h.box(r.position.x,r.end.y-4,r.size.x,4,color)
		h.middle(r.get_center().x,464,Strain.NAMES[i],18,color,true)
	var effect = Strain.describe(slot,strain) if strain else Strain.EFFECT[Strain.NATIVE]
	if strain and current:
		effect = "Compared to Native    /    "+effect
	h.fit_text(957,507,effect,438,17,tint,true)
	for i in [1,2]:
		var total = Strain.count(h.candidate,i)
		var color = Strain.TINT[i] if total>=Strain.NEED else h.SILVER
		var y = 511+i*26
		h.label(957,y,"%s  %d / 3"%[Strain.NAMES[i],total],16,color,true)
		h.fit_text(1063,y,Strain.EFFECT[i],334,16,color)
	h.line(957,581,1396,581,h.LINE)
	h.caption(957,608,"IF FITTED",16,h.SILVER)
	if current==strain:
		h.right(1396,608,"Brood  ×%d"%preview.families[3],17,tint,true)
		h.label(957,636,"2 living parts hatch a swarm every 8 kills.",16,h.SILVER)
		h.label(957,661,"4 living parts also repair 12 hull per swarm.",16,h.SILVER)
	else:
		h.right(1396,608,"%s  to  %s"%[Strain.NAMES[current],Strain.NAMES[strain]],17,tint,true)
		stat_table(h,changes,636,2)

func stat_table(h,rows,y,limit):
	var columns = 1 if rows.size()<=limit else 2
	Fit.table(h,{"changes":rows},957,y,451/columns,columns,limit,26)

func draw(h,c):
	catalogue(h,c)
	if evolving(c):
		evolution(h,c)
	else:
		fixed(h,c)
	var reason = problem(h,c)
	var note = "This copy keeps its level, chip and saved builds." if evolving(c) else "Choose Equip in Parts when it's ready."
	var locked = reason and not (evolving(c) and strain==current and not h.field())
	h.fit_text(957,699,reason if reason else note,438,17,h.ORANGE if locked else h.SILVER)
	var title = "Grow" if c.row==grow else "Build"
	if evolving(c):
		title = "Change to "+Strain.NAMES[strain]
	if h.confirmation==request(c):
		title = "Confirm"
	var label = "%s   /   %s"%[title,cost(h,c)]
	if evolving(c) and strain==current:
		label = Strain.NAMES[current]+" strain active"
	h.action(c.BUILD,label if reason else h.short(label,"Enter","A"),not reason,not reason)
