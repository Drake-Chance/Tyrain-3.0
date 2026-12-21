extends "res://tests/expedition.gd"

# An optional first trip on Pilot. Fly from a new profile using menu,
# chart and combat inputs, without moving enemies or granting equipment.
func aim_at_contact(target):
	var hover = InputEventMouseMotion.new()
	hover.position = target.box.get_center()
	hover.relative = Vector2.ONE
	game._input(hover)
	click(panel.chart.PIN.get_center())

func dodge_charge(leader):
	var axis = run.pos.direction_to(leader.pos)
	var key = KEY_D if axis.x>0 else KEY_A
	if absf(axis.y)>absf(axis.x):
		key = KEY_S if axis.y>0 else KEY_W
	press(key)
	tap(KEY_SHIFT)
	press(key,false)

func chase():
	for k in [KEY_ENTER,KEY_ENTER,KEY_1,KEY_ENTER,KEY_ESCAPE,KEY_4,KEY_ENTER,KEY_ESCAPE,KEY_5,KEY_ENTER]:
		tap(k)
	check(run.map.area==1 and run.record.enlisted() and game.gear.equipped[0].model==1,"Twin lance and Rook in Picket Drift")
	tick(90)
	tap(KEY_TAB)
	var icons = panel.chart.pins.filter(func(p):return p.id=="1/pursuit")
	check(icons.size()==1,"One visible Ministry ace")
	if not icons:
		return
	aim_at_contact(icons[0])
	check(panel.chart.bearing.hunt.area==1,"Pin the ace before taking a course")
	tap(KEY_ENTER)
	var entered = -1
	var dashes = 0
	var perfect = false
	var frames = 0
	for t in 2400:
		if run.pursuit.defeated or panel.panel!="":
			break
		if run.pursuit.active:
			if entered<0:
				entered = t
			var leader = run.pursuit.leader
			if leader.hint=="Rush" and leader.windup>0 and leader.windup<.076 and run.dash<=0:
				dodge_charge(leader)
				dashes += 1
			if run.shield<15 and run.charge<=0:
				tap(KEY_Q)
		tick(1)
		frames += 1
		perfect = perfect or run.perfect_dash
	print("Pike approach %.2fs, combat %.2fs, %d dashes, %.0f hull, %.0f shield, %.0f wing"%[entered/60.,(frames-entered)/60.,dashes,run.hull,run.shield,run.wing_hp])
	check(entered>0 and dashes>0 and perfect,"Answer the charge with a timed dash")
	check(run.pursuit.defeated and run.record.enlisted() and run.hull>0,"Survive with both ships")
	if not run.pursuit.defeated:
		return
	tick(34)
	var part = panel.loot.drop
	check(part and part.get("bounty")==1 and part.locked,"Protected prototype over other drops")
	if not part:
		return
	tap(KEY_I)
	var selected = game.gear.at(panel.address(panel.selected))
	check(is_same(selected,part),"Inspection follows the awarded part")
	click(panel.mounts.tile(6).get_center())
	check(panel.mounts.port==Gear.CAPACITY+6,"Focus thrusters")
	var preview = panel.Fit.project(game.gear,part,panel.mounts.port)
	tap(KEY_ENTER)
	check(is_same(game.gear.equipped[6],part) and run.stats==preview.after,"Ship gains the advertised total")
	tap(KEY_ESCAPE)
	tap(KEY_TAB)
	tap(KEY_L)
	check(panel.chart.roster and panel.chart.contact()==1,"Victorious pilot can review the log")
	tap(KEY_ESCAPE)
	check(not run.record.evidence(0) and not run.record.evidence(1),"The main case remains open")
	game.free()
	boot()
	tap(KEY_ENTER)
	check(run.map.area==0 and game.gear.equipped[6]==part,"Ship persists after reload in town")
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	check(run.map.area==1 and not run.pursuit.leader and run.record.taken.has("1/pursuit"),"No duplicate payout after restart")

func test():
	seed(727)
	path = "user://detour-%d.json"%Time.get_ticks_usec()
	boot()
	chase()
	game.free()
	print("%d of %d optional flight checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
