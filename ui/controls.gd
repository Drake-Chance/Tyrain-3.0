extends "res://ui/canvas.gd"

# Convert discrete inputs into the same menu actions as the keyboard. Only the
# active pilot steers, so a second connected stick cannot steal small dodges.
const ARROWS = [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]
const HAT = [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]
const LT = 100
const RT = 101
const RETURN = Rect2(1002,726,293,60)
var game
var pad = false
var device = -1
var analog = Vector2.ZERO
var held = {}
var dash_requested = false
var repeat = 0
var cycling = false
var vertical = false
var delay = 0.0
var keyboard_focus = false
var guide = false
var section = 0

func _ready():
	game = get_parent()
	Input.joy_connection_changed.connect(connection)

func connection(id,connected):
	if not connected and id==device:
		reset()
		guide = false
		device = -1
		pad = false
		if game.arcade.visible:
			game.arcade.device()
		game.pause_on_blur()
		game.message("Controller disconnected")
		queue_redraw()

func reset():
	cycling = false
	vertical = false
	held.clear()
	analog = Vector2.ZERO
	repeat = 0
	dash_requested = false

func direction():
	if not pad:
		return Vector2.ZERO
	if not game.drill.active:
		var hat = Vector2(float(held.has(HAT[3]))-float(held.has(HAT[2])),float(held.has(HAT[1]))-float(held.has(HAT[0])))
		if hat!=Vector2.ZERO:
			return hat.normalized()
	var dead = .10+.025*game.options.values.stick_deadzone
	return analog.normalized()*clampf((analog.length()-dead)/(1-dead),0,1)

func consume_dash():
	var active = dash_requested
	dash_requested = false
	return active

func firing():
	return pad and (held.has(JOY_BUTTON_A) or held.has(RT))

func toggle_guide():
	guide = not guide
	if guide:
		if game.front.visible:
			section = EXPLORE
			if game.front.page==game.Frontend.Page.GUIDEBOOK and game.front.selection!=game.front.EXPLORE_TAB:
				section = 1 if game.front.selection in [1,3,6] else 0
		elif game.storage.visible or game.workshop.visible or game.loadout.visible:
			section = 2
		elif game.dock and not game.school.active:
			section = 1
		else:
			section = 0
	game.release_controls()
	game.sfx("equip")
	queue_redraw()

func help_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE,KEY_F1,KEY_ENTER,KEY_KP_ENTER]:
			toggle_guide()
		elif event.keycode in ARROWS or event.keycode==KEY_TAB:
			section = posmod(section+(-1 if event.keycode in [KEY_LEFT,KEY_UP] else 1),PAGES.size())
			game.sfx("tick")
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if RETURN.has_point(event.position):
			toggle_guide()
		else:
			for i in PAGES.size():
				if tab(i).has_point(event.position):
					section = i
					game.sfx("tick")
					queue_redraw()

func send(code):
	if not code:
		return
	var key = InputEventKey.new()
	key.keycode = code
	key.pressed = true
	if guide:
		help_input(key)
	else:
		game.dispatch_input(key)

func flight():
	return (game.front.practicing() or (game.flying and not game.dock and not game.hive.choice and not game.gauntlet.choice)) and not guide

func navigate(code):
	if repeat==code:
		return
	repeat = code
	if code:
		delay = .34
		send(code)

func _process(dt):
	if repeat and not flight():
		delay -= dt
		if delay<=0:
			delay = .105
			send(repeat)

