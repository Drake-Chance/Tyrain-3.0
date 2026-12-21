extends "res://tests/explore_audio.gd"

# Run with a display and --audio-driver Dummy. Drive the actual encounter
# code by hand while Godot continues to render and mix in real time.
const Sector = preload("res://world/rogue_map.gd")
var run
var fight
var voice_count = 0

func approach(zone):
	mode.arrive(zone)
	layer.next_detail = 60
	run = mode.run
	fight = run.bridge
	run.record.taken[run.map.officer()] = true
	run.map.layout()
	run.pos = Vector2(1390,0)
	run.invincible = 30
	fight.tick(run,game,1.0/60)
	mode.score(4)
	# Let the backing track run at zero volume to isolate our instruments.
	game.music.gain = 0
	await create_timer(.17).timeout
	check(fight.active and layer.bridge_phase==1,"Approach activates "+fight.boss.title)
	check(not layer.pulse.playing and layer.bridge_rest>0,"Arrival horn gets the opening beat")
	await create_timer(.9).timeout

func listen(voice,stage):
	var before = layer.next_note
	var mix = await measure("Music",voice+" stage "+str(stage),1.47)
	check(layer.next_note>before and layer.next_note-before<=7,"A sparse phrase on Siege's clock")
	check(layer.bridge_phase==stage and layer.pulse.playing,"Pulse follows the encounter phase")
	check(layer.horns.size()==3 and layer.horns.any(func(p):return p.stream==layer.library[voice]),"Current bridge instrument")
	check(mix.x>.005 and mix.x<.046,"Phase leaves space for the backing track")
	check(layer.bridge_row>=0 and layer.phrase_track<0,"No overlapping ace fanfare")

func new_phase(voice):
	var first = layer.pulse.volume_linear
	fight.advance_stage(run,game)
	await create_timer(.16).timeout
	check(layer.bridge_phase==2 and layer.bridge_rest>0,"Second phase takes a breath")
	check(not layer.pulse.playing and layer.horns.all(func(p):return not p.playing),"Previous phrase releases for the alarm")
	await create_timer(.9).timeout
	await listen(voice,2)
	check(layer.pulse.volume_linear>first*1.5,"Second phase brings up the percussion")

func order(action,sound):
	fight.clear_order()
	fight.boss.aim = Vector2.LEFT
	fight.arm(run,game,action)
	var rms = await measure("Alerts",action,.37)
	var tell = layer.events.tell
	check(tell.playing and tell.stream==layer.library[sound],action+" signature")
	check(rms.length()>.008 and rms.length()<.073,action+" level")
	check(tell.stream.get_length()/tell.pitch_scale<fight.boss.duration-.05,"Signal clears "+action+" impact")
	check(tell.bus==&"Alerts" and layer.bridge_cue==fight.cue,"One warning per attack")

func counter():
	await create_timer(.13).timeout
	check(fight.exposed>0 and layer.counters==fight.counters,"Counter registered")
	check(layer.events.reaction.playing and layer.events.reaction.stream==layer.library.breach,"Exposed armor releases once")
	check(not layer.events.tell.playing,"Interrupted attack stops immediately")
	var rest = await measure("Music","Vulnerable",.37)
	check(rest.length()<.0001 and not layer.pulse.playing,"Only the underlying score remains during the opening")
	fight.tick(run,game,fight.exposed+.01)
	await create_timer(.31).timeout
	check(layer.pulse.playing and layer.bridge_rest==0,"Rhythm restores after the opening")

func krail():
	await approach(Sector.CINDER)
	await listen("anvil",1)
	await order("Press","press")
	fight.Fields.tick(run,game,fight,.96)
	await create_timer(.10).timeout
	check(layer.events.reaction.stream==layer.library.slam and layer.impacts==1,"Press lands with a single mechanical impact")
	await new_phase("anvil")
	await order("Press","press")
	run.pos = fight.boss.pos+Vector2(134,0)
	fight.plating(run,10)
	await counter()
	voice_count = layer.get_child_count()

func ives():
	await approach(Sector.MERCY)
	await listen("glass",1)
	await order("Scalpel","scalpel")
	await new_phase("glass")
	await order("Quarantine","quarantine")
	await order("Serum","serum")
	var field = fight.fields.front()
	var first = layer.events.tell.position.x
	# Pan follows the moving courier. Changing input device or moving the
	# cursor to the opposite side of the window must not pull it off course.
	mode.controller = true
	mode.mouse = Vector2.ZERO
	fight.Fields.tick(run,game,fight,.95)
	await create_timer(.13).timeout
	check(layer.events.tell.position.x>first+100,"Serum pans from courier to Ives")
	run.pos = fight.fields.front().pos
	fight.Fields.tick(run,game,fight,.02)
	await counter()
	mode.controller = false

func voss():
	await approach(Sector.COURT)
	await listen("edict",1)
	await order("Echo","decree")
	fight.Fields.tick(run,game,fight,1.06)
	await create_timer(.11).timeout
	check(layer.events.reaction.stream==layer.library.slam and layer.events.reaction.pitch_scale>1,"Shorter, quieter Echo impacts")
	check(layer.events.reaction.volume_linear<.11 and layer.impacts>0,"Echo leaves room for a second volley")
	await new_phase("edict")
	await order("Sweep","sweep")
	var angular = layer.events.tell.position.x
	mode.controller = true
	mode.mouse = Vector2.LEFT*500
	await create_timer(.12).timeout
	check(is_equal_approx(angular,layer.events.tell.position.x) and angular>720,"Emitter pan is independent of aim device")
	game.options.values.effects_level = 0
	await create_timer(.19).timeout
	check(not layer.events.tell.playing and layer.pulse.playing,"Music remains when effects are disabled")
	game.options.values.effects_level = 8
	var music = game.music
	music.players[4].stream = music.TRACKS[1]
	music.players[4].play()
	await create_timer(.18).timeout
	check(not layer.pulse.playing and layer.horns.all(func(p):return not p.playing),"No extra notes over a local song")
	await order("Sweep","sweep")
	music.players[4].stream = music.TRACKS[4]
	music.players[4].play()
	mode.score(4)
	game.sfx("rocket")
	game.sfx("fire")
	var peak_mix = await measure("Master","Voss with score and weapons",.58)
	check(peak_mix.length()>.03 and peak_mix.length()<.16,"Weapon and score headroom during a tell")
	mode.hud.open("pause")
	await create_timer(.15).timeout
	check(not layer.events.tell.playing and layer.bridge_row==-1,"Pause silences a live tell")
	mode.hud.open("")
	await create_timer(.2).timeout
	check(not layer.events.tell.playing,"No duplicate warning after resume")
	fight.complete(run)
	await create_timer(.12).timeout
	check(not layer.bridge_phase and layer.bridge_row==-1,"Victory leaves no lingering motif")
	check(layer.get_child_count()==voice_count,"Same voice budget for all three fights")
	mode.leave()
	check(layer.get_children().all(func(p):return not p.playing),"All voices close on exit")

func audition():
	mode.hud.confirm()
	game.options.values.music = true
	await krail()
	await ives()
	await voss()
