extends "res://combat_art.gd"

const Logbook = preload("res://world/recorder.gd")
var recorder = Logbook.new()
const Gear = preload("res://gear.gd")
const Routes = preload("res://routes.gd")
const Field = preload("res://world/field.gd")
var field = Field.new()
const Rivals = preload("res://world/rivals.gd")
var rivals = Rivals.new()
var frontier = preload("res://world/frontier.gd").new()
const Challenge = preload("res://world/difficulty.gd")
const Siege = preload("res://world/siege.gd")
var siege = Siege.new()
const Vault = preload("res://world/vault.gd")
var vault = Vault.new()
const Hive = preload("res://world/hive.gd")
var hive = Hive.new()
const Commanders = preload("res://world/commanders.gd")
var command = Commanders.new()
var wyrm = preload("res://world/wyrm.gd").new()
var signatures = Gear.Signature.new()
var specialists = preload("res://world/specialists.gd").new()
var traits = Gear.Affix.new()
var mastery = Gear.Mastery.new()
const Reactions = preload("res://world/reactions.gd")
var reactions = Reactions.new()
var charged = preload("res://world/charged.gd").new()
var squadrons = preload("res://world/squadrons.gd").new()
var gauntlet = preload("res://world/gauntlet.gd").new()
var fleet = preload("res://world/fleet.gd").new()
var difficulty:
	get: return clampi(options.values.difficulty,0,3)
var biology = Gear.Bio.new()
var strains = Gear.Bio.Strain.new()
var spores_earned = 0
var relics = preload("res://world/relics.gd").new()
var prize = null
var special = preload("res://world/special.gd").new()
var support = preload("res://world/support.gd").new()
var bellwire = preload("res://world/bellwire.gd").new()
const RelayArt = preload("res://ui/gate_relay_art.gd")
var relay = preload("res://world/gate_relay.gd").new()
var flight_fx = preload("res://world/flight_fx.gd").new()
var arsenal = preload("res://world/arsenal.gd").new()
var school = preload("res://world/academy.gd").new()
var drill = preload("res://world/drill.gd").new()
var secret = false
var pending_secret = false
const Story = preload("res://world/campaign.gd")
var story = Story.new()
var pending_story = false
var debrief = ""
var fragments = []
const SKY = "res://sky.png"
const MIN_POS = Vector2(45,124)
const MAX_POS = Vector2(1395,810)
var pulse_cost:
	get: return Hull.PULSE[gear.airframe]
var dash_seconds:
	get: return Hull.DASH[gear.airframe]*(.5 if 5 in hive.mutations else 1.0)*(.75 if gear.core==1 else 1.0)*(.5 if gear.legendary(6) else 1.0)
var sector = 0
var wave = 0
var leg_time = 0.0
var beat = 0
var pulse_charge = 0
var pulse_time = 0.0
var overdrive = 0.0
var following = false
var destination = Vector2.ZERO
var bank = 0.0
var damage_flash = 0.0
var impacts = preload("res://world/impact.gd").new()
var sound_times = {}
var banners = []
var beams = []
var music
var keys:
	get: return options.bindings
var controls
var feedback = preload("res://ui/flight_feedback.gd").new()
var music_on:
	get: return options.values.music
var score = 0
var chain = 0
var longest_chain = 0
var chain_window = 0.0
var new_record = false
var unlocked_ship = -1
var victory = false
var earned_xp = 0
var base_xp = 0
var levels_gained = 0
var chips_earned = []
var closing = false
var save_due = -1.0
var save_count = 0
var gear = Gear.new()
var flying = false
var dock = true
var pilot = Vector2(720,735)
var velocity = Vector2.ZERO
const Defense = preload("res://world/defense.gd")
var defense = Defense.new()
var cutters = preload("res://world/cutters.gd").new()
var tide = preload("res://world/solar_tide.gd").new()
var hull = 0.0
var meteor = preload("res://world/meteor.gd").new()
var fractures = preload("res://world/fractures.gd").new()
var shield = 0.0:
	set(value):
		shield = minf(value,fractures.cap(self)) if fractures.lost>0 else value
var stats = []
var enemies = []
var shots = []
var drops = []
const Sets = preload("res://world/set_powers.gd")
var set_power = Sets.new()
var razor = preload("res://world/razor.gd").new()
var field_loot = preload("res://ui/field_loot.gd").new()
var sparks = []
var elapsed = 0.0
var kills = 0
var reload = 0.0
var missile_timer = 0.0
var dash = 0.0
var burst_time = 0.0
var immune = 0.0
var regen_delay = 0.0
var outcome = ""
var toast = ""
var toast_time = 0.0
var auto_fire:
	get: return options.values.auto_fire
var loot_count = 0
var random_drops = 0
# Explore starts its own progression. Older pilots and their backups stay
# available to earlier builds. Subsequent Explore releases share this file.
const SAVE = "user://explore-v1.json"
const SETTINGS_PATH = "user://hangar-v1.cfg"
var save_path = SAVE
var sounds = {}
var sound_field = preload("res://world/sound_field.gd").new()
var muted:
	get: return not options.values.sound
	set(value): options.values.sound = not value

func set_option(key,value):
	if key=="difficulty" and flying:
		return
	options.update(key,value)
	if key=="fullscreen":
		options.apply_display()
	if key=="vibration":
		feedback.reset()
		feedback.play(self,"dash")
	if key=="mouse":
		release_controls()
	if key=="sound" and muted:
		sound_field.stop()
		for sound in sounds.values():
			sound.stop()
	if key in ["sound","music","effects_level","music_level"]:
		set_music()
	sfx("tick")

func quit_game():
	if closing:
		return
	closing = true
	feedback.reset()
	if fleet.ending:
		finish(true)
	else:
		persist()
	stop_audio()
	await get_tree().create_timer(.25).timeout
	get_tree().quit()

func sound_bank():
	sound_field.setup(self)
	add_child(music)
	set_music()
	# Short samples are authored separately from music, with quiet gunfire
	# and extra polyphony for overlapping impacts.
	for key in music.EFFECTS:
		var player = AudioStreamPlayer.new()
		player.bus = sound_field.channel(key)
		player.stream = load("res://assets/effects/"+key+".wav")
		player.volume_db = volume(key)
		player.max_polyphony = 3 if key in ["blast","loot","hit"] else 2
		add_child(player)
		sounds[key] = player

func stop_audio():
	var explore = get("arcade")
	if explore:
		explore.ambience.stop()
	sound_field.stop()
	if music:
		music.stop()
	for sound in sounds.values():
		sound.stop()

const INTERVAL = {"aftershock":.092,"ping":.08,"impact":.094,"blast":.059,"lock":.45,"turret":.16,"laser":.06,"reform":1.0,"flyby":.33,"symbiote":.34}

func sfx(key,x=NAN,ratio=1.0):
	if not muted and options.values.effects_level>0 and DisplayServer.get_name()!="headless":
		if key in ["loot","up"]:
			var explore = get("arcade")
			if explore and explore.visible:
				explore.ambience.ping(key)
				return
		if INTERVAL.has(key):
			if clock<sound_times.get(key,-1.0):
				return
			sound_times[key] = clock+INTERVAL[key]
		if is_nan(x):
			sounds[key].play()
		else:
			sound_field.emit(self,key,x,ratio)

func message(value):
	toast = value
	toast_time = 2.3

func persist():
	if drill.active or school.active:
		return
	if gear.save_game(save_path):
		save_count += 1
		save_due = -1.0
	else:
		save_due = 5.0
		message("Save failed  /  Check storage")

func queue_rewards():
	if save_due<0:
		save_due = 4.0

func save_tick(dt):
	if save_due>=0 and not drill.active and not school.active:
		save_due -= dt
		if save_due<=0:
			persist()

