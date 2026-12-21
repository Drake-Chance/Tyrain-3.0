extends "res://flight.gd"

# Only the main window owns input devices, music and the shared texture cache.
# The Shipyard can run the same flight weapons without taking over any of them.
func _init():
	controls = preload("res://ui/controls.gd").new()
	music = preload("res://world/score.gd").new()

func _exit_tree():
	feedback.reset()
	stop_audio()
	Textures.finish()

const Outfit = preload("res://ui/outfit.gd")
const Frontend = preload("res://ui/frontend.gd")
const RIVAL_PAGE = Rect2(429,449,149,43)
const STORAGE = Rect2(545,109,263,44)
const RELIC_TAB = Rect2(1242,675,127,26)
var refit = preload("res://ui/refit.gd").new()
var comparison = preload("res://ui/compare.gd").new()
var flight_log = preload("res://ui/flight_log.gd").new()
var master_panel = preload("res://ui/mastery_menu.gd").new()
var tuning = preload("res://ui/tuning_menu.gd").new()
var yard = preload("res://ui/shipyard.gd").new()
var storage = preload("res://ui/storage.gd").new()
const SHIP_SELECT = Rect2(46,109,219,44)
const DIFFICULTY = Rect2(279,109,249,44)
const SETTINGS = Rect2(581,23,139,43)
const BUILDS = Rect2(305,23,114,43)
const FOUNDRY = Rect2(430,23,149,43)
const BAYS = [Rect2(850,113,128,43),Rect2(985,113,150,43)]
const SORT_BAY = Rect2(1142,113,75,43)
const BULK = Rect2(1224,113,165,43)
const MARK = Rect2(1195,474,64,33)
const STORE = Rect2(1195,512,64,33)
var loadout = preload("res://ui/loadout_menu.gd").new()
var workshop = preload("res://ui/workshop.gd").new()
var bay = 0
var bulk = false
const MENU = Rect2(722,23,173,43)
const SECRET_MENU = Rect2(363,650,231,58)
const SECRET_SHIP = Rect2(796,650,281,58)
const RETURN_SHIP = Rect2(666,650,312,58)
const RESULT_SHIP = Rect2(349,650,276,58)
var front = Frontend.new()
var arcade = preload("res://ui/arcade.gd").new()
var ship_ui = preload("res://ui/ship_bay.gd").new()
var trip = preload("res://ui/expedition.gd").new()
const GRID = Vector2(850,166)
const CELL = 68
var picker = preload("res://ui/mount_picker.gd").new()
var selected = 0:
	set(address):
		# Only explicit choices in the hangar should keep a target across
		# selections. A pickup or a jump from the flight log starts fresh.
		selected = address
		picker.reset()
var held = -1
var click_pos = Vector2.ZERO
var confirm = false

func _ready():
	get_window().focus_exited.connect(check_focus, CONNECT_DEFERRED)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var default_profile = save_path==SAVE
	if default_profile:
		get_tree().auto_accept_quit = false
		get_window().close_requested.connect(quit_game)
	options.load_settings(SETTINGS_PATH if default_profile else save_path.get_basename()+".cfg")
	options.apply_display()
	init_art()
	sound_bank()
	load_profile([],default_profile)
	refresh()
	choose_bay(0)
	refit.begin(self)
	add_child(front)
	arcade.hide()
	add_child(arcade)
	add_child(workshop)
	workshop.hide()
	add_child(loadout)
	loadout.hide()
	add_child(storage)
	storage.hide()
	add_child(master_panel)
	master_panel.hide()
	add_child(tuning)
	tuning.hide()
	add_child(yard)
	yard.hide()
	add_child(comparison)
	comparison.hide()
	add_child(flight_log)
	flight_log.hide()
	add_child(controls)
	add_child(trip)
	add_child(ship_ui)
	Textures.request([SECTORS,Airframe.POSES[gear.airframe],WORLDS[sector],FLEET,MUNITIONS,
		SUPPORT_ART,impacts.ATLAS,SCENERY,SKY,Hull.LIVERY[gear.airframe]]+Hardware.ATLAS)

func load_profile(legacy,backup_on_open):
	# The backup is the last validated session start. Never replace a good
	# snapshot with a file that failed validation, even during migration.
	var snapshot = save_path+".bak"
	if gear.restore(save_path):
		if backup_on_open and not gear.save_game(snapshot):
			message("Backup unavailable    /    Check storage")
		return
	if FileAccess.file_exists(save_path):
		var damaged = save_path+".corrupt-"+str(int(Time.get_unix_time_from_system()))
		if DirAccess.rename_absolute(save_path,damaged)!=OK:
			save_path += ".recovery"
		message("Save unreadable    /    Original preserved")
	if gear.restore(snapshot):
		message("Pilot restored from backup")
	else:
		var migrated = false
		for source in legacy:
			if gear.restore(source):
				migrated = true
				break
		if not migrated:
			gear.initial(false)
		if backup_on_open and not gear.save_game(snapshot):
			message("Backup unavailable    /    Check storage")
	persist()

func browsing_gear():
	return dock and not (ship_ui.visible or arcade.visible or front.visible or loadout.visible or yard.visible or comparison.visible or tuning.visible or master_panel.visible or storage.visible or workshop.visible or flight_log.visible)

func away_from_port():
	# The full hangar, practice room and flight log all suspend Explore.
	# Hiding the sector for a refit does not dock the player at Breakwater.
	return (arcade.visible or trip.active()) and arcade.run.map.area!=0

func set_option(key,value):
	if key=="difficulty" and away_from_port():
		message("Return to Breakwater to change difficulty")
		return
	super.set_option(key,value)

func _process(dt):
	Textures.update()
	clock += dt
	toast_time -= dt
	if arcade.visible:
		arcade.sync()
	if browsing_gear():
		refit.tick(self,dt)
	queue_redraw()

func _physics_process(dt):
	if arcade.visible and not closing:
		arcade.advance(dt)
		save_tick(dt)
		return
	if front.practicing():
		front.exercise.advance(dt)
		return
	if controls.guide:
		save_tick(dt)
		return
	if closing:
		return
	if flying and not dock:
		step(dt)
	else:
		save_tick(dt)

func slot_rect(i):
	if i>=Gear.SUPPORT:
		return Rect2([46,611,328][i-Gear.SUPPORT],501,197,76)
	if i>=Gear.RESERVE:
		i -= Gear.RESERVE
	if i<32:
		return Rect2(GRID.x+(i%8)*CELL,GRID.y+floori(i/8.0)*CELL,62,62)
	var k = i-32
	return Rect2(46 if k<4 else 611,173+(k%4)*82,197,76)

func slot_at(p):
	if picker.listed and p.x>=GRID.x:
		return picker.row_at(self,p)
	for i in range(Gear.SUPPORT,Gear.END):
		if slot_rect(i).has_point(p):
			return i
	for i in 40:
		if slot_rect(i).has_point(p):
			return i+bay*Gear.RESERVE if i<32 else i
	return picker.pick_model(self,p)

func fitting_port(item):
	return picker.target(self,item)

func update_gear():
	var cue = refit.commit(self)
	bulk = false
	held = -1
	refresh()
	confirm = false
	sfx(cue)
	persist()

func swap(a,b):
	var target = picker.port
	var wing = picker.wing
	var transfer_selection = a==selected and not gear.mounted(a) and not gear.mounted(b)
	if gear.move_item(a,b):
		selected = b
		# A removed sidekick should refit on its original wing even if both
		# wings are empty. Keep the same target after a direct swap, too.
		if gear.mounted(a) and not gear.mounted(b):
			picker.port = a
		elif transfer_selection:
			picker.port = target
			picker.wing = wing
		if not gear.mounted(b):
			bay = int(b>=Gear.RESERVE)
		update_gear()
	else:
		message("Incompatible equipment slot")

func toggle_item(i):
	if i<0 or not gear.at(i):
		return
	var dest = gear.free_slot(bay==1) if gear.mounted(i) else fitting_port(gear.at(i))
	if dest < 0:
		message("Cargo full   /   Swap or salvage a part")
	else:
		swap(i,dest)

func choose_bay(page):
	bay = page
	held = -1
	bulk = false
	confirm = false
	var parts = gear.cargo if page==0 else gear.reserve
	var index = parts.find_custom(func(part): return part!=null)
	selected = bay*Gear.RESERVE+index if index>=0 else 32

func mark_item():
	var item = gear.at(selected)
	if item:
		item.locked = not gear.protected_item(item)
		update_gear()

func sort_parts():
	var item = gear.at(selected)
	var wing = picker.wing
	gear.sort_bay(bay)
	var address = gear.locate(item)
	if address>=0:
		picker.select(self,address)
		picker.wing = wing
	update_gear()

