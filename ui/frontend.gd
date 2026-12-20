extends "res://ui/canvas.gd"

const Routes = preload("res://routes.gd")
const TITLE_ART = preload("res://assets/title.png")
const Story = preload("res://world/campaign.gd")
const MENU = ["Fly mission","Ship outfitting","Story campaign","Star chart","Flight manual","Settings","Quit"]
const SETTINGS = [
	["fullscreen","Fullscreen","F11"],
	["mouse","Mouse steering",""],
	["auto_fire","Automatic fire","F"],
	["damage_numbers","Critical hit numbers",""],
	["reduced_motion","Reduced motion",""],
	["sound","Game audio","M"],
	["effects_level","Effects volume",""],
	["music","Music","B"],
	["music_level","Music volume",""],
	["low_flash","Reduced flashes",""],
	["stick_deadzone","Stick dead zone",""]
]
const GUIDE = [
	["Steer","MOUSE","Move the pointer anywhere over the playfield. No click needed."],
	["Manual flight","WASD","Use movement keys or arrows to take over from the mouse."],
	["Dash","SHIFT","Boost while moving to slip through a volley. Watch the blue bar."],
	["Pulse","RMB  /  Q","Clear shots and lasers. Destroy 12 ships to recharge, 8 with Oriel."],
	["Fire","LMB  /  SPACE","Tap to spend charge. Hold to fire. F switches auto-fire."],
	["Sidekicks","Z   /   X","Use the charged ability on the left or right wing. Watch the bars below."],
	["Rear gun","V   /   MMB","Switch the turret between tracking enemies and firing behind you."],
	["Refit","I  /  ESC","Pause and swap gear. Right-click an item or drag it to a mount."],
	["Collect","FLY NEAR","Catch blue shield fragments. Tab compares your latest pickup."]
]
const GEAR_HELP = [
	["Fit gear","E","Equip the selected part. Drag a sidekick to either wing."],
	["Storage","C   /   T","C changes cargo bays. T transfers a part to the other bay."],
	["Pin","L","Pinned, saved and socketed parts are protected from salvage."],
	["Foundry","G","Build a weapon. Switch to sidekicks or rear guns with Tab."],
	["Firing range","R","Test a foundry weapon. Keys 1–4 change its power level."],
	["Sockets","K","Level 4 opens one chip socket. Fit chips on mounted parts."],
	["Chips","1–4","Pick a chip. Enter installs it. R returns it to storage."],
	["Special","E IN FLIGHT","Match six chips to unlock a special. It recharges in 28 seconds."],
	["Saved ships","K THEN TAB","Save a ship in one of three slots. P in outfitting opens airframes."]
]
const TACTICS = [
	["Difficulty","H","Switch before launch. Records are separate for each setting."],
	["Lasers","RED ARROWS","Leave the marked lane before the beam goes live."],
	["Ambush","ORANGE ARROWS","Fighters astern. Press %s to shoot behind you."],
	["Guard drone","CYAN FIELD","Destroy the drone to remove protection from the ships inside."],
	["Fuel depot","RED TANK","Hit the tank to ignite nearby tanks and damage aircraft."],
	["Secret signal","GOLD DISH","Destroy the dish. Press Tab at mission select to see your maps."],
	["Flagships","SIDE WEAPONS","Each intact station blocks 18% of damage to the core."],
	["Rewards","CHIPS","Cripple a flagship weapon or clear a secret mission to earn a chip."],
	["Chains","5 SECONDS","Keep scoring kills without taking damage to reach ×5 points."]
]
const ADVANCED = [
	["Shipyard","O","Compare gear on all eleven mounts. I opens the 3D view."],
	["Build preview","R","In the Shipyard, test the preview for free. Tab tries a full Brood."],
	["Tuning","V","In outfitting, replace one bonus. R tests the changes first."],
	["Epic traits","PURPLE DROPS","Each trait grows at levels 4, 7 and 10. Only the best copy applies."],
	["Weapon links","K THEN L","Mix chip colors on weapons and hit one target within 1.65 seconds."],
	["Flight log","D","After a flight, compare damage and inspect the parts you found."],
	["Overrun","G","At mission select, cycle five ranks. Beat two commanders and win."],
	["Deep vaults","V","In a secret mission destroy all six targets and fly through the ring."],
	["The Hive","V AT TITLE","Choose a living part, then fight or extract at each chamber gate."]
]
const REFIT = [
	["Compare","X","In outfitting, compare exact spares. Up and Down change mounts."],
	["Test changes","R","In Compare, fly both ships for free. Use 1 and 2 to switch."],
	["Target loot","R THEN L","In outfitting, pick a priority mount for drops and freighters."],
	["Recycling","R THEN L","Auto-salvage level 1 commons or rares. Priority loot skips this rule."],
	["Level up","U","Every fitted part earns XP. Spend scrap to raise one level."],
	["Mastery","U AT LEVEL 10","Choose a branch. The first choice is free. Test both with R."],
	["Recover a chip","R THEN U","Remove a chip from a stored part without destroying the part."],
	["Synergies","S","In outfitting, see what powers your ship. Try any bonus with R."],
	["Pilot journal","P AT TITLE","Find the next mission, its unlock path and the rewards on offer."]
]
const Intercepts = preload("res://ui/intercepts.gd")
const MANUAL_PAGES = [GUIDE,GEAR_HELP,TACTICS,ADVANCED,[],[],REFIT,[]]
const MANUAL_TABS = ["Flight","Equipment","Tactics","Upgrades","Specialists","Intercepts","Refitting","Practice"]
const Exercise = preload("res://world/exercises.gd")
const TRAIN = Rect2(286,845,151,37)
const HELP = Rect2(92,845,177,37)
const ACE_GOAL = Rect2(820,670,228,58)
const CHANGE = Rect2(1032,372,298,51)
const PRACTICE = Rect2(1067,670,263,58)
var exercise_index = 0
var exercise
const Field = preload("res://world/field.gd")
const LEVEL = Rect2(589,784,228,54)
const SWITCH = Rect2(270,784,300,54)
var secret_page = false
var vault_page = false
const VAULTS = Rect2(940,71,233,53)
const Hunt = preload("res://world/siege.gd")
const HUNTS = Rect2(479,71,235,53)
const RANK = Rect2(728,71,197,53)
var rank = 0
var hunts = false
const BACK = Rect2(74,784,159,54)
const ACTION = Rect2(1102,777,266,65)
const LOADOUT = Rect2(837,777,248,65)
const DECLINE = Rect2(456,514,250,56)
const ACCEPT = Rect2(732,514,250,56)