func refresh():
	stats = gear.stats()
	if field_loot.active():
		if field_loot.stored(gear,field_loot.featured):
			field_loot.preview(gear,field_loot.featured)
		else:
			field_loot.forget(field_loot.featured)
	razor.fit(gear.equipped+gear.supports)
	set_power.fit(gear.equipped+gear.supports)
	traits.fit(gear.equipped+gear.supports)
	mastery.fit(gear.equipped+gear.supports)
	reactions.fit(gear.equipped+gear.supports)
	strains.fit(gear.equipped+gear.supports)
	biology.active = Gear.Bio.counts(gear.equipped+gear.supports)
	special.fit(gear)
	shield = minf(shield,stats[4])
	hull = minf(hull,stats[5])
	if flying and wear.scars:
		wear.mend(self)

func set_music():
	var level = options.values.music_level*.1
	var track = 0
	if flying:
		track = 4 if wave==Routes.BOSS_WAVE else sector+1
		if frontier.active>=0 and wave!=Routes.BOSS_WAVE:
			track = music.FRONTIER+frontier.active
		if hive.active:
			track = music.HIVE+int(hive.chamber==4)
		if vault.active>=0:
			track = [music.HIVE,4,music.HIVE+1][vault.active]
		if secret:
			track = music.RAIDS+sector
		if story.operation!="":
			track = music.SHELTER if story.phase==0 else music.PURSUIT
	music.cue(track,0 if muted or not music_on else level*(.38 if music.preview>=0 or (flying and not dock and not hive.choice and not gauntlet.choice) else .22))
	sound_field.mix(self)
	for key in sounds:
		sounds[key].volume_db = volume(key)

func volume(key):
	var level = options.values.effects_level*.1
	var trim = -11
	if key in ["falls","furnace","crossing","weld"]:
		trim = -23
	elif key in ["ping","impact"]:
		trim = -26
	elif key in ["wing","aft","primed"]:
		trim = -25
	elif key in ["fire","twin","drone","tick","aftershock"]:
		trim = -21
	elif key in ["clamp","ignition","cutter"]:
		trim = -16 if key=="clamp" else -13
	elif key in ["tide","curtain","rudder"]:
		trim = -17 if key=="curtain" else -14
	elif key=="centered":
		trim = -16
	elif key in ["flyby","symbiote"]:
		trim = -19 if key=="flyby" else -22
	elif key in ["scatter","arc","rail","rocket","blast","reform","install","graft","turret","lock","detonate","plasma","hail","fork","swarm"]:
		trim = -17
	elif key in ["secret","rupture","nova","sunder"]:
		trim = -8
	return -80 if level<=0 else trim+linear_to_db(level)

func release_controls():
	feedback.reset()
	charged.requested = false
	controls.reset()
	following = false
	velocity = Vector2.ZERO
	burst_time = 0
	bank = 0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func point_ship(pos):
	if not flying or dock or not options.values.mouse:
		return
	if pos.y < 80 or pos.y > 854:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	following = true
	destination = pos.clamp(MIN_POS,MAX_POS)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func steer(dt, movement, boost):
	if movement != Vector2.ZERO:
		following = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var offset = destination-pilot
	var direction = offset.normalized() if following else movement.normalized()
	if boost and dash<=0 and direction!=Vector2.ZERO:
		dash = dash_seconds
		if 5 in hive.mutations:
			restore_shield("Hive mutation",minf(stats[4],shield+10))
		burst_time = .12
		immune = maxf(.35,immune)
		velocity = direction*1740
		relics.dash(self)
		biology.dash(self)
		razor.dash()
		strains.dash(self)
		Gear.Core.dash(self)
		traits.dash(self)
		mastery.dash(self)
		bellwire.flight(self)
		burst(pilot,AQUA)
		feedback.play(self,"dash")
		sfx("dash")
	if following:
		# Keep up with small moves immediately. Cap large changes so gear and dash still matter.
		var speed = 1740 if burst_time>0 else stats[6]*2.65
		velocity = offset.limit_length(speed*dt)/dt
	elif burst_time<=0:
		velocity = velocity.lerp(movement.limit_length()*stats[6],1-exp(-dt*18))
	var old = pilot
	pilot = (pilot+velocity*dt).clamp(MIN_POS,MAX_POS)
	if relay.attack:
		relay.previous = old
		relay.moving = pilot.distance_squared_to(old)>90*90*dt*dt
	# Use actual displacement so steering into a wall or arriving at the cursor
	# levels the wings. The longitudinal axis and gun heading stay fixed.
	var lateral = (pilot.x-old.x)/dt
	var max_roll_speed = stats[6]*(1.45 if following else .96)
	var target = clampf(lateral/max_roll_speed,-1,1)
	bank = move_toward(bank,target,dt*(9.8 if target*bank<0 else 6.9))

func record_id():
	if gauntlet.active:
		return Challenge.record("gauntlet",difficulty)
	if vault.active>=0:
		return Challenge.record("vault-"+str(vault.active),difficulty)
	if command.rank:
		return Challenge.record(Commanders.record(sector,command.rank),difficulty)
	if hive.active:
		return Challenge.record('hive',difficulty)
	if siege.active>=0:
		return Challenge.record("hunt-"+str(siege.active),difficulty)
	if frontier.active>=0:
		return Challenge.record(frontier.record(frontier.active),difficulty)
	return Challenge.record(("story-" if story.active else "secret-" if secret else "")+str(sector),difficulty)

func standard_sector():
	return not story.active and not school.active and not drill.active and not secret and not gauntlet.active and siege.active<0 and not hive.active and vault.active<0

func restore_shield(source,value):
	var before = shield
	shield = value
	defense.charge(source,shield-before)

func restore_hull(source,value):
	var before = maxf(0,hull)
	hull = value
	defense.health(source,hull-before)
	if hull>before:
		wear.mend(self)

func launch():
	relay.end()
	bellwire.reset()
	defense = Defense.new()
	wear.reset()
	cutters.reset()
	tide.reset()
	gauntlet.begin(self)
	vault.begin(self)
	hive.begin(self)
	siege.begin(self)
	frontier.begin(self)
	secret = pending_secret and gear.maps[sector]
	pending_secret = false
	debrief = ""
	field.begin(sector,secret)
	story.begin(self,pending_story and not secret and not drill.active and sector<=Story.unlocked(gear))
	pending_story = false
	command.begin(self)
	meteor.reset()
	wyrm.reset()
	fractures.begin(self)
	specialists.reset()
	field.convoy.deploy(self)
	field.dread.deploy(self)
	signatures.reset()
	traits.reset()
	mastery.reset()
	reactions.reset()
	charged.reset()
	razor.reset()
	set_power.reset()
	refresh()
	release_controls()
	hull = stats[5]
	shield = stats[4]
	flying = true
	dock = false
	outcome = ""
	kills = 0
	score = 0
	chain = 0
	chain_window = 0
	longest_chain = 0
	earned_xp = 0
	base_xp = 0
	levels_gained = 0
	chips_earned.clear()
	new_record = false
	unlocked_ship = -1
	victory = false
	loot_count = 0
	random_drops = 0
	field_loot.reset()
	elapsed = 0
	immune = 0
	reload = 0
	dash = 0
	missile_timer = 1
	regen_delay = 0
	pulse_time = 0
	pulse_charge = pulse_cost
	overdrive = 0
	damage_flash = 0
	pilot = Vector2(720,735)
	fleet.reset()
	squadrons.reset()
	rivals.reset()
	impacts.reset()
	relics.reset()
	biology.reset()
	strains.reset()
	spores_earned = 0
	prize = null
	special.reset()
	flight_fx.reset()
	arsenal.volley = 0
	arsenal.salvos = 0
	support.begin(self)
	for group in [enemies,shots,sparks,drops,beams,banners,fragments,arsenal.traces]:
		group.clear()
	if gauntlet.active:
		gauntlet.start(self)
	elif vault.active>=0:
		vault.setup(self)
	elif hive.active:
		hive.enter(self,0)
	elif siege.active>=0:
		siege.setup(self)
	else:
		start_wave(1)
		frontier.setup(self)
	Textures.request([Airframe.POSES[gear.airframe],WORLDS[sector],FLEET,MUNITIONS,SUPPORT_ART,
		impacts.ATLAS,SCENERY,fleet.SHIPS,STRUCTURES,Rivals.ART]+Hardware.ATLAS)
	if frontier.active>=0:
		Textures.request([Frontier.MAPS[frontier.active],Frontier.FLEET,Frontier.OBJECTS])
	else:
		Textures.request([TERRAIN[sector]])
	if story.active:
		Textures.request([Story.PORTRAITS,LANDMARKS[sector],Story.CONVOY])
	if secret:
		field.radio(Field.ORDERS[sector]+"    /    Survive 78 seconds")
		message("Secret mission    /    "+Field.NAMES[sector])
	recorder.begin(self)
	set_music()
	sfx("dash")

