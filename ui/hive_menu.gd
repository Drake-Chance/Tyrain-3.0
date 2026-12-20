extends RefCounted

const Hive = preload("res://world/hive.gd")
const Bio = preload("res://world/biology.gd")
const Textures = preload("res://world/textures.gd")
const TRIAL = Rect2(441,406,254,53)
const ENTRY = Rect2(1031,584,341,91)
const CONFIRM = Rect2(735,654,289,54)
const CANCEL = Rect2(419,654,289,54)

func card(c):
	var hover = ENTRY.has_point(c.get_local_mouse_position())
	c.frame(ENTRY,Color("100e22ed"),Bio.BIO if hover else Color("727956"))
	Hive.sprite(c,Hive.MOTH,Vector2(1082,630),78)
	c.caption(1133,624,"THE HIVE",25,Bio.BIO)
	c.right(1350,623,"[LS]" if c.pilot.controls.pad else "[V]",16,c.ICE,true)
	c.label(1134,650,"Survival   /   Endgame",16,c.ICE,true)

func slot(i):
	return Rect2(784+i%5*112,254+i/5*103,102,93)

func mock(i):
	return {"slot":i,"model":Bio.MODELS[i],"living":true}

func try_part(c):
	var game = c.pilot
	var parts = game.gear.equipped+game.gear.supports
	var item = game.yard.blueprint(c.selection,game.Gear.NAMES[c.selection].size())
	item.razor = true
	item.level = 7+game.difficulty
	parts[c.selection if c.selection<9 else 10] = item
	game.drill.razor_trial = c.selection
	c.hide()
	game.drill.begin(game,0,0,game.gear.airframe,parts)

func input(c,event):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: c.confirm_choice()
			KEY_ESCAPE: c.back()
			KEY_I: c.open_hangar()
			KEY_H: c.change_level()
			KEY_R,KEY_TAB: try_part(c)
			KEY_A,KEY_LEFT: c.choose(posmod(c.selection-1,10))
			KEY_D,KEY_RIGHT: c.choose((c.selection+1)%10)
			KEY_UP,KEY_DOWN,KEY_W,KEY_S: c.choose((c.selection+5)%10)
			KEY_0: c.choose(9)
			_:
				if event.keycode>=KEY_1 and event.keycode<=KEY_9:
					c.choose(event.keycode-KEY_1)
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var p = event.position
		if TRIAL.has_point(p):
			try_part(c)
		elif c.BACK.has_point(p):
			c.back()
		elif c.LOADOUT.has_point(p):
			c.open_hangar()
		elif c.ACTION.has_point(p):
			c.confirm_choice()
		elif c.LEVEL.has_point(p):
			c.change_level()
		else:
			for i in 10:
				if slot(i).has_point(p):
					c.choose(i)
					break

func draw(c):
	var game = c.pilot
	var record = game.gear.records.get(game.Challenge.record("hive",game.difficulty),{})
	var tint = Bio.BIO
	c.subpage("The Hive",game.Challenge.HINT[game.difficulty])
	c.difficulty_button()
	c.frame(Rect2(75,173,650,559),c.PANEL,c.STEEL)
	c.draw_texture_rect_region(Textures.fetch(Hive.Terrain),Rect2(76,174,648,304),Rect2(0,553,1024,482))
	c.draw_texture_rect(Textures.fetch(Hive.Crown),Rect2(173,174,453,302),false)
	c.button(TRIAL,"Try Razor    [RB]" if game.controls.pad else "Try Razor    [R]")
	c.box(75,476,650,3,tint)
	c.caption(100,519,"SURVIVAL     /     4–6 MINUTES",21,tint)
	c.right(696,518,"Level 7+ gear advised",16,c.SILVER,true)
	c.label(100,560,"Survive four chambers. Choose a mutation at each exit.",18,c.ICE,true)
	c.label(100,592,"Break gold cocoons for extra spores. Leave at a checkpoint",17,c.ICE)
	c.label(100,619,"to keep them or risk them all in the next chamber.",17,c.ICE)
	c.line(100,651,698,651,c.STEEL)
	Hive.sprite(c,Hive.GOLD,Vector2(128,690),61)
	c.label(175,684,"Defeat the Empress to win your chosen part.",18,c.ORANGE,true)
	c.label(175,709,"Sever both claws first to add Razor to the living part.",16,c.SILVER)
	c.frame(Rect2(753,173,613,559),c.PANEL,c.STEEL)
	c.caption(785,222,"SELECT A LIVING REWARD",23,c.ICE)
	c.right(1333,220,"D-pad" if game.controls.pad else "1–0   /   Arrows",16,c.SILVER)
	var n = c.selection
	for i in 10:
		var r = slot(i)
		var hover = r.has_point(c.get_local_mouse_position())
		c.frame(r,Color(tint,.13) if i==n else c.INK,tint if i==n else c.AQUA if hover else c.LINE)
		c.icon(mock(i),r.get_center(),74)
		if not game.controls.pad:
			c.label(r.position.x+8,r.position.y+18,(i+1)%10,13,tint if i==n else c.SILVER,true)
	c.line(784,482,1332,482,c.STEEL)
	c.caption(784,528,game.gear.SLOTS[n].to_upper(),20,tint)
	c.right(1333,528,"Legendary    /    Level %d"%(7+game.difficulty),17,c.ORANGE,true)
	c.label(782,579,Bio.NAMES[n],34,c.ICE,true)
	c.label(784,621,Bio.EFFECT[n],18,c.ICE)
	c.line(784,651,1332,651,c.STEEL)
	c.label(784,698,game.gear.PERKS[n],17,tint,true)
	c.right(1333,698,"Chip socket",16,c.SILVER)
	c.caption(259,819,"%d WINS     /     BEST  %08d"%[record.get("wins",0),record.get("score",0)],18,c.SILVER)
	c.button(c.LOADOUT,"Outfitting    [X]" if game.controls.pad else "Outfitting    [I]")
	c.button(c.ACTION,"Enter Hive    [A]" if game.controls.pad else "Enter Hive    [Enter]",true)