enum Page { TITLE, ROUTES, GUIDEBOOK, OPTIONS, QUIT, ABORT, STORY, CHART, JUKEBOX, HIVE, JOURNAL, GAUNTLET }
var journal = preload('res://ui/journal.gd').new()
var gauntlet_menu = preload("res://ui/gauntlet_menu.gd").new()
var hive_menu = preload('res://ui/hive_menu.gd').new()
var jukebox = preload("res://ui/jukebox.gd").new()
var chart = preload("res://ui/chart.gd").new()
var page = Page.TITLE
var selection = 0
var menu_memory = 0
var from_dock = false
var time = 0.0
var entered = 0.0
var pilot
var slider_index = -1
var title_font = weight(890)
var title_gradient = GradientTexture2D.new()

func _ready():
	pilot = get_parent()
	get_window().files_dropped.connect(files_dropped)
	chart.place(self)
	title_gradient.width = 128
	title_gradient.height = 32
	title_gradient.gradient = Gradient.new()
	title_gradient.gradient.offsets = PackedFloat32Array([0,.39,.70,1])
	title_gradient.gradient.colors = PackedColorArray([Color("02091986"),Color("02091939"),Color.TRANSPARENT,Color.TRANSPARENT])
	title_gradient.fill_from = Vector2.ZERO
	title_gradient.fill_to = Vector2.RIGHT

func files_dropped(paths):
	if visible and page==Page.JUKEBOX:
		jukebox.receive(pilot,paths)

func _exit_tree():
	jukebox.detach()

func _process(dt):
	if not visible:
		return
	if page==Page.JUKEBOX:
		jukebox.update(pilot,dt)
	time += dt
	entered += dt
	queue_redraw()

func practicing():
	return exercise and exercise.running

func exercises(review=-1):
	if review>=0:
		exercise_index = review
	open(Page.GUIDEBOOK,review>=0)
	choose(7)

func open(view, via_hangar=false):
	if practicing():
		exercise.leave()
	if page==Page.JUKEBOX:
		jukebox.exit(pilot)
	page = view
	if page==Page.JUKEBOX:
		jukebox.enter(pilot)
	chart.set_visible(page==Page.CHART)
	from_dock = via_hangar
	slider_index = -1
	entered = 0.0
	match page:
		Page.TITLE:
			selection = menu_memory
		Page.JOURNAL:
			journal.open(self)
		Page.GAUNTLET:
			selection = pilot.gauntlet.sample
			Textures.request([pilot.Frontier.FLEET,pilot.FLEET])
		Page.HIVE:
			selection = pilot.hive.sample
			Textures.request([pilot.Hive.Terrain,pilot.Hive.Swarm,pilot.Hive.Crown])
		Page.CHART:
			selection = pilot.frontier.next(pilot.gear)
		Page.STORY:
			selection = mini(2,Story.unlocked(pilot.gear))
		Page.ROUTES:
			selection = pilot.sector
			secret_page = false
			vault_page = false
			hunts = false
			rank = 0
		_:
			selection = 0
	show()

func back():
	if from_dock:
		hide()
	elif page==Page.GAUNTLET:
		open(Page.ROUTES)
	elif page==Page.TITLE:
		open(Page.QUIT)
	else:
		open(Page.TITLE)
	pilot.sfx("equip")

func title_rect(i):
	return Rect2(92,390+i*57,345,52)

func card_rect(i):
	return Rect2(74+i*438,172,416,556)

func setting_rect(i):
	return Rect2(288,163+i*54,864,51)

func change_level():
	pilot.set_option("difficulty",(pilot.difficulty+1)%4)

func difficulty_button():
	button(LEVEL,pilot.Challenge.NAMES[pilot.difficulty]+("    [Y]" if pilot.controls.pad else "    [H]"))

func overrun():
	vault_page = false
	secret_page = false
	hunts = false
	rank = (rank+1)%pilot.Commanders.LEVELS.size()
	if rank:
		Textures.request([pilot.Commanders.ART])
	pilot.sfx("equip")

func toggle_hunts():
	vault_page = false
	rank = 0
	hunts = not hunts
	secret_page = false
	if hunts:
		Textures.request([Hunt.ART])
	pilot.sfx("equip")

func toggle_vaults():
	if vault_page:
		toggle_chart()
		return
	secret_page = false
	rank = 0
	hunts = false
	vault_page = true
	if not pilot.gear.vaults[selection] and pilot.gear.vaults.has(true):
		selection = pilot.gear.vaults.find(true)
	Textures.request([pilot.Vault.ART,pilot.Vault.DEPTHS])
	pilot.sfx("equip")

func toggle_chart():
	vault_page = false
	rank = 0
	hunts = false
	secret_page = not secret_page
	if secret_page and not pilot.gear.maps[selection] and pilot.gear.maps.has(true):
		selection = pilot.gear.maps.find(true)
	pilot.sfx("equip")

func open_hangar():
	if page==Page.STORY and selection>Story.unlocked(pilot.gear):
		pilot.sfx("alarm")
		return
	if page==Page.CHART and not pilot.frontier.unlocked(pilot.gear,selection):
		pilot.sfx("alarm")
		return
	if page==Page.ROUTES and vault_page and not pilot.gear.vaults[selection]:
		pilot.sfx("alarm")
		return
	pilot.vault.pending = selection if page==Page.ROUTES and vault_page else -1
	pilot.command.pending = rank if page==Page.ROUTES else 0
	pilot.gauntlet.pending = page==Page.GAUNTLET
	if pilot.gauntlet.pending:
		pilot.gauntlet.sample = selection
	pilot.hive.pending = page==Page.HIVE
	if pilot.hive.pending:
		pilot.hive.sample = selection
	pilot.siege.pending = selection if page==Page.ROUTES and hunts else -1
	pilot.frontier.pending = selection if page==Page.CHART else -1
	if page==Page.CHART:
		pilot.sector = pilot.frontier.BASE[selection]
	pilot.pending_story = page==Page.STORY
	if page in [Page.STORY,Page.ROUTES]:
		pilot.sector = selection
	pilot.pending_secret = page==Page.ROUTES and secret_page and pilot.gear.maps[selection]
	pilot.dock = true
	pilot.held = -1
	pilot.confirm = false
	hide()

