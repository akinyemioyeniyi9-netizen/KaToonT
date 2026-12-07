class_name FrameMarker
extends RefCounted
## Known-answer frame marker for export tests (PR-06, gate G04). The frame
## index is drawn as BITS black or white blocks along the top-left edge, most
## significant bit first, then one "beep" block that is white on frames where
## a test tone starts. Blocks are large so H.264 at any sensible bitrate
## cannot flip them. The same layout is drawn by the native self-test
## (native/katoont_native/src/test_pattern.cpp) and read by tools/verify_mp4.py.

const BITS := 12
const BLOCK := 24  ## pixels per block side
const WIDTH := (BITS + 1) * BLOCK


## Stamps `index` (and the beep flag) on an RGBA8 image in place.
static func stamp(img: Image, index: int, beep: bool) -> void:
	assert(img.get_format() == Image.FORMAT_RGBA8)
	var on := Color.WHITE
	var off := Color.BLACK
	for b in BITS:
		var bit := (index >> (BITS - 1 - b)) & 1
		img.fill_rect(Rect2i(b * BLOCK, 0, BLOCK, BLOCK), on if bit == 1 else off)
	img.fill_rect(Rect2i(BITS * BLOCK, 0, BLOCK, BLOCK), on if beep else off)


## Reads the index back; -1 if the image is too small. Used by unit tests.
static func read(img: Image) -> int:
	if img.get_width() < WIDTH or img.get_height() < BLOCK:
		return -1
	var value := 0
	for b in BITS:
		var c := img.get_pixel(b * BLOCK + BLOCK / 2, BLOCK / 2)
		value = (value << 1) | (1 if c.get_luminance() > 0.5 else 0)
	return value


static func read_beep(img: Image) -> bool:
	return img.get_pixel(BITS * BLOCK + BLOCK / 2, BLOCK / 2).get_luminance() > 0.5