func recover_spores(quantity):
	gear.spores += quantity
	spores_earned += quantity

func bank_chip(kind):
	gear.builds.stock[kind] += 1
	chips_earned.append(kind)

func finish(success):
	if not flying:
		return
	flying = false
	tide.active = false
	fleet.ending = false
	dock = false
	victory = success
	if victory:
		score += 5000 + roundi(2000.0*hull/stats[5])
		if not drill.active and not school.active:
			if not hive.active:
				recover_spores([1,1,2,3][difficulty]+int(secret))
			tide.award(self)
			var source = 7+sector if secret else 3+frontier.active if frontier.active>=0 else sector
			if gauntlet.active:
				prize = gauntlet.prize(self)
			elif vault.active>=0:
				prize = gear.specimen(vault.active,difficulty)
			else:
				prize = hive.prize(self) if hive.active else gear.hybrid(siege.active) if siege.active>=0 else gear.relic(source)
			if secret:
				gear.add_xp(prize,260)
			Gear.Salvage.prepare(gear,prize,Gear.Salvage.FLIGHT)
			recorder.collect(gear,prize,gear.collect(prize))
			loot_count += 1
	if secret and victory:
		gear.scrap += 120
		bank_chip((sector+2)%4)
		debrief = "Legendary %s  +  120 scrap"%gear.title(prize)
	elif secret:
		debrief = "Targets destroyed    %d / %d"%[mini(field.progress,Field.QUOTA[sector]),Field.QUOTA[sector]]
	elif field.discovered:
		debrief = "Secret mission unlocked    /    "+Field.NAMES[sector]
	elif rivals.trophies:
		var names = rivals.trophies.map(func(i): return Gear.Core.NAMES[i])
		debrief = "Cores    /    "+"   +   ".join(names)+"     •     Builds"
	elif field.broken>0:
		debrief = "%d ground targets destroyed    /    +%d scrap"%[field.broken,field.broken*10]
	if vault.found:
		var location = gear.arcade.gates.get_site("vault-"+str(sector)).location
		debrief = "Vault unlocked    /    "+Vault.NAMES[sector]+"    /    "+location
	if vault.active>=0:
		debrief = vault.summary(self,success)
	if story.active and victory:
		story.on_victory(self)
	if frontier.active>=0:
		var n = frontier.active
		debrief = "%s   %d / %d"%[frontier.ORDERS[n],mini(frontier.score,frontier.GOAL[n]),frontier.GOAL[n]]
		if frontier.earned:
			debrief += "    +150 scrap    /    "+gear.builds.NAMES[frontier.PAYOUT[n]]+" chip"
	if siege.active>=0:
		debrief = "Hybrid recovered    /    "+Gear.Relics.NAMES[prize.relic]+"   +   "+Gear.Bio.NAMES[prize.slot] if success else "%d of 6 sections destroyed"%siege.destroyed.size()
	if command.rank>0:
		debrief = "%d / 3 commanders down"%command.defeated
		if victory:
			var bonus = Commanders.payout(command.rank)
			gear.scrap += bonus
			recover_spores(command.rank)
			debrief += "    /    +%d scrap"%bonus
			if command.defeated>=2:
				var special_part = Gear.Signature.weapon(gear,sector,command.rank)
				recorder.collect(gear,special_part,gear.collect(special_part))
				loot_count += 1
				debrief += "    /    Lv %d "%special_part.level+gear.title(special_part)
	var locked = [1,2,3].filter(func(i): return not Hull.unlocked(gear,i))
	var previous = gear.records.get(record_id(),{"score":0,"wins":0})
	new_record = score>previous.score
	gear.records[record_id()] = {"score":maxi(score,previous.score),"wins":previous.wins+int(success)}
	for ship_id in locked:
		if Hull.unlocked(gear,ship_id):
			unlocked_ship = ship_id
	sfx("secret" if unlocked_ship>=0 else "up" if success else "alarm")
	release_controls()
	for drop in drops:
		if drop.has("item"):
			take_drop(drop)
	drops.clear()
	gear.record = maxi(gear.record,kills)
	toast_time = 0
	outcome = "Sector cleared" if success else "Ship disabled"
	if siege.active>=0:
		outcome = "Carrier down" if success else "Carrier escaped" if hull>0 else "Ship disabled"
	if frontier.active>=0 and victory:
		outcome = frontier.NAMES[frontier.active]+" cleared"
	if story.active and victory:
		outcome = "Chapter cleared" if sector<2 else "Campaign complete"
	if secret:
		outcome = "Mission complete" if success else "Objective missed" if hull>0 else "Ship disabled"
	if vault.active>=0:
		outcome = "Guardian defeated" if success else "Vault sealed" if hull>0 else "Ship disabled"
	if hive.active:
		hive.settle(self)
	if gauntlet.active:
		gauntlet.settle(self,success)
	relay.complete(self,success)
	recorder.finish(self)
	set_music()
	persist()

func start_wave(number):
	fractures.rebuild()
	field.battery.shells.clear()
	wave = number
	beat = 0
	leg_time = 0
	if wave==Routes.BOSS_WAVE:
		if story.active:
			story.speak(Story.THREAT[sector])
		fleet.flagship(self,spawn_enemy("boss",720))
		if frontier.active==3:
			field.radio("Coils disabled    /    Main battery weakened" if frontier.earned else "Battery charged    /    Watch for beam lanes")
		set_music()
		sfx("arrival")
	else:
		message("0%d   /   %s"%[wave,leg_name()])
	if wave>1 and not gauntlet.active:
		shots = shots.filter(func(b): return not b.bad)
		beams.clear()
		var repair = wave==4 or wave==Routes.BOSS_WAVE
		restore_shield("Wave resupply",minf(stats[4],shield+(stats[4] if repair else Challenge.RESUPPLY[difficulty])))
		if repair:
			restore_hull("Wave resupply",minf(stats[5], hull+Challenge.REARM[difficulty]))
			pulse_charge = pulse_cost
			popup(pilot,"+ REPAIRS   /   PULSE READY",GREEN)

func leg_name():
	if frontier.active>=0:
		return frontier.LEGS[frontier.active][wave-1] if wave<Routes.BOSS_WAVE else frontier.BOSSES[frontier.active]
	return Routes.LEGS[sector][wave-1] if wave<Routes.BOSS_WAVE else Routes.BOSSES[sector]

func duration():
	return frontier.INTERVAL[frontier.active]*6 if frontier.active>=0 else Routes.duration(sector)