func confirm_choice():
	pilot.sfx("equip")
	match page:
		Page.TITLE:
			menu_memory = selection
			match selection:
				0: open(Page.ROUTES)
				1: open_hangar()
				2: open(Page.STORY)
				3: open(Page.CHART)
				4: open(Page.GUIDEBOOK)
				5: open(Page.OPTIONS)
				6: open(Page.QUIT)
		Page.HIVE,Page.GAUNTLET:
			open_hangar()
			pilot.launch()
		Page.CHART:
			if not pilot.frontier.unlocked(pilot.gear,selection):
				pilot.sfx("alarm")
				return
			open_hangar()
			pilot.launch()
		Page.STORY:
			if selection>Story.unlocked(pilot.gear):
				pilot.sfx("alarm")
				return
			pilot.gauntlet.pending = false
			pilot.hive.pending = false
			pilot.frontier.pending = -1
			pilot.siege.pending = -1
			pilot.vault.pending = -1
			pilot.command.pending = 0
			pilot.pending_story = true
			pilot.pending_secret = false
			pilot.sector = selection
			hide()
			pilot.launch()
		Page.ROUTES:
			if (secret_page and not pilot.gear.maps[selection]) or (vault_page and not pilot.gear.vaults[selection]):
				pilot.sfx("alarm")
				return
			pilot.gauntlet.pending = false
			pilot.hive.pending = false
			pilot.frontier.pending = -1
			pilot.pending_story = false
			pilot.command.pending = rank
			pilot.pending_secret = secret_page
			pilot.vault.pending = selection if vault_page else -1
			pilot.siege.pending = selection if hunts else -1
			pilot.sector = selection
			hide()
			pilot.launch()
		Page.GUIDEBOOK:
			if selection==7:
				exercise.begin(exercise_index)
			else:
				back()
		Page.OPTIONS:
			adjust(1)
		Page.QUIT,Page.ABORT:
			if selection==0:
				back()
			elif page==Page.QUIT:
				pilot.quit_game()
			else:
				pilot.finish(false)
				pilot.outcome = "Flight ended"
				pilot.recorder.session.outcome = pilot.outcome
				hide()

func choose(i):
	if i==selection:
		return
	selection = i
	if page==Page.GUIDEBOOK and i==7 and not exercise:
		exercise = Exercise.new()
		add_child(exercise)
	pilot.sfx("tick")

func adjust(direction):
	var key = SETTINGS[selection][0]
	var value = pilot.options.values[key]
	pilot.set_option(key, not value if value is bool else value+direction)

func slide(x):
	var key = SETTINGS[slider_index][0]
	var value = clampi(roundi((x-840)/24.0),0,10)
	if value!=pilot.options.values[key]:
		pilot.set_option(key,value)

