extends RefCounted
## The order matches props.png, with the four card suits contiguous.
const SHEET = preload("res://art/streets/props.png")
enum { HORN, VIOLIN, CUP, BOMB, BLADE, BLASTER, CAR, ARMOR, PACKAGE, HOOK, QUILL, FLAME, HEART }
const REGIONS := [
	Rect2(14,84,296,196),Rect2(325,3,303,315),Rect2(653,60,260,256),Rect2(991,27,252,292),
	Rect2(24,319,275,304),Rect2(302,320,294,302),Rect2(596,388,352,196),Rect2(954,327,292,294),
	Rect2(15,644,289,271),Rect2(318,653,304,267),Rect2(632,715,327,135),Rect2(963,645,281,284),
	Rect2(55,949,211,292),Rect2(367,949,215,292),Rect2(670,949,223,292),Rect2(985,949,221,292)
]


static func paint(canvas: CanvasItem, icon: int, center: Vector2, width: float, angle := 0., mirror := false):
	var src: Rect2 = REGIONS[icon]
	var size := src.size*(width/src.size.x)
	canvas.draw_set_transform(center,angle,Vector2(-1 if mirror else 1,1))
	canvas.draw_texture_rect_region(SHEET,Rect2(-size*.5,size),src)
	canvas.draw_set_transform(Vector2.ZERO)
