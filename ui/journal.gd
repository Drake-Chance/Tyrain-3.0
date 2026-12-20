extends RefCounted

# Read the existing route records. Opening a page never rolls a piece of gear
# or writes to the player's save.
const Chart = preload("res://world/frontier.gd")
const Gear = preload("res://gear.gd")
const Relics = Gear.Relics
const D = preload("res://world/difficulty.gd")
const Story = preload("res://world/campaign.gd")
const Field = preload("res://world/field.gd")
const Routes = preload("res://routes.gd")
const Command = preload("res://world/commanders.gd")
const Bio = Gear.Bio
const Trophy = Gear.Signature
const ENTRY = Rect2(664,808,341,54)
const PAGES = ["Sector & story","Frontier","Hidden","Endgame","Rift I–V","Ember I–V","Neon I–V"]
const TAGS = ["Sector","Chapter","Planet","Secret","Vault","Carrier","Survival","Overrun","Endurance"]
enum { SECTOR, CHAPTER, PLANET, SECRET, VAULT, HUNT, HIVE, OVERRUN, GAUNTLET }
var groups = []
var counts = []
var cleared = 0
var total = 0
var page = 0
var row = 0

func route(kind,i,name,id,rank=0):
	return {"kind":kind,"i":i,"title":name,"id":id,"rank":rank,"wins":0,"stats":[]}

func open(c):
	var gear = c.pilot.gear
	groups = [[],[],[],[],[],[],[]]
	for i in 3:
		groups[0].append(route(SECTOR,i,Routes.NAMES[i],str(i)))
		groups[2].append(route(SECRET,i,Field.NAMES[i],"secret-"+str(i)))
		groups[3].append(route(HUNT,i,c.Hunt.NAMES[i],"hunt-"+str(i)))
		for rank in range(1,6):
			groups[4+i].append(route(OVERRUN,i,Command.LEVELS[rank],Command.record(i,rank),rank))
	for i in 3:
		groups[0].append(route(CHAPTER,i,Story.TITLES[i],"story-"+str(i)))
		groups[2].append(route(VAULT,i,c.pilot.Vault.NAMES[i],"vault-"+str(i)))
	for i in 4:
		groups[1].append(route(PLANET,i,Chart.NAMES[i],Chart.record(i)))
	groups[3].append(route(HIVE,0,"The Hive","hive"))
	groups[3].append(route(GAUNTLET,0,"Gauntlet","gauntlet"))
	total = 0
	cleared = 0
	counts.clear()
	var next = null
	for g in groups.size():
		var found = 0
		for index in groups[g].size():
			var entry = groups[g][index]
			total += 1
			for level in 4:
				var stats = gear.records.get(D.record(entry.id,level),{"wins":0,"score":0})
				entry.stats.append(stats)
				entry.wins += stats.wins
			if entry.wins>0:
				found += 1
				cleared += 1
			elif next==null:
				next = Vector2i(g,index)
		counts.append(found)
	page = next.x if next!=null else 0
	row = next.y if next!=null else 0

func picked():
	return groups[page][row]

# When a route is locked, the primary action takes the pilot to its first
# playable prerequisite, even when several earlier missions remain.
func destination(gear,item):
	var i = item.i
	match item.kind:
		CHAPTER:
			return groups[0][3+mini(i,Story.unlocked(gear))]
		PLANET:
			if not Chart.unlocked(gear,i):
				return groups[1][1 if Chart.won(gear,0) else 0]
		VAULT,SECRET:
			if not gear.maps[i]:
				return groups[0][i]
			if item.kind==VAULT and not gear.vaults[i]:
				return groups[2][i]
	return item

func go(c):
	var dest = destination(c.pilot.gear,picked())
	c.pilot.sfx("equip")
	match dest.kind:
		CHAPTER:
			c.open(c.Page.STORY)
			c.selection = dest.i
		PLANET:
			c.open(c.Page.CHART)
			c.selection = dest.i
		HIVE:
			c.open(c.Page.HIVE)
		GAUNTLET:
			c.open(c.Page.GAUNTLET)
		_:
			c.open(c.Page.ROUTES)
			c.selection = dest.i
			match dest.kind:
				HUNT: c.toggle_hunts()
				SECRET: c.toggle_chart()
				VAULT: c.toggle_vaults()
				OVERRUN:
					c.rank = dest.rank
					c.Textures.request([Command.ART])

func tab(i):
	return Rect2(74+i*186,163,176,64)

func tile(i):
	return Rect2(74,250+i*83,477,76)

func select(c,g,index=-1):
	page = posmod(g,groups.size())
	row = posmod(index,groups[page].size())
	if index<0:
		row = 0
		for i in groups[page].size():
			if groups[page][i].wins==0:
				row = i
				break
	c.pilot.sfx("tick")