func menu_input(ev):
	if page==Page.JOURNAL:
		journal.input(self,ev)
		return
	if page==Page.GAUNTLET:
		gauntlet_menu.input(self,ev)
		return
	if page==Page.HIVE:
		hive_menu.input(self,ev)
		return
	if page==Page.OPTIONS:
		if pilot.keys.active:
			pilot.keys.handle(self,ev)
			return
		if (ev is InputEventKey and ev.pressed and ev.keycode in [KEY_K,KEY_I]) or (ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT and pilot.keys.EDIT.has_point(ev.position)):
			pilot.keys.enter()
			return
	if page==Page.JUKEBOX:
		jukebox.input(self,ev)
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode==KEY_ESCAPE:
			back()
		elif ev.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
			confirm_choice()
		elif page==Page.CHART and ev.keycode in [KEY_1,KEY_2,KEY_3,KEY_4]:
			choose(ev.keycode-KEY_1)
		elif page==Page.TITLE and ev.keycode==KEY_F2:
			exercises()
		elif page==Page.TITLE and ev.keycode==KEY_F3:
			pilot.arcade.start()
		elif page==Page.TITLE and ev.keycode==KEY_P:
			open(Page.JOURNAL)
		elif page==Page.TITLE and ev.keycode==KEY_V:
			open(Page.HIVE)
		elif page==Page.TITLE and ev.keycode==KEY_T:
			pilot.school.begin(pilot)
		elif page==Page.TITLE and ev.keycode in [KEY_J,KEY_I]:
			open(Page.JUKEBOX)
		elif page==Page.TITLE and ev.keycode==KEY_N:
			open(Page.CHART)
		elif page in [Page.STORY,Page.ROUTES] and ev.keycode in [KEY_1,KEY_2,KEY_3]:
			choose(ev.keycode-KEY_1)
		elif page in [Page.ROUTES,Page.STORY,Page.CHART] and ev.keycode==KEY_H:
			change_level()
		elif page==Page.GUIDEBOOK and selection==7 and ev.keycode==KEY_H:
			exercise.mode(exercise_index)
		elif page==Page.GUIDEBOOK and selection==7 and ev.keycode==KEY_R:
			exercise.cycle(exercise_index)
		elif page==Page.GUIDEBOOK and selection==7 and ev.keycode in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
			exercise_index = posmod(exercise_index+(-1 if ev.keycode in [KEY_UP,KEY_W] else 1),Exercise.TOPICS.size())
			pilot.sfx("tick")
		elif page==Page.GUIDEBOOK and selection==7 and ev.keycode>=KEY_1 and ev.keycode<KEY_1+Exercise.TOPICS.size():
			exercise_index = ev.keycode-KEY_1
			pilot.sfx("tick")
		elif page==Page.GUIDEBOOK and ev.keycode==KEY_TAB:
			choose((selection+1)%MANUAL_PAGES.size())
		elif page==Page.ROUTES and ev.keycode==KEY_Q:
			open(Page.GAUNTLET)
		elif page==Page.ROUTES and ev.keycode==KEY_V:
			toggle_vaults()
		elif page==Page.ROUTES and ev.keycode==KEY_G:
			overrun()
		elif page==Page.ROUTES and ev.keycode==KEY_C:
			toggle_hunts()
		elif page==Page.ROUTES and ev.keycode==KEY_TAB:
			toggle_chart()
		elif page in [Page.ROUTES,Page.STORY,Page.CHART] and ev.keycode==KEY_I:
			open_hangar()
		elif ev.keycode in [KEY_UP,KEY_W,KEY_DOWN,KEY_S,KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D]:
			var delta = -1 if ev.keycode in [KEY_UP,KEY_W,KEY_A,KEY_LEFT] else 1
			if page==Page.OPTIONS and ev.keycode in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:
				adjust(delta)
			else:
				var counts = [MENU.size(),3,MANUAL_PAGES.size(),SETTINGS.size(),2,2,3,4]
				choose(posmod(selection+delta,counts[page]))
		return
	if ev is not InputEventMouseMotion and ev is not InputEventMouseButton:
		return
	var p = ev.position
	var click = ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT and ev.pressed
	if ev is InputEventMouseButton and not click:
		slider_index = -1
		return
	if ev is InputEventMouseMotion and slider_index>=0:
		if ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
			slide(p.x)
			return
		slider_index = -1
	if click and page in [Page.GUIDEBOOK,Page.OPTIONS,Page.ROUTES,Page.STORY,Page.CHART] and BACK.has_point(p):
		back()
		return
	match page:
		Page.TITLE:
			if click and pilot.arcade.ENTRY.has_point(p):
				pilot.arcade.start()
				return
			if click and TRAIN.has_point(p):
				exercises()
				return
			if click and HELP.has_point(p):
				pilot.controls.toggle_guide()
				return
			if click and journal.ENTRY.has_point(p):
				open(Page.JOURNAL)
				return
			if click and hive_menu.ENTRY.has_point(p):
				open(Page.HIVE)
				return
			if click and jukebox.ENTRY.has_point(p):
				open(Page.JUKEBOX)
				return
			if click and pilot.school.CARD.has_point(p):
				pilot.school.begin(pilot)
				return
			for i in MENU.size():
				if title_rect(i).has_point(p):
					choose(i)
					if click:
						confirm_choice()
					return
		Page.ROUTES,Page.STORY,Page.CHART:
			for i in 4 if page==Page.CHART else 3:
				var rect = chart.region(i) if page==Page.CHART else chapter_rect(i) if page==Page.STORY else card_rect(i)
				if rect.has_point(p) and click:
					choose(i)
					if ev.double_click:
						confirm_choice()
					return
			if click and LEVEL.has_point(p):
				change_level()
			elif page==Page.ROUTES and click and (secret_page or vault_page) and VAULTS.has_point(p):
				toggle_vaults()
			elif page==Page.ROUTES and click and not secret_page and not vault_page and not rank and VAULTS.has_point(p):
				open(Page.GAUNTLET)
			elif page==Page.ROUTES and click and RANK.has_point(p):
				overrun()
			elif page==Page.ROUTES and click and HUNTS.has_point(p):
				toggle_hunts()
			elif page==Page.ROUTES and click and SWITCH.has_point(p):
				toggle_chart()
			elif click and ACTION.has_point(p):
				confirm_choice()
			elif click and LOADOUT.has_point(p):
				open_hangar()
		Page.GUIDEBOOK:
			if selection==7 and click:
				if ACE_GOAL.has_point(p) and Exercise.ACE_OBJECTIVES.has(exercise_index):
					exercise.mode(exercise_index)
					return
				if CHANGE.has_point(p):
					exercise.cycle(exercise_index)
					return
				if PRACTICE.has_point(p):
					exercise.begin(exercise_index)
					return
				for i in Exercise.TOPICS.size():
					if practice_row(i).has_point(p):
						exercise_index = i
						pilot.sfx("tick")
			for i in MANUAL_PAGES.size():
				if click and manual_tab(i).has_point(p):
					choose(i)
		Page.OPTIONS:
			for i in SETTINGS.size():
				if setting_rect(i).has_point(p):
					choose(i)
					if click:
						if pilot.options.values[SETTINGS[i][0]] is int:
							slider_index = i
							slide(p.x)
						else:
							confirm_choice()
					return
		Page.QUIT,Page.ABORT:
			if DECLINE.has_point(p) or ACCEPT.has_point(p):
				choose(int(ACCEPT.has_point(p)))
				if click:
					confirm_choice()

func wordmark(p, k):
	# Angular hull stencil with a forward lean.
	var matrix = Transform2D(Vector2(k,0),Vector2(-.19*k,k),p)
	draw_set_transform_matrix(matrix)
	var white = Color("f2f6ff")
	poly([0,0,86,0,86,18,54,18,54,94,30,94,30,18,0,18],white)
	poly([91,0,119,0,139,31,161,0,188,0,151,52,151,94,127,94,127,52],white)
	poly([194,0,268,0,283,14,283,44,268,57,288,94,258,94,238,55,238,42,259,42,259,18,218,18,218,94,194,94],white)
	poly([292,94,330,0,365,0,401,94,375,94,347,20,320,94],white)
	poly([342,59,366,59,374,77,335,77],white)
	poly([410,0,435,0,435,94,410,94],white)
	poly([451,0,478,0,519,57,519,0,542,0,542,94,516,94,474,35,474,94,451,94],white)
	poly([2,105,381,105,365,112,2,112],ORANGE)
	poly([2,118,250,118,218,122,2,122],Color("e54c28"))
	draw_string(title_font,Vector2(447,145),"3.0",HORIZONTAL_ALIGNMENT_LEFT,-1,56,ORANGE)
	draw_set_transform(Vector2.ZERO)

