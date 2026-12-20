extends "res://tests/run.gd"

# Run with a display. Advance the score clock by hand to check transition
# timing independently of the actual render rate and the volume setting.
func test_all():
	game = Game.new()
	game.save_path = "user://fade-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	var score = game.music
	score.set_process(false)
	for level in [.038,.19,.38]:
		score.stop()
		score.cue(1,level)
		var first = score.players[1]
		var second = score.players[4]
		check(first.playing and is_equal_approx(first.volume_linear,level),"First track starts at selected gain")
		score.cue(4,level)
		check(second.playing and second.volume_linear>level*.5,"Hear the boss downbeat immediately")
		for frame in 12:
			var energy = first.volume_linear**2+second.volume_linear**2
			check(absf(energy-level**2)<.0001,"Constant energy throughout handoff")
			score._process(score.FADE/12)
		score._process(.001)
		check(not first.playing and second.playing and score.outgoing.is_empty(),"Finish transition at every volume")
		score.cue(2,level)
		score._process(.07)
		score.cue(3,level)
		score._process(.11)
		score.cue(2,level)
		score._process(.53)
		check(score.players[2].playing and score.players.filter(func(p):return p.playing).size()==1,"No abandoned audio after rapid switches")
		score.cue(1,level)
		score._process(.13)
		score.cue(1,0)
		score._process(.05)
		check(score.players.all(func(p):return p.volume_linear<.00001),"Mute silences the incoming and outgoing songs")
		score.cue(1,level)
		score._process(.3)
		check(first.volume_linear>=level*.995,"Unmute returns to the selected level")
	score.stop()
	score.cue(1,.2)
	await create_timer(.24).timeout
	score.cue(score.SHELTER,.2)
	check(score.resume_at.has(1) and score.resume_at[1]>.05,"Remember the sector position during an objective")
	score._process(1)
	score.cue(1,.2)
	check(score.players[1].get_playback_position()>.05,"Return to the sector phrase")
	score.cue(0,.16)
	check(not score.resume_at,"A trip back to the hangar clears the stored position")
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	print(checks-failures," of ",checks," mix checks passed")
	quit(1 if failures else 0)
