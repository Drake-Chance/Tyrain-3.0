extends Sprite2D

const Sector = preload("res://world/rogue_map.gd")
const Effects = preload("res://ui/explore_fx_props.gd")
const Sea = preload("res://ui/salt_sea.gd")
const Works = preload("res://ui/salt_works.gd")
const Heat = preload("res://ui/forge_heat.gd")
const ATMOSPHERE = preload("res://ui/explore_fx_space.gdshader")
const DREADNOUGHT = "res://assets/dreadnought.png"
const SCREEN = Rect2(-140,-140,1720,1180)
const SKY = "res://sky.png"
const NAME = "ExploreSpace"
var fixtures = Effects.new()
var mines = Effects.new()
var marks = Effects.new()
var sea = Sea.new()
var works = Works.new()
var heat = Heat.new()
var warmed = false
var foundry_warmed = false

static func prepare(c,area,images):
	if DisplayServer.get_name()=="headless":
		return
	var layer = c.get_node_or_null(NAME)
	if not layer:
		layer = new()
		layer.name = NAME
		layer.centered = false
		layer.show_behind_parent = true
		c.add_child(layer)
	layer.fixtures.reset()
	layer.mines.reset()
	layer.marks.reset()
	layer.warmed = false
	layer.foundry_warmed = false
	layer.visible = area in [Sector.DRIFT,Sector.REACH,Sector.SALT,Sector.ASH]
	var program = Sea.WATER if area==Sector.SALT else Heat.SHADER if area==Sector.ASH else ATMOSPHERE
	if not layer.material or layer.material.shader!=program:
		layer.material = ShaderMaterial.new()
		layer.material.shader = program
	if not layer.visible:
		layer.texture = null
		layer.material.set_shader_parameter("surface",null)
		return
	if area==Sector.SALT:
		images.append_array(Works.ART)
		layer.sea.prepare(layer,c)
		layer.works.prepare()
		return
	if area==Sector.ASH:
		layer.heat.prepare(layer,c)
		return
	var crown = area==Sector.REACH
	layer.texture = c.Textures.fetch(SKY)
	layer.scale = Vector2(1440,900)/layer.texture.get_size()
	layer.material.set_shader_parameter("crown",crown)
	layer.material.set_shader_parameter("surface",c.Textures.fetch(c.WORLDS[2] if crown else c.TERRAIN[0]))
	images.append(DREADNOUGHT if crown else c.View.Port.Freight.ART)

func _process(_dt):
	if not is_visible_in_tree() or material.shader!=ATMOSPHERE:
		return
	var c = get_parent()
	var quiet = c.options.values.reduced_motion
	material.set_shader_parameter("travel",Vector2.ZERO if quiet else c.CENTER-c.offset())
	material.set_shader_parameter("phase",0.0 if quiet else c.clock)

static func stars(c,t,travel,blur,quiet):
	# Batch pinpoints and speed streaks by depth into three line sets.
	for plane in 3:
		var streaks = PackedVector2Array()
		var colors = PackedColorArray()
		var glow = PackedVector2Array()
		for n in 51:
			var i = n*3+plane
			var depth = .12+.084*(plane*3+n%3)
			var p = Vector2(i*117.03+17*(i%13),i*272.8+i%7*73)-travel*(1 if quiet else depth)
			p = p.posmodv(Vector2(1470,930))-Vector2(15,15)
			var tail = blur*depth if blur.length_squared()*depth*depth>1 else Vector2(1.3,0)
			streaks.append(p)
			streaks.append(p-tail)
			colors.append(Color(c.ICE,.39+depth*.26+.12*sin(i+t*1.63)))
			if i%13==0:
				glow.append(p)
		c.draw_multiline_colors(streaks,colors,1.18+plane*.46)
		for p in glow:
			c.halo(p,10,Color(c.AQUA,.39))

static func fragments(c,t,travel,quiet):
	# Ice travels along the wreck trail in Picket Drift. Inside the Ministry
	# perimeter the patrol has swept most of the belt out of its shipping lane.
	var crown = c.run.map.area in [Sector.REACH,Sector.COURT]
	for i in 10 if crown else 34:
		var k = .24+(i%6)*.106
		var point = Vector2((i*1493)%4400-2200,(i*521)%2460-1230)
		point += c.CENTER-travel*(1 if quiet else .39+k*.61)
		if not SCREEN.has_point(point):
			continue
		var spin = i*7.1+t*.014*(i%5-2)
		var zone = 1 if crown or c.run.map.area==Sector.CINDER else 0
		c.rock(point,k,spin,zone)
		for j in (i%4):
			var unit = Vector2.from_angle(i*.82+j*.42)
			c.rock(point+unit*(k*154+j*12),k*(.26-.08*j),spin*1.7+j,zone)