func title_screen():
	var still = pilot.options.values.reduced_motion
	var drift = 0 if still else 4*sin(time*.24)
	draw_texture_rect(TITLE_ART,Rect2(-6,-6+drift,1452,912),false)
	draw_texture_rect(title_gradient,Rect2(0,0,1440,900),false)
	if not still:
		for i in 52:
			var x = fposmod(i*159.2-time*(8+i%13),1440)
			var y = fposmod(i*381.4+time*(7+i%11),900)
			var alpha = .17+.16*sin(time*1.8+i*2)
			draw_circle(Vector2(x,y),1+i%2,Color(ICE,alpha))
		pilot_light(798,594+drift)
		pilot_light(929,643+drift)
	wordmark(Vector2(103,164),.99)
	pilot.school.card(self)
	hive_menu.card(self)
	pilot.arcade.title_card(self)
	for i in MENU.size():
		var r = title_rect(i)
		var active = i==selection
		if active:
			cut_panel(r,ORANGE,11)
			chevron(Vector2(r.end.x-28,r.get_center().y),INK,1.08)
		else:
			line(94,r.position.y+14,94,r.position.y+42,STEEL,3)
		caption(116,r.position.y+38,MENU[i].to_upper(),29,INK if active else ICE)
	var y = 835
	box(93,y-12,8,8,GREEN)
	caption(115,y,"LOCAL PROFILE",16,SILVER)
	line(252,y-15,252,y,STEEL)
	caption(275,y,"%d SCRAP"%pilot.gear.scrap,16,SILVER)
	var pointer = get_local_mouse_position()
	caption(94,871,"VIEW   /   CONTROLS" if pilot.controls.pad else "F1   /   CONTROLS",17,ORANGE if HELP.has_point(pointer) else ICE)
	caption(293,871,"RT   /   PRACTICE" if pilot.controls.pad else "F2   /   PRACTICE",17,ORANGE if TRAIN.has_point(pointer) else AQUA)
	button(jukebox.ENTRY,"Jukebox    [X]" if pilot.controls.pad else "Jukebox    [J]")
	button(journal.ENTRY,"Pilot journal    [RS]" if pilot.controls.pad else "Pilot journal    [P]")
	box(503,811,149,44,Color("06101cda"))
	right(640,840,"PLAYTEST  %02d"%int(ProjectSettings.get_setting("application/config/version").get_slice(".",3)),14,ICE,true)

func pilot_light(x,y):
	var r = 66+sin(time*13)*10
	draw_texture_rect(pilot.glow,Rect2(x-r,y-r,2*r,2*r),false,Color("58daff4d"))

func subpage(title, subtitle):
	draw_texture_rect(TITLE_ART,Rect2(0,0,1440,900),false,Color(.32,.38,.5))
	box(0,0,1440,900,Color("020916ba"))
	caption(74,63,"TYRAIN   /   3.0",18,ORANGE)
	label(71,121,title,46,ICE,true)
	right(1366,115,subtitle,16,SILVER)
	line(74,143,1366,143,STEEL)
	button(BACK,"‹    Back    B" if pilot.controls.pad else "‹    Back    Esc")

