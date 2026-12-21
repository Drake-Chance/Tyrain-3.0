extends "res://tests/explore_audio.gd"

# Use a display and --audio-driver Dummy to monitor the real Godot
# stereo buses. Advance the weapons by hand to isolate each release.
const Rules = preload("res://world/reactions.gd")
var run
var power
var links
var rack

func fit(kind):
	for i in 6:
		var part = game.gear.equipped[i]
		part.level = 4
		part.chip = kind
	power.fit(game.gear)
	check(power.kind==kind,"Six matching chips arm power "+str(kind))

func enemy(x):
	run.enemies.clear()
	run.rounds.clear()
	var target = run.spawn("meter",run.pos+Vector2(x,0),3)
	target.hp = 10000
	target.max = target.hp
	return target

func connect_pair(pair,x):
	# Fire two real rounds through the same two equipped sockets. The
	# first hit only primes. Neither it nor repeat hits can ring the link.
	var target = enemy(x)
	links.tick(run,game,1.5)
	for i in 2:
		game.gear.equipped[i].level = 4
		game.gear.equipped[i].chip = Rules.PAIRS[pair][i]
	var parts = game.gear.equipped+game.gear.supports
	links.fit(parts)
	run.systems.mastery.fit(parts)
	run.shield = 0
	var before = links.cue
	for channel in [0,0,1,0,1]:
		var b = run.fire(target.pos,Vector2.UP,300,2,"pellet")
		links.arm(b,channel)
		links.react(run,game,b,target,2)
		if channel==0 and not links.cooldown:
			check(links.cue==before,"A repeated weapon is silent")
	check(links.cue==before+1 and links.last_kind==pair,"One contact for "+Rules.NAMES[pair])
	if pair==Rules.TRANSFER or pair==Rules.SURGE:
		check(links.bursts.back().amount>0,"The sound accompanies an actual resource gain")

func link_sounds():
	var voice
	for n in 6:
		var side = -1 if n%2==0 else 1
		connect_pair(n,side*302)
		var sample = rack.LINKS[n]
		var mix = await measure("Combat",sample,.24)
		var player = layer.events.link
		check(player.stream==layer.library[sample] and player.bus==&"Combat","Correct spatial link "+sample)
		check(mix.length()>.009 and mix.length()<.12,"Controlled level "+sample)
		check(mix[0 if side<0 else 1]>mix[1 if side<0 else 0]*1.08,"Heard on the target side "+sample)
		check(not voice or voice==player,"Reused the same link speaker")
		voice = player
		await create_timer(.55).timeout
		check(not player.playing,"Single release "+sample)
	connect_pair(Rules.SURGE,302)
	# Fill the bank for a quieter acknowledgement of the next contact.
	run.systems.mastery.bank(4)
	await create_timer(.1).timeout
	var normal = voice.volume_linear
	var tuning = voice.pitch_scale
	links.tick(run,game,1.5)
	var target = enemy(302)
	for i in 2:
		var b = run.fire(target.pos,Vector2.UP,300,2,"pellet")
		links.arm(b,i)
		links.react(run,game,b,target,2)
	await create_timer(.11).timeout
	check(links.bursts.back().amount==0 and voice.volume_linear<normal*.64 and voice.pitch_scale<tuning,"A full bank gets a lower, softer Surge")
	game.options.values.reduced_motion = true
	connect_pair(Rules.BREACH,-288)
	await create_timer(.11).timeout
	check(is_equal_approx(layer.events.link.position.x,720),"Reduced motion centers link cues")
	game.options.values.reduced_motion = false
	await create_timer(.42).timeout

func launch(kind):
	# Let the previous power finish before fitting the next one.
	power.tick(run,game,29)
	fit(kind)
	enemy(244)
	check(power.activate(run,game),"Power activated")
	check(not power.activate(run,game),"A held key cannot restart the opening")

func salvos(kind,period,count):
	launch(kind)
	var timbres = []
	for i in count:
		if i>0:
			power.tick(run,game,period)
		var id = rack.POWERS[kind]
		var mix = await measure("Combat",id+" volley "+str(i+1),.24)
		var voice = layer.events.power
		check(rack.volley==i+1 and voice.playing and voice.stream==layer.library[id],"Release tracks the actual wave")
		check(mix.length()>.016 and mix.length()<.14,"Audible release "+id)
		check(not timbres.has(voice.pitch_scale),"Successive waves vary in pitch")
		timbres.append(voice.pitch_scale)
		check(voice.stream.get_length()/voice.pitch_scale<period,"An attack finishes before the next one")
		await create_timer(period-.24).timeout
	power.tick(run,game,period)
	await create_timer(.21).timeout
	check(not layer.events.power.playing,"No extra volley after completion")

func reflect(x):
	var shot = run.fire(run.pos+Vector2(x,0),Vector2.LEFT,300,2,"bolt",true)
	check(power.reflect(run,game,shot),"A real reflection")