static func shipping(c,t,travel):
	# Broken guide beacons still mark the interrupted civilian trade route.
	var origin = c.CENTER+Vector2(10,32)-travel
	var tangent = Vector2(.918,-.397)
	for i in range(-5,6):
		var p = origin+tangent*(i*279)
		if not SCREEN.has_point(p) or i==0:
			continue
		if i in [-3,1]:
			c.draw_set_transform(p,i*.8+t*.03)
			c.draw_texture_rect_region(c.Textures.fetch(c.SCENERY),Rect2(-72,-66,144,132),Rect2(639,16,599,548),Color("577ca3ad"))
			c.draw_set_transform(Vector2.ZERO)
			c.halo(p,50,Color("3ac7f073"))
		else:
			var source = c.View.Port.Freight.SPRITES[abs(i)%3]
			var color = Color("4e729e94") if i%2==0 else Color("465c7ba6")
			for j in 2:
				var q = p+Vector2(12+58*j,28-38*j)
				c.draw_set_transform(q,1.18+i*.39+t*.004*(j-1))
				c.draw_texture_rect_region(c.Textures.fetch(c.View.Port.Freight.ART),Rect2(-10,-26,20,52),source,color)
				c.draw_set_transform(Vector2.ZERO)
		for j in 3:
			var q = p+tangent*(j*39-45)+Vector2(-52,-32)
			c.halo(q,12,Color(c.AQUA,.29))
			c.draw_circle(q,1.6,Color(c.AQUA,.48))

static func flotilla(c,t,travel):
	# A non-interactive fleet, low in orbit. Every ship sits below the active
	# star trails, with muted hulls and no targeting marks.
	var origin = c.CENTER-travel
	var atlas = c.Textures.fetch(DREADNOUGHT)
	var source = Rect2(Vector2.ZERO,atlas.get_size())
	var dir = Vector2(-.62,.785)
	for i in 5:
		var scale_factor = [1.0,.58,.72,.52,.66][i]
		var lane = [-822,-399,-114,305,640][i]
		var position_on_lane = fposmod(213+i*491+t*(9+i),1900.0)-955
		var point = origin+dir.orthogonal()*lane+dir*position_on_lane
		if not SCREEN.grow(200).has_point(point):
			continue
		c.draw_set_transform(point,Vector2.DOWN.angle_to(dir),Vector2.ONE*scale_factor)
		var dest = Rect2(-117,-175,234,350)
		c.draw_texture_rect_region(atlas,dest,source,Color("956972c3"))
		# Two tiny escorts form up astern, below the playable layer.
		for side in [-1,1]:
			var x = 135*side
			c.poly([x,47,x-11,9,x,16,x+11,9],Color("38212c"))
			c.box(x-1,3,2,10,Color("ffaf7867"))
		for x in [-40,0,40]:
			c.draw_texture_rect(c.glow,Rect2(x-20,-256,40,145),false,Color("ff74456e"))
			c.halo(Vector2(x,-159),26,Color("fc825aa2"))
			c.line(x,-156,x,-181,Color("ffd9a87e"),2.6)
		c.draw_set_transform(Vector2.ZERO)

static func atmosphere(c,area,t,travel,quiet):
	var underlay = c.get_node_or_null(NAME)
	if not underlay or not underlay.visible:
		var tint = Color("cfdffa") if area==Sector.PORT else Color("79b1ca") if area==Sector.MERCY else Color("e89a86")
		var shift = Vector2.ZERO if quiet else travel*.071
		c.draw_texture_rect(c.Textures.fetch(SKY),Rect2(Vector2(-180,-112)-shift,Vector2(1800,1125)),false,tint)
		c.box(0,0,1440,900,Color("04102855"))
	if area==Sector.DRIFT:
		shipping(c,t,travel*(1.0 if quiet else .43))
	elif area==Sector.REACH:
		flotilla(c,t,travel*(1.0 if quiet else .37))
	stars(c,t,travel,Vector2.ZERO if quiet or not area else c.run.speed*.012,quiet)
	if area:
		fragments(c,t,travel,quiet)
	if area in [Sector.DRIFT,Sector.REACH]:
		# Preserve the pilot's silhouette when passing above an ice shard.
		c.halo(c.run.pos+c.offset(),92,Color("030715c9"))
