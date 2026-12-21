extends "res://tests/explore_foundry.gd"

# A pilot can recover a chip on the way to Bonded cargo before doing
# anything with stargates. Drive through real map and aim controls.
func target_device(sentry,pressed):
	var event = InputEventMouseButton.new()
	event.position = sentry.pos+mode.offset()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	game._input(event)

func sentry_run():
	if not await cinder() or not await plot("2/cache/1"):
		return false
	var s = run.scenery.filter(func(v):return v.id=="2/deck/cargo-gun").front()
	var parts = game.gear
	var stock = parts.builds.stock.duplicate()
	var started = -1
	var hit = false
	var aiming = false
	var scrap = 0
	for i in 600:
		if panel.panel!="":
			break
		if s.state=="charging":
			if started<0:
				started = i
				await capture("lock")
			target_device(s,true)
			aiming = true
			if i==started+10:
				await capture("lock-aim")
			if run.charge<=0 and s.timer<.7:
				tap(KEY_Q)
		elif aiming:
			target_device(s,false)
			aiming = false
		if run.record.taken.has(s.id):
			hit = true
			break
		scrap = parts.scrap
		tick(1)
		frames += 1
	if not hit or started<0:
		print("Sentry ",s.state,"  ",s.hp," hull  pilot ",run.pos,"  target ",s.pos,"  panel ",panel.panel)
		return false
	var result = run.sparks.filter(func(v):return v.kind=="chip")
	check(result.size()==1 and result[0].chip==0,"Cinder battery gives one Ember on interruption")
	check(parts.builds.stock==[2,1,1,1] and parts.scrap>=scrap+20,"Both currency and chip credited")
	print("Bonded cargo   %.2fs    %s    %d scrap   stock %s"%[frames/60.,s.state,parts.scrap,parts.builds.stock])
	tick(15)
	await capture("reward")
	run.Deck.hit(run,game,s,999)
	tick(15)
	await capture("reward-home")
	check(parts.builds.stock[0]==stock[0]+1,"Additional hits never duplicate a chip")
	var pilot = Gear.new()
	check(pilot.restore(path) and pilot.arcade.taken.has(s.id) and pilot.builds.stock==parts.builds.stock,"Stock and battery stay synchronized on disk")
	tap(KEY_I)
	tap(KEY_K)
	await capture("ship")
	check(game.ship_ui.page=="chips" and game.ship_ui.visible,"Recovered stock is available through Ship")
	tap(KEY_ESCAPE)
	return true

func revisit():
	game.stop_audio()
	game.free()
	boot()
	tap(KEY_ENTER)
	check(run.map.area==0 and panel.panel=="","Return to port")
	tap(KEY_5)
	var dest = panel.destinations().find(Sector.CINDER)
	check(dest>=0,"Cinder Maru has a waypoint")
	for i in panel.destinations().size():
		if panel.selected==dest:
			break
		tap(KEY_DOWN)
	tap(KEY_ENTER)
	check(run.map.area==Sector.CINDER,"Board the same ship")
	if run.map.area!=Sector.CINDER:
		return
	var wreck = run.scenery.filter(func(v):return v.id=="2/deck/cargo-gun").front()
	check(wreck.state=="spent" and wreck.hp==0,"Reboarded battery is spent")
	run.Deck.hit(run,game,wreck,999)
	check(game.gear.builds.stock==[2,1,1,1],"No second reward after a relaunch")

func test():
	path = "user://sentry-%d.json"%Time.get_ticks_usec()
	seed(727)
	boot()
	if await sentry_run():
		revisit()
	else:
		check(false,"Reach the gun, aim and interrupt its lock")
	game.stop_audio()
	game.free()
	for name in [path,path+".bak"]:
		if FileAccess.file_exists(name):
			DirAccess.remove_absolute(name)
	print("%d of %d sentry chip checks passed"%[checks-failures,checks])
	quit(int(failures>0))