func mirror():
	launch(1)
	var mix = await measure("Combat","Shield opening",.54)
	var voice = layer.events.power
	check(voice.stream==layer.library.power_mirror and mix.length()>.015,"Mirror opens once")
	var gain = voice.volume_linear
	game.options.values.effects_level = 4
	await create_timer(.11).timeout
	check(is_equal_approx(voice.volume_linear,gain*.5),"Effects slider changes an active power")
	game.options.values.effects_level = 8
	await create_timer(.51).timeout
	for side in [-1,1]:
		for i in 9:
			reflect(side*121)
		var sound = await measure("Combat","Shield return "+str(side),.158)
		var ping = layer.events.deflect
		check(ping.stream==layer.library.power_rebound and rack.returned==power.rebounds,"One glint for a simultaneous barrage")
		check((ping.position.x-720)*side>0 and sound.length()>.009,"Reflection follows the actual bullet")
		await create_timer(.19).timeout
		check(not ping.playing,"No repeats after the barrage")
	power.tick(run,game,5)
	await create_timer(.23).timeout
	check(not power.ready(run) and not voice.playing,"Power expiry doesn't signal a recharge")
	power.tick(run,game,23)
	var ready = await measure("Combat","Recharged after 28 seconds",.203)
	check(power.ready(run) and voice.stream==layer.library.power_ready and ready.length()>.009,"Recharge and HUD readiness agree")
	await create_timer(.49).timeout
	check(not voice.playing,"No repeated ready signal")

func recovery():
	run.hull -= 70
	launch(3)
	var mix = await measure("Combat","Recovery",.321)
	var voice = layer.events.power
	check(voice.stream==layer.library.power_recovery and power.repaired==40 and mix.length()>.014,"Hear the hull repair")
	await open_ship()
	check(not voice.playing,"Ship cuts Recovery")
	await close_ship()
	await create_timer(.21).timeout
	check(not voice.playing and power.active==3,"Closing Ship cannot replay the healing cue")
	launch(0)
	connect_pair(Rules.FLARE,-220)
	var combined = await measure("Combat","Link and power together",.182)
	check(voice.playing and layer.events.link.playing and combined.length()>.02,"The two independent speakers overlap")
	mode.hud.open("map")
	await create_timer(.12).timeout
	check(not voice.playing and not layer.events.link.playing,"Map cuts the effect tails")
	mode.hud.open("")
	game.options.values.effects_level = 0
	power.tick(run,game,.6)
	connect_pair(Rules.ARC,198)
	await create_timer(.27).timeout
	var silent = await measure("Combat","Zero effects",.26)
	game.options.values.effects_level = 8
	await create_timer(.16).timeout
	check(silent.length()<.0001 and not voice.playing and not layer.events.link.playing,"No delayed weapons after restoring volume")
	power.tick(run,game,1.2)
	await create_timer(.12).timeout
	check(voice.playing and rack.volley==4 and is_equal_approx(voice.pitch_scale,rack.ROCKETS[3]),"A slow frame picks the latest release")
	mode.arrive(2)
	check(not voice.playing and power.active<0,"Changing area cancels Firestorm")
	layer.next_detail = 120
	await create_timer(.79).timeout

func warnings():
	game.options.values.music = true
	mode.score(12)
	await create_timer(.67).timeout
	check(is_equal_approx(rack.tune(),pow(2.0,2.0/12)),"Resonance follows Magnetite's first chord")
	run.safe_entry = false
	launch(2)
	connect_pair(Rules.STASIS,236)
	meters.Alerts.clear_buffer()
	game.sfx("alarm")
	var mix = await measure("Master","Score, Thunderhead, Stasis and alarm",.33)
	var alarm = reading("Alerts","Alarm over the weapons")
	check(alarm.length()>.014 and mix.length()>.028,"Alarm keeps its own bus")
	check(layer.events.power.bus==&"Combat" and layer.events.link.bus==&"Combat","Active effects stay under Alerts")
	layer.warn({"pos":run.pos,"windup":.79},run.pos,"sweep")
	power.tick(run,game,28)
	await create_timer(.21).timeout
	check(layer.events.tell.playing and power.ready(run) and not layer.events.power.playing,"An enemy tell takes the ready cue's place")
	await create_timer(.78).timeout
	check(not layer.events.power.playing,"The missed chime stays silent")
	game.music.players[12].stream = game.music.TRACKS[0]
	game.music.players[12].play()
	check(is_equal_approx(rack.tune(),1.0),"A replacement track supplies its own harmony")
	game.set_option("sound",false)
	power.tick(run,game,.7)
	await create_timer(.39).timeout
	var off = await measure("Master","All voices muted")
	check(off.length()<.0001 and layer.get_children().all(func(p):return not p.playing),"Master mute stops all cues")

func audition():
	seed(3078)
	mode.hud.confirm()
	mode.arrive(1)
	run = mode.run
	power = run.special
	links = run.links
	rack = layer.chips
	layer.next_detail = 120
	fit(1)
	check(not power.activate(run,game),"Safe arrival never starts a power")
	await create_timer(1.25).timeout
	check(not layer.events.has("power") and not layer.events.has("link"),"Silent until an actual trigger")
	run.safe_entry = false
	await link_sounds()
	await salvos(0,.6,5)
	await salvos(2,.7,3)
	await mirror()
	await recovery()
	await warnings()
	mode.leave()
	check(not layer.is_processing(),"No ticking at the title")
