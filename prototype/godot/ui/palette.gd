extends RefCounted

const GOLD = Color("b99452")
const INK = Color("102a56")
const BLUE = Color("1765d1")
const IVORY = Color.WHITE
const LINE = Color("cbdcef")
const MUTED = Color("526480")
const DANGER = Color("b42336")
const FELT = Color("173f76")
const CANVAS = Color("f7fbff")
const HOVER = Color("104fa9")
const SOFT = Color("eaf4ff")


static func box(fill: Color, edge: Color, radius := 10) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color("0a31652a")
	style.shadow_size = 7
	style.shadow_offset = Vector2(0, 5)
	return style
