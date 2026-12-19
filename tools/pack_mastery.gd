extends SceneTree
## Drawn around the rider's hat, sternum, muzzle and shoulder pivots respectively.
## Bake once offline. Runtime only loads the shared atlas on first use.
const INK := "#130e22"
const HIGHLIGHT := "#fff6cb"
const DARK := "#292039"
const METAL := "#544568"
const GOLD := "#ffbe45"
const PALE := "#ffe48e"
const PINK := "#ff3069"
const WHITE := "#fff6e9"
const MINT := "#54ffb2"
const ORANGE := "#ff532b"
const CYAN := "#64f9ff"
var svg := ""

func path(d: String,fill: String,edge := INK,w := 3.):
	svg += '<path d="'+d+'" fill="'+fill+'" stroke="'+edge+'" stroke-linejoin="round" stroke-linecap="round" stroke-width="'+str(w)+'"/>'

func line(d: String,col: String,w := 2.):
	path(d,"none",col,w)

func dot(x,y,r,col,edge := INK,w := 2.):
	svg += '<circle cx="%s" cy="%s" r="%s" fill="%s" stroke="%s" stroke-width="%s"/>'%[x,y,r,col,edge,w]

func box(x,y,w,h,col,edge := INK,stroke := 2.):
	svg += '<rect x="%s" y="%s" width="%s" height="%s" fill="%s" stroke="%s" stroke-width="%s"/>'%[x,y,w,h,col,edge,stroke]

func flip(side):
	svg += '<g transform="scale(%d 1)">'%side

func close():
	svg += '</g>'

func hats(i):
	match i:
		0:
			path("M-32 5L-24 -24L-10 -29L7 -23L18 -28L27 -24L33 5Z",DARK)
			path("M-25 -18L-9 -22L-1 -19L-13 -17L-18 -1L-29 0Z",METAL,"none")
			path("M-31 -5Q0 2 31 -6L33 4Q0 12 -33 5Z",GOLD)
			path("M-51 -3Q0 12 51 -3L47 5Q0 20 -47 5Z",DARK)
			line("M-47 1Q0 15 47 1",PALE)
			path("M12 2L11 -18L23 -19L24 1Z",WHITE,INK,2.)
			path("M17 -15L21 -10L18 -5L14 -10Z",PINK,"none")
		1:
			path("M-31 10L-40 -8L-24 -21L-7 -21L0 -31L8 -21L26 -20L38 -7L29 11L16 1L-18 -1Z",WHITE)
			path("M-33 -4L-20 -16L12 -14L27 -9L35 2L23 8L13 0L-20 1Z",GOLD)
			path("M-31 2L-17 -8H14L37 4L24 10L5 4L-24 7Z",DARK)
			line("M-25 3L-14 -3H10L23 3",CYAN,3)
			dot(22,-8,12,GOLD)
			dot(22,-8,8,DARK)
			dot(22,-8,4,CYAN,"none")
			dot(24,-10,2,WHITE,"none")
		2:
			path("M-36 4L-26 -20L0 -30L26 -20L36 4L22 -2L0 8L-22 -2Z","#184242")
			for side in [-1,1]:
				flip(side)
				path("M1 1L20 -12L38 -37L34 -15L17 0L5 5Z",GOLD)
				line("M12 -3L29 -17L36 -32",PALE)
				path("M23 1L35 -1L43 21L27 14Z","#154137")
				line("M27 5L36 7M30 10L39 13",MINT)
				close()
			path("M0 -21L10 -5L0 10L-10 -5Z",MINT)
			path("M0 -15L4 -5L0 3L-3 -5Z","#176250","none")
		3:
			for side in [-1,1]:
				flip(side)
				line("M14 -6Q21 -29 33 -29",INK,6)
				line("M14 -6Q21 -29 33 -29",GOLD,2)
				dot(33,-29,5,PALE)
				close()
			path("M-32 -11L-14 -5L0 -27L14 -5L32 -11L26 5L0 12L-26 5Z",GOLD)
			line("M-26 -5L-12 0L0 -18L13 0L25 -5",HIGHLIGHT,3)
			path("M-10 -3L0 -10L10 -3L10 5L0 10L-10 5Z",DARK)
			path("M-5 -1L0 -5L5 -1L5 4L0 6L-5 4Z",CYAN,"none")
		4:
			path("M-33 6L-34 -16L-16 -26L-7 -20L0 -25L9 -20L24 -23L34 -9L33 6Z",METAL)
			path("M-35 3L-31 -12L-9 -9L0 -2L11 -10L35 -9L31 6L10 10L0 5L-14 11Z",DARK)
			for side in [-1,1]:
				flip(side)
				path("M5 1L12 -6L29 -5L26 2L13 5Z",ORANGE,INK,2)
				line("M13 1L21 -2",PALE,3)
				path("M31 -3L40 -14L40 11L34 18L28 12Z",METAL)
				line("M35 0V9",ORANGE,3)
				close()
		5:
			path("M-32 2V-19H-21V-11H-13V-22H-6V-29H6V-22H13V-11H21V-19H32V2L16 6H-18Z","#972ded")
			path("M-27 -14V-6H-10V-15H-4V-23H4V-15H10V-6H27V-14",GOLD,"none")
			path("M-11 -10H-3V-6H3V-10H11V-1H6V4H-6V-1H-11Z",PINK)
			for side in [-1,1]:
				flip(side)
				box(26,1,13,22,DARK)
				box(31,4,6,14,CYAN,"none")
				close()