func input(c,ev):
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_ESCAPE,KEY_P: c.back()
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: go(c)
			KEY_LEFT,KEY_A: select(c,page-1)
			KEY_RIGHT,KEY_D,KEY_TAB: select(c,page+1)
			KEY_UP,KEY_W: select(c,page,row+groups[page].size()-1)
			KEY_DOWN,KEY_S: select(c,page,row+1)
			KEY_H: c.change_level()
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT:
		var p = ev.position
		if c.BACK.has_point(p):
			c.back()
		elif c.ACTION.has_point(p):
			go(c)
		elif c.LEVEL.has_point(p):
			c.change_level()
		else:
			for i in groups.size():
				if tab(i).has_point(p):
					select(c,i)
					return
			for i in groups[page].size():
				if tile(i).has_point(p):
					select(c,page,i)
					if ev.double_click:
						go(c)
					return

func prize(c,item):
	var i = item.i
	var relic = i
	match item.kind:
		PLANET: relic = i+3
		SECRET: relic = i+7
		HUNT: relic = Bio.PARENTS[i]
		VAULT:
			var slot = Gear.Affix.SLOTS[i]
			return {"slot":slot,"model":Bio.MODELS[slot],"living":true,"vault":i,"affix":Gear.Affix.TRAITS[i],"level":5+c.pilot.difficulty}
		GAUNTLET:
			var slot = c.pilot.gauntlet.sample
			return {"slot":slot,"model":Bio.MODELS[slot],"living":true,"crown":0,"level":4,"affix":Gear.Affix.CROWN[slot]}
		HIVE:
			var slot = c.pilot.hive.sample
			return {"slot":slot,"model":Bio.MODELS[slot],"living":true}
		OVERRUN:
			return {"slot":Trophy.SLOTS[i],"model":Trophy.MODELS[i],"signature":i}
	var part = {"slot":Relics.SLOTS[relic],"model":Relics.MODELS[relic],"relic":relic}
	if item.kind==HUNT:
		part.living = true
	return part

func tip(c,item):
	var i = item.i
	match item.kind:
		SECTOR:
			return "Destroy both red escorts before each freighter for extra spores."
		CHAPTER:
			return ["Collect four green rings. Cover the ferry from incoming mines.",
				"Break five generators. Shoot twelve mines before they close in.",
				"Shoot down twelve mines and cover the ferry into the city."][i]
		PLANET:
			return ["Shatter 12 ice mines","Destroy 8 freight cars","Break 14 bloom pods","Destroy 7 power coils"][i]+" for a bonus chip and 150 scrap."
		SECRET:
			return Field.ORDERS[i]+" and survive until extraction."
		VAULT:
			return "Break both seals twice. "+c.pilot.Vault.HINTS[i]
		HUNT:
			return "Disable engines, deck guns and tower before the jump at 3:30."
		GAUNTLET: return "Beat seven flagships in a row. Each has a 75s timer."
		HIVE:
			return "Save your spores through four chambers and kill the Empress."
		_:
			return "Down two commanders and defeat the flagship for this weapon."

func instruction(c,item,target):
	var i = item.i
	if item.id!=target.id:
		match target.kind:
			SECTOR: return "Break the gold dish during a descent in "+target.title+"."
			SECRET: return "Destroy all six marked targets. Fly through the gold ring."
			PLANET:
				if i==3 and target.i==1:
					return "Clear Red Mesa or Nacre to reach the Boneyard."
		return "Clear "+target.title+" to advance."
	match item.kind:
		OVERRUN: return "Level %d    /    "%[item.rank+5]+Trophy.EFFECTS[i]
		GAUNTLET: return "Choose a living prize with a trait. Each risk adds a level."
		HIVE: return "Pick any living part in the briefing. Victory earns it at level %d."%(7+c.pilot.difficulty)
		VAULT: return "Level %d    /    "%(5+c.pilot.difficulty)+Bio.NAMES[Gear.Affix.SLOTS[i]]+" with "+Gear.Affix.NAMES[Gear.Affix.TRAITS[i]]
		HUNT: return "Level 4    /    "+Relics.NAMES[Bio.PARENTS[i]]+" with "+Bio.NAMES[Relics.SLOTS[Bio.PARENTS[i]]]
	return Relics.RULES[prize(c,item).relic][0]

