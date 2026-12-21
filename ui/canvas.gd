extends Node2D

const Hardware = preload("res://world/hardware.gd")
const Textures = preload("res://world/textures.gd")
const ICE = Color("e8f4ff")
const DIM = Color("8fa8bf")
const ORANGE = Color("ff8846")
const AQUA = Color("60e1ff")
const GREEN = Color("60edb9")
const RED = Color("ff6764")
const INK = Color("06101c")
const STEEL = Color("364c64")
const SILVER = Color("93adc7")
const PEARL = Color("dce6ed")

const LINE = Color("273b50")
const PANEL = Color("0d1929ee")

const SECTION_FONT = preload("res://assets/fonts/Rajdhani-SemiBold.ttf")
const BODY_FONT = preload("res://assets/fonts/Exo2.ttf")
const SECTORS = "res://assets/sectors.png"
var font = weight(490)
var bold = weight(690)

func weight(amount):
	var variant = FontVariation.new()
	variant.base_font = BODY_FONT
	variant.variation_opentype = { TextServerManager.get_primary_interface().name_to_tag("weight"): amount }
	return variant

func caption(x,y,value,size=18,tint=DIM):
	draw_string(SECTION_FONT,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,tint)

func sector_image(i,rect,tint=Color.WHITE):
	var crop = Vector2(712,712)
	if rect.size.x > rect.size.y:
		crop.y *= rect.size.y/rect.size.x
	else:
		crop.x *= rect.size.x/rect.size.y
	var center = Vector2((i+.5)*724,362)
	draw_texture_rect_region(Textures.fetch(SECTORS),rect,Rect2(center-crop*.5,crop),tint)

func cut_panel(r,tint,bevel=10):
	var x = r.position.x
	var y = r.position.y
	var u = r.end.x
	var v = r.end.y
	poly([x,y,u-bevel,y,u,y+bevel,u,v,x+bevel,v,x,v-bevel],tint)

func chevron(p,tint,k=1.0,sign_x=1):
	var u = Vector2(7*sign_x,0)*k
	var v = Vector2(0,8)*k
	draw_polyline(PackedVector2Array([p-u*.5-v,p+u*.5,p-u*.5+v]),tint,2.4*k,true)

func poly(coords, tint):
	var points = PackedVector2Array()
	for i in range(0,coords.size(),2):
		points.append(Vector2(coords[i],coords[i+1]))
	draw_colored_polygon(points,tint)

func box(x,y,w,h,tint):
	draw_rect(Rect2(x,y,w,h),tint)

func line(x,y,u,v,tint,width=1):
	draw_line(Vector2(x,y),Vector2(u,v),tint,width,true)

func ring(x,y,r,tint,width=1):
	draw_arc(Vector2(x,y),r,0,TAU,80,tint,width,true)

func label(x,y,value,size=16,tint=ICE,strong=false,width=-1,align=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(bold if strong else font,Vector2(x,y),str(value),align,width,size,tint)

func middle(x,y,value,size=16,tint=ICE,strong=false):
	var face = bold if strong else font
	var width = face.get_string_size(str(value),HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	label(round(x-width/2),y,value,size,tint,strong)

func right(x,y,value,size=16,tint=ICE,strong=false):
	var face = bold if strong else font
	var width = face.get_string_size(str(value),HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	label(round(x-width),y,value,size,tint,strong)

func frame(rect,color,edge=LINE):
	draw_rect(rect,color)
	draw_rect(rect,edge,false,1)

func button(rect,value,accent=false,disabled=false):
	var over = rect.has_point(get_local_mouse_position()) and not disabled
	var bg = Color("14253a") if not accent else ORANGE
	if disabled:
		bg = Color("101926")
	elif over:
		bg = bg.lightened(.15)
	frame(rect,bg,bg if accent else AQUA if over else LINE.lightened(.1))
	middle(rect.get_center().x,rect.get_center().y+6,value,17,STEEL.lightened(.25) if disabled else INK if accent else ICE,true)

func meter(x,y,w,f,c,h=5):
	box(x,y,w,h,Color("29374a"))
	box(x,y,w*clampf(f,0,1),h,c)

const SUPPORT_ART = "res://assets/auxiliary.png"
const TROPHIES = ["res://assets/relics.png","res://assets/rare.png"]

func icon(item,center,size,_tint=Color.WHITE):
	if item.has("strain"):
		Hardware.Bio.Strain.fin(self,item,center,Vector2.ONE*size*.78)
	draw_part(item,center,size)
	if item.has("freight"):
		Hardware.confiscated(self,item,center,Vector2.ONE*size*.83)
	if item.has("razor"):
		Hardware.Bio.Razor.fangs(self,center,Vector2.ONE*size*.89)
	if item.has("crown"):
		Hardware.crown(self,center,Vector2.ONE*size*.92)
	if item.has("affix"):
		Hardware.Affix.emblem(self,item,center+Vector2(-.29,.12)*size,maxf(5.1,size*.17))
	if item.has("bounty"):
		var badge = center+Vector2(-.28,-.25)*size
		var d = clampf(size*.115,4.,10.)
		draw_circle(badge,d+1,INK)
		for i in 2:
			var p = badge+Vector2(0,d*(.17-i*.62))
			draw_polyline(PackedVector2Array([p+Vector2(-d*.8,0),p+Vector2(0,d*.45),p+Vector2(d*.8,0)]),Color("ffd28c"),maxf(1.15,d*.28),true)
	if item.has("signature"):
		Hardware.Signature.emblem(self,item,center,size)
	if item.has("mastery"):
		Hardware.Mastery.seal(self,center+Vector2(.28,.23)*size,item.mastery,clampf(size*.13,4.5,14.0))
	if item.has("tune"):
		Hardware.Tune.facets(self,item,center+Vector2(.27,-.25)*size,clampf(size*.093,3.2,7))

func draw_part(item,center,size):
	if not item.has("relic"):
		var box_size = Vector2.ONE*size
		Hardware.sprite(self,item,Rect2(center-box_size*.5,box_size),Hardware.Bio.Strain.FINISH[Hardware.Bio.Strain.id(item)])
		return
	var group = int(item.relic>=6)
	var atlas = Textures.fetch(TROPHIES[group])
	var columns = 3-group
	var index = item.relic-6*group
	var unit = Vector2(atlas.get_size())/Vector2(columns,2)
	var origin = Vector2(index%columns,floori(float(index)/columns))*unit
	var dest = Rect2(center-Vector2.ONE*size*.5,Vector2.ONE*size)
	draw_texture_rect_region(atlas,dest,Rect2(origin+Vector2.ONE*3,unit-Vector2.ONE*6))
	if Hardware.Bio.alien(item):
		var c = Hardware.Bio.BIO
		var radius = size*.44
		for sign_x in [-1,1]:
			var direction = 0 if sign_x==1 else PI
			draw_arc(center,radius,direction-.69,direction+.69,14,INK,maxf(3,size*.085),true)
			draw_arc(center,radius,direction-.69,direction+.69,14,c,maxf(1,size*.032),true)
			for side in [-1,1]:
				var p = center+Vector2.from_angle(direction+.69*side)*radius
				draw_circle(p,.069*size,INK)
				draw_circle(p,.047*size,c)