func chest(i):
	var accent: String = [GOLD,GOLD,MINT,GOLD,ORANGE,"#e463ff"][i]
	var cloth: String = [DARK,WHITE,"#18504b",DARK,"#42233c","#322258"][i]
	for side in [-1,1]:
		flip(side)
		path("M1 -10L20 -20L31 -15L29 2L21 20L13 18L18 39L4 28Z",cloth,INK,2)
		path("M3 -5L19 -16L15 1L7 11Z",accent,INK,2)
		path("M10 15L22 6L18 23L9 27Z",DARK,INK,2)
		line("M13 16L19 12M13 21L18 18",accent,2)
		path("M20 -17L31 -23L43 -15L44 -5L28 -7Z",cloth)
		line("M25 -16L32 -19L40 -13M30 -11L42 -9",accent)
		if i==2 or i==4: path("M30 -20L44 -30L39 -15Z",accent,INK,2)
		if i==3: dot(33,-14,3,GOLD,"none")
		if i==5: box(31,-17,7,5,CYAN,"none")
		close()
	match i:
		0:
			path("M0 -9Q20 5 6 8L2 6L6 12H-6L-2 6Q-17 9 -8 0Z",GOLD,INK,2)
		1,4:
			dot(0,3,13,accent)
			dot(0,3,9,DARK)
			dot(0,3,6,CYAN if i==1 else GOLD,"none")
			dot(-2,1,3,WHITE,"none")
		2,3:
			path("M-10 -4L0 -10L10 -4L10 7L0 13L-10 7Z",accent)
			path("M-6 -1L0 -5L6 -1L6 4L0 8L-6 4Z",DARK,"none")
			line("M-4 0H4M-3 4H3",accent)
		5:
			path("M-12 -5H-3V-1H3V-5H12V4H8V8H4V12H-4V8H-8V4H-12Z",PINK,INK,2)
			box(-9,-3,4,4,WHITE,"none")