func handle(event):
	if event is InputEventJoypadMotion or event is InputEventJoypadButton:
		if event is InputEventJoypadMotion:
			if event.axis in [JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y] and game.yard.visible and game.yard.inspection.room and not guide and pad and device==event.device:
				game.yard.inspection.axis[event.axis-JOY_AXIS_RIGHT_X] = event.axis_value
				return true
			if event.axis==JOY_AXIS_RIGHT_Y and pad and event.device==device:
				if absf(event.axis_value)<.39:
					vertical = false
				elif not vertical and not cycling and absf(event.axis_value)>.75:
					vertical = true
					if not guide and game.browsing_gear() and game.picker.port>=0 and (event.axis_value>0)!=game.picker.listed:
						send(KEY_SPACE)
				return true
			if event.axis==JOY_AXIS_RIGHT_X and pad and event.device==device:
				if absf(event.axis_value)<.39:
					cycling = false
				elif not cycling and not vertical and absf(event.axis_value)>.65:
					cycling = true
					if not guide and game.browsing_gear() and game.picker.port>=0:
						send(KEY_PAGEDOWN if event.axis_value>0 else KEY_PAGEUP)
				return true
			if event.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y,JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
				return true
			if (not pad or device!=event.device) and absf(event.axis_value)<.4:
				return true
		elif not event.pressed and (not pad or event.device!=device):
			return true
		if device!=event.device or not pad:
			reset()
			device = event.device
		pad = true
		keyboard_focus = true
		if event is InputEventJoypadMotion:
			axis(event.axis,event.axis_value)
		else:
			button_press(event.button_index,event.pressed)
		return true
	if event is InputEventKey and event.pressed or event is InputEventMouseButton and event.pressed or event is InputEventMouseMotion and event.relative.length_squared()>2:
		if pad:
			reset()
			pad = false
		keyboard_focus = event is InputEventKey
	if guide:
		help_input(event)
		return true
	if event is InputEventKey and event.keycode==KEY_F1 and event.pressed and not event.echo:
		toggle_guide()
		return true
	return false

func axis(index,amount):
	if index in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
		var code = LT if index==JOY_AXIS_TRIGGER_LEFT else RT
		if amount>.65 or amount<.32:
			button_press(code,amount>.65)
		return
	if index==JOY_AXIS_LEFT_X:
		analog.x = amount
	else:
		analog.y = amount
	if flight():
		return
	# Require a deliberate tilt to navigate and a softer release to rearm.
	if analog.length()<.39:
		navigate(0)
	elif analog.length()>.62 and not repeat:
		if absf(analog.y)>absf(analog.x):
			navigate(KEY_DOWN if analog.y>0 else KEY_UP)
		else:
			navigate(KEY_RIGHT if analog.x>0 else KEY_LEFT)