func routes():
	var heading = "Deep vaults" if vault_page else "Carrier hunts" if hunts else "Secret missions" if secret_page else "Mission select"
	var subtitle = "Break both seals twice and kill the guardian within 90 seconds" if vault_page else "Endgame    /    Disable engines, turrets and bridge in 3:30" if hunts else pilot.Challenge.HINT[pilot.difficulty]
	if rank:
		subtitle = "Rank %d of 5    /    +%d%% fighter hull    /    +%d%% incoming damage    /    Clear bonus   +%d scrap, +%d spores"%[rank,28*rank,roundi(rank*11.5),pilot.command.payout(rank),rank]
	subpage(heading,"")
	right(1366,52,subtitle,16,SILVER)
	var next = pilot.Commanders.LEVELS[rank] if rank else "Overrun"
	button(RANK,next+("   [LS]" if pilot.controls.pad else "   [G]"),rank>0)
	if rank:
		right(1366,92,"Down 2 commanders and win for the bonus weapon",16,ORANGE,true)
		right(1366,117,("Flank fire     /     " if rank>=3 else "")+"+%d%% flagship hull"%(46*rank),15,SILVER)
	elif secret_page or vault_page:
		var vault_label = "Secret missions" if vault_page else "Vaults    %d / 3"%pilot.gear.vaults.count(true)
		button(VAULTS,vault_label+("   [RS]" if pilot.controls.pad else "   [V]"),vault_page)
	else:
		button(VAULTS,"Gauntlet    [RS]" if pilot.controls.pad else "Gauntlet    [Q]")
		right(1366,105,["Cadet","2 specialists","4 specialists","6 specialists"][pilot.difficulty],15,SILVER,true)
	var hotkey = "    [LB]" if pilot.controls.pad else "    [C]"
	button(HUNTS,("Main sectors" if hunts else "Carrier hunts")+hotkey,hunts)
	difficulty_button()
	for i in 3:
		var r = card_rect(i)
		var x = r.position.x
		var c = Routes.COLORS[i]
		var chosen = selection==i
		var hover = r.has_point(get_local_mouse_position())
		var found = pilot.gear.maps[i]
		var best = pilot.gear.records.get(pilot.Challenge.record(("hunt-" if hunts else "secret-" if secret_page else "")+str(i),pilot.difficulty),{})
		if vault_page:
			found = pilot.gear.vaults[i]
			best = pilot.gear.records.get(pilot.Challenge.record("vault-"+str(i),pilot.difficulty),{})
			c = pilot.Vault.TINT[i] if found else DIM
		elif rank:
			best = pilot.gear.records.get(pilot.Challenge.record(pilot.command.record(i,rank),pilot.difficulty),{})
			c = pilot.Commanders.COLORS[i]
		elif hunts:
			c = Hunt.TINT[i]
		elif secret_page:
			c = Field.AMBER if found else DIM
		frame(r,Color("0e1c2d"),STEEL)
		var art = Rect2(x+1,173,414,316)
		var tint = Color.WHITE if chosen or hover else Color(.66,.72,.8)
		if vault_page:
			pilot.Vault.backdrop(self,i,art,280,390,tint if found else Color(.22,.29,.39))
			pilot.Vault.sprite(self,i,art.get_center(),235,false,tint if found else Color(.025,.04,.076))
			if not found:
				middle(x+207,354,"?",64,SILVER,true)
		elif hunts:
			var surface = Textures.fetch(pilot.TERRAIN[i])
			draw_texture_rect_region(surface,art,Rect2(0,455,941,718),Color(.34,.42,.52))
			var position = art.get_center()
			Hunt.sprite(self,i,position+Vector2(9,8),.292,Color("02061998"))
			Hunt.sprite(self,i,position,.292,tint)
			for j in 3:
				draw_circle(position+Vector2(Hunt.OUTLETS[i][j],427)*.292,5,c)
		elif secret_page:
			var terrain = Textures.fetch(pilot.TERRAIN[i])
			draw_texture_rect_region(terrain,art,Rect2(0,455,941,718),tint if found else Color(.2,.25,.32))
			if found:
				var complete = pilot.gear.vaults[i]
				cut_panel(Rect2(x+17,429,382,40),INK,7)
				middle(x+208,455,"Vault open    /    "+pilot.Vault.NAMES[i] if complete else "Vault    /    Destroy all 6 and fly through the ring",16,GREEN if complete else c,true)
			if not found:
				middle(x+207,355,"?",72,SILVER,true)
		else:
			sector_image(i,art,tint)
			if rank:
				draw_rect(art,Color("080c2a75"))
				pilot.command.sprite(self,i,art.get_center()+Vector2(12,23),250,Color("00071ccc"))
				pilot.command.sprite(self,i,art.get_center(),250,tint)
			elif found:
				cut_panel(Rect2(x+20,429,213,39),INK,6)
				caption(x+34,455,"SECRET ROUTE FOUND",19,Field.AMBER)
		cut_panel(Rect2(x+18,193,63,43),INK,6)
		middle(x+49,222,"0%d"%(i+1),22,c,true)
		if best.get("wins",0)>0:
			cut_panel(Rect2(x+274,195,122,34),INK,5)
			caption(x+288,218,"CLEARED",18,GREEN)
			caption(x+369,218,str(best.wins),18,GREEN)
		box(x,488,416,3,c)
		if vault_page:
			label(x+25,539,pilot.Vault.NAMES[i] if found else "Sealed",32,ICE,true)
			caption(x+26,572,pilot.Vault.WARDENS[i].to_upper() if found else Field.NAMES[i].to_upper(),19,c)
			if found:
				var affix = pilot.Gear.Affix
				label(x+26,608,pilot.Vault.HINTS[i],17,SILVER)
				label(x+26,636,"Lv %d   %s   /   %s + %s"%[5+pilot.difficulty,affix.SPECIMENS[i],pilot.Gear.Bio.NAMES[affix.SLOTS[i]],affix.NAMES[affix.TRAITS[i]]],16,c,true)
			else:
				label(x+26,608,"Destroy all six marked targets in one flight.",17,SILVER)
				label(x+26,636,"Fly through the ring before it fades.",17,SILVER)
		elif rank:
			label(x+25,539,Routes.NAMES[i],32,ICE,true)
			caption(x+26,572,"FIRST CONTACT    /    "+pilot.Commanders.NAMES[i].to_upper(),19,c)
			label(x+26,607,"Lv. %d   %s    /    %s"%[rank+5,pilot.gear.Signature.NAMES[i],pilot.gear.SLOTS[pilot.gear.Signature.SLOTS[i]]],17,c,true)
			label(x+26,635,pilot.gear.Signature.EFFECTS[i],16,SILVER)
		elif hunts:
			label(x+25,539,Hunt.NAMES[i],32,ICE,true)
			caption(x+26,572,Routes.NAMES[i].to_upper()+"    /    "+Hunt.SIGNS[i].to_upper(),18,c)
			label(x+26,608,Hunt.HINTS[i],17,SILVER)
			label(x+26,637,"Lv. 4 living relic    /    "+Hunt.Bio.HYBRIDS[i],17,Hunt.Bio.BIO,true)
		elif secret_page:
			label(x+25,539,Field.NAMES[i] if found else "Encrypted",32,ICE,true)
			caption(x+26,572,Routes.NAMES[i].to_upper()+("    /    78 SEC" if found else ""),19,c)
			label(x+26,609,Field.ORDERS[i] if found else "Find the gold dish on the ground.",17,SILVER)
			var reward = pilot.gear.SLOTS[Field.PAYOUT[i]].to_lower()
			label(x+26,635,"Legendary %s  +  120 scrap"%reward if found else "Destroy it to decode the signal.",17,c)
		else:
			label(x+25,539,Routes.NAMES[i],32,ICE,true)
			caption(x+26,572,["ORBITAL PATROL","CANYON ASSAULT","CITY SIEGE"][i],19,c)
			for j in 3:
				box(x+322+j*22,556,16,12,c if j<=i else STEEL)
			label(x+26,609,Routes.BRIEF[i][0],17,SILVER)
			label(x+26,635,Routes.BRIEF[i][1],17,SILVER)
		line(x+25,662,x+391,662,LINE)
		caption(x+26,701,"BEST SCORE",18,DIM)
		right(x+388,703,"%08d"%best.get("score",0),22,ICE,true)
		if chosen or hover:
			draw_rect(r,c if chosen else SILVER,false,3 if chosen else 1)
		if chosen:
			poly([x+197,729,x+219,729,x+208,740],c)
		if not chosen:
			draw_rect(r,Color("020a1526"))
	if (rank or pilot.difficulty>=2) and not (secret_page or vault_page or hunts):
		var drop = pilot.Gear.Bio.HYBRIDS[selection]
		middle(720,764,"Glasswyrm after wave 5    /    Break all three hearts first for "+drop,17,pilot.Gear.Bio.BIO,true)
	var locked = (secret_page and not pilot.gear.maps[selection]) or (vault_page and not pilot.gear.vaults[selection])
	var switch_text = "Secret missions" if vault_page else "Main sectors" if secret_page else "Secret missions    %d / 3"%pilot.gear.maps.count(true)
	button(SWITCH,switch_text+("   [RB]" if pilot.controls.pad else "   [Tab]"))
	button(LOADOUT,"Ship outfitting   [X]" if pilot.controls.pad else "Ship outfitting   [I]")
	button(ACTION,"Signal locked" if locked else "Launch   [A]   ›" if pilot.controls.pad else "Launch    [Enter]    ›",true,locked)

func options():
	if pilot.keys.active:
		pilot.keys.draw(self)
		return
	subpage("Settings","Changes save automatically" if pilot.options.last_error==OK else "Could not save settings")
	for i in SETTINGS.size():
		var row = SETTINGS[i]
		var r = setting_rect(i)
		var y = r.get_center().y
		var value = pilot.options.values[row[0]]
		box(r.position.x,r.position.y,r.size.x,r.size.y,Color("1d354c") if selection==i else Color("0b1727ee"))
		if selection==i:
			box(r.position.x,r.position.y,4,r.size.y,ORANGE)
		label(321,y+8,row[1],21,ICE,true)
		if row[2]!="":
			caption(664,y+6,row[2],20,DIM)
		if value is bool:
			caption(1011,y+7,"ON" if value else "OFF",20,AQUA if value else DIM)
			box(1062,y-11,59,22,AQUA if value else STEEL)
			box(1095 if value else 1066,y-8,22,16,INK)
		else:
			for n in 10:
				box(840+n*24,y-8,20,16,AQUA if n<value else STEEL)
			right(1120,y+7,(str(10+value*2.5)+"%") if row[0]=="stick_deadzone" else str(value*10),17,ICE,true)
	caption(283,817,"D-PAD    Select or adjust           A    Toggle" if pilot.controls.pad else "UP / DOWN    Select           LEFT / RIGHT    Adjust           ENTER    Toggle",18,SILVER)
	button(pilot.keys.EDIT,"Flight keys    [X]" if pilot.controls.pad else "Flight keys    [K]")

