extends RefCounted

# Use one set of ribs for the inspection mesh and the flight silhouette.
# Coordinates are relative to the main gun port, in hull texture pixels.
const Sets = preload("res://world/set_powers.gd")
const Pose = preload("res://world/kestrel.gd")
const SKINS = [
	["132944","1e668d","57c2e5","c3fbff","3f9abf","185276"],
	["341e2a","713125","cc4a16","ffbd4d","fb7e23","721d14"],
	["241b2b","5e202a","df3c29","ffc0a0","9b1821","6a111d"],
	["281733","4a2555","993c87","d8ff7a","701d5d","302038"]
]
static var shapes = {}
static var banks = {}

# Each rib specifies lateral offset, longitudinal offset, height and half width.
static func profiles(kind):
	match kind:
		Sets.ICE:
			return [
				[[5,53,-9,5],[17,28,-2,18],[23,-28,8,13],[21,-85,13,.24]],
				[[22,48,-8,4],[36,28,-4,11],[43,-4,7,8],[51,-43,9,.24]]]
		Sets.FIRE:
			var result = []
			for i in 3:
				var x = 12+i*14
				var y = -64+i*16
				result.append([[5+i*8,49,-8,5],[x,18,3,10],[x+4,y+12,5,8],[x+3,y,6,5]])
			return result
		Sets.TALONS:
			return [
				[[6,56,-9,4],[14,23,-3,16],[31,-3,2,18],[57,-48,8,6],[63,-74,11,.23]],
				[[19,33,-3,5],[41,19,2,10],[61,-14,6,.25]]]
		_:
			return [
				[[4,55,-8,6],[22,38,-5,16],[37,14,3,14],[44,-14,7,11],[42,-40,11,9],[31,-63,16,5],[7,-82,15,.25]],
				[[31,24,-1,6],[50,11,3,9],[57,-7,5,7],[53,-32,7,.3]]]

static func shell(kind,socket):
	var key = Vector2i(kind,socket.x)
	if shapes.has(key):
		return shapes[key]
	var faces = []
	for side in [-1,1]:
		for ribs in profiles(kind):
			var previous = []
			var colors = SKINS[kind]
			var ribbed = [ribs[0]]
			for n in range(1,ribs.size()):
				var a = ribs[n-1]
				var b = ribs[n]
				# Ferrules grip each blade. The living claws taper through
				# dark joints into the growing tip.
				if (kind==Sets.ROOT and n in [2,3,4]) or (kind!=Sets.ROOT and n in [1,2]):
					for f in [.18,.24,.39,.45]:
						var step = []
						for axis in 4:
							step.append(lerpf(a[axis],b[axis],f))
						if f in [.24,.39]:
							step[3] += 1.55
							step[2] += 1
						step.append(1 if f==.39 else 2 if f==.45 else 3 if f==.24 else 0)
						ribbed.append(step)
				ribbed.append(b)
			for rib in ribbed:
				var w = rib[3]
				var ring = []
				var base = socket+Vector3(rib[0],rib[1],rib[2])
				for f in [Vector2(-1,0),Vector2(-.78,.5),Vector2(-.22,.77),Vector2(.1,.83),Vector2(.74,.44),Vector2(1,.06),Vector2(0,-.63)]:
					var p = base+Vector3(f.x*w,0,f.y*w)
					p.x *= side
					ring.append(p)
				if previous:
					for i in 7:
						var j = (i+1)%7
						var tint = Color(colors[(i+1)%6]) if i<5 else Color(colors[0])
						if kind==Sets.FIRE and i==2:
							tint = Color("fff4a2")
						if kind==Sets.ROOT and i==2 and rib[2]>=11:
							tint = Color("87c12b")
						if rib.size()>4:
							if rib[4]==1:
								tint = tint.lerp(Color("192333" if kind!=Sets.ROOT else "230c26"),.67)
							elif rib[4]==2:
								tint = tint.lightened(.36)
							elif rib[4]==3:
								tint = tint.darkened(.6)
						faces.append([previous[i],previous[j],ring[j],ring[i],tint,i<5])
				else:
					cap(faces,ring,Color(colors[0]))
				previous = ring
			cap(faces,previous,Color(colors[3]))
	shapes[key] = faces
	return faces

static func cap(faces,ring,tint):
	for i in range(1,6):
		faces.append([ring[0],ring[i],ring[i+1],ring[0],tint,false])

static func paint(canvas,kind,socket,center,k,frame):
	if kind<0:
		return
	var key = Vector3i(kind,socket.x,frame)
	if not banks.has(key):
		var skin = []
		for face in shell(kind,socket):
			if not face[5]:
				continue
			var poly = PackedVector2Array()
			for i in 4:
				var p = face[i]
				poly.append(Vector2(Pose.project(p.x,p.z,frame),p.y))
			skin.append([poly,face[4]])
		banks[key] = skin
	canvas.draw_set_transform(center,0,Vector2.ONE*k)
	for panel in banks[key]:
		canvas.draw_colored_polygon(panel[0],panel[1])
	canvas.draw_set_transform(Vector2.ZERO)

static func build(parts,socket):
	var kind = Sets.full(parts)
	if kind<0:
		return null
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in shell(kind,socket):
		for i in [0,1,2,0,2,3] if face[0]!=face[3] else [0,1,2]:
			surface.set_color(face[4])
			surface.add_vertex(face[i]*Vector3(1,-1,1)/336.0)
	var finish = StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.set_material(finish)
	return surface.commit()