func dispatch():
	if wave==Routes.BOSS_WAVE:
		return
	var sequence = Field.PATROLS[sector] if secret else Routes.WAVES[sector][wave-1]
	var interval = Field.INTERVAL if secret else Routes.INTERVALS[sector]
	if frontier.active>=0:
		sequence = frontier.WAVES[frontier.active][wave-1]
		interval = frontier.INTERVAL[frontier.active]
	if beat<sequence.length() and leg_time>=beat*interval:
		var lane = [720,350,1040,520,880,1130,400,720][(beat+2*(wave-1))%8]
		var mirror = 1 if (beat+wave)%2==0 else -1
		var linked = squadrons.scheduled(self)
		if linked:
			squadrons.deploy(self)
		for unit in Routes.formation(sequence[beat],lane,mirror):
			spawn_enemy(unit[0],unit[1],unit[2]-(210 if linked else 0),unit[3])
		if frontier.active>=0:
			frontier.formation(self)
		elif not secret:
			if beat==3:
				fleet.encounter(self)
			rivals.encounter(self)
			command.intercept(self)
			specialists.dispatch(self)
		beat += 1

func spawn_enemy(kind="dart", x=720, offset=0, side=1):
	var boss = kind=="boss"
	var elite = kind=="ace" or boss
	var index = frontier.TYPES.find(kind)
	var hp = frontier.TARGET_HP[index] if index>=0 else {"lancer":74,"guard":176,"pod":825,"bomber":298,"mine":27, "node":132, "dart":27, "weaver":23, "dive":31, "heavy":115, "rail":82, "ace":1310, "boss":4820}[kind]
	hp = roundi(hp*(1.0+.24*sector+.09*(wave-1))*Challenge.HULL[difficulty])
	var radius = frontier.RADII[index] if index>=0 else {"lancer":29,"guard":38,"pod":42,"bomber":48,"mine":25,"node":47,"dart":21,"weaver":20,"dive":19,"heavy":36,"rail":30,"ace":54,"boss":86}[kind]
	var p = Vector2(x, -radius+offset)
	var e = {"kind":kind,"pos":p,"x":x,"side":side,"hp":hp,"max":hp,"age":0.0,
		"boss":boss,"elite":elite,"radius":radius,"tilt":0.0,"cycle":0,"locked":false,
		"cd":2.1 if elite else 1.25+fposmod(x*.015,.9),"flash":0.0}
	if boss and frontier.active>=0:
		e.planet = frontier.active
		e.hp = roundi(e.hp*(1.15+frontier.active*.12))
		e.max = e.hp
	command.enhance(e)
	enemies.append(e)
	if kind=="ace":
		message("Interceptor   /   "+Routes.ELITES[sector])
		sfx("alarm")
	return e

func pulse():
	if (school.active and school.stage<3) or fleet.ending or (drill.active and drill.duel<0) or not flying or dock or pulse_charge < pulse_cost:
		return
	field.battery.pulse(self)
	cutters.pulse(self)
	if wyrm.active:
		wyrm.interrupt()
	if hive.active:
		hive.pincers.interrupt(self)
	pulse_charge = 0
	pulse_time = .55
	if 3 in hive.mutations:
		restore_hull("Hive mutation",minf(stats[5],hull+12))
	immune = maxf(immune,.6)
	var before = shots.size()
	shots = shots.filter(func(b): return not b.bad)
	defense.clear_rounds("Pulse",before-shots.size())
	beams.clear()
	for e in enemies.duplicate():
		if e.pos.y>76:
			strike(e,120 if e.elite else 65,Logbook.POWERS)
	for target in field.targets.duplicate():
		field.strike(self,target,35,Logbook.POWERS)
	if mastery.branch[3]==1:
		mastery.bank(self,2)
	Gear.Core.pulse(self)
	feedback.play(self,"nova")
	sfx("nova")

func roll_critical():
	return randf()*100 < stats[2]

func shoot(p,v,damage,hostile=false,missile=false,effect="",channel=Logbook.GUN):
	var multiplier = 3 if gear.legendary(2) else 2
	var crit = not hostile and roll_critical()
	if hostile:
		v *= Challenge.SPEED[difficulty]
	if hostile and effect=="":
		effect = "tracer"
	var start = .50 if missile else .66 if effect in ["torpedo","seeker"] else 1.0
	var speed = (670 if effect=="bomb" else 796) if missile else v.length()
	shots.append({"pos":p,"origin":p,"v":v*start,"damage":damage*(multiplier if crit else 1),
		"channel":channel,"socket":-1 if hostile else reactions.color(channel),"bad":hostile,"guided":missile,"crit":crit,"fx":effect,"age":0.0,
		"speed":speed,"tail":[],"sampling":0.0})

func muzzle(x,y,z=0.0):
	var frame = Airframe.frame_index(0.0 if options.values.reduced_motion else bank)
	var id = gear.airframe
	if id==2 and absf(x)==12:
		x *= 2.0
		y = -22
	return pilot+Vector2(Airframe.project(x,z,frame),y)*Hull.SPAN[id]

func fire():
	var gun = gear.equipped[0]
	var mode = gun.model if gun else 0
	arsenal.shoot(self,mode)

func burst(p,tint,count=14):
	for i in count:
		sparks.append({"pos":p,"v":Vector2.from_angle(randf()*TAU)*randf_range(60,345),"life":randf_range(.15,.52),"c":tint})

func damage(amount,normal=Vector2.UP):
	amount *= Challenge.DAMAGE[difficulty]*(1+.115*command.rank)
	if gauntlet.active:
		amount *= gauntlet.damage()
	if hive.active:
		amount = hive.incoming(amount)
	if immune > 0:
		if relay.attack and burst_time>0 and amount>0:
			relay.evade()
		return
	chain = 0
	chain_window = 0
	var exposure = minf(hull,maxf(0,amount-shield))
	amount = mastery.hit(self,amount)
	defense.plating += maxf(0,exposure-minf(hull,maxf(0,amount-shield)))
	recorder.incoming(self,amount)
	regen_delay = Challenge.RECOVERY[difficulty]
	damage_flash = .2
	immune = .55
	hull -= maxf(0,amount-shield)
	if school.active:
		hull = stats[5]
	if amount>shield and not school.active:
		wear.add_hit(self,normal)
	var absorbed = shield>0
	var paid = minf(shield,amount)
	shield = maxf(0,shield-amount)
	fractures.detach(self,paid)
	var key = "shield" if shield>0 else "fracture" if absorbed else "hit"
	impacts.react(normal,key)
	feedback.play(self,key)
	if key=="fracture":
		relics.fracture(self)
		biology.fracture(self)
	charged.lose()
	traits.hit(self)
	relics.rescue(self)
	burst(pilot,AQUA if shield>0 else RED)
	sfx(key)

func field_part(tier=-1):
	random_drops += 1
	var slot = gear.priority_slot if random_drops%3==0 else -1
	return Gear.Salvage.prepare(gear,Gear.Affix.mark(gear.roll(slot,tier)))

func store_drop(item):
	var kept = gear.collect(item)
	recorder.collect(gear,item,kept)
	if kept and recorder.recording:
		field_loot.found(gear,item)
	return kept

func take_drop(drop):
	if drop.has("power"):
		if drop.power=="repair":
			restore_hull("Repair pickup",minf(stats[5],hull+28*Challenge.REPAIR[difficulty]))
			siege.sweep.jam = 0
			restore_shield("Repair pickup",minf(stats[4],shield+22*Challenge.REPAIR[difficulty]))
			popup(pilot,"+ REPAIR",GREEN)
		else:
			overdrive = [8.0,5.0,4.0,3.25][difficulty]
			popup(pilot,"OVERDRIVE",ORANGE)
		sfx("up")
		return
	var item = drop.item
	relics.pickup(self)
	biology.collect(self)
	traits.collect(self)
	mastery.pickup(self)
	loot_count += 1
	if gear.filtered(item):
		gear.scrap += gear.price(item)
		recorder.collect(gear,item,false,true)
		message("Auto-salvage    /    %s    +%d scrap"%[gear.title(item),gear.price(item)])
		sfx("loot")
		return
	var waiting = gear.pending_rewards.size()
	var kept = store_drop(item)
	if not kept:
		message("Storage full    +%d scrap" % gear.price(item))
	elif gear.pending_rewards.size()>waiting:
		message("Gear waiting    /    Free a slot")
	sfx("loot")

