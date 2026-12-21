extends SceneTree

# Exercise the title via the real input dispatcher with an isolated pilot.
const Game = preload("res://main.gd")
const Page = Game.Frontend.Page
const Record = preload("res://world/rogue.gd")
var game
var front
var path
var checks = 0
var failures = 0

func _initialize():
	test.call_deferred()

func check(value,description):
	checks += 1
	if not value:
		failures += 1
		push_error(description)

func key(code):
	var event = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._input(event)

func pad(button):
	var event = InputEventJoypadButton.new()
	event.button_index = button
	for down in [true,false]:
		event.pressed = down
		game._input(event)

func click(rect):
	var event = InputEventMouseButton.new()
	event.position = rect.get_center()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	game._input(event)

func start():
	game = Game.new()
	game.save_path = path
	root.add_child(game)
	game.set_physics_process(false)
	front = game.front

func at_title():
	return front.visible and front.page==Page.TITLE and front.selection==0 and not game.arcade.visible and not game.flying

func navigation():
	check(at_title(),"New pilot defaults to Explore")
	check(game.gear.cargo.count(null)==game.gear.cargo.size()-1 and game.gear.cargo[0].slot==0 and game.gear.cargo[0].model==1,"Explore starts with a single spare Twin lance")
	for code in [KEY_V,KEY_P,KEY_T,KEY_N]:
		key(code)
		check(at_title(),"Old menu hotkey cannot bypass exploration")
	for stick in [JOY_BUTTON_LEFT_STICK,JOY_BUTTON_RIGHT_STICK]:
		pad(stick)
		check(at_title(),"Stick clicks do not jump to old menus")
	# The illustration is no longer a bank of invisible launch targets.
	for y in [525,630,742,836]:
		click(Rect2(1120,y,1,1))
		check(at_title(),"Cover art has no legacy actions")
	key(KEY_UP)
	check(front.selection==front.MENU.size()-1,"Title wraps to Quit")
	key(KEY_ENTER)
	check(front.page==Page.QUIT and front.selection==0,"Quit requires confirmation")
	key(KEY_ESCAPE)
	check(at_title(),"Cancel defaults back to Explore")
	key(KEY_DOWN)
	var parked = InputEventMouseMotion.new()
	parked.position = front.title_rect(4).get_center()
	game._input(parked)
	check(front.selection==1,"A parked mouse cannot steal keyboard focus")
	key(KEY_ENTER)
	check(front.page==Page.GUIDEBOOK and front.selection==front.EXPLORE_TAB,"Guide opens on Explore")
	key(KEY_TAB)
	check(front.selection==0,"Gate flight controls follow Explore")
	for i in front.MANUAL_PAGES.size()-1:
		key(KEY_RIGHT)
	check(front.selection==front.EXPLORE_TAB,"Forward through every page returns to Explore")
	click(front.manual_tab(7))
	check(front.selection==7 and front.exercise!=null,"Practice is a guide tab")
	click(front.BACK)
	click(front.TRAIN)
	check(front.page==Page.GUIDEBOOK and front.selection==7,"Practice remains a secondary tool")
	key(KEY_ESCAPE)
	click(front.HELP)
	var controls = game.controls
	check(controls.guide and controls.section==controls.EXPLORE,"Controls open on free flight")
	key(KEY_TAB)
	check(controls.section==0,"Controls cycle to gate flight")
	click(controls.tab(controls.EXPLORE))
	check(controls.section==controls.EXPLORE,"Explore controls respond to clicks")
	pad(JOY_BUTTON_B)
	pad(JOY_BUTTON_Y)
	check(front.page==Page.GUIDEBOOK and front.selection==front.EXPLORE_TAB,"Controller opens Explore guide")
	pad(JOY_BUTTON_B)
	pad(JOY_BUTTON_X)
	check(front.page==Page.JUKEBOX,"Controller opens jukebox")
	pad(JOY_BUTTON_B)
	click(front.title_rect(2))
	check(front.page==Page.OPTIONS,"Settings remain accessible from title")
	click(front.setting_rect(4))
	check(game.options.values.reduced_motion,"Motion reduction is available before playing")
	key(KEY_ESCAPE)
	check(at_title() and not game.gear.arcade.started,"Menus never start the case")

func objectives():
	var state = Record.new()
	var cover = front.Title
	var first = cover.objective(state)
	state.started = true
	check(cover.objective(state)!=first and cover.objective(state).contains("Picket Drift"),"Accepting changes the objective")
	for i in 2:
		state.taken = {}
		state.taken["%d/boss"%(2+i)] = true
		check(cover.objective(state).contains(Record.FILES[1-i][1]),"Guide to the remaining freighter in either order")
	state.taken["2/boss"] = true
	check(cover.objective(state).contains("Crown Reach"),"Two logs lead to the north gate")
	state.taken["4/officer"] = true
	check(cover.objective(state).contains("High Court"),"Docking clearance leads to High Court")
	state.taken["5/boss"] = true
	check(cover.objective(state).contains("cleared"),"Continue recognizes a closed case")

func first_flight():
	var original = game.gear.scrap
	key(KEY_ENTER)
	check(game.arcade.visible and not front.visible and game.arcade.hud.panel=="intro","Enter presents the warrant")
	key(KEY_ESCAPE)
	check(at_title() and not game.gear.arcade.started and game.gear.scrap==original,"Cancelling the introduction leaves a new pilot")
	click(front.title_rect(0))
	check(game.arcade.hud.panel=="intro","Click presents the same warrant")
	key(KEY_ENTER)
	check(game.gear.arcade.started and game.arcade.run.map.area==0 and game.arcade.hud.panel=="","Accept at Breakwater")
	var balance = game.gear.scrap
	check(balance==original+game.gear.arcade.OPENING,"Exactly one opening advance")
	key(KEY_5)
	check(game.arcade.hud.panel=="jumps" and game.arcade.hud.selected==0,"Waypoints default to Picket Drift")
	key(KEY_ENTER)
	check(game.arcade.run.map.area==1 and game.arcade.hud.panel=="","First flight matches the Explore guide")
	game.arcade.leave()
	check(at_title(),"Leaving the world returns to Continue")
	game.stop_audio()
	game.free()
	start()
	check(at_title() and game.gear.arcade.started and game.options.values.reduced_motion,"Restart restores pilot and comfort settings")
	pad(JOY_BUTTON_A)
	check(game.arcade.visible and game.arcade.hud.panel=="" and game.gear.scrap==balance,"Controller continues without the warrant or extra advance")
	game.arcade.leave()
	key(KEY_F3)
	check(game.arcade.visible and game.gear.scrap==balance,"F3 continues the same pilot")

func test():
	path = "user://explore-title-%d.json"%Time.get_ticks_usec()
	start()
	navigation()
	objectives()
	first_flight()
	game.stop_audio()
	game.free()
	for file in [path,path.get_basename()+".cfg",path+".bak"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("Explore title — %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