func manual_tab(i):
	return Rect2(249+i*141,784,132,54)

func manual():
	subpage("Flight manual","Practice    /    No rewards" if selection==7 else MANUAL_TABS[selection]+"    /    "+pilot.Hull.NAMES[pilot.gear.airframe])
	if selection==4:
		pilot.specialists.manual(self)
	elif selection==5:
		Intercepts.manual(self)
	elif selection==7:
		practice_page()
	var rows = MANUAL_PAGES[selection]
	for i in rows.size():
		var y = 181+66*i
		line(75,y+33,1366,y+33,LINE)
		cut_panel(Rect2(80,y-21,185,44),Color("15334d"),6)
		var mapping = rows[i][1]
		if selection==0:
			mapping = pilot.keys.manual(i)
		elif selection==1 and i==7:
			mapping = pilot.keys.name(10)+" IN FLIGHT"
		middle(172,y+8,mapping,15 if mapping.length()>13 else 18,AQUA,true)
		label(309,y+8,rows[i][0],23,ICE,true)
		var description = rows[i][2]%pilot.keys.name(9) if selection==2 and i==2 else rows[i][2]
		label(540,y+7,description,19,SILVER)
	right(1366,70,"RB   Next page" if pilot.controls.pad else "Tab   Next page",16,DIM)
	for i in MANUAL_PAGES.size():
		button(manual_tab(i),MANUAL_TABS[i],selection==i)

func confirm_dialog():
	var quit = page==Page.QUIT
	if quit:
		draw_texture_rect(TITLE_ART,Rect2(0,0,1440,900),false)
	box(0,0,1440,900,Color("020914cc"))
	frame(Rect2(402,296,636,312),PANEL,STEEL)
	middle(720,386,"Exit Tyrain?" if quit else "End this flight?",34,ICE,true)
	middle(720,442,"Your ship and equipment are saved." if quit else "Keep earned gear and return to the hangar.",19,SILVER)
	button(DECLINE,"Cancel",selection==0)
	button(ACCEPT,"Quit" if quit else "End flight",selection==1)

func _draw():
	match page:
		Page.TITLE: title_screen()
		Page.ROUTES: routes()
		Page.STORY: chapters()
		Page.CHART: chart.draw(self)
		Page.JUKEBOX: jukebox.draw(self)
		Page.HIVE: hive_menu.draw(self)
		Page.GAUNTLET: gauntlet_menu.draw(self)
		Page.JOURNAL: journal.draw(self)
		Page.GUIDEBOOK: manual()
		Page.OPTIONS: options()
		Page.ABORT,Page.QUIT: confirm_dialog()
	if not pilot.options.values.reduced_motion and entered<.17:
		box(0,0,1440,900,Color(INK,.55*(1-entered/.17)))

func chapter_rect(i):
	return Rect2(75,178+i*142,337,127)

func chapters():
	var unlocked = Story.unlocked(pilot.gear)
	var cleared = Story.wins(pilot.gear,selection)>0
	var locked = selection>unlocked
	var hue = Routes.COLORS[selection]
	subpage("The last ferry",pilot.Challenge.HINT[pilot.difficulty])
	difficulty_button()
	caption(272,819,"%d OF 3 CHAPTERS CLEARED"%unlocked,18,SILVER)
	for i in 3:
		var r = chapter_rect(i)
		var chosen = selection==i
		var hover = r.has_point(get_local_mouse_position())
		var done = Story.wins(pilot.gear,i)>0
		var ink = Routes.COLORS[i] if i<=unlocked else DIM
		var y = r.position.y
		frame(r,Color(ink,.12) if chosen else PANEL,ink if chosen else STEEL if hover else LINE)
		if chosen:
			box(75,y,4,127,ink)
		caption(97,y+32,"CHAPTER   0%d"%(i+1),18,ink)
		if done:
			right(385,y+31,"CLEARED",14,GREEN,true)
		elif i>unlocked:
			right(385,y+31,"LOCKED",14,DIM,true)
		label(96,y+69,Story.TITLES[i],26,ICE if i<=unlocked else SILVER,true)
		label(97,y+101,Routes.NAMES[i],17,SILVER)
		if chosen:
			chevron(Vector2(377,y+88),ink,.88)
	caption(77,649,"BONUS OBJECTIVES",17,ORANGE)
	for i in 2:
		var complete = pilot.gear.badges[selection] & (1<<i)
		var color = GREEN if complete else STEEL
		var y = 679+i*35
		ring(85,y-6,8,color,2)
		if complete:
			draw_circle(Vector2(85,y-6),4,GREEN)
		label(107,y,Story.ORDERS[Story.TASKS[selection][i]],18,GREEN if complete else ICE,true)
	var image = Rect2(451,179,914,301)
	draw_texture_rect_region(Textures.fetch(Story.CHAPTERS),image,Rect2(0,selection*417+3,1254,410))
	box(451,479,914,3,hue)
	frame(Rect2(451,483,914,249),PANEL,LINE)
	Story.portrait(self,Story.SPEAKER[selection],Rect2(471,503,210,210))
	caption(715,541,Story.CREW[Story.SPEAKER[selection]].to_upper(),23,hue)
	for i in 3:
		label(714,585+i*30,Story.BRIEFING[selection][i],21,ICE,true)
	line(715,673,1339,673,LINE)
	var info = "Complete chapter 0%d to unlock"%selection if locked else "Clear reward    /    200 scrap"
	label(715,704,info,16,ORANGE if locked else SILVER)
	if cleared:
		var id = pilot.Challenge.record("story-"+str(selection),pilot.difficulty)
		right(1338,704,"Best score    %08d"%pilot.gear.records.get(id,{}).get("score",0),16,hue,true)
	elif not locked:
		right(1338,704,"4–6 minutes",16,hue,true)
	button(LOADOUT,"Outfitting    [X]" if pilot.controls.pad else "Outfitting    [I]",false,locked)
	button(ACTION,"Locked" if locked else "Replay chapter" if cleared else "Begin chapter",not locked,locked)