func multiplier():
	return 1+mini(4,floori(chain/5.0))

func explode(pos,radius,site=null,chain_blast=false):
	impacts.detonate(pos,radius,site,chain_blast)
	burst(pos,ORANGE,14 if radius<75 else 40)
	if not options.values.reduced_motion:
		for i in (5 if radius<75 else 13):
			var speed = Vector2.from_angle(randf()*TAU)*randf_range(84,290)
			fragments.append({"pos":pos,"v":speed,"life":randf_range(.24,.74),"size":randf_range(2,6),"spin":randf_range(-14,14)})

func recover_kill():
	if gear.legendary(3) and siege.sweep.jam<=0 and hive.corrosion<=0:
		restore_shield("Legendary reactor",minf(shield+5,stats[4]))
	if gear.legendary(5) and hive.corrosion<=0:
		restore_hull("Legendary hull",minf(hull+2,stats[5]))

func destroy(e):
	enemies.erase(e)
	kills += 1
	if e.has("vault"):
		vault.defeated(self,e)
		return
	if e.has("deck"):
		siege.defeated(self,e)
		return
	if drill.active or school.active:
		if drill.duel>=0 and e.kind=="rival":
			drill.won = true
			rivals.active = null
		if drill.shipyard or drill.duel>=0:
			biology.on_kill(self)
		explode(e.pos,83)
		sfx("blast",e.pos.x,clampf(1.13-e.radius*.004,.82,1.1))
		return
	if e.has("squad"):
		squadrons.down(self,e)
	traits.down(self,e)
	chain += 1
	relics.chain(self)
	biology.on_kill(self)
	chain_window = 5.0
	longest_chain = maxi(longest_chain,chain)
	if story.active:
		story.on_kill(e)
	if frontier.active>=0 and e.kind==frontier.TYPES[frontier.active]:
		frontier.count(self)
	if e.kind in ["officer","auxiliary"]:
		command.down(self,e)
	if e.kind=="wyrm":
		wyrm.down(self,e)
	if e.kind=="specialist":
		specialists.down(self,e)
	if e.kind=="hive":
		hive.defeated(self,e)
	fleet.defeated(self,e)
	if e.kind=="rival":
		rivals.claimed(self,e)
	var points = {"lancer":225,"guard":425,"pod":1250,"bomber":575,"mine":125,"node":450,"dart":100,"weaver":125,"dive":125,"rail":300,"heavy":300,"ace":1500,"boss":3500}
	score += points.get(e.kind,325)*multiplier()
	if chain in [5,10,15,20]:
		popup(e.pos,"×%d  CHAIN"%multiplier(),ORANGE)
	pulse_charge = mini(pulse_cost,pulse_charge+1)
	explode(e.pos,e.radius*2.3,null,e.kind in ["guard","heavy","bomber","pod","ace","engine"])
	if e.elite:
		sfx("rupture")
		shots = shots.filter(func(b): return not b.bad)
		beams.clear()
	gear.scrap += (20 if e.boss else 3) * (2 if gear.legendary(7) else 1)
	recover_kill()
	base_xp += 22 if e.kind=="rival" else 60 if e.boss else 30 if e.elite else 15 if e.kind=="specialist" else 12 if e.kind=="pod" else 8 if e.kind in ["heavy","rail","guard","bomber"] else 3
	var xp = roundi(base_xp*Challenge.XP[difficulty])-earned_xp
	earned_xp += xp
	var leveled = gear.reward(xp)
	levels_gained += leveled
	if leveled > 0:
		if (gear.equipped+gear.supports).any(func(part): return part and part.level==4 and part.xp<xp):
			message("Sockets open    /    Ship    [%s]    /    Chips"%("Start" if controls.pad else "I"))
		else:
			message("%d parts leveled up" % leveled)
		sfx("up")
		refresh()
	elif not e.elite:
		sfx("blast",e.pos.x,clampf(1.13-e.radius*.004,.82,1.1))
	if e.kind!="specialist" and (e.elite or e.kind=="officer" or kills == 1 or randf()<.052):
		var chance = [0.025,0.06,0.13,0.21][difficulty]
		var item
		if e.elite and randf()<chance:
			item = Gear.Salvage.prepare(gear,gear.graft(randi_range(0,9)),Gear.Salvage.OFFICER)
		else:
			item = field_part(3 if e.boss else 2 if e.elite or e.kind=="officer" else -1)
		drops.append({"pos":e.pos,"item":item})
	if kills%10==0 and not e.boss and (difficulty==0 or kills%40!=0):
		drops.append({"pos":e.pos+Vector2(37,0),"power":"repair" if kills%20==0 else "boost"})
	if e.elite or e.kind in ["pod","officer"] or leveled>0:
		persist()
	else:
		queue_rewards()

func nearest(p):
	var target = null
	var best = INF
	for e in enemies:
		if e.pos.y<76 or e.pos.y>854 or e.hp<=0 or (hive.eyes and is_same(e,hive.heart)) or (vault.seals and is_same(e,vault.core)):
			continue
		if e.kind=="hive" and e.species==hive.CLAW:
			continue
		var d = e.pos.distance_squared_to(p)
		if d < best:
			best = d
			target = e
	return target

func fan(e, count, angle, speed, spread, power):
	var style = "tracer"
	if e.kind in ["gun","heavy","pod"]:
		sfx("turret",e.pos.x,.9 if e.kind=="heavy" else 1.0)
	match e.kind:
		"rival":
			style = ["flak","tracer","flak","shard","shard","shard"][e.id]
		"weaver","ice","bloom","hive":
			style = "shard"
		"heavy","gun","engine":
			style = "flak"
		"ace","boss":
			style = ["tracer","flak","shard"][sector]
	for i in count:
		var ray = Vector2.DOWN.rotated(angle+spread*(i-(count-1)*.5))
		var origin = e.pos
		var effect = style
		if e.kind=="gun":
			origin += Vector2.DOWN.rotated(e.aim)*60
		elif e.kind=="pod":
			origin += Vector2.DOWN.rotated(e.tilt)*40
			effect = "flak"
		elif e.kind=="heavy" and i==count/2:
			effect = "torpedo"
		elif e.kind in ["boss","ace"]:
			if count>=16:
				origin += ray*44
			else:
				var mount = 64 if e.kind=="boss" else 33
				origin += Vector2(mount*signf(i-(count-1)*.5),12)
			if e.cycle%5==0 and i==count/2:
				effect = "seeker"
		shoot(origin,ray*speed,power,true,false,effect)

func warning_beam(e,x):
	if tide.active:
		return
	sfx("lock",x)
	beams.append({"owner":e,"x":x,"time":1.15})

