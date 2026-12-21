extends "res://tests/expedition.gd"

const Port = preload("res://ui/explore_fx_port.gd")
const Traffic = Port.Traffic
const Memories = Port.Memories

func services():
	var bay = Rect2(mode.CENTER+Port.WING_BAY.position,Port.WING_BAY.size)
	var tip = Port.Bays.tooltip(bay)
	var bounds = Rect2(0,81,1440,739)
	check(run.map.sites.size()==Sector.SERVICES.size(),"No additional port services")
	check(bounds.encloses(bay) and bounds.encloses(tip),"Crew details fit between HUD bars")
	check(not bay.has_point(mode.CENTER) and not Port.focus(mode,mode.CENTER),"Neutral landing pad")
	mode.controller = true
	for site in run.map.sites:
		check(not Port.lit(mode,site),"No active berth at idle on controller")
		run.pos = site.pos
		check(Port.lit(mode,site),"Nearby physical berth responds")
		run.pos = Vector2.ZERO
	mode.controller = false
	for site in run.map.sites:
		var plate = mode.View.site_rect(mode,site)
		check(bounds.encloses(plate) and not plate.intersects(bay) and not plate.intersects(tip),"Clear label for "+site.title)
		var service = mode.SERVICES[site.to]
		var center = plate.get_center()
		mode.hero.position = center
		check(mode.hero.opacity(mode,0)<.4 and mode.hero.opacity(mode,1)==1.,"Ship fades only in port")
		click(center)
		check(panel.panel==service,"Open "+site.title+" from its sign")
		panel.open("")
		if site.to<4:
			var latch = mode.CENTER+Port.Hardware.anchor(site)
			check(Port.cradle(mode,site,latch) and not Port.cradle(mode,site,latch+Vector2(43,0)),"Cradle and rim match")
			var toward_hub = latch.direction_to(mode.CENTER)
			for offset in [0,37]:
				click(latch+toward_hub*offset)
				check(panel.panel==service,"Open "+site.title+" from its machinery and inner rim")
				panel.open("")
			click(latch+toward_hub*44)
			check(panel.panel=="" and not run.path.is_empty(),"Free travel just off "+site.title+" machinery")
			mode.stop()
	mode.hero.position = mode.CENTER
	check(mode.hero.opacity(mode,0)==1.,"Ship is fully visible on landing")
	var point = bay.get_center()
	click(Vector2(bay.position.x-4,point.y))
	check(panel.panel=="" and not run.path.is_empty(),"No roster outside the crew plate")
	mode.stop()
	mode.hero.position = point
	check(mode.hero.opacity(mode,0)<.4 and Port.focus(mode,point),"Crew plate stays visible under the player")
	mode.hero.position = mode.CENTER
	return point

func contract(point):
	var state = run.record
	var gear = game.gear
	var balance = gear.scrap
	click(point)
	check(panel.panel=="crew" and not state.enlisted() and gear.scrap==balance,"Reading the roster costs nothing")
	tap(KEY_ENTER)
	tap(KEY_ESCAPE)
	check(state.enlisted() and state.escort==0 and gear.scrap==balance-Record.ROSTER[0][2],"Only a confirmed choice hires a wing")
	state.service.kill(0,3)
	state.service.win(0)
	var text = Port.Bays.Roster.record_text(state.service,0)
	check("1 kill " in text and text.ends_with("1 gate win"),"Service record uses singular quantities")
	check(mode.bold.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x<=218,"Crew record fits the plate")
	balance = gear.scrap
	click(point)
	tap(KEY_ENTER)
	tap(KEY_ESCAPE)
	check(state.berthed and gear.scrap==balance,"Berthing from the dock is free")
	click(point)
	check(panel.panel=="crew" and panel.selected==0 and state.berthed,"Parked hull opens the same contract")
	tap(KEY_ENTER)
	tap(KEY_ESCAPE)
	state.casualty(Sector.MERCY)
	click(point)
	check(panel.panel=="crew" and state.lost(0) and state.service.loss[0]==Sector.MERCY,"Memorial opens the lost pilot's record")
	tap(KEY_ESCAPE)

