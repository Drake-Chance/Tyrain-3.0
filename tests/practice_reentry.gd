extends "res://tests/cells.gd"

# Exercise exit and reentry with a display so the three offscreen 3D
# renderers are allocated and have to survive transitions and focus loss.
func test_all():
	seed(7753)
	game = Game.new()
	game.save_path = "user://reentry-%d.json"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.muted = true
	game.gear.builds.assign(game.gear,1)
	game.persist()
	var before = FileAccess.get_file_as_bytes(game.save_path)
	var pilot = game.gear
	var controls = game.controls
	var registered = []
	var nodes = 0
	for lap in 8:
		press(KEY_F2)
		var ex = game.front.exercise
		for index in 7:
			var id = posmod(index+lap*3,7)
			press(KEY_1+id)
			if lap%2:
				press(KEY_R)
			if id in [2,4,5,6]:
				press(KEY_H)
			press(KEY_ENTER)
			check(ex.running and ex.visible and ex.task==id,"Begin lesson")
			for tick in [63,79,132,112,131,175,238][id]:
				ex.advance(1./60)
			await process_frame
			await RenderingServer.frame_post_draw
			if (index+lap)%3==0:
				game.pause_on_blur()
			else:
				press(KEY_ESCAPE)
			check(not ex.running and not ex.visible and not ex.flying,"Stop lesson")
			check(is_same(controls,ex.controls) and is_same(pilot,game.gear),"Shared controls and private gear")
			check(before==FileAccess.get_file_as_bytes(game.save_path),"Real save bytes unchanged")
		press(KEY_ESCAPE)
		check(game.front.page==game.Frontend.Page.TITLE,"Back at title")
		if DisplayServer.get_name()!="headless":
			var rigs = [ex.wyrm.rig,ex.meteor.rig,ex.hive.pincers.rig]
			if lap==0:
				registered = rigs
				nodes = ex.find_children("*","",true,false).size()
			check(rigs==registered and not null in rigs,"Reuse each 3D encounter renderer")
			check(ex.find_children("*","",true,false).size()==nodes,"Stable scene node count")
			print("Pass ",lap+1," / ",nodes," practice nodes")
	game.stop_audio()
	DirAccess.remove_absolute(game.options.path)
	DirAccess.remove_absolute(game.save_path)
	print(checks-failures," of ",checks," reentry checks passed")
	quit(1 if failures else 0)