func command_attack(e):
	if e.has("planet"):
		frontier.boss_attack(self,e)
		return
	var aimed = Vector2.DOWN.angle_to(e.pos.direction_to(pilot))
	var phase_two = e.hp<e.max*.5
	var difficulty = sector + int(phase_two) + int(e.boss)
	var speed = 212+difficulty*22
	e.cd = 1.37 - difficulty*.12
	if e.cycle%5==3:
		# The two guide lines lock in place, leaving space to escape before ignition.
		warning_beam(e,clampf(pilot.x,60,1380))
		if e.boss:
			warning_beam(e,pilot.x+(-220 if pilot.x>720 else 220))
		e.cd = 1.9
	elif e.cycle%5==0:
		fan(e,5+difficulty*2,aimed,speed,.18,12)
	else:
		match sector:
			0:
				fan(e,7+difficulty,.28*sin(e.age*2),speed,.27,11)
			1:
				fan(e,4,aimed-.5,speed,.15,12)
				fan(e,4,aimed+.5,speed,.15,12)
				if phase_two:
					fan(e,1,aimed,speed*1.45,0,14)
			2:
				var count = 16+difficulty*3
				fan(e,count,e.age*.6,speed*.8,TAU/count,10)
				fan(e,3,aimed,speed*1.25,.22,11)
	e.cycle += 1

# A flank guard brackets the escape line. Higher settings lead the pilot,
# but lock their heading at the muzzle so a reversal will dodge the round.
func pursuit(e,aim,speed):
	var range_to_ship = e.pos.distance_to(pilot)
	var coverage = difficulty
	# Gradually teach the crossfire pattern in The Rift. This only widens
	# the number of firing lanes, never the close-range exclusion radius.
	if sector==0 and difficulty==1 and not field.convoy.groups.is_empty():
		coverage = 3 if wave>=4 else 2 if wave>=2 else 1
	var bracket = coverage>0 and (int(e.x/81)+wave)%3<coverage and range_to_ship>200
	var lead = 0.0
	if difficulty>=2 and range_to_ship>260:
		var offset = (velocity*.32).limit_length(170.0)
		var predicted = Vector2.DOWN.angle_to(e.pos.direction_to(pilot+offset))
		lead = clampf(angle_difference(aim,predicted),-.31,.31)
	fan(e,1,aim,speed,0,9)
	if bracket:
		var cross = .23*e.side if absf(lead)<.075 else lead
		fan(e,1,aim+cross,speed*1.08,0,10)
		if difficulty>=2:
			fan(e,1,aim-cross,speed*.92,0,10)
		if difficulty==3 and e.kind=="weaver":
			shoot(e.pos,Vector2.DOWN.rotated(aim+.42*e.side)*234,12,true,false,"seeker")

func move_enemy(e,dt):
	if e.kind=="wyrm":
		return
	if e.has("squad"):
		if e.hp>0 and e.pos.y<860 and e.pos.distance_to(pilot)<e.radius+11:
			damage(19,e.pos-pilot)
		return
	if e.kind=="specialist":
		specialists.move(self,e,dt)
		return
	if e.has("deck") or e.has("vault") or e.kind in ["officer","auxiliary"]:
		return
	e.age += dt
	e.cd -= dt*Challenge.RATE[difficulty]
	e.flash -= dt
	var age = e.age
	var p = e.pos
	var aim = Vector2.DOWN.angle_to(p.direction_to(pilot))
	match e.kind:
		"hive":
			hive.move(self,e,dt)
			if e.species==hive.CLAW:
				return
		"rival":
			rivals.move(self,e,dt)
			if not is_same(e,rivals.active):
				return
		"ice","bloom","engine","freight":
			frontier.move(self,e,dt)
			if not enemies.has(e):
				return
		"pod","guard","lancer","bomber":
			fleet.move(self,e,dt)
		"mine","node":
			story.hazards(self,e,dt)
			if not enemies.has(e):
				return
		"dart":
			e.pos.y += (142+sector*9)*dt
			e.pos.x = e.x + sin(age*1.85)*73*e.side
			if e.cd<=0 and p.y>95 and p.y<575:
				pursuit(e,aim,242+sector*20)
				e.cd = 2.65
		"weaver":
			e.pos.y += 165*dt
			e.pos.x = e.x+e.side*(1-cos(maxf(0,p.y)*.0057))*530
			if e.cd<=0 and p.y>110 and p.y<525:
				pursuit(e,aim,256)
				e.cd = 2.6
		"dive":
			if p.y<192:
				e.pos.y += 220*dt
				e.cd = .78
			elif not e.locked:
				if e.cd<=0:
					e.locked = true
					e.dir = Vector2(clampf(pilot.x-p.x,-530,530),maxf(245,pilot.y-p.y)).normalized()
			else:
				e.pos += e.dir*535*dt
				e.tilt = Vector2.DOWN.angle_to(e.dir)
		"heavy","rail":
			e.pos.y += (160 if p.y<180 or age>5.5 else 45)*dt
			e.pos.x = e.x+e.side*sin(age*1.4)*78
			if e.cd<=0 and p.y>110 and p.y<550:
				if e.kind=="rail":
					warning_beam(e,p.x)
					e.cd = 3.2
				else:
					fan(e,3+2*int(sector==2),aim,245,.26,11)
					e.cd = 1.8
		"ace","boss":
			var enraged = e.hp<e.max*.5
			e.pos.y = minf(221+sin(age*1.6)*(39 if enraged else 18),e.pos.y+dt*182)
			e.pos.x = 720+sin(age*(.68+sector*.13))*395*minf(1,age*.6)
			if enraged:
				e.pos.x += sin(age*2.5)*73
			if is_same(fleet.counter.host,e) and fleet.counter.kind>=0:
				e.pos = fleet.counter.origin
				e.cd = maxf(.95,e.cd)
			elif is_same(fleet.counter.host,e) and fleet.counter.drifting>0:
				e.pos = fleet.counter.origin.lerp(e.pos,smoothstep(.85,0.0,fleet.counter.drifting))
			elif e.cd<=0 and p.y>130:
				command_attack(e)
	if e.kind not in ["dive","mine","node","rival"] and e.kind not in fleet.TYPES and e.kind not in frontier.TYPES:
		e.tilt = lerpf(e.tilt,clampf((p.x-e.pos.x)/dt*.0005,-.48,.48),1-exp(-dt*10))
	if e.kind=="rival" and not rivals.can_collide(e):
		return
	if e.pos.y<860 and e.pos.distance_to(pilot)<e.radius+11 and not frontier.trains(e):
		damage(19,e.pos-pilot)
	if e.pos.y>950 or e.pos.x < -100 or e.pos.x > 1540:
		enemies.erase(e)

func update_beams(dt):
	for beam in beams.duplicate():
		beam.time -= dt
		if beam.time<-.36 or beam.owner.hp<=0:
			beams.erase(beam)
		elif beam.time<=0:
			if beam.time+dt>0:
				sfx("laser",beam.x)
			if absf(pilot.x-beam.x)<23 and pilot.y>beam.owner.pos.y+18:
				damage(34 if beam.owner.elite or beam.owner.kind=="pod" else 25,Vector2.UP)

func strike(e,amount,channel=Logbook.GUN,socket=-2):
	if e.hp<=0 or fleet.ending:
		return
	amount = traits.damage(self,e,amount,channel)
	amount = mastery.damage(self,e,amount,channel)
	if e.has("vault"):
		amount = vault.adjust(e,amount)
		if amount<=0:
			return
	elif e.kind=="wyrm" and e.node==0:
		amount *= 1.0-.01*wyrm.armor()
	elif e.kind=="officer":
		amount = command.guard(amount)
	elif e.kind=="hive":
		amount = hive.outgoing(amount,channel,e.species)
		if e.species==hive.CLAW:
			amount *= 2.0 if hive.pincers.vulnerable(e) else .65
		if amount<=0:
			return
	elif e.boss:
		amount *= [1.0,.82,.64][e.get("stations",0)]
		if fleet.counter.open>0 and is_same(fleet.counter.host,e):
			amount *= 1.35
	elif not drill.active:
		var guard = fleet.protected_by(self,e)
		if guard:
			amount *= .36
			guard.flash = .05
	if reactions.enabled or e.has("breach"):
		amount = reactions.react(self,e,amount,channel,socket)
	if drill.active:
		drill.hit(self,e,amount)
	elif e.kind=="specialist":
		specialists.disrupt(self,e,amount,channel)
	recorder.hit(e,amount,channel)
	e.hp -= amount
	e.flash = .065
	if e.hp<=0:
		destroy(e)