func button_press(index,down):
	if held.has(index)==down:
		return
	if not down:
		held.erase(index)
		if index in HAT and ARROWS[HAT.find(index)]==repeat:
			navigate(0)
		return
	held[index] = true
	if index==JOY_BUTTON_BACK:
		toggle_guide()
		return
	if index in HAT:
		if not flight():
			navigate(ARROWS[HAT.find(index)])
		elif game.drill.active:
			send(KEY_1+HAT.find(index))
		return
	if guide:
		if index in [JOY_BUTTON_A,JOY_BUTTON_B,JOY_BUTTON_START]:
			toggle_guide()
		elif index in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
			send(KEY_LEFT if index==JOY_BUTTON_LEFT_SHOULDER else KEY_RIGHT)
		return
	if game.front.practicing() and game.front.exercise.result:
		send({JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_RIGHT_SHOULDER:KEY_TAB,JOY_BUTTON_START:KEY_ESCAPE,JOY_BUTTON_Y:KEY_R}.get(index,0))
		return
	if game.front.visible and game.front.page==game.Frontend.Page.GUIDEBOOK and game.front.selection==7 and not game.front.practicing() and index in [JOY_BUTTON_Y,LT]:
		send(KEY_R if index==JOY_BUTTON_Y else KEY_H)
		return
	if flight():
		if index in [JOY_BUTTON_B,LT]:
			dash_requested = true
		send({JOY_BUTTON_A:KEY_SPACE,RT:KEY_SPACE,JOY_BUTTON_X:KEY_Q,JOY_BUTTON_Y:KEY_E,JOY_BUTTON_START:KEY_I,
			JOY_BUTTON_LEFT_STICK:KEY_TAB,JOY_BUTTON_RIGHT_STICK:KEY_V,JOY_BUTTON_LEFT_SHOULDER:KEY_Z,JOY_BUTTON_RIGHT_SHOULDER:KEY_X}.get(index,0))
	elif game.hive.choice or game.gauntlet.choice:
		send({JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE}.get(index,0))
	elif game.front.visible and game.front.page==game.Frontend.Page.TITLE:
		send({JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_START:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,
			JOY_BUTTON_X:KEY_J,JOY_BUTTON_Y:KEY_G,JOY_BUTTON_LEFT_SHOULDER:KEY_F3,RT:KEY_F2}.get(index,0))
	elif game.school.active or game.school.report:
		send({JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_START:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE}.get(index,0))
	elif game.comparison.visible:
		send({JOY_BUTTON_A:KEY_E,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_R,JOY_BUTTON_Y:KEY_TAB}.get(index,0))
	elif game.loadout.visible and game.loadout.synergies.shown:
		send({JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_R,JOY_BUTTON_LEFT_SHOULDER:KEY_LEFT,JOY_BUTTON_RIGHT_SHOULDER:KEY_RIGHT,RT:KEY_ESCAPE}.get(index,0))
	elif game.loadout.visible and game.loadout.planner.shown:
		send({JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_R,JOY_BUTTON_Y:KEY_SPACE,LT:KEY_Q}.get(index,0))
	elif game.loadout.visible and index==RT and not game.loadout.links.shown:
		send(KEY_INSERT)
	elif game.loadout.visible and index==LT and not game.loadout.links.shown:
		send(KEY_Q)
	elif game.loadout.visible and game.loadout.page==0 and index==JOY_BUTTON_LEFT_STICK and not game.loadout.links.shown:
		game.comparison.open()
	elif game.loadout.visible and game.loadout.page==0 and index==JOY_BUTTON_START and not game.loadout.links.shown:
		game.loadout.hide()
		send(KEY_F3)
	elif game.flight_log.visible:
		send({LT:KEY_V,JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_Y:KEY_TAB,JOY_BUTTON_B:KEY_ESCAPE,
			JOY_BUTTON_LEFT_SHOULDER:KEY_PAGEUP,JOY_BUTTON_RIGHT_SHOULDER:KEY_PAGEDOWN}.get(index,0))
	elif game.loadout.visible and game.loadout.page==0 and index==JOY_BUTTON_RIGHT_SHOULDER:
		send(KEY_L)
	elif game.loadout.visible and game.loadout.page==0 and index==JOY_BUTTON_RIGHT_STICK and game.recorder.session and not game.loadout.links.shown:
		game.loadout.hide()
		game.flight_log.open()
	elif game.master_panel.visible:
		send({JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_R}.get(index,0))
	elif game.tuning.visible:
		send({JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_R,
			JOY_BUTTON_Y:KEY_TAB,JOY_BUTTON_LEFT_SHOULDER:KEY_PAGEUP,
			JOY_BUTTON_RIGHT_SHOULDER:KEY_PAGEDOWN,JOY_BUTTON_START:KEY_DELETE}.get(index,0))
	elif game.yard.visible:
		send({JOY_BUTTON_RIGHT_STICK:KEY_PAGEUP,JOY_BUTTON_LEFT_STICK:KEY_G,JOY_BUTTON_A:KEY_E,JOY_BUTTON_X:KEY_R,JOY_BUTTON_Y:KEY_TAB,JOY_BUTTON_B:KEY_ESCAPE,
			JOY_BUTTON_LEFT_SHOULDER:KEY_I,JOY_BUTTON_RIGHT_SHOULDER:KEY_SPACE,JOY_BUTTON_START:KEY_C,LT:KEY_MINUS,
			RT:KEY_EQUAL if game.yard.inspection.room else KEY_SPACE}.get(index,0))
	elif game.loadout.visible and index==JOY_BUTTON_LEFT_SHOULDER and not game.loadout.links.shown:
		game.yard.open()
	elif game.storage.visible:
		send({JOY_BUTTON_LEFT_STICK:KEY_L,JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_E,
			JOY_BUTTON_Y:KEY_G,JOY_BUTTON_START:KEY_DELETE,JOY_BUTTON_LEFT_SHOULDER:KEY_TAB,
			JOY_BUTTON_RIGHT_SHOULDER:KEY_C,JOY_BUTTON_RIGHT_STICK:KEY_U,LT:KEY_X}.get(index,0))
	elif game.workshop.visible and index==JOY_BUTTON_RIGHT_SHOULDER:
		game.workshop.hide()
		game.tuning.open()
	elif game.workshop.visible and index==JOY_BUTTON_LEFT_SHOULDER:
		game.storage.open()
	elif game.workshop.visible or game.loadout.visible:
		send({JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_R,
			JOY_BUTTON_Y:KEY_TAB,JOY_BUTTON_RIGHT_STICK:KEY_DELETE}.get(index,0))
	elif game.front.visible and game.front.page==game.Frontend.Page.ROUTES and index==JOY_BUTTON_LEFT_STICK:
		send(KEY_G)
	elif game.front.visible and game.front.page==game.Frontend.Page.ROUTES and index==JOY_BUTTON_RIGHT_STICK:
		send(KEY_V if game.front.secret_page or game.front.vault_page else KEY_Q)
	elif game.front.visible and game.front.page==game.Frontend.Page.ROUTES and index==JOY_BUTTON_LEFT_SHOULDER:
		send(KEY_C)
	elif not game.front.visible and not game.dock and index==JOY_BUTTON_X:
		send(KEY_I if game.trip.active() else KEY_F2)
	elif not game.front.visible and not game.dock and index==JOY_BUTTON_Y:
		send(KEY_D)
	elif game.front.visible or not game.dock:
		send({JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_I,
			JOY_BUTTON_Y:KEY_H,JOY_BUTTON_LEFT_SHOULDER:KEY_TAB,JOY_BUTTON_RIGHT_SHOULDER:KEY_TAB}.get(index,0))
	else:
		var end_flight = game.flying and not game.picker.listed and not game.bulk and not game.confirm
		send({JOY_BUTTON_A:KEY_E,JOY_BUTTON_B:KEY_END if end_flight else KEY_ESCAPE,JOY_BUTTON_X:KEY_L,
			JOY_BUTTON_Y:KEY_U,JOY_BUTTON_START:KEY_ENTER,JOY_BUTTON_LEFT_SHOULDER:KEY_G,
			JOY_BUTTON_RIGHT_SHOULDER:KEY_K,JOY_BUTTON_RIGHT_STICK:KEY_DELETE,JOY_BUTTON_LEFT_STICK:KEY_HOME,
			LT:KEY_C,RT:KEY_T}.get(index,0))