func bar(game):
	var hive = game.hive
	game.label(46,839,"Flight paused" if game.flying else "The Hive",18,game.ICE,true)
	game.label(46,864,"Refit your ship" if game.flying else "1–3   Free flight",15,game.DIM)
	game.frame(Rect2(235,815,846,64),Color(Bio.BIO,.1),Bio.BIO)
	game.caption(257,842,Hive.NAMES[hive.chamber].to_upper() if game.flying else "SURVIVAL",20,Bio.BIO)
	var info = "   /   ".join(hive.mutations.map(func(m): return Hive.CHOICES[m][0]))
	game.label(257,866,info if info else "Choose a mutation after each chamber",16,game.ICE)
	game.right(1050,854,"Reward    /    "+Bio.NAMES[hive.sample],18,game.ICE,true)

func option(i):
	return Rect2(190+360*i,316,339,301)

func decision(game,event):
	var hive = game.hive
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: hive.confirm = false
			KEY_ENTER,KEY_KP_ENTER: hive.choose(game)
			KEY_A,KEY_LEFT,KEY_UP,KEY_D,KEY_RIGHT,KEY_DOWN,KEY_1,KEY_2,KEY_3:
				if hive.confirm:
					return
				if event.keycode>=KEY_1 and event.keycode<=KEY_3:
					hive.selected = event.keycode-KEY_1
				else:
					hive.selected = posmod(hive.selected+(-1 if event.keycode in [KEY_A,KEY_LEFT,KEY_UP] else 1),3)
				game.sfx("tick")
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if hive.confirm:
			if CONFIRM.has_point(event.position):
				hive.choose(game)
			elif CANCEL.has_point(event.position):
				hive.confirm = false
			return
		for i in 3:
			if option(i).has_point(event.position):
				hive.selected = i
				hive.choose(game)
				break

func options(c):
	var hive = c.hive
	var pad = c.controls.pad
	c.box(0,0,1440,900,Color("030714c9"))
	c.frame(Rect2(153,114,1134,679),Color("0a1021fb"),Color("544769"))
	c.middle(720,163,"THE HIVE    /    CHAMBER %d OF 5 CLEARED"%hive.cleared,18,Bio.BIO,true)
	c.middle(720,221,"Extract or descend?",41,c.ICE,true)
	c.middle(720,264,"Hull  %d / %d     •     Shield and pulse recharge     •     Next    /    %s"%[ceili(c.hull),c.stats[5],Hive.NAMES[hive.chamber+1]],18,c.ICE)
	for i in 3:
		var r = option(i)
		var x = r.get_center().x
		var active = i==hive.selected
		var hover = not hive.confirm and r.has_point(c.get_local_mouse_position())
		var index = hive.deck[hive.chamber*2+i] if i<2 else -1
		var icon = Hive.ICONS[index] if i<2 else Hive.GOLD
		var accent = Hive.COLORS[icon]
		var lines = Hive.CHOICES[index] if i<2 else ["Extract","Secure "+hive.quantity(hive.pot),"End flight without the part"]
		c.frame(r,Color(accent,.13) if active else c.PANEL,accent if active or hover else c.STEEL)
		if active:
			c.box(r.position.x,316,339,4,accent)
		c.middle(x,355,("0%d    /    "%(i+1))+("MUTATE" if i<2 else "RETURN"),16,accent,true)
		Hive.sprite(c,icon,Vector2(x,422),106)
		c.middle(x,511,lines[0],25,c.ICE,true)
		c.middle(x,554,lines[1],17,c.ICE,true)
		c.middle(x,582,lines[2],16,c.SILVER)
	var target = hive.selected
	if hive.confirm:
		c.button(CANCEL,"Back   [B]" if pad else "Back   [Esc]")
		var label = "Extract" if target==2 else "Take "+Hive.CHOICES[hive.deck[hive.chamber*2+target]][0]
		c.button(CONFIRM,label+("    [A]" if pad else "    [Enter]"),true)
	else:
		c.middle(720,676,"D-pad to select     /     A to choose" if pad else "Select with arrows or 1–3     /     Enter to choose",18,c.ICE,true)
	c.middle(720,750,"Risking %s     •     Mutations expire after this flight     •     Reward    /    %s"%[hive.quantity(hive.pot),Bio.NAMES[hive.sample]],17,c.ORANGE,true)