const MANUAL_ART = "res://assets/flight_manual.webp"
const TIPS = [
	["Blue fragments land beside the ship after a hit.","Collect them to restore lost shield capacity."],
	["Line up with the cross, then dash into the green ring.","The arc around the drone measures the time left."],
	["Leave the striped lane before it turns red.","A pulse can also interrupt a cutter lock."],
	["Watch the pink rounds and dash as they arrive.","Your loaned Molt jets turn nearby rounds into thorns."],
	["Only the bright cores count. Dodge the dark rocks.","Use a charged shot to destroy a rock from a distance."],
	["Each heart blocks 21% of damage to the head.","Avoid the beam and wait for the second blast."],
	["Move out of the amber circle before the lunge.","Fire at the exposed gland for double damage."],
	["Watch the green arrows. The gap reverses twice.","Dodge the walls to earn four seconds of Overdrive."]
]
const ART_TINT = [AQUA,GREEN,ORANGE,Color("fb87c1"),Color("ffb241"),Color("bdff71"),Color("d59aff"),Color("61ffbf")]

func practice_row(i):
	return Rect2(74,152+i*76,404,68)

# Show the eleven real mounts, active set wings and core. The loaner
# illustration stays wide until a personal build has been selected.
func draw_practice_ship(build,color):
	var parts = build[0]
	var model = build[1]
	var center = Vector2(1240,253)
	var k = .49
	var size = Vector2.ONE*336*k
	var elapsed = 0. if pilot.options.values.reduced_motion else time
	box(1114,153,252,201,INK)
	box(1114,153,2,201,color)
	for radius in [49,89]:
		ring(center.x,center.y,radius,Color(color,.19),1)
	for i in 24:
		var axis = Vector2.from_angle(i*TAU/24)
		draw_line(center+axis*89,center+axis*(96 if i%3==0 else 92),Color(color,.55),1.5,true)
	draw_texture_rect(Textures.fetch(pilot.Hull.LIVERY[model]),Rect2(center-size*.5,size),false,Hardware.skin(parts))
	Hardware.paint(self,parts,model,center,k,0,false,-1,elapsed,true)
	Hardware.core(self,build[2],model,center,k,0)

func practice_page():
	var id = exercise_index
	var color = ART_TINT[id]
	for i in Exercise.TOPICS.size():
		var r = practice_row(i)
		var y = r.position.y
		var tint = ART_TINT[i]
		var hot = i==id or r.has_point(get_local_mouse_position())
		frame(r,Color(tint,.15) if hot else PANEL,tint if hot else LINE)
		if i==id:
			box(74,y,4,r.size.y,tint)
		label(94,y+41,"0%d"%(i+1),18,tint,true)
		label(140,y+29,Exercise.TOPICS[i],23,ICE,true)
		var done = exercise.trophies.has(i)
		label(140,y+53,"Ace cleared" if done else "Cleared" if exercise.medals[i] else "Practice",16,ORANGE if done else GREEN if exercise.medals[i] else DIM,true)
		right(452,y+40,"%d s"%Exercise.TIME[i],18,SILVER,true)
	var panel = Rect2(505,152,862,600)
	frame(panel,PANEL,LINE)
	var source = exercise.selected_ship(id)
	var image = Textures.fetch(MANUAL_ART)
	if source:
		var offset = [215,260,52,160,160,52,289,109][id]
		draw_texture_rect_region(image,Rect2(506,153,608,202),Rect2(offset,id*256,768,256))
		draw_practice_ship(exercise.loadout(source),color)
	else:
		draw_texture_rect_region(image,Rect2(506,153,860,202),Rect2(0,id*256,1088,256))
	box(506,354,860,3,color)
	var frame_id = exercise.loadout(source)[1] if source else 0
	var nameplate = Exercise.SOURCES[source]+"    /    "+pilot.Hull.NAMES[frame_id]
	caption(542,403,"EXERCISE   %02d    /    "%[id+1]+nameplate.to_upper(),17,color)
	var next = exercise.next_ship(id)
	if source!=next:
		button(CHANGE,"Switch to "+Exercise.SOURCES[next]+("    [Y]" if pilot.controls.pad else "    [R]"))
	else:
		right(1326,403,"Razor required" if id==Exercise.RAZOR else "Needs 32 shield",17,SILVER)
	label(540,455,Exercise.TOPICS[id],39,ICE,true)
	label(540,496,exercise.objective(id),21,ICE,true)
	for i in 2:
		label(540,546+32*i,TIPS[id][i],20,SILVER)
	line(540,611,1328,611,LINE)
	var safety = "Practice leaves your equipment and records unchanged."
	if not source and exercise.ace[id] and id in [Exercise.HEART,Exercise.CLAW]:
		var key = "Y" if pilot.controls.pad else pilot.keys.name(10)
		var power = "Mirror" if id==Exercise.CLAW else "Firestorm"
		safety = "Loaner    /    "+power+"    ["+key+"]    •    Six matching chips"
	if source:
		var loadout = exercise.loadout(source)
		var parts = loadout[0]
		var numbers = pilot.gear.stats_for(parts,frame_id,loadout[2])
		var gun = pilot.gear.title(parts[0]) if parts[0] else "Backup gun"
		safety = "%s    /    %d damage    •    %d hull    •    %d shield"%[gun,numbers[0],numbers[5],numbers[4]]
	label(540,654,safety,18,SILVER)
	label(540,702,"%d / %d cleared   •   %d / %d Ace"%[exercise.medals.count(true),Exercise.TOPICS.size(),exercise.trophies.size(),Exercise.ACE_OBJECTIVES.size()],18,GREEN,true)
	if Exercise.ACE_OBJECTIVES.has(id):
		var key = "LT" if pilot.controls.pad else "H"
		button(ACE_GOAL,("Ace" if exercise.ace[id] else "Standard")+"    ["+key+"]",exercise.ace[id])
	button(PRACTICE,"Start    [A]" if pilot.controls.pad else "Start    [Enter]",true)