# The two banks of four mounts flank the ship. A fifth row holds three
# auxiliary weapons. The eight cargo columns follow the right bank.
func next_slot(slot,bay,key):
	var base = bay*40
	var rows = []
	for r in 4:
		rows.append([32+r,36+r])
		for col in 8:
			rows.back().append(base+r*8+col)
	rows.append([72,74,73])
	var delta = -1 if key in [KEY_LEFT,KEY_UP] else 1
	for i in rows.size():
		var col = rows[i].find(slot)
		if col<0:
			continue
		if key in [KEY_LEFT,KEY_RIGHT]:
			return rows[i][posmod(col+delta,rows[i].size())]
		if i==4:
			return rows[3 if delta<0 else 0][mini(col,1)]
		if col>=2:
			return rows[posmod(i+delta,4)][col]
		var row = posmod(i+delta,5)
		return rows[row][col*2 if row==4 else col]
	return 32

const EXPLORE = 3
const PAGES = ["Gate flight","Ship","Menus & tools","Explore"]
const GUIDE = [
	[
		["Steer","Mouse or WASD","Left stick or D-pad"],
		["Fire / charged shot","Left mouse or Space","A or RT"],
		["Dash while moving","Shift","B or LT"],
		["Clear shots with a pulse","Right mouse or Q","X"],
		["Activate six-chip special","E","Y"],
		["Command sidekicks","Z  /  X","LB  /  RB"],
		["Switch rear aim","Middle mouse or V","Press right stick"],
		["Pause in Ship","I or Esc","Start"],
		["Leave the firing range","Esc","Start"]
	],[
		["Select a mount","Click the ship or use A / D","Left stick left / right"],
		["Compare matching spares","PgUp / PgDn or scroll","LB / RB"],
		["Browse stored parts","Arrow keys","D-pad"],
		["Inspect fitted part or spare","Click fitted card or spare","Left stick up / down"],
		["Fit the selected spare","Enter","A"],
		["Switch wings","Q","X"],
		["Inspect the next drop","N","Y"],
		["Move a spare to the other bay","T","Press right stick"],
		["Pin or unpin a part","L","Press left stick"],
		["Switch tools","[  /  ]","LT / RT"],
		["Rotate the ship","V","Flick right stick"],
		["Close Ship or resume flight","Esc or I","B"]
	],[
		["Choose and confirm","Arrows and Enter","Stick or D-pad and A"],
		["Back or cancel","Esc","B"],
		["Open the flight guide at title","G","Y"],
		["Open gate practice at title","F2","RT"],
		["Open the jukebox at title","J","X"],
		["Test fire at Breakwater","F2","Start"],
		["Switch range samples","1 / 2","D-pad up / down"],
		["Remove a fitted part in Parts","R twice","Fitted, then View twice"],
		["Sell a spare at port in Parts","X twice","Spare, then View twice"],
		["Withdraw from a paused flight","End","Start"]
	],[
		["Steer or set a course","WASD, hold LMB or click","Left stick or D-pad"],
		["Interact or enter a stargate","E or click a target","A"],
		["Confirm a jump or briefing","Enter","A"],
		["Fire manually","Space or hold right mouse","RT or right stick"],
		["Dash while moving","Shift","RB"],
		["Clear shots with a pulse","Q","X"],
		["Activate six-chip special","R or click its icon","LT"],
		["Open Ship","I","Y"],
		["Ship from gate briefing","I","Press right stick"],
		["Guard your mercenary","C","Press left stick"],
		["Open the map","Tab","View"],
		["Recall to Breakwater","T","LB"],
		["Pause","Esc","B or Start"]
	]
]
func tab(i):
	return Rect2(142+(i+1)%PAGES.size()*215,726,203,60)

func _draw():
	if not guide:
		return
	box(0,0,1440,900,Color("010612cc"))
	frame(Rect2(100,72,1240,755),Color("091424fc"),STEEL)
	box(101,72,1238,4,ORANGE)
	label(142,148,"Controls",41,ICE,true)
	right(1292,142,"PILOT GUIDE     /     F1  OR  VIEW",17,ORANGE,true)
	caption(144,202,"ACTION",19,SILVER)
	caption(618,202,"MOUSE & KEYBOARD",19,AQUA)
	caption(991,202,"CONTROLLER",19,ORANGE)
	var spacing = mini(47,floori(469.0/GUIDE[section].size()))
	for i in GUIDE[section].size():
		var row = GUIDE[section][i]
		var y = 244+i*spacing
		if i%2==0:
			box(141,y-7-spacing*.5,1154,spacing-2,Color("112337"))
		label(157,y,row[0],19,ICE,true)
		label(618,y,game.keys.guide(i) if section==0 else row[1],18,AQUA)
		label(991,y,row[2],18,ORANGE)
	for i in PAGES.size():
		button(tab(i),PAGES[i],i==section)
	button(RETURN,"Return    [B]" if pad else "Return    [Esc]")