func memorials():
	var state = run.record
	game.gear.scrap = 600
	for loss_count in range(1,4):
		if loss_count<3:
			state.hire(game.gear,loss_count)
			check(state.escort==loss_count,"Current contract is distinct from the memorial")
		for i in loss_count:
			var plate = Port.Bays.plaque(state,i)
			var p = mode.CENTER+plate.get_center()
			check(Port.memorial(mode,p)==i and Port.focus(mode,p),"Candle points to its own pilot")
			check(Port.memorial(mode,p+Vector2(36,0))==-1,"Gap stays clear between adjacent plaques")
			click(p)
			check(panel.panel=="crew" and panel.selected==i and state.lost(i),"Candle opens "+Record.ROSTER[i][0]+"'s record")
			tap(KEY_ESCAPE)
		if loss_count<3:
			state.casualty(Sector.DRIFT if loss_count==1 else Sector.SALT)
	check(state.service.loss==[Sector.MERCY,Sector.DRIFT,Sector.SALT],"No records change when reviewed")
	for mask in range(1,8):
		var profile = Record.new()
		profile.fallen = mask
		var row = Rect2()
		for i in 3:
			var plate = Port.Bays.plaque(profile,i)
			check(plate.has_area()==profile.lost(i),"Only the fallen receive a plaque")
			if plate.has_area():
				row = row.merge(plate) if row.has_area() else plate
		check(row.get_center().x==Port.WING_BAY.get_center().x,"Every combination stays centered")

func milestones():
	var state = run.record
	check(not Memories.cleared(state) and Memories.specimen(state)==0,"New port has no victory or expedition decorations")
	state.visited |= 1<<Sector.SALT
	check(Memories.specimen(state)==1,"Landing at Saltglass brings back a specimen")
	state.taken[Sector.Tide.id(3)] = true
	check(Memories.specimen(state)==2,"Dredge victory develops the specimen")
	state.taken["6/nest"] = true
	check(Memories.specimen(state)==3,"The nest hatches")
	state.taken["5/boss"] = true
	check(Memories.cleared(state),"Broadcast earns the lantern standards")
	check(state.next_case() and Memories.cleared(state) and Memories.specimen(state)==0,"Verdict standards survive a new warrant, coastal expedition resets")
	check(state.lost(0),"Memorial survives a new warrant")

func artwork():
	game.options.values.reduced_motion = false
	game.options.values.low_flash = false
	for atlas in [Port.PortSky.WORLD,Port.Freight.ART,Memories.Hive.Swarm,Port.Hardware.TOOLS]+Port.WingArt.ART:
		check(ResourceLoader.exists(atlas),"Missing home artwork "+atlas)
	for mesh in [Port.PortSky.city(),Port.PortSky.atmosphere()]:
		check(mesh.get_surface_count()==1 and mesh.surface_get_array_len(0)>0,"Intact horizon mesh")
	check(Traffic.pass_at(6.0).is_equal_approx(mode.CENTER),"Freighter audio and center crossing agree")
	check(Traffic.pass_at(0).x< -300 and Traffic.pass_at(Traffic.PERIOD-.01).x>1740,"Freighter wraps offscreen")
	for stop in [1.5,3.6,7.8,11.1]:
		var point = Traffic.pass_at(stop)
		check(point.is_equal_approx(Traffic.pass_at(stop+Traffic.PERIOD)),"Same flyby every orbit")
		check(point.x<Traffic.pass_at(stop+.1).x,"Eastbound through the harbor")
	mode.transit.begin(Sector.DRIFT,Sector.PORT)
	mode.transit.advance(mode.transit.DURATION*.5)
	check(Port.Hardware.reception(mode)>.99,"Docking pulse welcomes the player")
	game.options.values.low_flash = true
	check(Port.Hardware.reception(mode)==0.,"Disable the pulse with low flash")
	game.options.values.low_flash = false
	game.options.values.reduced_motion = true
	check(Port.Hardware.reception(mode)==0.,"Disable the pulse with reduced motion")

func test():
	seed(751)
	path = "user://harbor-%d.json"%Time.get_ticks_usec()
	boot()
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	tick(60)
	contract(services())
	memorials()
	milestones()
	artwork()
	game.free()
	DirAccess.remove_absolute(path)
	print("%d of %d Breakwater checks passed"%[checks-failures,checks])
	quit(int(failures>0))
