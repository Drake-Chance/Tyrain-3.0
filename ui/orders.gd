extends RefCounted

const ENTRY = Rect2(527,63,258,55)
const BACK = Rect2(74,782,243,62)
const APPLY = Rect2(1038,782,328,62)
const RULES = ["Keep new parts","Salvage common","Salvage common and rare"]
const INFO = ["Store new parts while space remains.","Common parts give 12 scrap on pickup.","Common parts give 12 scrap. Rare parts give 24."]
var active = false
var choice = -1
var rule = 0
var armed = false

func open(c):
	c.confirm = false
	choice = c.game.gear.priority_slot
	rule = c.game.gear.auto_salvage
	active = true
	armed = false
	c.game.sfx("equip")

func select(c,index,policy):
	choice = posmod(index+1,11)-1
	rule = posmod(policy,3)
	armed = false
	c.game.sfx("tick")

func save(c):
	var gear = c.game.gear
	if rule>gear.auto_salvage and not armed:
		armed = true
		c.game.sfx("tick")
		return
	gear.priority_slot = choice
	gear.auto_salvage = rule
	c.game.persist()
	active = false
	armed = false
	c.status = "Loot rules saved"
	c.game.sfx("equip")

func cancel(c):
	if armed:
		armed = false
	else:
		active = false
	c.game.sfx("tick")

func tile(i):
	if i<0:
		return Rect2(74,216,594,52)
	return Rect2(74+301*(i%2),278+89*(i/2),293,81)

func mode(i):
	return Rect2(733,452+65*i,602,56)

func handle(c,ev):
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_L,KEY_R,KEY_ESCAPE: cancel(c)
			KEY_LEFT,KEY_A: select(c,choice-1,rule)
			KEY_RIGHT,KEY_D: select(c,choice+1,rule)
			KEY_UP,KEY_W: select(c,9 if choice<0 else -1 if choice<2 else choice-2,rule)
			KEY_DOWN,KEY_S: select(c,0 if choice<0 else -1 if choice>=8 else choice+2,rule)
			KEY_TAB: select(c,choice,rule-1 if c.game.controls.pad or ev.shift_pressed else rule+1)
			KEY_C: select(c,choice,rule+1)
			KEY_1,KEY_2,KEY_3: select(c,choice,ev.keycode-KEY_1)
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: save(c)
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT:
		var p = ev.position
		if BACK.has_point(p):
			cancel(c)
		elif APPLY.has_point(p):
			save(c)
		else:
			for i in range(-1,10):
				if tile(i).has_point(p):
					select(c,i,rule)
					return
			for i in 3:
				if mode(i).has_point(p):
					select(c,choice,i)
					return

func draw(c):
	var game = c.game
	var gear = game.gear
	var pad = game.controls.pad
	var pointer = c.get_local_mouse_position()
	c.draw_texture_rect(c.Textures.fetch(game.SKY),Rect2(0,0,1440,900),false,Color(.31,.44,.62))
	c.box(0,0,1440,900,Color("020b19ae"))
	c.caption(74,53,"MANAGE STORAGE    /    NEW PICKUPS",18,c.ORANGE)
	c.label(73,110,"Loot rules",44,c.ICE,true)
	c.right(1366,78,"%d    SCRAP"%gear.scrap,23,c.ORANGE,true)
	c.right(1366,111,"Stored parts and mission rewards stay unchanged.",18,c.SILVER)
	c.line(74,143,1366,143,c.LINE)
	c.caption(74,192,"PRIORITY MOUNT",21,c.AQUA)
	c.right(667,192,"D-pad" if pad else "Arrow keys",16,c.SILVER)
	for i in range(-1,10):
		var rect = tile(i)
		var selected = i==choice
		var hot = rect.has_point(pointer)
		var tint = c.AQUA if selected else c.ICE
		c.frame(rect,Color("153549") if selected else Color("192b42") if hot else c.PANEL,c.AQUA if selected else c.STEEL)
		if i<0:
			c.middle(371,249,"No priority",19,tint,true)
		else:
			var pos = rect.position
			var item = {"slot":i,"model":0}
			c.icon(item,pos+Vector2(54,40),68)
			c.label(pos.x+101,pos.y+48,gear.SLOTS[i],20,tint,true)
		if selected:
			c.chevron(rect.get_center()+Vector2(rect.size.x*.5-24,0),tint,.85)
	c.frame(Rect2(704,167,662,216),c.PANEL,c.STEEL)
	if choice>=0:
		var count = gear.NAMES[choice].size()
		for i in count:
			c.icon({"slot":choice,"model":i},Vector2(1035+(i-(count-1)*.5)*95,225),82)
		c.middle(1035,305,"Every third random drop fits this mount.",20,c.GREEN,true)
		c.middle(1035,346,"Green arrows mark matching parts. They skip auto-salvage.",17,c.SILVER)
	else:
		c.middle(1035,230,"All mounts have their usual odds.",23,c.ICE,true)
		c.middle(1035,288,"Choose a mount to focus random enemy and crate drops.",18,c.SILVER)
		c.middle(1035,324,"Living gear and specialist drops keep their usual rules.",18,c.SILVER)
	c.caption(733,429,"AUTO-SALVAGE",20,c.ORANGE)
	c.right(1335,429,"LB / RB" if pad else "1–3   /   Choose",17,c.SILVER)
	for i in 3:
		var r = mode(i)
		c.frame(r,Color("3d281e") if i==rule else Color("192b42") if r.has_point(pointer) else c.PANEL,c.ORANGE if i==rule else c.LINE)
		c.label(766,r.position.y+35,RULES[i],19,c.ORANGE if i==rule else c.ICE,true)
		if i==rule:
			c.right(1309,r.position.y+35,"SELECTED",15,c.ORANGE,true)
	c.label(734,686,INFO[rule],18,c.ICE,true)
	c.label(734,719,"Only new level 1 drops qualify. Full bays still handle overflow.",17,c.SILVER)
	c.line(74,754,1366,754,c.STEEL)
	c.button(BACK,"Cancel    [B]" if pad else "Cancel    [Esc]")
	c.middle(677,820,"Confirm automatic salvage on pickup." if armed else "Settings apply to future pickups.",18,c.ORANGE if armed else c.SILVER,true)
	c.button(APPLY,("Confirm" if armed else "Apply")+("    [A]" if pad else "    [Enter]"),true)