func wing(i):
	match i:
		0:
			path("M5 -18L43 -43L29 -8L50 54L33 48L31 68L9 52Z",DARK)
			path("M13 1L36 -36L23 -5L44 48L32 41L31 57Z","#a43351",GOLD,2)
			path("M23 24L29 33L25 42L19 33Z",PALE,"none")
			line("M16 -9L21 12M33 17L39 35",GOLD)
		1:
			path("M9 -5L32 -43L35 -31L79 -69L75 -48L45 -22L74 -31L66 -17L50 -9L76 -6L69 6L29 12Z",WHITE)
			line("M22 -10L72 -57M32 -5L57 -18M36 1L65 -1",GOLD,4)
			dot(45,-32,14,GOLD)
			dot(45,-32,10,DARK)
			dot(45,-32,7,"#527dc2")
			dot(42,-34,3,WHITE,"none")
		2:
			path("M11 53Q64 27 47 -2L36 -9L52 -12L38 -30L51 -26L49 -48L59 -38L75 -55L69 -29L81 -28L70 -14L75 -4L65 -8Q80 36 11 53Z","#164048",GOLD)
			path("M56 -24L73 -30L65 -18L54 -16Z",MINT,INK,2)
			line("M22 47Q80 22 54 -14L64 -17L66 -30",MINT,3)
			line("M61 0L50 3M61 8L49 11M57 17L45 18M51 26L41 26",GOLD,2)
		3:
			path("M20 -3Q42 -64 88 -67Q111 -36 47 -3Q92 -5 78 35Q53 49 20 5Z","#393549",GOLD,3)
			path("M28 -7L54 -49L82 -60L86 -38L50 -11L34 -4M32 6L68 2L74 26L59 31Z","#89f9ff","#fff7ae",2)
			line("M39 -12L58 -29L86 -37M58 -29L57 -48M58 -29L65 -22M42 10L60 13L68 3M60 13L59 30",DARK,3)
		4:
			path("M13 5L47 23L70 -3L63 -40L49 -45L43 -27L51 -5L30 7Z",DARK)
			line("M23 12L43 15L61 -1L56 -35",ORANGE,7)
			dot(45,14,9,METAL)
			dot(45,14,4,GOLD)
			path("M39 -30L28 -52L35 -67L44 -47L58 -47L69 -66L79 -54L67 -29Z",METAL)
			line("M34 -54L42 -39H61L72 -57",ORANGE,5)
			line("M41 -39H59",PALE,2)
		5:
			path("M10 7L37 -27H44V-46H57V-61H77V-38H69V-16H83V0H68V17H56V30H34Z",DARK,"#ca70ff")
			line("M25 6H43V-9H58V-23H64V-39H70V-51",CYAN,5)
			box(44,-31,8,8,PINK,"none")
			box(58,-6,11,10,GOLD,"none")
			box(41,10,8,8,PINK,"none")
			box(86,-33,8,8,CYAN,INK,2)

func weapon(i):
	if i==4:
		path("M-59 -11L-36 -21L-9 -18L2 -7L-24 -9L-31 -3V3L-22 10L2 7L-11 21L-35 19L-59 10Z",METAL)
		line("M-49 -7L-30 -15L-10 -12M-48 6L-30 13L-11 14",WHITE,4)
		dot(-44,0,12,GOLD)
		dot(-44,0,7,DARK)
		dot(-44,0,4,WHITE,"none")
		return
	path("M-77 -9L-63 -12L-55 -7H-32L-28 -11L-11 -9L-8 -5H0V6H-11L-19 10H-36L-32 19H-45L-49 8L-58 7L-61 18L-73 16L-68 5H-77Z",DARK)
	path("M-70 -6H-27L-23 -9H-13V-2L-22 5H-59L-63 1H-70Z",WHITE,INK,2)
	line("M-70 -4H-31M-23 -5H-16",GOLD,2)
	box(-11,-6,7,13,WHITE)
	match i:
		0:
			dot(-48,-1,10,GOLD)
			for j in 6: dot(-48+6*cos(j*PI/3),-1+6*sin(j*PI/3),1.6,INK,"none")
		1:
			box(-69,-19,36,12,METAL)
			box(-41,-21,11,16,WHITE)
			line("M-32 -17V-10",CYAN,3)
		2: path("M-59 6L-5 10L-16 16L-42 13Z",MINT)
		3:
			for x in [-56,-40,-24]: dot(x,-1,7,GOLD)
		5:
			for x in [-58,-42,-26]: box(x,-3,8,7,PINK if x==-42 else CYAN)

func _initialize():
	svg = '<svg xmlns="http://www.w3.org/2000/svg" width="1536" height="1024">'
	for i in 6:
		for j in 4:
			svg += '<g transform="translate(%d %d)">'%[128+256*i,128+256*j]
			match j:
				0: hats(i)
				1: chest(i)
				2: weapon(i)
				3: wing(i)
			close()
	svg += '</svg>'
	var img := Image.new()
	var result := img.load_svg_from_string(svg,2.)
	assert(result==OK)
	img.fix_alpha_edges()
	img.generate_mipmaps()
	var atlas := ImageTexture.create_from_image(img)
	var error := ResourceSaver.save(atlas,"res://art/mastery.res",ResourceSaver.FLAG_COMPRESS)
	print("Mastery art ",img.get_size()," status ",error)
	quit(error)