func advance_round(b,dt):
	b.age += dt
	var jet = b.guided or b.fx in ["seeker","torpedo"]
	if jet:
		# Launch, burn, then coast. Steering has a finite turn rate and lock time.
		var heading = b.v.normalized()
		var desired = heading
		var rate = 0.0
		if b.guided and b.age>.05:
			var lock = nearest(b.pos)
			if lock:
				desired = b.pos.direction_to(lock.pos)
				rate = 9.8 if b.fx=="bomb" else 13.0
		elif b.fx=="seeker" and b.age<.8:
			desired = b.pos.direction_to(pilot)
			rate = .76
		var turn = clampf(heading.angle_to(desired),-rate*dt,rate*dt)
		var thrust = 1980 if b.guided else 265
		var speed = move_toward(b.v.length(),b.speed,dt*thrust)
		b.v = heading.rotated(turn)*speed
	if b.fx=="spore" and b.drifting:
		b.v *= exp(-2.4*dt)
	b.sampling -= dt
	if b.sampling<=0 and not options.values.reduced_motion:
		b.tail.append(b.pos)
		if b.tail.size()>(8 if jet else 3):
			b.tail.pop_front()
		b.sampling = .024 if b.bad else .014
	b.pos += b.v*dt

func update_shots(dt):
	for b in shots.duplicate():
		if fleet.ending:
			break
		if b.get("dispelled",false):
			continue
		var rate = reactions.speed(b.pos) if b.bad and reactions.zones else 1.0
		advance_round(b,dt*rate)
		if b.age>5 or not Rect2(-40,45,1520,865).has_point(b.pos):
			shots.erase(b)
		elif meteor.live and meteor.block(self,b):
			shots.erase(b)
		elif b.bad:
			if signatures.block(self,b) or special.reflect(self,b) or mastery.intercept(self,b) or strains.intercept(self,b):
				continue
			var radius = 19 if b.fx in ["torpedo","seeker"] else 17
			if Hull.hit(gear.airframe,b.pos-pilot,radius):
				if b.fx in ["torpedo","seeker","flak"]:
					explode(b.pos,58)
				else:
					burst(b.pos,HOT,7)
				# The impact itself cannot count as a shot cleared by a shield break.
				shots.erase(b)
				damage(b.damage,-b.v)
			elif relay.attack and burst_time>0:
				relay.crossing(self,b,dt*rate,radius)
			else:
				var fresh = relay.attack and not b.has("passed")
				traits.dodge(self,b)
				if fresh and b.has("passed"):
					relay.evade()
		else:
			var contacted = false
			for e in enemies:
				if e.pos.y<=76 or e.pos.y>=860:
					continue
				var pad = 45 if b.fx=="spore" and b.drifting else 6
				var hit = frontier.hit_train(e,b.pos,pad) if frontier.trains(e) else b.pos.distance_to(e.pos)<e.radius+pad
				if hit:
					if frontier.blocked(e,b) or (vault.seals and is_same(e,vault.core)):
						burst(b.pos,Vault.TINT[vault.active] if e.has("vault") else AQUA,7)
						shots.erase(b)
						contacted = true
						break
					if e.kind=="rival":
						b.damage = rivals.adjust(self,e,b.damage,b.pos.x,b.v.normalized(),b.guided)
					burst(b.pos,AQUA,4)
					impacts.impact(b.pos,b.v,b.crit)
					sfx("ping" if b.crit else "impact",b.pos.x,.91 if b.guided else 1.0)
					if b.crit:
						relics.critical(self)
						biology.critical(self)
					if b.crit and options.values.damage_numbers:
						popup(b.pos,"%d!"%roundi(b.damage),GREEN)
					shots.erase(b)
					strike(e,b.damage,b.channel,b.get("socket",-2))
					arsenal.impact(self,b,e)
					contacted = true
					break
			if not contacted:
				field.hit(self,b)

func popup(pos,caption,tint):
	banners.append({"pos":pos,"caption":caption,"tint":tint,"life":.84})

func update_effects(dt):
	arsenal.tick(dt)
	if bellwire.links:
		bellwire.tick(dt)
	for part in fragments.duplicate():
		part.life -= dt
		part.pos += part.v*dt
		part.v *= exp(-2.6*dt)
		if part.life<=0:
			fragments.erase(part)
	for s in sparks.duplicate():
		s.pos += s.v*dt
		s.life -= dt
		if s.life < 0:
			sparks.erase(s)
	impacts.tick(self,dt)
	for b in banners.duplicate():
		b.pos.y -= dt*62
		b.life -= dt
		if b.life<0:
			banners.erase(b)

func step(dt):
	save_tick(dt)
	if hive.choice or gauntlet.choice:
		return
	if drill.duel>=0 and drill.update_duel(self,dt):
		return
	if fleet.ending:
		if siege.active>=0:
			siege.finale(self,dt)
		else:
			fleet.finale(self,dt)
		return
	elapsed += dt
	field_loot.tick(dt)
	if recorder.recording:
		recorder.session.duration = elapsed
	relics.tick(dt)
	biology.tick(dt)
	strains.tick(dt)
	signatures.tick(self,dt)
	leg_time += dt
	dash -= dt
	burst_time -= dt
	immune -= dt
	regen_delay -= dt
	reload -= dt
	missile_timer -= dt
	pulse_time -= dt
	overdrive -= dt
	damage_flash -= dt
	chain_window -= dt
	if chain_window<=0:
		chain = 0
	if regen_delay<0 and siege.sweep.jam<=0:
		if shield<=0 and stats[4]>0:
			sfx("reform")
		restore_shield("Shield recharge",minf(stats[4],shield+dt*Challenge.REGEN[difficulty]*(2.2 if gear.legendary(4) else 1.0)))
	var move = keys.direction()
	if move==Vector2.ZERO:
		move = controls.direction()
	steer(dt,move,controls.consume_dash() or keys.pressed(5))
	razor.tick(self,dt)
	flight_fx.tick(self,dt)
	wear.tick(self,dt)
	fractures.tick(self,dt)
	traits.tick(self,dt)
	mastery.tick(self,dt)
	reactions.tick(self,dt)
	if fleet.ending:
		return
	if school.active:
		school.tick(self,dt)
		if not school.active:
			return
	elif drill.active:
		drill.tick(self,dt)
	else:
		if vault.active>=0:
			vault.tick(self,dt)
		elif hive.active:
			hive.tick(self,dt)
		elif siege.active>=0:
			siege.tick(self,dt)
		elif story.operation=="":
			dispatch()
		if command.enabled:
			command.tick(self,dt)
		story.tick(self,dt)
		fleet.tick(self,dt)
		squadrons.tick(self,dt)
		field.tick(self,dt)
		flyover.ambience(self,dt)
		tide.tick(self,dt)
		cutters.tick(self,dt)
		meteor.tick(self,dt)
		if wyrm.active:
			wyrm.tick(self,dt)
		if secret:
			vault.claim(self,dt)
		special.tick(self,dt)
		if fleet.ending:
			return
	charged.tick(self,dt)
	set_power.tick(self,dt)
	if fleet.ending:
		return
	var trigger = auto_fire or controls.firing() or keys.pressed(4) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if school.active and (school.stage<2 or school.stage==3 or school.delay>0):
		trigger = false
	var preview_rack = drill.active and drill.part!=null and drill.part.slot!=0
	if reload <= 0 and trigger and not preview_rack:
		fire()
	support.tick(self,dt,trigger)
	if missile_timer <= 0 and gear.equipped[1] and nearest(pilot):
		arsenal.missiles(self,gear.equipped[1].model)
	if not drill.active or drill.duel>=0:
		for e in enemies.duplicate():
			move_enemy(e,dt)
		update_beams(dt)
	update_shots(dt)
	if relay.attack:
		relay.tick(self,dt)
	for d in drops.duplicate():
		d.pos.y += dt*115
		if special.active==3 or d.pos.distance_to(pilot)<stats[7]:
			d.pos = d.pos.move_toward(pilot,dt*935)
		if d.pos.distance_to(pilot)<38:
			take_drop(d)
			drops.erase(d)
			if d.has("item"):
				persist()
		elif d.pos.y > 930:
			drops.erase(d)
	update_effects(dt)
	if drill.active or school.active or fleet.ending:
		return
	if hull <= 0:
		finish(false)
	elif gauntlet.active:
		gauntlet.tick(self)
	elif vault.active>=0:
		vault.end_step(self)
	elif hive.active:
		hive.end_step(self)
	elif siege.active>=0:
		if elapsed>=Siege.LIMIT:
			finish(false)
	elif secret:
		if elapsed>=Field.RAID_TIME:
			finish(field.cleared)
	elif enemies.is_empty() and story.operation=="":
		if wave==Routes.BOSS_WAVE:
			finish(true)
		elif leg_time>=duration():
			if wyrm.eligible(self):
				wyrm.start(self)
			elif story.active and wave in [2,4]:
				story.begin_operation(self)
			else:
				start_wave(wave+1)

