extends "res://tests/arcade.gd"

# A new pilot uses the same title, crew, map and equipment controls as a player.
# Capture at 30 frames per second, two ordinary physics ticks per frame.
func plot(p):
	click(panel.CHART.get_center()+p*panel.CHART.size/run.map.bounds.size)

func test():
	seed(727)
	path = "user://arcade-reel-%d.json"%Time.get_ticks_usec()
	boot()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var bridge = -1
	var zone = -1
	var finale = -1
	for frame in 1560:
		match frame:
			32: click(mode.ENTRY.get_center())
			120: press(KEY_ENTER)
			186: press(KEY_1)
			221: press(KEY_ENTER)
			248: press(KEY_ESCAPE)
			264: press(KEY_4)
			307: press(KEY_ENTER)
			340: press(KEY_ESCAPE)
			376: press(KEY_5)
			426: press(KEY_ENTER)
			458: press(KEY_TAB)
			501: plot(Vector2(-1500,-485))
		if run.map.area==1 and run.pos.distance_to(Vector2(-1500,-485))<45:
			press(KEY_E)
			zone = frame
		if zone>0:
			if frame==zone+23:
				press(KEY_TAB)
			if frame==zone+75:
				plot(Sector.LOCKS[2])
			if bridge<0 and run.record.taken.has("2/officer"):
				bridge = frame
			if bridge>=0:
				if frame==bridge+24:
					press(KEY_TAB)
				if frame==bridge+62:
					plot(Vector2(1600,0))
		if panel.panel=="evidence" and finale<0:
			finale = frame
		for step in 2:
			if panel.panel=="" and run.charge<=0 and run.nearest(run.pos,300):
				press(KEY_Q)
			tick(1)
		if frame%100==0:
			print(frame," area ",run.map.area," ",run.pos," hull ",run.hull," ",panel.panel)
		if DisplayServer.get_name()!="headless":
			await process_frame
		if finale>=0 and frame>finale+75:
			break
	check(zone>0 and run.map.area==2,"Reached Cinder Maru")
	check(bridge>0,"Recovered bridge key")
	check(finale>bridge and run.record.evidence(0),"Defeated Krail")
	check(game.gear.equipped[0].model==1 and run.record.escort==0,"Twin lance and Rook")
	print("Boarded at ",zone," / Key ",bridge," / Log ",finale)
	print("%d of %d reel checks passed"%[checks-failures,checks])
	game.free()
	DirAccess.remove_absolute(path)
	quit(1 if failures else 0)