func recycle_common():
	if away_from_port():
		message("Return to Breakwater to salvage gear")
		return
	var preview = gear.recycle(bay)
	if preview[0]<=0:
		bulk = false
		message("No unprotected common parts here")
	elif bulk:
		gear.recycle(bay,true)
		choose_bay(bay)
		update_gear()
		message("%d parts salvaged   /   +%d scrap"%preview)
	else:
		confirm = false
		bulk = true
		message("Salvage %d common parts for %d scrap?"%preview)

func transfer(index):
	if gear.mounted(index) or not gear.at(index):
		return
	var next = gear.cargo.find(null) if bay==1 else gear.reserve.find(null)
	if next<0:
		message("Destination full")
		return
	swap(index,(1-bay)*Gear.RESERVE+next)

func open_builds(tab=0):
	held = -1
	confirm = false
	bulk = false
	toast_time = 0
	loadout.open(tab)
	sfx("equip")

func toggle_foundry():
	held = -1
	confirm = false
	bulk = false
	toast_time = 0
	workshop.open()
	sfx("equip")

func cancel_outfit_action(close_list=true):
	if bulk:
		bulk = false
		toast_time = 0
	elif confirm:
		confirm = false
	elif close_list and dock and picker.listed:
		picker.toggle_list(self)
	else:
		return false
	return true

func bay_tabs(items):
	cut_panel(Rect2(850,101,538,59),Color("0b1929f2"),11)
	for i in 2:
		var qty = 32-(gear.cargo if i==0 else gear.reserve).count(null)
		var r = BAYS[i]
		var title = "Cargo" if i==0 else "Reserve"
		if picker.port>=0:
			var count = 0
			for address in items:
				count += int(int(address>=Gear.RESERVE)==i)
			picker.tab(self,i,r,title,qty,count)
			if i==bay:
				box(r.position.x,r.end.y-2,r.size.x,2,AQUA)
		else:
			Outfit.link(self,r,title,"%d/32"%qty,16,i==bay)
	Outfit.link(self,SORT_BAY,"Sort","LS" if controls.pad else "",15)
	Outfit.link(self,BULK,"Port only" if away_from_port() else "Confirm?" if bulk else "Salvage common","",15,bulk,away_from_port())

func check_focus():
	# A mouse grab can send a focus-out/focus-in pair in the same frame on X11.
	if not get_window().has_focus():
		pause_on_blur()

func pause_on_blur():
	feedback.reset()
	controls.reset()
	if arcade.visible:
		arcade.pause()
		return
	yard.end_fire()
	held = -1
	if front.practicing():
		front.exercise.leave()
	elif drill.active:
		drill.stop(self)
	elif flying and not dock and not fleet.ending and not hive.choice and not gauntlet.choice:
		change_view()

func change_view():
	if trip.active() and not flying:
		trip.resume()
		return
	picker.reset()
	bulk = false
	held = -1
	confirm = false
	toast_time = 0
	if flying:
		dock = not dock
		if dock:
			refit.begin(self)
			if not school.active:
				ship_ui.start("flight")
		else:
			ship_ui.hide()
			recorder.refit(self)
		release_controls()
		set_music()
		persist()
	elif not dock:
		dock = true
		refit.begin(self)
		choose_bay(0)
		if gauntlet.active:
			front.open(Frontend.Page.GAUNTLET)
		elif command.rank:
			front.open(Frontend.Page.ROUTES)
			front.rank = command.rank
		elif hive.active:
			front.open(Frontend.Page.HIVE)
		elif vault.active>=0:
			front.open(Frontend.Page.ROUTES)
			front.toggle_vaults()
			front.selection = vault.active
		elif siege.active>=0:
			front.open(Frontend.Page.ROUTES)
			front.toggle_hunts()
			front.selection = siege.active
		elif frontier.active>=0:
			front.open(Frontend.Page.CHART)
			if not victory:
				front.selection = frontier.active
		elif story.active:
			front.open(Frontend.Page.STORY)
			front.selection = mini(2,sector+int(victory))
	else:
		launch()

func open_secrets():
	dock = true
	held = -1
	confirm = false
	front.open(Frontend.Page.ROUTES)
	front.toggle_chart()
	set_music()

func _input(event):
	if event is InputEventJoypadMotion and (ship_ui.visible or not arcade.visible):
		arcade.observe_power(event)
	if not closing and ship_ui.visible:
		ship_ui.handle(event)
		return
	if event is InputEventJoypadMotion:
		ship_ui.observe_axis(event)
	if arcade.visible and not closing:
		arcade.handle(event)
		return
	if event is InputEventKey and not closing and front.visible and keys.active and keys.capturing and not controls.guide:
		controls.pad = false
		front.menu_input(event)
		return
	if closing or fleet.ending or controls.handle(event):
		return
	if ((front.practicing() and not front.exercise.result) or (flying and not dock and not hive.choice and not gauntlet.choice)) and event is InputEventKey:
		event = keys.translate(event)
		if not event:
			return
	dispatch_input(event)