func battlefield():
	if not school.active and not hive.active and vault.active<0:
		draw_world(sector,elapsed,Vector2(720,450) if options.values.reduced_motion else pilot)
	if school.active:
		school.draw(self)
	elif vault.active>=0:
		vault.surface(self)
	elif hive.active:
		hive.surface(self)
	elif drill.active:
		drill.draw(self)
	else:
		draw_surface(field)
		field.dread.draw(self)
		if siege.active>=0:
			siege.draw(self)
		if frontier.active>=0:
			frontier.weather(self)
		if story.active:
			story.draw(self)
	wear.trails(self)
	flight_fx.draw_trails(self)
	fleet.wreckage(self)
	impacts.draw(self)
	for d in drops:
		var c
		if d.has("item"):
			c = Gear.Bio.BIO if Gear.Bio.alien(d.item) else Color(gear.COLORS[d.item.tier])
		else:
			c = GREEN if d.power=="repair" else ORANGE
		halo(d.pos,49+sin(clock*5)*4,c)
		draw_circle(d.pos,21,INK)
		ring(d.pos.x,d.pos.y,21,c,2)
		if d.has("item"):
			icon(d.item,d.pos,30,c)
			if gear.priority(d.item):
				for side in [-1,1]:
					chevron(d.pos+Vector2(side*32,0),GREEN,1.2,-side)
				ring(d.pos.x,d.pos.y,25,GREEN,2)
			elif gear.filtered(d.item):
				box(d.pos.x-14,d.pos.y+17,28,13,INK)
				middle(d.pos.x,d.pos.y+29,"+"+str(gear.price(d.item)),13,ORANGE,true)
		elif d.power=="repair":
			box(d.pos.x-4,d.pos.y-12,8,24,c)
			box(d.pos.x-12,d.pos.y-4,24,8,c)
		else:
			draw_set_transform(d.pos)
			poly([7,-16,-10,3,-2,3,-6,16,11,-4,2,-4],c)
			draw_set_transform(Vector2.ZERO)
	if secret and vault.life>0:
		vault.portal(self)
	if relay.attack:
		RelayArt.draw(self,relay)
	if bellwire.links:
		bellwire.draw(self)
	for beam in beams:
		beam_art(beam)
	if fleet.counter.kind<3:
		fleet.counter.draw(self)
	fleet.links(self)
	squadrons.signals(self)
	wyrm.draw(self)
	for e in enemies:
		if e.kind=="wyrm":
			continue
		if e.has("deck") or e.has("vault") or e.kind in ["officer","auxiliary"]:
			continue
		if e.kind=="specialist":
			specialists.paint(self,e)
		elif e.kind=="hive":
			hive.paint(self,e)
		elif e.kind=="rival":
			rivals.draw(self,e)
		elif e.kind in frontier.TYPES:
			frontier.art(self,e)
		elif e.kind in fleet.TYPES:
			fleet.paint(self,e)
		elif e.kind in ["node","mine"]:
			story.hazard_art(self,e)
		else:
			enemy_art(e,sector)
	if fleet.counter.kind>=3:
		fleet.counter.draw(self)
	squadrons.marker(self)
	if command.enabled:
		command.draw(self)
	if not hive.active:
		fleet.alerts(self)
	impacts.draw_marks(self)
	for part in fragments:
		draw_set_transform(part.pos,part.life*part.spin,Vector2.ONE*part.size)
		poly([-1,0,1,-.7,.7,.6,-.6,.5],Color("734f41",minf(1,part.life*4)))
		line(-1,0,1,-.7,Color(ORANGE,minf(1,part.life*4)),.5)
	draw_set_transform(Vector2.ZERO)
	if meteor.live:
		meteor.draw(self)
	field.battery.draw(self)
	wear.courier.paint(self)
	tide.draw(self)
	cutters.draw(self)
	fractures.draw(self)
	set_power.draw(self)
	charged.paint(self)
	arsenal.draw(self)
	support.draw(self)
	bellwire.illuminate(self)
	signatures.draw(self)
	traits.draw(self)
	mastery.draw(self)
	if reactions.enabled or reactions.zones or reactions.bursts or reactions.arcs:
		reactions.draw(self)
	special.draw(self)
	relics.draw(self)
	# Friendly volleys should never obscure hostile projectiles or a lock timer.
	for b in shots:
		if not b.bad:
			round_art(b,options.values.reduced_motion,options.values.low_flash)
	cutters.countdown(self)
	if relay.attack:
		RelayArt.mark(self,relay)
	for b in shots:
		if b.bad:
			round_art(b,options.values.reduced_motion,options.values.low_flash)
	for s in sparks:
		draw_line(s.pos,s.pos-s.v*.045,Color(s.c,minf(.41 if options.values.low_flash else 1.0,s.life*4)),3)
	if pulse_time>0 and not options.values.low_flash:
		var r = (.55-pulse_time)*2600
		ring(pilot.x,pilot.y,r,Color(AQUA,pulse_time*1.7),7)
		ring(pilot.x,pilot.y,r*.92,Color(AQUA,pulse_time*.5),28)
	if overdrive>0:
		halo(pilot,83,Color(ORANGE,.62))
	ship(pilot,flight_fx.SCALE,0 if options.values.reduced_motion else bank,2.8 if burst_time>0 else 1.2,gear.airframe,gear.equipped+gear.supports)
	wear.plate(self,pilot,flight_fx.SCALE,flight_fx.pose(self))
	flight_fx.draw(self)
	support.draw_turret(self)
	if shield>0 or immune>0:
		ring(pilot.x,pilot.y,45,AQUA if immune>0 else Color("58caff66"),2)
	impacts.shield_art(self)
	wear.hud(self)
	razor.draw(self)
	strains.draw(self)
	# The center dot is the hit point, with an outer reticle at the mouse destination.
	draw_circle(pilot,5,INK)
	draw_circle(pilot,3,AQUA)
	if following and pilot.distance_to(destination)>12:
		ring(destination.x,destination.y,12,ICE,1.5)
		for d in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
			draw_line(destination+d*7,destination+d*18,AQUA,2)
	if damage_flash>0 and not (options.values.reduced_motion or options.values.low_flash):
		draw_rect(Rect2(0,80,1440,774),Color(RED,damage_flash*1.7),false,18)
