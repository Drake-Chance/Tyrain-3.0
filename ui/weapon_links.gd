extends RefCounted

const Fit = preload("res://world/loadouts.gd")
const Combo = preload("res://world/reactions.gd")
const TAB = Rect2(1121,157,247,61)
const PICK = Rect2(1058,781,310,68)
var shown = false
var index = 0

func open(menu):
	index = maxi(0,Combo.MOUNTS.find(menu.mount))
	shown = true
	menu.reset()
	menu.game.sfx("equip")

func jump(menu):
	menu.mount = Combo.MOUNTS[index]
	var part = menu.game.gear.at(Fit.MOUNTS[menu.mount])
	menu.chip = part.get("chip",0) if part else 0
	shown = false
	menu.reset()
	menu.game.sfx("tick")

func tile(i):
	return Rect2(72+i*261,182,251,110)

func input(menu,event):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_L,KEY_ESCAPE,KEY_K,KEY_TAB:
				shown = false
				menu.game.sfx("tick")
			KEY_ENTER,KEY_KP_ENTER:
				jump(menu)
			KEY_LEFT,KEY_A,KEY_UP,KEY_W:
				index = posmod(index-1,5)
				menu.game.sfx("tick")
			KEY_RIGHT,KEY_D,KEY_DOWN,KEY_S:
				index = posmod(index+1,5)
				menu.game.sfx("tick")
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:
				index = event.keycode-KEY_1
				jump(menu)
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if menu.BACK.has_point(event.position):
			shown = false
			menu.game.sfx("tick")
		elif PICK.has_point(event.position):
			jump(menu)
		else:
			for i in 5:
				if tile(i).has_point(event.position):
					index = i
					jump(menu)
					return

func preview(menu,parts):
	var socket = Combo.MOUNTS.find(menu.mount)
	var text = "Level 4 unlocks a socket. Remove a chip to reuse it."
	if socket>=0:
		var fitted = Combo.read(parts)
		var effects = []
		for i in 5:
			var n = Combo.pair(menu.chip,fitted[i])
			if n>=0 and i!=socket and not Combo.NAMES[n] in effects:
				effects.append(Combo.NAMES[n])
		if effects:
			text = "With "+Fit.NAMES[menu.chip]+"    /    "+"    +    ".join(effects)
		else:
			text = "Mix chip colors across weapons to trigger reactions."
	menu.label(482,213,text,17,menu.SILVER)
	menu.button(TAB,"Weapon links   [RB]" if menu.game.controls.pad else "Weapon links   [L]")

func draw(c,gear):
	var pad = c.game.controls.pad
	var parts = gear.equipped+gear.supports
	var colors = Combo.read(parts)
	var matches = 0
	c.box(0,0,1440,900,c.INK)
	c.caption(73,48,"LOADOUTS    /    CHIP SOCKETS",17,c.ORANGE)
	c.label(70,108,"Weapon links",44,c.ICE,true)
	c.label(73,149,"Hit one enemy with two different chip colors within 1.65s. The second weapon triggers the effect.",19,c.SILVER)
	for i in 5:
		var r = tile(i)
		var x = r.position.x
		var p = parts[Combo.MOUNTS[i]]
		var color = Fit.COLOR[colors[i]] if colors[i]>=0 else c.DIM
		var hover = r.has_point(c.get_local_mouse_position())
		c.frame(r,c.PANEL.lerp(color,.14 if i==index or hover else .02),c.AQUA if i==index else c.STEEL if hover else c.LINE)
		c.box(x,288,251,4,color)
		if p:
			c.icon(p,Vector2(x+42,237),78)
		c.label(x+86,217,Combo.LABEL[i],17,c.ICE,true)
		c.label(x+86,248,Fit.NAMES[colors[i]] if colors[i]>=0 else "Open" if p and p.level>=4 else "Locked" if p else "No gear",19,color,true)
		c.label(x+86,273,"Lv. %d"%p.level if p else "Empty mount",15,c.SILVER)
		if colors[i]>=0:
			Fit.icon(c,colors[i],Vector2(x+217,236),50)
	for n in 6:
		var x = 72+655*(n%2)
		var y = 327+132*(n/2)
		var live = Combo.matches(colors,n)
		var tint = Combo.TINT[n]
		var pair = Combo.PAIRS[n]
		if live:
			matches += 1
		c.frame(Rect2(x,y,641,117),c.PANEL.lerp(tint,.07 if live else 0.0),Color(tint,.75) if live else c.LINE)
		c.line(x+53,y+58,x+125,y+58,tint if live else c.STEEL,3)
		for j in 2:
			var point = Vector2(x+47+j*76,y+58)
			var key = pair[j]
			c.ring(point.x,point.y,34,Fit.COLOR[key] if key in colors else c.STEEL,1.5)
			Fit.icon(c,key,point,65)
			if key not in colors:
				c.draw_circle(point,32,Color("041020a0"))
		c.label(x+177,y+39,Combo.NAMES[n],23,tint if live else c.ICE,true)
		c.right(x+619,y+38,"LINKED" if live else Fit.NAMES[pair[0]]+" + "+Fit.NAMES[pair[1]],15,c.GREEN if live else c.DIM,true)
		c.label(x+178,y+75,Combo.EFFECT[n],17,c.ICE if live else c.SILVER)
		c.label(x+178,y+99,"Triggered %d times"%c.game.reactions.counts[n] if c.game.flying and live else Fit.NAMES[pair[0]]+" + "+Fit.NAMES[pair[1]] if live else "Fit both colors to weapons",14,c.DIM)
	c.right(1367,96,"%d / 6   LINKED"%matches,22,c.GREEN if matches else c.DIM,true)
	c.line(72,764,1368,764,c.STEEL)
	c.button(c.BACK,"‹   Sockets   [B]" if pad else "‹   Sockets   [Esc]")
	c.button(PICK,"Edit socket    [A]" if pad else "Edit socket    [Enter]",true)
	c.middle(690,817,"All links share a 1.4s cooldown. Armor chips still count toward sets.",16,c.SILVER)
	c.middle(690,842,"Select a weapon with the D-pad." if pad else "Click a weapon or press 1–5 to change its chip.",15,c.DIM)
