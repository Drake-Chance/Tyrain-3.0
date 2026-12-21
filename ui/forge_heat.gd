extends RefCounted

const Ash = preload("res://world/ash.gd")
const SHADER = preload("res://ui/forge_heat.gdshader")
const ROCK = "res://assets/smelter.png"
const PLANT = "res://assets/plant.png"
const DECK = "res://assets/deck.png"
const ART = [ROCK,PLANT,DECK]
const DEPTH = .075
var grain:ImageTexture
var cooling = 0.
var dim = 0.
var last_time = -1.

func prepare(layer,c):
	last_time = -1.
	if not grain:
		var source = FastNoiseLite.new()
		source.seed = 763
		source.frequency = .029
		source.fractal_octaves = 3
		grain = ImageTexture.create_from_image(source.get_seamless_image(256,256))
	layer.texture = c.Textures.fetch(ROCK)
	layer.scale = Vector2(1440,900)/layer.texture.get_size()
	var mat = layer.material
	mat.set_shader_parameter("grain",grain)
	mat.set_shader_parameter("plant",c.Textures.fetch(PLANT))
	mat.set_shader_parameter("plate",c.Textures.fetch(DECK))
	mat.set_shader_parameter("center",Ash.CENTER)
	mat.set_shader_parameter("limits",c.Sector.LIMIT.size*.5)

func update(layer,c,d,t):
	var mat = layer.material
	var still = c.options.values.reduced_motion
	var eye = Ash.CENTER if still else c.CENTER-d
	# When the pilot enters the pit, soften the background behind the
	# wire. On shutdown only the casting bay cools, not the live vents.
	var now = 1. if Ash.won(c.run.record) else .0
	var active = 1. if c.run.forge.active else .0
	var dt = maxf(t-last_time,0.)
	cooling = now if still or last_time<0. else move_toward(cooling,now,dt*.65)
	dim = active if still or last_time<0. else move_toward(dim,active,dt*1.84)
	last_time = t
	mat.set_shader_parameter("phase",t)
	mat.set_shader_parameter("camera",-d)
	mat.set_shader_parameter("parallax",eye*DEPTH)
	mat.set_shader_parameter("rotor",Vector2.from_angle(t*.072))
	mat.set_shader_parameter("cooled",cooling)
	mat.set_shader_parameter("occupied",dim)