func dispatch_input(event):
	if ship_ui.visible:
		ship_ui.handle(event)
		return
	if arcade.visible:
		arcade.handle(event)
		return
	if front.practicing():
		front.exercise.handle(event)
		return
	if gauntlet.choice:
		front.gauntlet_menu.decision(self,event)
		return
	if hive.choice:
		front.hive_menu.decision(self,event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if front.visible and keys.active:
			front.menu_input(event)
			return
		var shortcuts = {KEY_F11:"fullscreen", KEY_B:"music", KEY_M:"sound", KEY_F:"auto_fire"}
		if event.keycode in shortcuts:
			var setting = shortcuts[event.keycode]
			set_option(setting,not options.values[setting])
			return
	if (school.active or school.report) and school.handle(self,event):
		return
	if flying and not dock and not front.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_E:
			special.activate(self)
			return
		if special.kind>=0 and not drill.active and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and special.ACTION.has_point(event.position):
			special.activate(self)
			return
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_Z,KEY_X,KEY_V]:
			support.command(self,[KEY_Z,KEY_X,KEY_V].find(event.keycode))
			return
		if event is InputEventMouseButton and event.pressed:
			if event.button_index==MOUSE_BUTTON_MIDDLE:
				support.command(self,2)
				return
			if (not drill.active or (drill.airframe>=0 and not drill.lab and drill.razor_trial<0)) and event.button_index==MOUSE_BUTTON_LEFT and support.click(self,event.position):
				return
	if flying and not dock and not school.active and not front.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SPACE:
			charged.requested = true
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and event.position.y>80 and event.position.y<854:
			charged.requested = true
	if drill.active:
		if drill.duel>=0 and ((event is InputEventKey and event.pressed and event.keycode==KEY_Q) or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT)):
			pulse()
			return
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode in [KEY_ESCAPE,KEY_I,KEY_G,KEY_R,KEY_ENTER]:
				drill.stop(self)
			elif drill.comparison_mode() and event.keycode in [KEY_1,KEY_2]:
				drill.compare(self,event.keycode-KEY_1)
			elif not drill.comparison_mode() and event.keycode in [KEY_1,KEY_2,KEY_3,KEY_4]:
				drill.change_level(self,event.keycode-KEY_1)
		elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			if drill.lab and drill.lab.section==drill.lab.CHIP and drill.lab.SKILL.has_point(event.position):
				special.activate(self)
			elif drill.special_ready(self) and drill.SPECIAL.has_point(event.position):
				special.activate(self)
			elif drill.RETURN.has_point(event.position):
				drill.stop(self)
			elif drill.comparison_mode():
				for i in 2:
					if drill.comparison(i).has_point(event.position):
						drill.compare(self,i)
						return
			else:
				for i in 4:
					if drill.tier_button(i).has_point(event.position):
						drill.change_level(self,i)
						return
		elif event is InputEventMouseMotion and event.relative!=Vector2.ZERO:
			point_ship(event.position)
		return
	if comparison.visible:
		comparison.handle(event)
		return
	if flight_log.visible:
		flight_log.handle(event)
		return
	if master_panel.visible:
		master_panel.handle(event)
		return
	if tuning.visible:
		tuning.handle(event)
		return
	if yard.visible:
		yard.handle(event)
		return
	if storage.visible:
		storage.handle(event)
		return
	if loadout.visible:
		loadout.handle(event)
		return
	if workshop.visible:
		workshop.handle(event)
		return
	if front.visible:
		front.menu_input(event)
		return
	if not dock and not flying and recorder.session:
		var hotkey = event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F2
		var tap = event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT
		if hotkey or (tap and Frontend.Exercise.LESSON.has_point(event.position)):
			var missed = Frontend.Exercise.suggest(self)
			if missed:
				front.exercises(missed[0])
				return
	if (dock or not flying) and recorder.session:
		var hotkey = event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_D
		var clicked = event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT
		if hotkey or (clicked and (flight_log.ENTRY if dock else flight_log.report_button()).has_point(event.position)):
			flight_log.open()
			return
	if trip.active() and not flying and not dock:
		var key = event.keycode if event is InputEventKey and event.pressed and not event.echo else 0
		var click = event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT
		if key in [KEY_I,KEY_O] or (click and RESULT_SHIP.has_point(event.position)):
			dock = true
			ship_ui.start("debrief",gear.locate(prize) if prize else -1)
		elif key in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER]:
			trip.resume()
		elif click and RETURN_SHIP.has_point(event.position):
			trip.resume()
		return
	if event is InputEventMouseMotion:
		if event.relative != Vector2.ZERO:
			point_ship(event.position)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				if dock:
					picker.toggle_list(self)
			KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT:
				if dock and picker.listed:
					if event.keycode in [KEY_LEFT,KEY_RIGHT]:
						picker.turn_page(self,-1 if event.keycode==KEY_LEFT else 1)
					else:
						picker.cycle(self,-1 if event.keycode==KEY_UP else 1)
				elif dock:
					picker.select(self,controls.next_slot(selected,bay,event.keycode))
					sfx("tick")
			KEY_F3:
				if dock:
					front.open(Frontend.Page.OPTIONS,true)
			KEY_PAGEUP, KEY_PAGEDOWN:
				if dock:
					picker.cycle(self,-1 if event.keycode==KEY_PAGEUP else 1)
			KEY_END:
				if dock and flying:
					front.open(Frontend.Page.ABORT,true)
			KEY_DELETE:
				if dock:
					salvage_selected()
			KEY_HOME:
				if dock:
					sort_parts()
			KEY_U:
				if dock:
					upgrade_selected()
			KEY_N:
				if not flying and not trip.active():
					front.open(Frontend.Page.CHART)
			KEY_H:
				if dock and not flying:
					front.change_level()
			KEY_C:
				if dock:
					picker.switch(self,1-bay,true)
			KEY_X:
				if dock:
					comparison.open()
			KEY_V:
				if dock:
					tuning.open()
			KEY_O:
				if dock:
					yard.open()
			KEY_Y:
				if dock:
					open_builds(3)
			KEY_P:
				if dock:
					open_builds(2)
			KEY_K:
				if dock:
					open_builds()
			KEY_L:
				if dock:
					mark_item()
			KEY_R:
				if dock:
					storage.open()
			KEY_J:
				if dock:
					toggle_foundry()
					var item = gear.at(selected)
					workshop.trophies.enter(workshop,item.get("relic",0) if item else 0)
			KEY_G:
				if dock:
					toggle_foundry()
			KEY_T:
				if dock:
					transfer(selected)
			KEY_I, KEY_ESCAPE:
				if cancel_outfit_action(event.keycode==KEY_ESCAPE):
					return
				if flying or not dock or trip.active():
					change_view()
				elif event.keycode==KEY_ESCAPE:
					held = -1
					front.open(Frontend.Page.TITLE)
			KEY_ENTER,KEY_KP_ENTER:
				change_view()
			KEY_TAB:
				if not flying and not trip.active():
					open_secrets()
				elif flying:
					field_loot.inspect(self)
			KEY_S:
				if dock:
					open_builds()
					loadout.synergies.open(loadout,true)
			KEY_Q:
				if dock:
					open_builds()
					loadout.planner.open(loadout)
				else:
					pulse()
			KEY_1, KEY_2, KEY_3:
				if dock and not flying and not trip.active():
					frontier.pending = -1
					pending_secret = false
					pending_story = false
					command.pending = 0
					gauntlet.pending = false
					hive.pending = false
					vault.pending = -1
					siege.pending = -1
					sector = event.keycode-KEY_1
					sfx("equip")
			KEY_E:
				if dock:
					toggle_item(selected)
	if not event is InputEventMouseButton:
		return
	var p = event.position
	if not dock:
		if event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
			pulse()
		if event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			if flying:
				if field_loot.active() and field_loot.BAR.has_point(p):
					field_loot.inspect(self)
				elif (special.INVENTORY if special.kind>=0 else Rect2(1227,18,172,44)).has_point(p):
					change_view()
			elif gear.maps[sector] and SECRET_MENU.has_point(p):
				open_secrets()
			elif (SECRET_SHIP if gear.maps[sector] else RETURN_SHIP).has_point(p):
				change_view()
		return
	if event.pressed and event.button_index==MOUSE_BUTTON_LEFT and loadout.synergies.ENTRY.has_point(p):
		open_builds()
		loadout.synergies.open(loadout,true)
		return
	if event.pressed and event.button_index==MOUSE_BUTTON_LEFT and MENU.has_point(p) and cancel_outfit_action():
		return
	if event.pressed and not BULK.has_point(p):
		if bulk:
			toast_time = 0
		bulk = false
	if not flying and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if DIFFICULTY.has_point(p):
			front.change_level()
			return
		if trip.active() and p.y>=799 and p.x<=1082:
			return
		if gauntlet.pending and Rect2(46,808,1036,80).has_point(p):
			front.open(Frontend.Page.GAUNTLET)
			return
		if command.pending and Rect2(46,808,1036,80).has_point(p):
			front.open(Frontend.Page.ROUTES)
			front.rank = command.pending
			return
		if hive.pending and Rect2(46,808,1036,80).has_point(p):
			front.open(Frontend.Page.HIVE)
			return
		if vault.pending>=0 and Rect2(46,808,1036,80).has_point(p):
			front.open(Frontend.Page.ROUTES)
			front.toggle_vaults()
			front.selection = vault.pending
			return
		if siege.pending>=0 and Rect2(46,808,1036,80).has_point(p):
			front.open(Frontend.Page.ROUTES)
			front.toggle_hunts()
			front.selection = siege.pending
			return
		if frontier.pending>=0 and Rect2(46,808,1036,80).has_point(p):
			front.open(Frontend.Page.CHART)
			front.selection = frontier.pending
			return
		for j in Routes.NAMES.size():
			if route_rect(j).has_point(p):
				frontier.pending = -1
				pending_secret = false
				pending_story = false
				command.pending = 0
				gauntlet.pending = false
				hive.pending = false
				vault.pending = -1
				siege.pending = -1
				sector = j
				sfx("equip")
				return
	var i = slot_at(p)
	if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if picker.port>=0 and (i>=0 or picker.NEXT.has_point(p)):
			picker.cycle(self,-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
		return
	if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
		toggle_item(i)
		return
	if event.button_index!=MOUSE_BUTTON_LEFT:
		return
	if not event.pressed:
		if held>=0 and i>=0 and held!=i and p.distance_to(click_pos)>6:
			swap(held,i)
		held = -1
		return
	held = -1
	if i>=0:
		confirm = false
		if gear.at(i) or gear.mounted(i):
			picker.select(self,i)
			if gear.mounted(i):
				sfx("tick")
		else:
			picker.show_all(self)
		if gear.at(i):
			if event.shift_pressed:
				transfer(i)
			elif event.double_click:
				toggle_item(i)
			else:
				held = i
				click_pos = p
		return
	var part = gear.at(selected)
	if picker.listed and picker.HEADER.has_point(p):
		picker.list_header(self,p)
	elif picker.port>=0 and picker.LIST.has_point(p):
		picker.toggle_list(self)
	elif BAYS[0].has_point(p) or BAYS[1].has_point(p):
		picker.switch(self,int(BAYS[1].has_point(p)),false)
		sfx("equip")
	elif picker.port>=0 and picker.NEXT.has_point(p):
		picker.cycle(self,1)
	elif picker.port>=0 and picker.CLEAR.has_point(p):
		picker.show_all(self)
		sfx("tick")
	elif SORT_BAY.has_point(p):
		sort_parts()
	elif BULK.has_point(p):
		recycle_common()
	elif comparison.OPEN.has_point(p):
		comparison.open()
	elif RIVAL_PAGE.has_point(p):
		open_builds(3)
	elif yard.ENTRY.has_point(p) or picker.MODEL.has_point(p):
		yard.open()
	elif STORAGE.has_point(p):
		storage.open()
	elif RELIC_TAB.has_point(p) and part and part.has("relic"):
		toggle_foundry()
		workshop.trophies.enter(workshop,part.relic)
	elif tuning.ENTRY.has_point(p) and part:
		tuning.open()
	elif MARK.has_point(p):
		mark_item()
	elif STORE.has_point(p):
		transfer(selected)
	elif SHIP_SELECT.has_point(p):
		open_builds(2)
	elif BUILDS.has_point(p):
		open_builds()
	elif FOUNDRY.has_point(p):
		toggle_foundry()
	elif Rect2(1110,815,280,58).has_point(p):
		change_view()
	elif Rect2(1255,25,135,40).has_point(p):
		set_option("sound",muted)
	elif SETTINGS.has_point(p):
		front.open(Frontend.Page.OPTIONS,true)
	elif MENU.has_point(p):
		if flying:
			front.open(Frontend.Page.ABORT,true)
		elif trip.active():
			trip.resume()
		else:
			front.open(Frontend.Page.TITLE)
	elif part and Outfit.EQUIP.has_point(p):
		toggle_item(selected)
	elif part and Outfit.LEVEL.has_point(p):
		upgrade_selected()
	elif part and not gear.mounted(selected) and Outfit.SELL.has_point(p):
		salvage_selected()
	else:
		confirm = false

func upgrade_selected():
	var part = gear.at(selected)
	if part:
		if part.level==gear.MAX_LEVEL:
			master_panel.open()
		elif gear.upgrade(part):
			update_gear()
			sfx("up")
			message("Level %d   /   %s" % [part.level,gear.title(part)])
		else:
			message("Earn scrap from kills or salvage")

func salvage_selected():
	if away_from_port():
		message("Return to Breakwater to salvage gear")
		return
	var part = gear.at(selected)
	bulk = false
	if part and not gear.mounted(selected):
		if gear.builds.holds(part):
			message("Clear this part from saved ships first    [K]")
		elif part.has("chip"):
			message("Recover the chip in Manage storage    [R]")
		elif gear.protected_item(part):
			message("Unpin this part before salvaging")
		elif confirm:
			gear.salvage(selected)
			update_gear()
			if gear.at(selected):
				message("Legendary delivered to cargo")
			else:
				selected = gear.destination(part)
		else:
			confirm = true

func draw_brand():
	box(0,0,1440,90,Color("070f1cfa"))
	poly([0,0,295,0,251,90,0,90],Color("112237"))
	poly([282,0,288,0,244,90,238,90],Color("29415c"))
	line(0,89,1440,89,LINE)
	poly([46,28,92,28,85,37,70,37,58,62,51,62,59,37,46,37],ORANGE)
	poly([75,41,83,41,68,62,60,62],ORANGE)
	caption(109,48,"OUTFIT",37,ICE)
	var equipped = gear.equipped+gear.supports
	caption(111,68,"%d / 11 FITTED"%(11-equipped.count(null)),16,AQUA)
	var pad = controls.pad
	Outfit.link(self,BUILDS,"Builds","RB" if pad else "K",17)
	Outfit.link(self,FOUNDRY,"Foundry","LB" if pad else "G",17)
	Outfit.link(self,SETTINGS,"Settings","RB › Start" if pad else "F3",16)
	var back = "End flight" if flying else "Return" if trip.active() else "Main menu"
	var nested = confirm or bulk or picker.listed
	if nested:
		back = "Cancel" if confirm or bulk else "Close list"
	Outfit.link(self,MENU,back,"B" if pad else "End" if flying and not nested else "Esc",17)
	if recorder.session:
		Outfit.link(self,flight_log.ENTRY,"Log" if pad else "Flight log","RB › RS" if pad else "D",16)
	var x = 1068 if recorder.session else 993
	draw_set_transform(Vector2(x,44))
	for k in 3:
		poly([0,-10+k*5,12,-4+k*5,0,2+k*5,-12,-4+k*5],ORANGE)
		line(-12,-4+k*5,0,2+k*5,INK)
		line(12,-4+k*5,0,2+k*5,INK)
	draw_set_transform(Vector2.ZERO)
	label(x+24,52,gear.scrap,21,ICE,true)
	if not recorder.session and gear.scrap<1000000:
		right(1198,51,"SCRAP",15,DIM,true)
	line(1224,25,1224,65,LINE)
	Outfit.link(self,loadout.synergies.ENTRY,"Synergies","RB › RT" if pad else "S",16)

func draw_mount(index,hover,target):
	var r = slot_rect(index)
	var x = r.position.x
	var y = r.position.y
	var item = gear.at(index)
	var kind = gear.mount_type(index)
	var title = yard.mount_title(Gear.Loadouts.MOUNTS.find(index))
	var c = Gear.Bio.BIO if Gear.Bio.alien(item) else Color(gear.COLORS[item.tier]) if item else STEEL
	var active = target==index
	var over = index==hover
	var compatible = held>=0 and gear.at(held) and gear.at(held).slot==kind
	var edge = AQUA if active else SILVER if over else c if compatible else LINE
	cut_panel(r,edge,10)
	cut_panel(r.grow(-2 if active else -1),Color("14354a") if active else Color("172638") if over else Color("0b1929"),9)
	box(x,y+1,3,64,c)
	if active:
		poly([x+156,y,x+187,y,x+194,y+7,x+163,y+7],AQUA)
	var point = Vector2(x+32,y+38)
	if item:
		halo(point,35,Color(c,.29))
		icon(item,point,44,c)
		caption(x+62,y+22,title.to_upper(),15,AQUA if active else SILVER)
		var nameplate = gear.title(item)
		label(x+62,y+46,nameplate,Outfit.fit(self,nameplate,128,17),ICE,true)
		label(x+62,y+65,"Lv. %d"%item.level,13,c,true)
		if item.has("chip"):
			gear.builds.icon(self,item.chip,Vector2(x+176,y+21),27)
		elif item.level>=4:
			ring(x+176,y+21,6,SILVER,1.5)
		meter(x+107,y+59,72,1.0 if item.level==10 else float(item.xp)/gear.need(item),c,3)
	else:
		middle(x+33,y+48,"+",28,STEEL)
		label(x+62,y+36,title,16,DIM,true)
		label(x+62,y+57,"Empty",14,DIM)

func draw_cargo(i,hover):
	var r = slot_rect(i)
	var part = gear.at(i)
	var c = Gear.Bio.BIO if Gear.Bio.alien(part) else Color(gear.COLORS[part.tier]) if part else LINE
	var bg = Color("0b1625ee")
	if part:
		bg = bg.lerp(c,.105)
	if selected==i:
		bg = bg.lerp(AQUA,.14)
	frame(r,bg,AQUA if selected==i else SILVER if hover==i else c.darkened(.43) if part else LINE)
	if part:
		var p = r.get_center()
		halo(p,31,Color(c,.16))
		icon(part,p,43,c)
		box(p.x-15,p.y+28,30,2,c)
		if gear.protected_item(part):
			box(p.x-30,p.y-30,15,16,INK)
			middle(p.x-23,p.y-17,"P",13,ORANGE,true)
		if part.has("chip"):
			gear.builds.icon(self,part.chip,p+Vector2(19,18),29)
		if gear.builds.holds(part):
			box(p.x-30,p.y+13,15,16,INK)
			middle(p.x-23,p.y+26,"S",13,AQUA,true)
		if part.level>1:
			box(p.x+9,p.y-30,21,17,INK)
			middle(p.x+19,p.y-17,part.level,12,c,true)
		if field_loot.new_part(part):
			box(p.x-12,p.y+19,24,11,INK)
			middle(p.x,p.y+29,"NEW",11,GREEN,true)
		if picker.matches(gear,part):
			picker.mark(self,r,selected==i)
		elif picker.port>=0 and hover!=i:
			draw_rect(r,Color("030f20a8"))
	elif hover!=i:
		draw_circle(r.get_center(),1.6,LINE)

	if selected==i:
		draw_rect(r.grow(1),AQUA,false,2)
		if not controls.keyboard_focus:
			Outfit.corners(self,r.grow(1),ICE)

func draw_details(view):
	var item = view.item
	cut_panel(Rect2(850,465,538,313),Color("0a1626fd"),11)
	if not item:
		if picker.port>=0:
			var title = yard.mount_title(Gear.Loadouts.MOUNTS.find(picker.port))
			middle(1119,601,title+" empty",24,ICE,true)
			var hint = "Open the Shipyard to see available designs."
			if gear.alternatives(picker.port):
				hint = "Flick the right stick to preview a spare, then press A." if controls.pad else "Choose a highlighted spare, then equip it."
			middle(1119,636,hint,17,SILVER)
		else:
			middle(1119,601,"No part selected",23,ICE,true)
			middle(1119,636,"Use the D-pad to choose a fitted part." if controls.pad else "Choose a part on your ship or in either bay.",17,SILVER)
		return
	cut_panel(Rect2(850,465,538,92),Color("162a40"),11)
	var c = Gear.Bio.BIO if Gear.Bio.alien(item) else Color(gear.COLORS[item.tier])
	box(850,465,527,2,c)
	halo(Vector2(906,515),50,Color(c,.26))
	icon(item,Vector2(906,516),62,c)
	var port = view.port
	var state = "FITTED" if view.fitted else "REMOVED" if view.removing else "PREVIEW"
	caption(956,487,state+"   /   "+yard.mount_title(view.focus).to_upper(),16,GREEN if view.fitted else ORANGE if view.removing else AQUA)
	var nameplate = gear.title(item)
	label(955,516,nameplate,Outfit.fit(self,nameplate,230,26),ICE,true)
	var category = gear.SLOTS[item.slot]
	if item.slot==0:
		category = gear.PATTERNS[item.model]
	elif item.slot==1:
		category = gear.PAYLOADS[item.model]
	var description = gear.RARITY[item.tier]+"   /   "+category
	var tint = c
	if item.has("signature"):
		description = "Overrun   /   "+category
		tint = Gear.Signature.TINT[item.signature]
	elif Gear.Bio.alien(item):
		description = "Living   /   "+category
		if item.has("razor"):
			description = "Razor   /   Dash converts fire to thorns"
			tint = Gear.Bio.Razor.COLOR
		elif item.has("strain"):
			description = Gear.Bio.Strain.NAMES[item.strain]+"   /   "+Gear.Bio.Strain.describe(item.slot,item.strain)
			tint = Gear.Bio.Strain.color(item)
		elif item.has("crown"):
			description = "Crowned   /   "+category
			tint = Hardware.ROYAL
		elif item.has("relic"):
			description = "Living relic   /   "+gear.PERKS[item.slot]
	elif item.has("relic"):
		description = "Relic   /   "+gear.NAMES[item.slot][item.model]
		tint = Gear.Relics.HUE
	elif Gear.Bio.family(item)>=0:
		var family = Gear.Bio.family(item)
		description = gear.RARITY[item.tier]+"   /   "+Gear.Bio.LINES[family]
		tint = Gear.Bio.COLORS[family]
	label(956,539,description,Outfit.fit(self,description,232,16),tint,false,232)
	Outfit.link(self,MARK,"Pin" if not gear.protected_item(item) else "Unpin","X" if controls.pad else "L",14,gear.protected_item(item))
	var full = null not in (gear.reserve if bay==0 else gear.cargo)
	Outfit.link(self,STORE,"Full" if full and not view.fitted else "Move","RT" if controls.pad else "T",14,false,view.fitted or full)
	right(1366,504,"LEVEL %d"%item.level,15,ICE,true)
	right(1366,529,("%d / %d XP" % [item.xp,gear.need(item)]) if item.level<10 else "MAX",13,DIM)
	meter(1270,539,96,1.0 if item.level==10 else float(item.xp)/gear.need(item),c,4)
	line(870,557,1368,557,LINE)
	var mounted = gear.at(port)
	var values = gear.bonuses(item)
	var row = 0
	var tuned = item.has("tune")
	var tone = Gear.Tune.COLORS[item.tune.target] if tuned else AQUA
	var entry = tuning.ENTRY
	cut_panel(entry,Color(tone,.23 if Outfit.over(self,entry) else .10),5)
	var shortcut = "   LB › RB" if controls.pad else "    [V]"
	middle(entry.get_center().x,581,("Tuned   %d"%(item.tune.grade+1) if tuned else "Tune part")+shortcut,14,tone,true)
	var heading = "REPLACES   /   "+gear.title(mounted).to_upper() if mounted else "EMPTY MOUNT"
	caption(1113,581,"IN FLIGHT" if view.fitted else heading,16,AQUA)
	for i in [item.slot]+range(8):
		if values[i]==0:
			continue
		label(872,607+row*24,"+%d%s  %s"%[values[i],gear.UNITS[i],gear.STATS[i]],16,ICE if row==0 else c)
		values[i] = 0
		row += 1
	if item.has("affix"):
		label(872,679,Gear.Affix.label(item),15,Gear.Affix.COLORS[item.affix],true)
	elif item.tier==3:
		if item.has("relic") and Gear.Bio.alien(item):
			label(872,679,Gear.Bio.describe(item),14,Gear.Bio.BIO,true)
		else:
			label(872,679,gear.PERKS[item.slot],15,ORANGE,true)
	elif item.slot in [0,1,8,9]:
		var recipe = {0:0,1:6,8:9,9:12}[item.slot]+item.model
		label(872,679,Gear.RECIPES[recipe][3],15,SILVER)
	if Gear.Foundry.fitted(item):
		label(872,696,Gear.Foundry.detail(gear,item),14,Gear.Foundry.VOLT,true)
	elif item.has("signature"):
		label(872,696,Gear.Signature.EFFECTS[item.signature],14,Gear.Signature.TINT[item.signature],true)
	elif item.has("relic"):
		var relic = item.relic
		label(872,696,Gear.Relics.HOOKS[relic]+"   /   "+Gear.Relics.detail(relic,gear.rank(item)),14,Gear.Relics.HUE,true)
		frame(RELIC_TAB,Color("213954") if RELIC_TAB.has_point(get_local_mouse_position()) else INK,LINE)
		middle(1306,694,"Relics    [J]" if not controls.pad else "Foundry / Relics",13,AQUA,true)
	elif Gear.Bio.alien(item):
		label(872,696,Gear.Bio.describe(item),14,Gear.Bio.BIO,true)
	elif Gear.Bio.family(item)>=0:
		label(872,696,Gear.Bio.describe(item),14,Gear.Bio.COLORS[Gear.Bio.family(item)],true)
	elif item.slot in [0,1]:
		right(1363,698,gear.pattern(item),15,AQUA,true)
	if view.fitted:
		if Gear.Foundry.fitted(item) and trip.state==trip.State.OUTFIT:
			label(1113,607,"Dash    ["+("RB" if controls.pad else "Shift")+"]",16,GREEN)
			label(1113,631,"Arc to three nearby enemies",15,DIM)
		elif item.slot==8:
			var left = selected==Gear.SUPPORT
			var key = ("LB" if left else "RB") if controls.pad else keys.name(7 if left else 8)
			label(1113,607,"Wing command    ["+key+"]",16,GREEN)
			label(1113,631,["Guided salvo","Shield transfer","Lightning fan"][item.model],15,DIM)
		elif item.slot==9:
			label(1113,607,"Switch aim    ["+("RS" if controls.pad else keys.name(9))+"]",16,GREEN)
			label(1113,631,"Tracking or rear fire",15,DIM)
		else:
			var hint = "Chip socket opens at level 4" if item.level<4 else "Mastery opens at level 10"
			label(1113,607,"Gains XP on kills" if item.level<10 else "Maximum level",16,GREEN)
			if item.level==10:
				hint = "Review your mastery." if item.has("mastery") else "Select Mastery to specialize."
			label(1113,631,hint,15,DIM)
	elif view.removing:
		label(1113,607,"Stored in "+("Reserve" if bay else "Cargo"),16,SILVER,true)
		label(1113,631,"Equip to fit it again.",15,DIM)
	else:
		Outfit.differences(self,view,mounted)
	if view.fitted and gear.free_slot()<0:
		Outfit.secondary(self,Outfit.EQUIP,"Bays full",true)
	else:
		Outfit.primary(self,"Unequip" if view.fitted else "Equip")
	var cost = gear.upgrade_cost(item)
	if item.level==10:
		var r = Outfit.LEVEL
		var title = (Gear.Mastery.name(item) if item.has("mastery") else "Mastery")+("  [Y]" if controls.pad else "  [U]")
		var hue = Gear.Mastery.TINT[item.mastery] if item.has("mastery") else GREEN
		frame(r,Color(hue,.25 if r.has_point(get_local_mouse_position()) else .11),hue)
		middle(r.get_center().x,736,title,Outfit.fit(self,title,r.size.x-12,16),hue,true)
	else:
		Outfit.secondary(self,Outfit.LEVEL,"Level   [%s]   ·   %d"%["Y" if controls.pad else "U",cost],gear.scrap<cost)
	var locked = not gear.can_recycle(item)
	var status = "Saved ship" if gear.builds.holds(item) else "Chip fitted" if item.has("chip") else "Pinned"
	var resale = "Port only" if away_from_port() else "Salvage +%d"%gear.price(item)+("?" if confirm else "")
	var sell_rect = Outfit.SELL
	if confirm and not locked and not away_from_port():
		frame(sell_rect,Color("411927"),RED)
		middle(sell_rect.get_center().x,736,resale,17,ICE,true)
	else:
		Outfit.secondary(self,sell_rect,status if locked else resale,view.fitted or locked or away_from_port())

func hangar():
	if sector==0:
		draw_texture_rect(Textures.fetch(SKY),Rect2(0,0,1440,900),false)
	else:
		draw_texture_rect(Textures.fetch(WORLDS[sector]),Rect2(0,-435,1440,2160),false)
	box(0,0,1440,900,Color("04091562"))
	draw_brand()
	Outfit.tools(self)
	var items = gear.alternatives(picker.port)
	if picker.listed and selected not in items:
		picker.listed = false
	if not picker.listed:
		bay_tabs(items)
	var center = Vector2(427,317)
	var hover = -1 if controls.keyboard_focus else slot_at(get_local_mouse_position())
	var view = Outfit.selection(self)
	var preview = view.parts
	var fit = view.item
	var focus = view.focus
	var previewing = view.previewing
	var projected = view.stats
	Outfit.cradle(self,center)
	var origin = picker.origin(self)
	for i in 8:
		var p = slot_rect(32+i).get_center()
		var side = -1 if i<4 else 1
		var start = p.x-side*99
		var tip = refit.anchor(self,origin,i,side)
		var arm = 427+side*(153 if i%4==0 else 138)
		var c = AQUA if focus==i else Color("5481a77a")
		line(start,p.y,arm,p.y,c)
		line(arm,p.y,tip.x,tip.y,c)
		draw_circle(tip,3,c)
		if previewing and focus==i:
			Outfit.trace_wire(self,Vector2(start,p.y),Vector2(arm,p.y),tip)
	var changed = view.changed
	var installation = refit if changed and not options.values.reduced_motion else null
	ship(origin,.79,0.0,1.0,gear.airframe,preview,focus,installation)
	if installation:
		refit.withdraw(self,origin)
	if flying:
		wear.plate(self,origin,.79,0)
	for i in 8:
		draw_mount(32+i,hover,view.port)
	for i in 3:
		if i<2 and preview[8+i] and not (installation and i+8 in refit.transfers and refit.age(i+8)<.08):
			var x = 427+(-147 if i==0 else 147)
			var location = Vector2(x,414)
			if installation and 8+i in refit.transfers:
				location = refit.approach(self,location,8+i,1)
			icon(preview[8+i],location,53)
			if focus==8+i:
				ring(location.x,location.y,32,AQUA,2)
		draw_mount(Gear.SUPPORT+i,hover,view.port)
	if changed:
		refit.draw(self,origin)
	cut_panel(Rect2(275,449,303,43),Color("0e2134fb"),7)
	line(426,456,426,486,LINE)
	Outfit.link(self,yard.ENTRY,"Shipyard","RB › LB" if controls.pad else "O")
	Outfit.link(self,RIVAL_PAGE,"Rivals","RB › Y×3" if controls.pad else "Y")
	cut_panel(Rect2(46,589,762,189),Color("0a1626fa"),12)
	cut_panel(Rect2(46,589,762,49),Color("0f2a3f"),12)
	Outfit.link(self,comparison.OPEN,"Compare","RB › LS" if controls.pad else "X")
	if not (changed or previewing) or not refit.changes(self,preview,changed):
		var counts = gear.builds.counts(preview)
		for i in 4:
			var xx = 245+i*71
			gear.builds.icon(self,i,Vector2(xx,614),30)
			label(xx+19,620,counts[i],15,gear.builds.COLOR[i] if counts[i]>0 else DIM,true)
	var summary = gear.PATTERNS[preview[0].model] if preview[0] else "Backup gun"
	if gear.core>=0:
		summary = Gear.Core.NAMES[gear.core]+" core"
	if changed:
		var which = refit.mounts[0]
		var equipment = gear.at(Gear.Loadouts.MOUNTS[which])
		summary = ("Fitted    /    "+gear.title(equipment) if equipment else yard.mount_title(which)+" empty") if refit.mounts.size()==1 else "%d mounts updated"%refit.mounts.size()
	if view.removing:
		summary = "Removed   /   "+gear.title(fit)
	elif previewing:
		summary = "Preview   /   "+gear.title(fit)
	elif view.fitted and fit and not changed and gear.core<0:
		summary = "Fitted   /   "+gear.title(fit)
	right(785,620,summary,Outfit.fit(self,summary,265,17),ORANGE if view.removing else GREEN if changed else AQUA,true)
	line(68,638,786,638,LINE)
	for i in 8:
		var x = 69+(i%4)*184
		var y = 663+floori(i/4.0)*58
		var title_stat = gear.STATS[i]
		if flying and i in [4,5]:
			title_stat += "    /    %d left"%ceili(shield if i==4 else hull)
		label(x,y,title_stat,15,RED if flying and i==5 and hull<stats[5]*.25 else DIM)
		label(x,y+26,str(projected[i])+gear.UNITS[i],22,ICE,true)
		var delta = refit.difference[i] if changed else projected[i]-stats[i]
		if delta:
			label(x+72,y+24,"%+d"%delta+gear.UNITS[i],18,GREEN if delta>0 else RED,true)
	if picker.listed:
		picker.draw_list(self,items,hover)
	else:
		for i in 32:
			draw_cargo(i+bay*Gear.RESERVE,hover)
	Outfit.spare_strip(self,items)
	draw_details(view)
	box(0,799,1440,101,Color("060e19fc"))
	line(0,799,1440,799,LINE)
	route_bar()
	if controls.keyboard_focus and selected>=0:
		var focus_box = picker.row(items.find(selected)) if picker.listed else slot_rect(selected)
		Outfit.corners(self,focus_box.grow(2),ORANGE)
	if held>=0 and gear.at(held) and click_pos.distance_to(get_local_mouse_position())>6:
		var item = gear.at(held)
		icon(item,get_local_mouse_position(),54,Color(gear.COLORS[item.tier]))

func route_bar():
	if trip.active() and not flying:
		var gate = trip.state==trip.State.OUTFIT and trip.return_page=="gate"
		var cargo = trip.state==trip.State.OUTFIT and trip.return_page=="stash"
		var title = trip.site.title if gate else arcade.Sector.NAMES[arcade.run.map.area]
		var hint = "Review your flight plan before crossing" if gate else "Your ship and crew are waiting"
		if confirm or bulk or picker.listed:
			var action = "Cancel salvage" if confirm or bulk else "Close list"
			hint = ("B    " if controls.pad else "Esc    ")+action
		elif cargo:
			hint = "A    Equip or remove      /      B    Back to Cargo" if controls.pad else "E    Equip or remove      /      Esc    Back to Cargo"
		caption(46,835,"STARGATE" if gate else "EXPLORE",18,AQUA)
		label(46,864,title,21,ICE,true)
		label(390,851,hint,19,SILVER)
		var back = "Back to gate" if gate else "Back to Cargo" if cargo else "Back to Explore"
		button(Rect2(1110,815,280,58),back+("   [Start]" if controls.pad else "   [Enter]"))
		return
	var destination_id = frontier.active if flying else frontier.pending
	if gauntlet.active if flying else gauntlet.pending:
		front.gauntlet_menu.bar(self)
	elif destination_id>=0:
		var tint = frontier.LIGHTS[destination_id]
		label(46,839,"Flight paused" if flying else "Star chart    [N]",19,ICE,true)
		label(46,864,"Refit your ship" if flying else "1–3   Free flight",15,DIM)
		frame(Rect2(235,815,846,64),Color(tint,.15),tint)
		label(261,840,frontier.NAMES[destination_id].to_upper(),16,tint,true)
		label(261,864,frontier.TITLES[destination_id],18,ICE,true)
		right(1050,854,frontier.ORDERS[destination_id],18,ICE,true)
	elif command.rank if flying else command.pending:
		var tier = command.rank if flying else command.pending
		label(46,839,"Flight paused" if flying else "Overrun",18,ICE,true)
		label(46,864,"Refit your ship" if flying else "1–3   Free flight",15,DIM)
		frame(Rect2(235,815,846,64),Color(ORANGE,.13),ORANGE)
		label(258,854,Routes.NAMES[sector]+"   /   "+Commanders.LEVELS[tier],21,ICE,true)
		right(1055,854,"Down %d/2 and win   /   "%[mini(2,command.defeated) if flying else 0]+Gear.Signature.NAMES[sector],17,ORANGE,true)
	elif hive.active if flying else hive.pending:
		front.hive_menu.bar(self)
	elif (vault.active if flying else vault.pending)>=0:
		var n = vault.active if flying else vault.pending
		frame(Rect2(235,815,846,64),Color(Vault.TINT[n],.12),Vault.TINT[n])
		label(46,839,"Flight paused" if flying else "Deep vault",19,ICE,true)
		label(46,864,"Refit your ship" if flying else "1–3   Free flight",15,DIM)
		label(255,854,Vault.NAMES[n],22,Vault.TINT[n],true)
		right(1050,854,Vault.HINTS[n],18,ICE,true)
	elif (siege.active if flying else siege.pending)>=0:
		var n = siege.active if flying else siege.pending
		frame(Rect2(235,815,846,64),Color(Siege.TINT[n],.12),Siege.TINT[n])
		label(46,839,"Flight paused" if flying else "Carrier hunt",19,ICE,true)
		label(46,864,"Refit your ship" if flying else "1–3   Free flight",15,DIM)
		label(255,854,Siege.NAMES[n],22,Siege.TINT[n],true)
		right(1050,854,Siege.ORDERS[siege.phase] if flying else Siege.HINTS[n],18,ICE,true)
	elif flying:
		label(46,839,"Flight paused    /    Swap equipment here",18,ICE,true)
		label(46,865,"Left stick to steer     •     X to pulse     •     B to dash     •     View for controls" if controls.pad else "Mouse or "+keys.movement()+" to steer     •     Right-click for pulse     •     "+keys.name(5)+" to dash",15,DIM)
		right(1081,839,"CHAPTER  0%d"%(sector+1) if story.active else "SECRET MISSION" if secret else "SECTOR  0%d"%(sector+1),14,ORANGE,true)
		right(1081,864,Story.TITLES[sector] if story.active else Field.NAMES[sector] if secret else Routes.NAMES[sector],19,ICE,true)
	else:
		label(46,839,"Select sector",19,ICE,true)
		label(46,864,"View   /   Guide" if controls.pad else "Secrets   [Tab]" if gear.maps.has(true) else "Keys  1   2   3",15,DIM)
		for i in Routes.NAMES.size():
			var r = route_rect(i)
			var x = r.position.x
			var hot = i==sector
			var chapter = pending_story and hot
			var special = pending_secret and hot
			var c = Field.AMBER if special else Routes.COLORS[i]
			var hover = r.has_point(get_local_mouse_position())
			frame(r,Color(c,.12) if hot or hover else PANEL,c if hot else SILVER if hover else LINE)
			sector_image(i,Rect2(x+6,821,61,48))
			label(x+80,838,"CHAPTER  0%d"%(i+1) if chapter else "SECRET    /    78 SEC" if special else "0%d    /    %s"%[i+1,["PATROL","ASSAULT","SIEGE"][i]],12,c if hot else DIM,true)
			label(x+80,862,Story.TITLES[i] if chapter else Field.NAMES[i] if special else Routes.NAMES[i],18,ICE if hot else SILVER,true)
			if hot:
				box(x,876,r.size.x,3,c)
	var launch_text = "Resume flight   [I]" if flying else "Launch   [Enter]    ›"
	if controls.pad:
		launch_text = "Resume   [Start]" if flying else "Launch   [Start]"
	button(Rect2(1110,815,280,58),launch_text,true)

func route_rect(i):
	return Rect2(235+i*283,815,265,64)

func hud():
	if drill.active:
		drill.hud(self)
		charged.meter(self,true)
		return
	for b in banners:
		var x = clampf(b.pos.x,115,1325)
		var alpha = minf(1,b.life*3)
		var width = bold.get_string_size(b.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
		var point = Vector2(round(x-width*.5),round(b.pos.y))
		draw_string_outline(bold,point,b.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,17,5,Color(INK,alpha))
		draw_string(bold,point,b.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color(b.tint,alpha))
	box(0,0,1440,80,Color("06101df5"))
	box(0,79,1440,1,LINE)
	label(37,33,"HULL",14,ICE,true)
	var fraction = float(hull)/stats[5]
	meter(101,22,169,fraction,RED if fraction<=.24 else ORANGE,10)
	label(285,33,"%d / %d"%[maxi(0,ceili(hull)),stats[5]],14)
	label(37,58,"SHIELD",14,ICE,true)
	meter(101,47,169,float(shield)/maxi(1,stats[4]),AQUA,10)
	fractures.meter(self)
	charged.meter(self)
	var commander = enemies.find_custom(func(e): return e.elite)
	var c = Routes.COLORS[sector]
	if vault.active>=0:
		vault.hud(self)
	elif hive.active:
		hive.hud(self)
	elif siege.active>=0:
		siege.hud(self)
	elif fleet.ending:
		middle(684,46,"FLAGSHIP DESTROYED",22,GREEN,true)
	elif story.active and (story.hold>0 or story.operation!=""):
		story.hud(self)
	elif secret:
		var hunt_key = field.cleared and not gear.vaults[sector] and field.progress<6
		var target = "Vault • all marked targets" if hunt_key else Field.ORDERS[sector]
		var goal = 6 if hunt_key else Field.QUOTA[sector]
		middle(684,31,"%s   /   %d of %d     •     %ds"%[target,mini(field.progress,goal),goal,maxi(0,ceili(Field.RAID_TIME-elapsed))],17,Field.AMBER,true)
		meter(460,46,448,elapsed/Field.RAID_TIME,GREEN if field.cleared else Field.AMBER,7)
	elif wyrm.active:
		wyrm.hud(self)
	elif rivals.active:
		rivals.hud(self)
	elif gauntlet.choice:
		middle(684,46,"FLAGSHIP DESTROYED",22,GREEN,true)
	elif commander>=0:
		var e = enemies[commander]
		var nameplate = leg_name() if e.boss else Routes.ELITES[sector]
		var display = "%s   /   %s   •   %d%%" % [nameplate.to_upper(),"PHASE II" if e.hp<e.max*.5 else "PHASE I",ceili(100.0*e.hp/e.max)]
		if e.boss and e.has("stations"):
			display += "    /    %d%% armor"%(18*e.stations) if e.stations else "    /    Exposed"
		if gauntlet.active:
			display = "%d/7    %s    •    %d%%    /    %ds"%[gauntlet.stage+1,nameplate.to_upper(),ceili(100.0*e.hp/e.max),maxi(0,ceili(gauntlet.LIMIT-leg_time))]
		middle(684,33,display,17,RED,true)
		meter(460,42,448,float(e.hp)/e.max,RED,7)
		if e.boss:
			for i in fleet.stations.size():
				var pod = fleet.stations[i]
				var x = 462+i*240
				var color = fleet.TINT[pod.design]
				caption(x,69,fleet.PODS[sector][i].to_upper() if pod.hp>0 else "OFFLINE",15,color if pod.hp>0 else DIM)
				meter(x+81,60,124,float(pod.hp)/pod.max,color,5)
	else:
		if frontier.active>=0:
			var n = frontier.active
			c = frontier.LIGHTS[n]
			var progress = "%d / %d"%[mini(frontier.score,frontier.GOAL[n]),frontier.GOAL[n]]
			middle(684,32,"%s     /     %02d   %s"%[frontier.NAMES[n].to_upper(),wave,leg_name()],17,ICE,true)
			middle(684,72,frontier.ORDERS[n]+"    •    "+progress,15,GREEN if frontier.earned else c,true)
		else:
			var route_name = Commanders.LEVELS[command.rank].to_upper() if command.rank else Routes.NAMES[sector].to_upper()
			middle(684,31,"%s     /     %02d   %s"%[route_name,wave,leg_name()],17,ICE,true)
		for i in 6:
			meter(460+i*76,45,68,1 if i+1<wave else leg_time/duration() if i+1==wave else 0,c,6)
	var free_line = not wyrm.active and not fleet.ending and commander<0 and not rivals.active
	if free_line and field.dread.active and not field.dread.missed and not field.dread.prize:
		field.dread.hud(self)
	elif free_line and meteor.live:
		meteor.hud(self)
	elif free_line and command.rank:
		middle(684,73,"%d / 2 COMMANDERS    •    %s"%[mini(command.defeated,2),Gear.Signature.NAMES[sector].to_upper()],14,GREEN if command.defeated>=2 else ORANGE,true)
	elif free_line and not field.convoy.groups.is_empty():
		field.convoy.hud(self)
	label(987,33,"PULSE",14,GREEN if pulse_charge==pulse_cost else DIM,true)
	meter(1057,24,132,float(pulse_charge)/pulse_cost,GREEN,7)
	label(987,58,"DASH",14,AQUA if dash<=0 else DIM,true)
	meter(1057,49,132,1-dash/dash_seconds,AQUA,7)
	if special.kind>=0:
		special.hud(self)
	else:
		button(Rect2(1227,18,172,44),"Ship   [Start]" if controls.pad else "Ship  [I]")
	box(0,854,1440,46,Color("06101df4"))
	var parts = "1 part" if loot_count==1 else "%d parts"%loot_count
	var tally = "1 kill" if kills==1 else "%d kills"%kills
	if flying and field_loot.active() and not drill.active and not gauntlet.choice and not hive.choice and not fleet.ending:
		field_loot.draw(self)
	else:
		label(29,883,"%02d:%02d    •    %s    •    %s    •    %d scrap"%[int(elapsed)/60,int(elapsed)%60,tally,parts,gear.scrap],15,ICE,true)
	support.hud(self)
	var notice = ""
	var ink = c
	if tide.active:
		tide.hud(self)
	elif field.alert>0:
		notice = field.notice
		ink = Field.AMBER
	elif toast_time>0:
		notice = toast
	elif overdrive>0:
		notice = "OVERDRIVE   %.1fs"%overdrive
		ink = ORANGE
	if notice!="":
		var width = bold.get_string_size(notice,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+46
		var y = 115 if pilot.y>245 else 818
		frame(Rect2(720-width*.5,y-23,width,34),Color("06101de0"),Color(ink,.45))
		middle(720,y,notice,16,ink,true)
	if chain>0:
		caption(1062,883,"%d CHAIN"%chain,18,ORANGE)
		meter(1062,890,89,chain_window/5.0,ORANGE,2)
		right(1203,884,"×%d"%multiplier(),21,ORANGE,true)
	else:
		caption(1070,883,"AUTO" if auto_fire else "MANUAL",17,DIM)
	caption(1238,883,"SCORE",17,DIM)
	right(1410,883,"%08d"%score,21,ICE,true)
	if gauntlet.choice:
		front.gauntlet_menu.options(self)
	elif hive.choice:
		front.hive_menu.options(self)
	elif not flying:
		results()

func results():
	box(0,0,1440,900,Color("010813ca"))
	if prize:
		var tint = Gear.Bio.BIO if hive.active or vault.active>=0 or siege.active>=0 else Gear.Relics.HUE
		frame(Rect2(414,39,612,82),INK,tint)
		icon(prize,Vector2(474,80),76)
		caption(535,72,("CROWNED    /    " if gauntlet.active else "SPECIMEN    /    " if vault.active>=0 else "BROOD RECOVERED    /    " if hive.active else "HYBRID RECOVERED     /     " if siege.active>=0 else "RELIC RECOVERED     /     ")+gear.SLOTS[prize.slot].to_upper(),17,tint)
		label(534,104,gear.title(prize),25,ICE,true)
		right(1002,75,"Level %d"%prize.level if gauntlet.active or hive.active or vault.active>=0 else "Living relic" if siege.active>=0 else "Foundry    /    Relics",16,SILVER)
		right(1002,103,("+1 spore" if spores_earned==1 else "+%d spores"%spores_earned)+"    /    Ship",16,Gear.Bio.BIO,true)
	if unlocked_ship>=0:
		var tone = Hull.COLORS[unlocked_ship]
		frame(Rect2(406,762,628,76),INK,tone)
		draw_texture_rect(Textures.fetch(Hull.LIVERY[unlocked_ship]),Rect2(426,768,65,65),false)
		caption(513,795,"NEW AIRFRAME    /    "+Hull.NAMES[unlocked_ship].to_upper(),21,tone)
		label(513,820,"Choose Airframes in Builds to take it for a spin.",17,ICE)
	var missed = Frontend.Exercise.suggest(self)
	if missed:
		var tint = Frontend.ART_TINT[missed[0]]
		frame(Rect2(338,762,764,78),INK,LINE)
		box(338,762,4,78,tint)
		caption(363,795,Frontend.Exercise.TOPICS[missed[0]].to_upper(),20,tint)
		label(363,821,missed[1],17,ICE)
		button(Frontend.Exercise.LESSON,"Practice    [X]" if controls.pad else "Practice    [F2]")
	var c = GREEN if victory else ORANGE
	frame(Rect2(338,142,764,605),PANEL,STEEL)
	if vault.active>=0:
		Vault.backdrop(self,vault.active,Rect2(339,143,762,164),366,111)
	elif hive.active:
		draw_texture_rect_region(Textures.fetch(Hive.Terrain),Rect2(339,143,762,164),Rect2(0,580,1024,220))
	elif frontier.active>=0:
		draw_texture_rect_region(Textures.fetch(frontier.MAPS[frontier.active]),Rect2(339,143,762,164),Rect2(0,649,941,202),Color(.65,.69,.77))
	else:
		sector_image(sector,Rect2(339,143,762,164),Color(.52,.6,.7))
	box(339,143,762,164,Color("01091660"))
	box(339,305,762,3,c)
	var heading = "SECTOR  0%d    /    %s"%[sector+1,Routes.NAMES[sector].to_upper()]
	if gauntlet.active:
		heading = "FLAGSHIP GAUNTLET    /    %d OF 7"%gauntlet.cleared
	elif command.rank:
		heading = Commanders.LEVELS[command.rank].to_upper()+"   /   "+Routes.NAMES[sector].to_upper()
	elif hive.active:
		heading = "THE HIVE    /    "+Hive.NAMES[hive.chamber].to_upper()
	elif vault.active>=0:
		heading = "DEEP VAULT    /    "+Vault.NAMES[vault.active].to_upper()
	elif siege.active>=0:
		heading = "CARRIER HUNT    /    "+Siege.NAMES[siege.active].to_upper()
	elif frontier.active>=0:
		heading = "FRONTIER   /   "+frontier.TITLES[frontier.active].to_upper()
	elif story.active:
		heading = "CHAPTER  0%d    /    %s"%[sector+1,Story.TITLES[sector].to_upper()]
	elif secret:
		heading = "SECRET MISSION    /    "+Field.NAMES[sector].to_upper()
	middle(720,203,heading+"     /     "+Challenge.NAMES[difficulty].to_upper(),17,ICE,true)
	middle(720,266,outcome,44,ICE,true)
	caption(389,360,"NEW BEST" if new_record else "SCORE",21,c)
	label(388,410,"%08d"%score,36,ICE,true)
	right(1051,361,"FLIGHT TIME",15,DIM,true)
	right(1051,410,"%02d:%02d"%[int(elapsed)/60,int(elapsed)%60],32,ICE,true)
	if not chips_earned.is_empty():
		middle(720,357,"CHIPS EARNED",15,DIM,true)
		for i in chips_earned.size():
			var x = 720+(i-(chips_earned.size()-1)*.5)*60
			gear.builds.icon(self,chips_earned[i],Vector2(x,396),64)
	line(389,440,1051,440,STEEL)
	var rows = [["Ships down",kills],["Best chain",longest_chain],["Parts found",loot_count],["Item XP",earned_xp],["Levels gained",levels_gained],["Wins",gear.records[record_id()].wins]]
	if gauntlet.active:
		rows[1] = ["Risks taken",gauntlet.risks]
	elif hive.active:
		rows[1] = ["Chambers",hive.cleared]
	elif vault.active>=0:
		rows[0] = ["Seals broken",vault.broken]
		rows[1] = ["Phase",vault.phase+1]
	elif siege.active>=0:
		rows[1] = ["Gaps cleared",siege.sweep.passes]
	for i in rows.size():
		var x = 390+(i%3)*233
		var y = 489+floori(i/3.0)*50
		label(x,y,rows[i][0],17,SILVER)
		right(x+192,y,rows[i][1],19,ICE,true)
	line(389,569,1051,569,STEEL)
	if story.active and victory:
		var ending = Story.ENDINGS[sector]
		middle(720,593,ending[0]+" "+ending[1],16,ICE,true)
		middle(720,622,debrief,18,Field.AMBER,true)
	else:
		if debrief!="":
			middle(720,599,debrief,18,Field.AMBER,true)
		if tide.earned:
			var summary = "Perfect tides    %d    /    +1 bonus spore included"%tide.perfect
			if not gear.pending_rewards.is_empty():
				summary = "+1 bonus spore    /    Free a slot to receive your queued gear"
			middle(720,626,summary,16,tide.GOLD,true)
		elif gear.pending_rewards.is_empty():
			middle(720,626,"Equipment, XP and scrap retained",16,GREEN)
		else:
			middle(720,626,"Free a slot to receive your queued gear",16,ORANGE)
	if recorder.session:
		button(flight_log.report_button(),"Flight log    [Y]" if controls.pad else "Flight log    [D]")
	if trip.active():
		button(RESULT_SHIP,"Ship    [X]" if controls.pad else "Ship    [I]")
		button(RETURN_SHIP,"Back through gate    [A]" if controls.pad else "Back through gate    [Enter]",true)
		return
	if gear.maps[sector]:
		button(SECRET_MENU,"Secret missions   [RB]" if controls.pad else "Secret missions   [Tab]")
	var action = "Gauntlet   [Enter]" if gauntlet.active else "Vaults   [Enter]" if vault.active>=0 else "Overrun   [Enter]" if command.rank else "Hive    [Enter]" if hive.active else "Hunts    [Enter]" if siege.active>=0 else "Star chart    [Enter]" if frontier.active>=0 else "Chapters   [Enter]" if story.active else "Return to ship   [Enter]"
	button(SECRET_SHIP if gear.maps[sector] else RETURN_SHIP,action.replace("[Enter]","[A]") if controls.pad else action,true)

func _draw():
	if arcade.visible or ship_ui.visible:
		return
	if school.active:
		battlefield()
		school.hud(self)
		return
	if school.report:
		school.panel(self,true)
		return
	if comparison.visible or master_panel.visible or flight_log.visible or tuning.visible or yard.visible or storage.visible or loadout.visible or workshop.visible or front.visible:
		return
	if dock:
		hangar()
		if toast_time>0:
			frame(Rect2(492,106,456,44),INK,STEEL)
			middle(720,134,toast,16,ICE,true)
	else:
		battlefield()
		hud()
