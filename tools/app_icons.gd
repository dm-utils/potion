extends RefCounted
## App icon rendering from icon.svg with a foreground marker (design 16.7). Games preload this script from their
## icon tools and tests. Background layer = file up to the marker; foreground layer = file without the part between
## the defs (or the svg tag) and the marker.

const MARKER := "<!-- foreground -->"
const ADAPTIVE := 432
const SAFE := 264 # 66 dp circle of the 108 dp canvas
const MARGIN := 2.0
const VISIBLE := 0.05 # alpha that counts as drawn


## {"background", "foreground"}; {} unless MARKER occurs exactly once and the svg tag and its end are there.
static func layers(svg: String) -> Dictionary:
	if svg.count(MARKER) != 1:
		return {}
	var m := svg.find(MARKER)
	var end := svg.rfind("</svg>")
	var head_end := svg.find(">", svg.find("<svg")) + 1
	if end < m or svg.find("<svg") < 0 or head_end <= 0 or head_end > m:
		return {}
	var defs := svg.find("</defs>")
	var keep := head_end
	if defs >= 0 and defs < m:
		keep = defs + "</defs>".length()
	return {
		"background": svg.substr(0, m) + svg.substr(end),
		"foreground": svg.substr(0, keep) + svg.substr(m + MARKER.length()),
	}


static func _raster(svg: String, n: int) -> Image:
	var img := Image.new()
	img.load_svg_from_string(svg, n / 128.0)
	return img


## n x n RGB8, scale n / 128, no fill colour.
static func render(svg: String, n: int) -> Image:
	var img := _raster(svg, n)
	img.convert(Image.FORMAT_RGB8)
	return img


## True when every pixel has alpha 1 at size n.
static func opaque(svg: String, n: int) -> bool:
	if svg.is_empty():
		return false
	var img := _raster(svg, n)
	if img.is_empty():
		return false
	img.convert(Image.FORMAT_RGBA8)
	var data := img.get_data()
	for i in range(3, data.size(), 4):
		if data[i] != 255:
			return false
	return true


## Background layer at ADAPTIVE x ADAPTIVE, RGB8; an empty image without a marker.
static func background(svg: String) -> Image:
	var l := layers(svg)
	if l.is_empty():
		return Image.new()
	return render(l.background, ADAPTIVE)


## Foreground layer, largest even size that stays MARGIN inside the SAFE circle, centred, ADAPTIVE x ADAPTIVE RGBA8.
static func foreground(svg: String) -> Image:
	var l := layers(svg)
	if l.is_empty():
		return Image.new()
	var n := SAFE
	var src := _raster(l.foreground, n)
	while n > 2 and reach(src) > SAFE / 2.0 - MARGIN:
		n -= 2
		src = _raster(l.foreground, n)
	var img := Image.create(ADAPTIVE, ADAPTIVE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	src.convert(Image.FORMAT_RGBA8)
	var at := (ADAPTIVE - src.get_width()) >> 1
	img.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(at, at))
	return img


## Max distance of a visible pixel from the image centre.
static func reach(img: Image) -> float:
	var src := img.duplicate() as Image
	src.convert(Image.FORMAT_RGBA8)
	var w := src.get_width()
	var data := src.get_data()
	var c := Vector2(w, src.get_height()) / 2.0
	var r2 := 0.0
	for i in range(3, data.size(), 4):
		if data[i] > VISIBLE * 255.0:
			var p := (i - 3) / 4
			var d := Vector2(p % w + 0.5, p / w + 0.5) - c
			r2 = maxf(r2, d.length_squared())
	return sqrt(r2)