func panorama(c,item,rect):
	var i = item.i
	var t = c.Textures
	var center = rect.get_center()
	match item.kind:
		CHAPTER:
			c.draw_texture_rect_region(t.fetch(Story.CHAPTERS),rect,Rect2(0,i*417+50,1254,306))
		PLANET:
			c.draw_texture_rect_region(t.fetch(Chart.MAPS[i]),rect,Rect2(0,630,941,224),Color(.64,.72,.84))
			var span = Chart.ARMADA[i][0].size
			var scale = 170.0/span.y
			c.draw_texture_rect_region(t.fetch(Chart.FLEET),Rect2(center-span*scale*.5,span*scale),Chart.ARMADA[i][0])
		VAULT:
			c.pilot.Vault.backdrop(c,i,rect,370,123)
			c.pilot.Vault.sprite(c,i,center,147)
		SECRET,HUNT:
			c.draw_texture_rect_region(t.fetch(c.pilot.TERRAIN[i]),rect,Rect2(0,650,941,224))
			if item.kind==HUNT:
				c.draw_rect(rect,Color("05163196"))
				c.Hunt.sprite(c,i,center,.174,Color.WHITE)
		GAUNTLET:
			c.sector_image(0,rect)
			c.draw_rect(rect,Color("130f22a8"))
			for n in 3:
				c.gauntlet_menu.portrait(c,c.pilot,2*n,center+Vector2((n-1)*198,7),132)
		HIVE:
			var pic = t.fetch(c.pilot.Hive.Terrain)
			c.draw_texture_rect_region(pic,rect,Rect2(0,320,pic.get_width(),pic.get_width()*.24))
			c.pilot.Hive.sprite(c,c.pilot.Hive.MOTH,center,159)
		_:
			c.sector_image(i,rect)
			if item.kind==OVERRUN:
				c.draw_rect(rect,Color("0a052b78"))
				c.pilot.command.sprite(c,i,center,152,Color.WHITE)

func draw(c):
	var gear = c.pilot.gear
	var pad = c.pilot.controls.pad
	var item = picked()
	var target = destination(gear,item)
	var part = prize(c,item)
	var locked = item.id!=target.id
	c.subpage("Pilot journal","")
	c.right(1364,70,"%d / %d   cleared across all difficulties"%[cleared,total],19,c.ICE,true)
	c.meter(957,92,408,cleared/float(total),c.GREEN,8)
	for i in groups.size():
		var r = tab(i)
		var color = c.ORANGE if i==page else c.ICE
		var hot = r.has_point(c.get_local_mouse_position())
		c.frame(r,Color("382521") if i==page else Color("172e47") if hot else c.PANEL,color if i==page else c.STEEL)
		c.middle(r.get_center().x,191,PAGES[i],19,color,true)
		c.middle(r.get_center().x,215,"%d / %d"%[counts[i],groups[i].size()],15,c.GREEN if counts[i]==groups[i].size() else c.SILVER,true)
	for i in groups[page].size():
		var entry = groups[page][i]
		var r = tile(i)
		var unavailable = entry.id!=destination(gear,entry).id
		var hot = r.has_point(c.get_local_mouse_position())
		var hue = c.GREEN if entry.wins else c.ORANGE if unavailable else c.DIM
		var cy = r.get_center().y
		c.frame(r,Color("143449") if i==row else Color("16263c") if hot else c.PANEL,c.AQUA if i==row else c.LINE)
		if i==row:
			c.box(74,r.position.y,5,76,c.AQUA)
		c.icon(prize(c,entry),Vector2(123,cy),58)
		c.caption(167,cy-6,TAGS[entry.kind].to_upper(),16,c.AQUA if i==row else c.SILVER)
		c.label(166,cy+21,entry.title,22,c.ICE,true)
		c.right(524,cy+6,"Cleared" if entry.wins else "Locked" if unavailable else "Open",16,hue,true)
	var art = Rect2(578,250,787,193)
	panorama(c,item,art)
	c.box(578,438,787,5,c.AQUA)
	c.cut_panel(Rect2(592,264,294,45),Color("07111bf0"),9)
	c.caption(612,294,(Routes.NAMES[item.i] if item.kind==OVERRUN else TAGS[item.kind]).to_upper()+"   /   "+("LOCKED" if locked else "AVAILABLE"),19,c.ORANGE if locked else c.AQUA)
	c.frame(Rect2(578,443,787,155),c.PANEL)
	c.icon(part,Vector2(655,522),109)
	c.label(730,482,gear.title(part) if item.kind!=HIVE else "Living part of your choice",25,c.ICE,true)
	c.label(730,519,tip(c,item),18,c.SILVER)
	c.label(730,563,instruction(c,item,target),18,c.ORANGE if locked else c.GREEN,true)
	for level in 4:
		var stats = item.stats[level]
		var x = 578+level*199
		c.frame(Rect2(x,614,190,126),c.PANEL,c.AQUA if level==c.pilot.difficulty else c.STEEL)
		c.caption(x+16,647,D.NAMES[level].to_upper(),19,c.AQUA if level==c.pilot.difficulty else c.SILVER)
		c.label(x+16,684,str(stats.score) if stats.score else "—",24,c.ICE,true)
		c.label(x+16,719,"%d clear%s"%[stats.wins,"" if stats.wins==1 else "s"],16,c.GREEN if stats.wins else c.DIM)
	c.label(264,818,"D-pad    /    Browse" if pad else "Left / Right   •   Up / Down",17,c.SILVER)
	c.difficulty_button()
	c.right(1081,818,target.title,18,c.ORANGE if locked else c.AQUA,true)
	c.button(c.ACTION,("Next step" if locked else "Briefing")+("    [A]" if pad else "    [Enter]"),true)
