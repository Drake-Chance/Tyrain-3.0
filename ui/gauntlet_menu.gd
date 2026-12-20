extends RefCounted

const Textures = preload("res://world/textures.gd")
const GOLD = Color("ffcb6c")
const DANGER = Color("ff6748")
const START = Rect2(502,664,438,62)

func input(c,event):
	# Both briefings use the same ten-slot selector and row of buttons.
	c.hive_menu.input(c,event)

func portrait(c,g,i,center,width):
	var data = g.gauntlet.art(g,i)
	var atlas = g.Frontier.FLEET if g.gauntlet.ORDER[i]>=0 else g.FLEET
	var d = data[0].size*width/data[0].size.x
	c.draw_texture_rect(c.pilot.glow if c!=g else g.glow,Rect2(center-d*.82,d*1.64),false,Color(data[3],.29))
	c.draw_texture_rect_region(Textures.fetch(atlas),Rect2(center-d*.5,d),data[0])

func draw(c):
	var g = c.pilot
	var run = g.gauntlet
	var best = g.gear.records.get(g.Challenge.record("gauntlet",g.difficulty),{})
	c.subpage("Flagship gauntlet","ENDGAME     /     7 flagships     •     75 seconds each     •     Level 7+ gear recommended")
	c.difficulty_button()
	c.frame(Rect2(74,170,651,565),c.PANEL,c.STEEL)
	c.box(75,171,649,277,Color("060f20"))
	for i in 7:
		var p = Vector2(176+i%4*148,252) if i<4 else Vector2(250+(i-4)*148,382)
		portrait(c,g,i,p,113)
	c.box(75,460,649,3,DANGER)
	c.caption(103,509,"ONE SHIP     /     SEVEN FIGHTS",23,DANGER)
	c.label(102,545,"Hull damage and cooldowns carry over. Take a repair",20,c.ICE,true)
	c.label(102,574,"after each win or risk a stronger enemy for better loot.",20,c.ICE,true)
	c.label(102,618,"The run ends if time runs out or you lose your ship.",17,c.SILVER)
	c.line(102,650,698,650,c.LINE)
	c.caption(102,697,"CLEARS   %d"%best.get("wins",0),19,c.SILVER)
	c.right(698,697,"BEST     %08d"%best.get("score",0),20,GOLD,true)
	c.frame(Rect2(755,170,612,565),c.PANEL,c.STEEL)
	c.caption(784,219,"CHOOSE A CROWNED PART",21,GOLD)
	var index = c.selection
	c.right(1332,219,"D-pad" if g.controls.pad else "1–0   /   Arrows",16,c.SILVER)
	for i in 10:
		var r = c.hive_menu.slot(i)
		var active = index==i
		c.frame(r,Color("322a24") if active else c.INK,GOLD if active else c.STEEL if r.has_point(c.get_local_mouse_position()) else c.LINE)
		var reward = c.hive_menu.mock(i)
		reward.crown = 0
		c.icon(reward,r.get_center(),80)
		if active:
			c.box(r.position.x+4,r.end.y-6,r.size.x-8,4,GOLD)
	var affix = g.Gear.Affix.CROWN[index]
	var chip = index%4
	c.label(783,505,g.Gear.Bio.NAMES[index],28,g.Gear.Bio.BIO,true)
	c.right(1333,504,g.gear.SLOTS[index],18,c.SILVER,true)
	c.label(783,540,g.Gear.Bio.EFFECT[index],17,c.ICE)
	c.line(784,568,1334,568,c.STEEL)
	c.caption(784,607,"ON CLEAR",17,GOLD)
	c.right(1332,606,"Level 4   +   "+g.Gear.Affix.NAMES[affix]+" trait",18,g.Gear.Affix.COLORS[affix],true)
	c.caption(784,650,"PER RISK",17,GOLD)
	c.right(1332,650,"+1 level    /    +125 scrap    /    +1 spore",17,c.ICE,true)
	c.caption(784,694,"3 RISKS",17,GOLD)
	c.right(1332,694,g.gear.builds.NAMES[chip]+" chip fitted",18,g.gear.builds.COLOR[chip],true)
	c.button(c.LOADOUT,"Outfitting   [X]" if g.controls.pad else "Outfitting   [I]")
	c.button(c.ACTION,"Launch   [A]" if g.controls.pad else "Launch    [Enter]",true)

func bar(g):
	var run = g.gauntlet
	g.label(46,839,"Flight paused" if g.flying else "Gauntlet",19,g.ICE,true)
	g.label(46,864,"Refit your ship" if g.flying else "1–3   Free flight",15,g.DIM)
	g.frame(Rect2(235,815,846,64),Color(GOLD,.11),GOLD)
	g.label(257,855,"Gauntlet    /    "+("Fight %d of 7"%(run.stage+1) if g.flying else "Seven flagships"),21,g.ICE,true)
	g.right(1055,855,"Crowned "+g.Gear.Bio.NAMES[run.sample],17,GOLD,true)

static func card(i):
	return Rect2(278+i*453,400,431,209)

func decision(g,event):
	var run = g.gauntlet
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
				run.accept(g)
				return
			KEY_LEFT,KEY_A,KEY_1,KEY_ESCAPE: run.selection = 0
			KEY_RIGHT,KEY_D,KEY_2: run.selection = 1
			_: return
		g.sfx("tick")
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		for i in 2:
			if card(i).has_point(event.position):
				run.selection = i
				g.sfx("tick")
		if START.has_point(event.position):
			run.accept(g)

func options(g):
	var run = g.gauntlet
	g.box(0,0,1440,900,Color("030914d7"))
	g.frame(Rect2(242,141,957,618),Color("0a1629fa"),g.STEEL)
	portrait(g,g,run.stage+1,Vector2(1041,273),183)
	g.caption(279,198,"GAUNTLET     /     %d OF 7 DESTROYED"%run.cleared,20,GOLD)
	g.label(277,259,"Next up    /    "+run.name_at(g,run.stage+1),37,g.ICE,true)
	g.label(279,309,"Hull %d / %d     •     Shield %d / %d     •     %d risks"%[ceili(g.hull),g.stats[5],ceili(g.shield),g.stats[4],run.risks],20,g.SILVER)
	g.label(279,348,"Crowned %s on clear     /     Level %d"%[g.Gear.Bio.NAMES[run.sample],4+run.risks],19,GOLD,true)
	for i in 2:
		var r = card(i)
		var tint = DANGER if i else g.GREEN
		var on = run.selection==i
		var x = r.position.x+27
		g.frame(r,Color(tint,.12 if on else .04),tint if on or r.has_point(g.get_local_mouse_position()) else g.STEEL)
		if on:
			g.box(x-27,400,431,5,tint)
		g.label(x,450,"Raise the stakes" if i else "Repair and rearm",25,tint,true)
		g.label(x,495,"+1 prize level    /    +1 spore" if i else "Restore 35% of maximum hull",18,g.ICE,true)
		g.label(x,529,"+125 scrap on victory" if i else "Refill your shield and pulse",18,g.ICE,true)
		g.label(x,576,"Enemy damage +16%   •   Hull +18%" if i else "Keep your current reward level",17,g.SILVER)
	g.middle(720,640,"Each risk strengthens all remaining flagships. Three risks add a fitted chip.",17,g.SILVER)
	g.button(START,("Take risk" if run.selection else "Repair")+" and continue"+("    [A]" if g.controls.pad else "    [Enter]"),true)
