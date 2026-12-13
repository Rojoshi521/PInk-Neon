# Builds the "Alley" level (scenes\levels\alley.tscn) from the cut-out tile art in art\tiles\ and
# art\props\. Layers, in order: floor tiles -> building walls -> roofs -> fences and other terrain
# pieces -> rubbish.
#
# Every piece is re-drawn ("baked") at game size and at the game's 2:1 isometric angle into
# art\map\, then placed. Re-running this rebuilds the level from scratch (manual edits to
# alley.tscn are lost - change the layout numbers in the LAYOUT section instead).
#
# Map coordinates: tile (i, j) sits at screen ((i - j) * 128, (i + j) * 64). i grows toward the
# bottom-right, j toward the bottom-left. Tiles are 256 x 128 on screen (2 x 2 test-grid squares).
#
# Usage: powershell -File tools\build_alley.ps1
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$tiles = "$root\art\tiles"
$out = "$root\art\map"
New-Item -ItemType Directory -Force $out | Out-Null
Get-ChildItem $out -Filter "*.png*" | Remove-Item -Force
Add-Type -ReferencedAssemblies System.Drawing -Path "$root\tools\lib\MapTools.cs"
$inv = [Globalization.CultureInfo]::InvariantCulture
function F([double]$v) { [Math]::Round($v, 2).ToString($inv) }
function V($x, $y) { "Vector2($(F $x), $(F $y))" }
function TilePos([double]$i, [double]$j) { @((($i - $j) * 128.0), (($i + $j) * 64.0)) }
$rng = New-Object System.Random 7

# ================================================================== LAYOUT
$MAP = 28                                    # tiles across
$OUTER = 3                                   # rows of darkened ground outside the border
$ROAD = @{ 11 = "floor_01"; 12 = "floor_04"; 13 = "floor_02" }   # i -> asphalt tile (the road runs along j)
$CROSSWALKS = 8, 20                           # j of the crosswalk tiles
$CONCRETE = "floor_06","floor_07","floor_08","floor_16","floor_17","floor_18","floor_19","floor_20"
$METAL = "floor_11","floor_12","floor_13","floor_14","floor_15"
$WET_SLABS = "puddles_11","puddles_12","puddles_13","puddles_14","puddles_15"
$METAL_YARD = @{ i0 = 6; i1 = 9; j0 = 11; j1 = 15 }

# Buildings: bottom (front) corner at a tile point; right face = walls front-to-back, left face =
# walls (mirrored) front-to-back (the back walls reuse them). Pillar = corner piece. Details sit
# on the roof: name, u (0..1 along the right face), v (0..1 along the left face).
$BUILDINGS = @(
  @{ name = "Building1"; bottom = (TilePos 4.0 5.5);  right = "walls_03","walls_01"; left = "walls_02"; pillar = "walls_06"
     details = @(@("ac_big", 0.35, 0.45), @("turbine", 0.75, 0.3), @("chimney", 0.15, 0.75), @("antenna", 0.85, 0.75)) },
  @{ name = "Building2"; bottom = (TilePos 9.6 5.5);  right = "walls_04","walls_02"; left = "walls_01"; pillar = "walls_06"
     details = @(@("ac_small", 0.25, 0.3), @("ac_small", 0.42, 0.3), @("duct", 0.7, 0.55), @("pipe_column", 0.12, 0.8)) },
  @{ name = "Building3"; bottom = (TilePos 5.0 15.0); right = "walls_07","walls_10"; left = "walls_09"; pillar = "walls_12"
     details = @(@("skylight", 0.42, 0.45), @("shed_small", 0.78, 0.7), @("vent", 0.18, 0.3), @("box_vent", 0.62, 0.15)) }
)
$ROOF_TILES = "floor_06","floor_07","floor_08","floor_16","floor_18","floor_20"   # slabs the roofs are paved with

# Fences along the two back edges of the map (the camera side stays open).
$FENCE_SCALE = 0.75
$FENCE_NW = "chain","chain_rust","chain","chain_torn","chain_gate","chain","chain_rust","chain","chain_torn","chain"   # left corner -> top corner
$FENCE_NE = @("chain","chain_rust","chain","chain_torn","chain","chain_rust","chain","chain","chain","chain","double_gate","chain","chain")   # right corner -> top corner (mirrored)

# Big pieces (art\props\ cut-outs): name, scale, tile i, tile j, mirrored, ground outline, climb.
# The outline is traced by hand, as fractions of the art's width and height, going around.
# Climb = @(low point, high point, height): you can walk up these. Height 0 at the low point
# (fractions of the art, on the floor), full height (screen pixels) from the high point on.
$STRUCTURES = @(
  @("loading_dock", 0.6, 8.0, 11.8, $false, @(@(0.01,0.89), @(0.2,0.99), @(0.68,0.95), @(0.97,0.8), @(0.55,0.6), @(0.25,0.75)), @(@(0.105,0.94), @(0.37,0.82), 135)),
  # taken out (put the line back, without the #, to bring it back):
  # @("walkway_bridge", 0.5, 0.6, 8.6, $false, @(@(0.02,0.95), @(0.28,0.99), @(0.98,0.72), @(0.92,0.62), @(0.25,0.86), @(0.02,0.86)), @(@(0.14,0.95), @(0.19,0.925), 210)),
  # @("metal_stairs", 0.42, 8.7, 7.2, $true, @(@(0.02,0.86), @(0.3,0.98), @(0.52,0.97), @(0.92,0.78), @(0.78,0.68), @(0.2,0.78)), @(@(0.18,0.9), @(0.48,0.88), 350)),
  # stairs that led nowhere:
  # @("ramp", 0.36, 14.6, 3.6, $false, @(@(0.01,0.78), @(0.38,0.97), @(0.98,0.65), @(0.61,0.46)), @(@(0.195,0.875), @(0.555,0.683), 110)),
  # @("concrete_stairs", 0.36, 14.6, 12.4, $false, @(@(0.0,0.75), @(0.4,0.98), @(0.99,0.65), @(0.59,0.42)), @(@(0.318,0.799), @(0.613,0.634), 145)),
  # whole buildings (with their paved lot): solid where the building's walls stand (BUILDING_LAYOUT)
  @("bldg_garage", 0.95, 20.4, 4.8, $false, $null, $null, 0.68),
  @("bldg_fire_escape", 0.85, 20.6, 13.6, $false, $null, $null, 0.7),
  @("bldg_rooftop_deck", 0.8, 20.6, 22.0, $false, $null, $null, 0.7),
  @("bldg_balcony", 0.95, 4.6, 22.6, $false, $null, $null, 0.66)
)
# The whole-building pictures, traced by hand (pixels in the art):
#   body  = the walls' base on the ground: left, front, right corners (it's solid)
#   stairs: their bottom edge (on the ground) and top edge (as drawn, up at the landing)
#   landing = the landing/balcony/deck floor as drawn; height = how far up it is (art pixels) - picked so
#             the stairs run along the building on the floor (drawn rise minus half the sideways run)
#   open  = people on the ground can walk under the landing (the balcony's walkway)
#   door  = where to stand at the upstairs door (as drawn, on the landing) - it leads to a room
$BUILDING_LAYOUT = @{
  "bldg_fire_escape" = @{ body = @(@(125,875), @(455,1040), @(1075,730)); bottom = @(@(650,945), @(770,1000)); top = @(@(845,612), @(945,662))
                          landing = @(@(830,600), @(1025,520), @(1185,595), @(990,680)); height = 245; open = $false; door = @(865,612) }
  "bldg_balcony" = @{ body = @(@(260,974), @(465,1070), @(1060,838)); bottom = @(@(130,1058), @(262,1092)); top = @(@(345,752), @(455,787))
                      landing = @(@(346,751), @(362,726), @(995,612), @(1005,655), @(462,800), @(456,786)); height = 205; open = $false; door = @(795,672) }
  "bldg_rooftop_deck" = @{ body = @(@(45,925), @(520,1055), @(830,895)); bottom = @(@(1062,962), @(1160,930)); top = @(@(925,680), @(995,660))
                           landing = @(@(835,570), @(1010,472), @(1212,537), @(1000,660), @(925,676), @(835,690)); height = 202; open = $false; door = @(860,600) }
  "bldg_garage" = @{ body = @(@(70,965), @(550,1055), @(1010,830)); bottom = @(@(858,1072), @(972,1084)); top = @(@(999,817), @(1085,827))
                     landing = @(@(602,782), @(1010,692), @(1210,760), @(880,882)); height = 193; open = $false; door = @(930,760) }
}
# upstairs doors, in this order, lead to the last rooms in ROOMS
$UPSTAIRS = @("bldg_fire_escape", "bldg_balcony", "bldg_rooftop_deck", "bldg_garage")
# ---- doors you can go through (E), each leading to a room
# wall pieces with a door: how far along the piece the door is (0..1)
$WALL_DOORS = @{ "walls_03" = 0.48 }
# doors on the whole-building pieces: building node, door bottom (fractions of its art), which
# face it's on (left = faces down-left, right = faces down-right)
$BUILDING_DOORS = @(
  @("BldgGarage1", 0.32, 0.82, "left"),
  @("BldgFireEscape1", 0.43, 0.82, "right"),
  @("BldgRooftopDeck1", 0.34, 0.86, "left"),
  @("BldgBalcony1", 0.63, 0.84, "right")
)
# the rooms, in the order the doors are found (Building 1's door first, then the list above):
# art, where to stand at the room's own door (fractions of its art)
$ROOMS = @(
  @("room_living", 0.25, 0.71),
  @("room_utility", 0.26, 0.71),
  @("room_stairwell", 0.74, 0.69),
  @("room_bar", 0.23, 0.72),
  @("room_entry", 0.3, 0.69),
  # upstairs rooms (UPSTAIRS order): office, kitchen and bathroom; the garage's upstairs is a stairwell
  @("room_office", 0.5, 0.84),
  @("room_kitchen", 0.5, 0.84),
  @("room_bathroom", 0.28, 0.72),
  @("room_stairwell", 0.74, 0.69)
)
$ROOM_SCALE = 0.45
$structPlace = @{}
$outDoors = New-Object System.Collections.Generic.List[object]

# Barriers and railings (art\tiles\fences\): name, scale, tile i, tile j, mirrored
$BARRIERS = @(
  @("jersey_red", 0.5, 10.3, 2.2, $false), @("jersey_yellow", 0.5, 10.3, 4.4, $false)
  # (the sawhorse and bollard in the street were taken out: they were in the way)
)
# Terrain pieces from earlier (scenes\props\): name, tile i, tile j
$PROPS = @(
  @("dumpster", 5.6, 2.3), @("barrel", 6.6, 1.2), @("barrel", 6.95, 1.6),
  # street lamps along the road, alternating sides
  @("streetlamp", 10.4, 3.3), @("streetlamp", 10.4, 12.6), @("streetlamp", 10.4, 18.5), @("streetlamp", 10.4, 25.0),
  @("streetlamp", 14.4, 8.6), @("streetlamp", 14.4, 17.6), @("streetlamp", 14.4, 25.6),
  @("dumpster", 15.6, 10.4), @("boxes", 15.4, 19.4), @("barrel", 15.2, 1.6), @("barrel", 15.6, 1.9),
  @("electrical_box", 17.0, 26.4), @("barrel", 1.2, 26.0),
  # light bettys (short bollard lights)
  @("betty", 10.6, 22.0), @("betty", 14.3, 15.0), @("betty", 1.6, 20.0), @("betty", 16.8, 18.0)
)
# Wall lights ("tripline", scenes\props\tripline.tscn): the floor point at the foot of the wall
# they're bolted to (tile i, j), and mirrored. Not mirrored = on a wall facing down-right (the
# light line points down-right); mirrored = on a wall facing down-left.
$WALL_LIGHTS = @(
  @(-0.45, 21.0, $false),                                                     # north-west fence
  @(5.2, -0.45, $true),                                                       # north-east fence (between Buildings 1 and 2)
  @(2.8, 5.52, $true),                                                        # Building 1, left front (its right front faces Building 2 too closely for the long line)
  @(9.62, 2.0, $false),                                                       # Building 2, facing the road
  @(3.8, 15.02, $true)                                                        # Building 3, left front
)
$WALL_LIGHT_ARM = @(103.5, 51.6)    # from the wall out to the light's pole (import_tripline_colors.ps1 prints it)
# Floor lights (low neon bars, scenes\props\floorlight.tscn) along the foot of a wall: tile i, j
# of the wall's foot under the bar's middle, and mirrored (same rule as the wall lights).
$FLOOR_LIGHTS = @(
  @(8.3, 5.52, $true),                               # Building 2, left front
  @(4.02, 1.6, $false),                              # Building 1, right front (back end, away from its door)
  @(5.02, 11.2, $false), @(5.02, 13.8, $false)       # Building 3, right front (two along its long wall; the fence draws over anything right against it)
)
$FLOOR_LIGHT_GAP = @(20, 13)        # from the wall out to the bar's middle (import_floor_light_colors.ps1 prints it)
# Neon half walls (scenes\props\halfwall.tscn): freestanding cover in the open areas. Tile i, j of
# the wall's middle, and mirrored (not mirrored = runs up-right; mirrored = runs up-left).
$HALF_WALLS = @(
  @(24.5, 11.0, $false), @(25.0, 17.0, $true),     # east corner
  @(22.0, 18.0, $false), @(16.5, 22.5, $true),     # between the east buildings / south
  @(7.5, 21.0, $false), @(5.0, 8.5, $true)         # west side
)
# Buffs you pick up by walking over them (scenes\pickups\buff.tscn) are only found inside
# buildings: one per room, in ROOMS order ("" = none). Kinds: health, speed, gun, shield,
# cooldown, light. How strong/long: the Player's "Buffs" settings.
$ROOM_BUFFS = @("health", "speed", "gun", "shield", "cooldown", "light", "health", "shield", "gun")
# Player and henchmen start points (tile i, j, henchman runs while wandering)
$PLAYER = @(8.4, 9.8)
$HENCH = @(@(3.6, 9.4, $false), @(16.0, 9.0, $true), @(7.5, 18.5, $false), @(6.0, 1.0, $true))
# Light Addicts (scenes/characters/light_addict.tscn): tile i, j
$LIGHT_ADDICTS = @(@(22.5, 16.0), @(6.8, 17.2))
# Henchmen with Uzis (scenes/characters/guard_h2.tscn): tile i, j, runs while wandering (named after the first henchmen: Henchman 5, 6...)
$HENCH2 = @(@(17.0, 7.0, $false), @(8.5, 24.5, $true))
# Snipers (scenes/characters/guard_h3.tscn): tile i, j (numbered after the others)
$HENCH3 = @(@(12.5, 12.0), @(24.0, 25.0))
# Grenade launcher henchmen (scenes/characters/guard_h4.tscn): tile i, j (numbered after the others)
$HENCH4 = @(@(18.5, 20.5), @(6.0, 11.0))
# Overseers (scenes/characters/overseer.tscn): tile i, j
$OVERSEERS = @(@(22.0, 10.0), @(13.5, 22.0))

# Rubbish (art\tiles\trash\, drawn at 0.4 of the sheet)
$TRASH_SCALE = 0.4
$SOLID_TRASH = "box","crate","can_and_bag","bag_pile","small_box","big_bag","box_stack","pallet","open_box","spilled_can"
$FLAT_TRASH = "newspaper","papers","cans","cigarettes","stain_big","stain","bottle_down","paper_bits","crumpled","can_pair","tray","rings","napkins","can_tab","bottle","cardboard","flat_box","green_bag","coffee","cup","bottles","pizza_box"
$PUDDLES = "puddles_01","puddles_02","puddles_03","puddles_04","puddles_06","puddles_07","puddles_08","puddles_09","puddles_10"
$SOLID_TRASH_ROUNDS = 0       # each solid piece appears up to this many times (0: none - they got in the way)
$FLAT_TRASH_ROUNDS = 1
$PUDDLE_ROUNDS = 2
$PUDDLE_SKIP = 3              # leave out every 3rd puddle (fewer puddles without moving anything else)
$WET_SLAB_CHANCE = 0.07       # how often a floor tile is a wet, puddled slab
$BRIGHTNESS = 0.9             # 1 = full brightness; the whole map is dimmed by this (not the HUD)

# ================================================================== helpers
$ext = New-Object System.Collections.Generic.List[string]
$extId = @{}
function Ext($type, $path) {
  if (-not $extId.ContainsKey($path)) { $id = "$($extId.Count + 1)"; $extId[$path] = $id; $ext.Add("[ext_resource type=`"$type`" path=`"$path`" id=`"$id`"]") }
  return "ExtResource(`"$($extId[$path])`")"
}
function TexRes($name) { Ext "Texture2D" "res://art/map/$name.png" }
function WriteImport($png) {
  [IO.File]::WriteAllText("$png.import", "[remap]`n`nimporter=`"texture`"`ntype=`"CompressedTexture2D`"`n`n[params]`n`ncompress/mode=0`nmipmaps/generate=true`nprocess/fix_alpha_border=true`n")
}
$baked = @{}
function Bake($src, $name, [double]$s, [double]$q, [double]$k, [bool]$flip, [int]$crop = 0) {
  if ($baked.ContainsKey($name)) { return $baked[$name] }
  $dst = "$out\$name.png"
  $o = [MapTools]::Bake($src, $dst, $s, $q, $k, $flip, $crop)
  WriteImport $dst
  $sz = [MapTools]::Size($src)
  $r = @{ name = $name; path = $dst; off = $o; s = $s; q = $q; k = $k; flip = $flip; W = ($sz[0] - $crop); H = $sz[1] }
  $baked[$name] = $r; return $r
}
function BakedPoint($b, [double]$x, [double]$y) {
  $xp = if ($b.flip) { $b.s * ($b.W - $x) } else { $b.s * $x }
  @(($xp + $b.off[0]), ($b.s * $b.q * $y + $b.k * $xp + $b.off[1]))
}
$world = New-Object System.Text.StringBuilder
function W([string]$line) { [void]$world.AppendLine($line) }
$solids = New-Object System.Collections.Generic.List[object]    # footprint polygons (world), for keeping rubbish off them
$nodeNo = @{}
function NextName($base) { $nodeNo[$base] = 1 + $(if ($nodeNo.ContainsKey($base)) { $nodeNo[$base] } else { 0 }); return "$base$($nodeNo[$base])" }
# Outline around a set of points (convex hull, monotone chain).
function Hull($pts) {
  $s = @($pts | Sort-Object { $_[0] }, { $_[1] })
  if ($s.Count -lt 3) { return $s }
  $cross = { param($o, $a, $b) ($a[0] - $o[0]) * ($b[1] - $o[1]) - ($a[1] - $o[1]) * ($b[0] - $o[0]) }
  $lower = New-Object System.Collections.ArrayList; $upper = New-Object System.Collections.ArrayList
  foreach ($p in $s) { while ($lower.Count -ge 2 -and (& $cross $lower[$lower.Count - 2] $lower[$lower.Count - 1] $p) -le 0) { $lower.RemoveAt($lower.Count - 1) }; [void]$lower.Add($p) }
  for ($i = $s.Count - 1; $i -ge 0; $i--) { $p = $s[$i]; while ($upper.Count -ge 2 -and (& $cross $upper[$upper.Count - 2] $upper[$upper.Count - 1] $p) -le 0) { $upper.RemoveAt($upper.Count - 1) }; [void]$upper.Add($p) }
  $lower.RemoveAt($lower.Count - 1); $upper.RemoveAt($upper.Count - 1)
  return @($lower) + @($upper)
}
function PolyStr($pts) { "PackedVector2Array(" + (($pts | ForEach-Object { "$(F $_[0]), $(F $_[1])" }) -join ", ") + ")" }
# One strip of a baked image as a y-sorted sprite: the strip is drawn at world (wx, wy) = its sort point.
function Strip($b, [int]$x0, [int]$x1, [double]$ax, [double]$ay, [double]$wx, [double]$wy, [string]$group = "", [string]$parent = "World", [double]$px = 0, [double]$py = 0) {
  $n = NextName "Piece"
  W "[node name=`"$n`" type=`"Sprite2D`" parent=`"$parent`"]"
  W "position = $(V ($wx - $px) ($wy - $py))"
  W "texture_filter = 4"
  W "texture = $(TexRes $b.name)"
  W "centered = false"
  W "offset = $(V ($x0 - $ax) (-$ay))"
  W "region_enabled = true"
  W "region_rect = Rect2($x0, 0, $($x1 - $x0), $([int]$b.off[3]))"
  if ($group -ne "") { W "metadata/piece = `"$group`"" }
  W ""
}

# ---------------------------------------------------------------- walls and fences (long pieces)
function WallInfo($src, [double]$scale, [bool]$flip, [int]$crop, [string]$tag) {
  $sz = [MapTools]::Size($src)
  $base = [MapTools]::FitEdge($src, 0.08, 0.8, $true)
  $top = [MapTools]::FitEdge($src, 0.08, 0.8, $false)
  $slope = ($base[1] + $top[1]) / 2.0
  $k = if ($flip) { 0.5 + $slope } else { -0.5 - $slope }
  $nm = [IO.Path]::GetFileNameWithoutExtension($src) + $(if ($flip) { "_m" } else { "" }) + $(if ($crop -gt 12) { "_c$crop" } else { "" }) + $tag
  $b = Bake $src $nm $scale 1.0 $k $flip $crop
  $xl = 3.0; $xe = $sz[0] - $crop - 1.0
  $pl = BakedPoint $b $xl ($base[0] + $base[1] * $xl)
  $pe = BakedPoint $b $xe ($base[0] + $base[1] * $xe)
  return @{ b = $b; p1 = $pl; p2 = $pe; height = ($scale * ($base[0] - $top[0])) }
}
# Places a long piece so baked point p1 lands at world (wx, wy), cut into strips sorted by its base line.
function PlaceLong($w, [double]$wx, [double]$wy, [string]$group = "", [string]$parent = "World", [double]$px = 0, [double]$py = 0) {
  $b = $w.b; $ox = $wx - $w.p1[0]; $oy = $wy - $w.p1[1]
  $slope = ($w.p2[1] - $w.p1[1]) / ($w.p2[0] - $w.p1[0])
  $tw = [int]$b.off[2]
  for ($x0 = 0; $x0 -lt $tw; $x0 += 48) {
    $x1 = [Math]::Min($tw, $x0 + 48); $cx = ($x0 + $x1) / 2.0
    $by = $w.p1[1] + $slope * ($cx - $w.p1[0])
    Strip $b $x0 $x1 $cx $by ($ox + $cx) ($oy + $by) $group $parent $px $py
  }
}

# ---------------------------------------------------------------- buildings
function Building($def) {
  # Four walls (front walls sorted strip by strip; back walls are drawn as part of the roof),
  # corner pillars, and a roof surface laid exactly inside the wall tops with rooftop details.
  $B = $def.bottom; $name = $def.name
  $WALL_S = 1.3; $OVER = 10          # neighbouring wall pieces overlap a little so there are no gaps
  $minH = 1e9
  # front-right face: from the bottom corner up and to the right
  $cur = @($B[0], $B[1]); $end = $cur
  foreach ($wn in $def.right) { $w = WallInfo "$tiles\walls\$wn.png" $WALL_S $false 12 ""
    PlaceLong $w $cur[0] $cur[1] $name; $run = $w.p2[0] - $w.p1[0]
    if ($WALL_DOORS.ContainsKey($wn)) {   # a wall piece with a door in it: remember where the door is
      $fr = $WALL_DOORS[$wn]; $script:outDoors.Add(@{ base = @(($cur[0] + $run * $fr), ($cur[1] - $run * $fr / 2.0)); normal = @(0.45, 0.9) }) }
    $end = @(($cur[0] + $run), ($cur[1] - $run / 2.0)); $cur = @(($end[0] - $OVER), ($end[1] + $OVER / 2.0)); $minH = [Math]::Min($minH, $w.height) }
  $R = $end
  # front-left face: mirrored walls from the bottom corner up and to the left (mirrored: p1 is their right end)
  $cur = @($B[0], $B[1]); $end = $cur
  foreach ($wn in $def.left) { $w = WallInfo "$tiles\walls\$wn.png" $WALL_S $true 12 ""
    PlaceLong $w $cur[0] $cur[1] $name; $run = $w.p1[0] - $w.p2[0]
    $end = @(($cur[0] - $run), ($cur[1] - $run / 2.0)); $cur = @(($end[0] + $OVER), ($end[1] + $OVER / 2.0)); $minH = [Math]::Min($minH, $w.height) }
  $L = $end
  $T = @(($L[0] + $R[0] - $B[0]), ($L[1] + $R[1] - $B[1]))
  $H = $minH
  $roofH = $H - 14                   # the roof surface sits a little below the wall tops, so the walls form a rim
  # the roof group: back walls, roof surface, rooftop details - drawn together, behind the front walls
  $gx = ($L[0] + $R[0]) / 2.0; $gy = [Math]::Min($L[1], $R[1]) - 2
  $g = "World/${name}Roof"
  W "[node name=`"${name}Roof`" type=`"Node2D`" parent=`"World`"]"
  W "position = $(V $gx $gy)"
  W "metadata/piece = `"$name`""
  W ""
  # back-left wall: from the left corner up and to the right, to the back corner
  BackRun $def.right $L $T $false $g $gx $gy $WALL_S
  # back-right wall: mirrored, from the right corner up and to the left, to the back corner
  BackRun $def.left $R $T $true $g $gx $gy $WALL_S
  # roof surface: floor slabs painted into one image, trimmed to the area inside the walls
  $top = @($L, $B, $R, $T) | ForEach-Object { ,@(($_[0] - $gx), ($_[1] - $roofH - $gy)) }
  $minX = ($top | ForEach-Object { $_[0] } | Measure-Object -Minimum).Minimum; $maxX = ($top | ForEach-Object { $_[0] } | Measure-Object -Maximum).Maximum
  $minY = ($top | ForEach-Object { $_[1] } | Measure-Object -Minimum).Minimum; $maxY = ($top | ForEach-Object { $_[1] } | Measure-Object -Maximum).Maximum
  $ti = @($L, $B, $R, $T) | ForEach-Object { ,@((($_[0] / 128.0 + $_[1] / 64.0) / 2.0), (($_[1] / 64.0 - $_[0] / 128.0) / 2.0)) }
  $tis = @($ti | ForEach-Object { $_[0] }); $tjs = @($ti | ForEach-Object { $_[1] })
  $i0 = [Math]::Floor(($tis | Measure-Object -Minimum).Minimum) - 1; $i1 = [Math]::Ceiling(($tis | Measure-Object -Maximum).Maximum) + 1
  $j0 = [Math]::Floor(($tjs | Measure-Object -Minimum).Minimum) - 1; $j1 = [Math]::Ceiling(($tjs | Measure-Object -Maximum).Maximum) + 1
  $roofTiles = @()
  for ($ri = $i0; $ri -le $i1; $ri++) { for ($rj = $j0; $rj -le $j1; $rj++) { $roofTiles += ,@($ri, $rj) } }
  $imgs = @(); $xs = @(); $ys = @()
  foreach ($rt in ($roofTiles | Sort-Object { $_[0] + $_[1] }, { $_[0] })) {
    $tn = $ROOF_TILES[$rng.Next($ROOF_TILES.Count)]; $flip = $rng.NextDouble() -lt 0.5
    $src = "$tiles\floor\$tn.png"; $sz = [MapTools]::Size($src)
    $bk = Bake $src ("floor_" + $tn + $(if ($flip) { "_m" } else { "" })) $FLOOR_S $FLOOR_Q 0 $flip
    $c = BakedPoint $bk ($sz[0] / 2.0) (2 + 0.295 * $sz[0])
    $p = TilePos $rt[0] $rt[1]
    $imgs += $bk.path; $xs += ($p[0] - $gx - $c[0] - $minX); $ys += ($p[1] - $roofH - $gy - $c[1] - $minY)
  }
  $roofPng = "$out\roof_$name.png"
  [MapTools]::Composite($roofPng, [int][Math]::Ceiling($maxX - $minX) + 1, [int][Math]::Ceiling($maxY - $minY) + 1, [string[]]$imgs, [double[]]$xs, [double[]]$ys,
    [double[]]@($top | ForEach-Object { $_[0] - $minX }), [double[]]@($top | ForEach-Object { $_[1] - $minY }), 0.78, 0.75, 0.8)
  WriteImport $roofPng
  W "[node name=`"Top`" type=`"Sprite2D`" parent=`"$g`"]"
  W "position = $(V $minX $minY)"
  W "texture = $(TexRes ("roof_" + $name))"
  W "centered = false"
  W ""
  $k = 0  # rooftop details: name, u (along the right face), v (along the left face), as fractions of the roof
  $dets = @($def.details | ForEach-Object { $p = @(($B[0] + ($R[0] - $B[0]) * $_[1] + ($L[0] - $B[0]) * $_[2]), ($B[1] + ($R[1] - $B[1]) * $_[1] + ($L[1] - $B[1]) * $_[2])); ,@($_[0], $p) } | Sort-Object { $_[1][1] })
  foreach ($d in $dets) {
    $src = "$tiles\roof_details\roof_details_$($d[0]).png"; $sz = [MapTools]::Size($src)
    $ds = if ($d[0] -like "shed*") { 1.1 } else { 0.85 }
    $bk = Bake $src ("roofdetail_" + $d[0]) $ds 1.0 0 $false
    $a = BakedPoint $bk ($sz[0] / 2.0) ($sz[1] * 0.82)
    $k++
    W "[node name=`"D$k`" type=`"Sprite2D`" parent=`"$g`"]"
    W "position = $(V ($d[1][0] - $gx) ($d[1][1] - $roofH - $gy))"
    W "texture_filter = 4"
    W "texture = $(TexRes $bk.name)"
    W "centered = false"
    W "offset = $(V (-$a[0]) (-$a[1]))"
    W ""
  }
  # corner pillars hide the joins at the three visible corners
  foreach ($cp in @(@($B, 3), @($L, 3), @($R, 3))) {
    $src = "$tiles\walls\$($def.pillar).png"; $sz = [MapTools]::Size($src)
    $ps = ($H + 8) / ($sz[1] - 4)
    $bk = Bake $src ("pillar_" + $def.pillar) $ps 1.0 0 $false
    $fp = [MapTools]::Footprint($bk.path, 0.6)
    Strip $bk 0 ([int]$bk.off[2]) $fp[2] $fp[3] $cp[0][0] ($cp[0][1] + $cp[1]) $name
  }
  $foot = @($L, $B, $R, $T); $solids.Add($foot)
  $topY = $H + 20
  W "[node name=`"$name`" type=`"StaticBody2D`" parent=`"World`"]"
  W ""
  W "[node name=`"Footprint`" type=`"CollisionPolygon2D`" parent=`"World/$name`"]"
  W "polygon = $(PolyStr $foot)"
  W ""
  W "[node name=`"Hitbox`" type=`"Area2D`" parent=`"World/$name`"]"
  W "collision_layer = 2`ncollision_mask = 0`nmonitoring = false"
  W ""
  W "[node name=`"Shape`" type=`"CollisionPolygon2D`" parent=`"World/$name/Hitbox`"]"
  W "polygon = $(PolyStr @($L, $B, $R, @($R[0], ($R[1] - $topY)), @($T[0], ($T[1] - $topY)), @($L[0], ($L[1] - $topY))))"
  W ""
  Write-Host ("{0}: L({1:F0},{2:F0}) B({3:F0},{4:F0}) R({5:F0},{6:F0}) wall height {7:F0}" -f $name, $L[0], $L[1], $B[0], $B[1], $R[0], $R[1], $H)
}

# A back wall along one edge, drawn inside the roof group (parent $g at gx, gy). Pieces are taken
# from $pieces in turn; the last one is shortened so the wall ends exactly at $to.
function BackRun($pieces, $from, $to, [bool]$flip, $g, $gx, $gy, $scale) {
  $pieces = @($pieces)     # one wall name or a list
  $len = [Math]::Abs($to[0] - $from[0]); $cur = @($from[0], $from[1]); $done = 0.0; $n = 0
  while ($done -lt $len - 4) {
    $wn = $pieces[$n % $pieces.Count]; $n++
    $w = WallInfo "$tiles\walls\$wn.png" $scale $flip 12 ""
    $run = [Math]::Abs($w.p2[0] - $w.p1[0])
    if ($done + $run -gt $len) {
      $left = $len - $done + 10                      # what's still needed (including the overlap)
      if ($left -lt 24) { break }
      $sz = [MapTools]::Size("$tiles\walls\$wn.png")
      $cut = [int][Math]::Min($sz[0] - 30, (($run - $left) / $scale) + 12)
      $w = WallInfo "$tiles\walls\$wn.png" $scale $flip $cut ""
      $run = [Math]::Abs($w.p2[0] - $w.p1[0])
    }
    if ($run -le 12) { break }
    if ($flip) { $start = @($cur[0], $cur[1]); PlaceLong $w $start[0] $start[1] "" $g $gx $gy; $cur = @(($cur[0] - $run + 10), ($cur[1] - ($run - 10) / 2.0)) }
    else { PlaceLong $w $cur[0] $cur[1] "" $g $gx $gy; $cur = @(($cur[0] + $run - 10), ($cur[1] - ($run - 10) / 2.0)) }
    $done += $run - 10
  }
}
# ---------------------------------------------------------------- fences (visual: the map edge already blocks walking)
function FenceRun($pieces, $start, $end, [bool]$flip) {
  $len = $end[0] - $start[0]; if ($flip) { $len = $start[0] - $end[0] }
  $cur = @($start[0], $start[1]); $done = 0.0; $n = 0
  while ($done -lt $len - 40) {
    $pn = $pieces[$n % $pieces.Count]; $n++
    $w = WallInfo "$tiles\fences\fences_$pn.png" $FENCE_SCALE $flip 0 "_f"
    $run = if ($flip) { $w.p1[0] - $w.p2[0] } else { $w.p2[0] - $w.p1[0] }
    $run -= 8      # posts overlap a little
    PlaceLong $w $cur[0] $cur[1] "Fence"
    if ($flip) { $cur = @(($cur[0] - $run), ($cur[1] - $run / 2.0)) } else { $cur = @(($cur[0] + $run), ($cur[1] - $run / 2.0)) }
    $done += $run
  }
}

# ---------------------------------------------------------------- single pieces standing on the floor
# Bakes the art, finds its base on the floor, and places it with its base center at world (wx, wy).
# Wide pieces are cut into strips (sorted along their front edge) so characters sort correctly.
function Structure($src, $title, [double]$scale, [double]$wx, [double]$wy, [bool]$flip, [bool]$solid, $outline = $null, $climb = $null, [double]$shrink = 0.95, $body = $null) {
  $n = NextName $title
  $nm = [IO.Path]::GetFileNameWithoutExtension($src) + "_s" + [int]($scale * 100) + $(if ($flip) { "_m" } else { "" })
  $b = Bake $src $nm $scale 1.0 0 $flip
  $fp = [MapTools]::Footprint($b.path, 0.55); $top = $fp[6]
  if ($null -ne $outline) {
    # hand-traced ground outline (fractions of the source art) -> baked image pixels
    $sz = [MapTools]::Size($src)
    $poly = @($outline | ForEach-Object { ,(BakedPoint $b ($_[0] * $sz[0]) ($_[1] * $sz[1])) })
  } else {
    # automatic: left, front and right base corners from the outline; thin pieces get a minimum depth
    $L = @($fp[0], $fp[1]); $Fr = @($fp[2], $fp[3]); $R = @($fp[4], $fp[5])
    $depth = [Math]::Max(14.0, 0.16 * $b.off[2])
    if ($Fr[0] - $L[0] -lt $depth) { $Fr = @(($L[0] + $depth), ($L[1] + $depth / 2.0)) }
    if ($R[0] - $Fr[0] -lt $depth) { $Fr = @(($R[0] - $depth), ($R[1] + $depth / 2.0)) }
    $poly = @($L, $Fr, $R, @(($L[0] + $R[0] - $Fr[0]), ($L[1] + $R[1] - $Fr[1])))
  }
  $c = @(0.0, 0.0); foreach ($pt in $poly) { $c[0] += $pt[0] / $poly.Count; $c[1] += $pt[1] / $poly.Count }
  # the solid part (and what sorting goes by): the outline pulled in toward its middle
  $sp = @($poly | ForEach-Object { ,@(($c[0] + ($_[0] - $c[0]) * $shrink), ($c[1] + ($_[1] - $c[1]) * $shrink)) })
  if ($null -ne $body) {
    # hand-traced walls (art pixels): solid and sorted by those, not by the whole paved lot
    $sp = @($body | ForEach-Object { ,(BakedPoint $b $_[0] $_[1]) })
  }
  $minX = ($sp | ForEach-Object { $_[0] } | Measure-Object -Minimum).Minimum; $maxX = ($sp | ForEach-Object { $_[0] } | Measure-Object -Maximum).Maximum
  $ox = $wx - $c[0]; $oy = $wy - $c[1]
  $script:structPlace[$n] = @{ b = $b; ox = $ox; oy = $oy; size = [MapTools]::Size($src); scale = $scale }
  $tw = [int]$b.off[2]
  if ($tw -gt 180) {
    for ($x0 = 0; $x0 -lt $tw; $x0 += 48) {
      $x1 = [Math]::Min($tw, $x0 + 48); $sx = ($x0 + $x1) / 2.0
      # front (lowest) edge of the base outline under this strip
      $qx = [Math]::Min($maxX - 0.5, [Math]::Max($minX + 0.5, $sx)); $sy = -1e9
      for ($a = 0; $a -lt $sp.Count; $a++) { $p1 = $sp[$a]; $p2 = $sp[($a + 1) % $sp.Count]
        if (($qx -ge [Math]::Min($p1[0], $p2[0])) -and ($qx -le [Math]::Max($p1[0], $p2[0])) -and ($p1[0] -ne $p2[0])) {
          $yy = $p1[1] + ($p2[1] - $p1[1]) * ($qx - $p1[0]) / ($p2[0] - $p1[0]); if ($yy -gt $sy) { $sy = $yy } } }
      Strip $b $x0 $x1 $sx $sy ($ox + $sx) ($oy + $sy) $n
    }
  } else {
    Strip $b 0 $tw $c[0] $c[1] $wx $wy $n
  }
  if ($solid) {
    $foot = @($sp | ForEach-Object { ,@(($ox + $_[0]), ($oy + $_[1])) })
    $solids.Add($foot)
    $local = @($foot | ForEach-Object { ,@(($_[0] - $wx), ($_[1] - $wy)) })
    # bullet hitbox: the base outline raised up to the top of the art
    $hh = $c[1] - $top
    $hit = Hull (@($local) + @($local | ForEach-Object { ,@($_[0], ($_[1] - $hh)) }))
    W "[node name=`"$n`" type=`"StaticBody2D`" parent=`"World`"]"
    W "position = $(V $wx $wy)"
    if ($null -ne $climb) { W "collision_layer = 4" }    # climbable: only henchmen bump into it (layer 3); the player walks up it
    W ""
    W "[node name=`"Footprint`" type=`"CollisionPolygon2D`" parent=`"World/$n`"]"
    W "polygon = $(PolyStr $local)"
    W ""
    if ($null -ne $climb) {
      $sz2 = [MapTools]::Size($src)
      $toLocal = { param($fr) $bp = BakedPoint $b ($fr[0] * $sz2[0]) ($fr[1] * $sz2[1]); ,@(($bp[0] + $ox - $wx), ($bp[1] + $oy - $wy)) }
      $wout = @($poly | ForEach-Object { ,@(($_[0] + $ox - $wx), ($_[1] + $oy - $wy)) })
      $lo = & $toLocal $climb[0]; $hi = & $toLocal $climb[1]
      W "[node name=`"Walkable`" type=`"Node2D`" parent=`"World/$n`"]"
      W "script = $(Ext 'Script' 'res://scripts/walkable.gd')"
      W "outline = $(PolyStr $wout)"
      W "low_point = $(V $lo[0] $lo[1])"
      W "high_point = $(V $hi[0] $hi[1])"
      W "height = $(F $climb[2])"
      W ""
      return
    }
    W "[node name=`"Hitbox`" type=`"Area2D`" parent=`"World/$n`"]"
    W "collision_layer = 2`ncollision_mask = 0`nmonitoring = false"
    W ""
    W "[node name=`"Shape`" type=`"CollisionPolygon2D`" parent=`"World/$n/Hitbox`"]"
    W "polygon = $(PolyStr $hit)"
    W ""
  }
}

# ================================================================== 1. floor
$FLOOR_S = 1.02 * 256.0 / 295.0      # floor sheet tiles are ~295 px wide; a little overlap hides seams
$FLOOR_Q = 0.85                      # the sheet draws them a bit steep: squash to 2:1
$floorNodes = New-Object System.Text.StringBuilder
$floorList = @()
for ($i = 0; $i -lt $MAP; $i++) { for ($j = 0; $j -lt $MAP; $j++) {
  if ($ROAD.ContainsKey($i)) { $t = if ($CROSSWALKS -contains $j) { "floor_03" } else { $ROAD[$i] } }
  elseif ($i -ge $METAL_YARD.i0 -and $i -le $METAL_YARD.i1 -and $j -ge $METAL_YARD.j0 -and $j -le $METAL_YARD.j1) { $t = $METAL[$rng.Next($METAL.Count)] }
  elseif ($rng.NextDouble() -lt $WET_SLAB_CHANCE) { $t = $WET_SLABS[$rng.Next($WET_SLABS.Count)] }
  else { $t = $CONCRETE[$rng.Next($CONCRETE.Count)] }
  $flip = (-not $ROAD.ContainsKey($i)) -and ($rng.NextDouble() -lt 0.5)
  $floorList += ,@($i, $j, $t, $flip, 0)
} }
# a ring of ground outside the border, darker the further out, so the map doesn't just stop
for ($i = -$OUTER; $i -lt $MAP + $OUTER; $i++) { for ($j = -$OUTER; $j -lt $MAP + $OUTER; $j++) {
  if ($i -ge 0 -and $i -lt $MAP -and $j -ge 0 -and $j -lt $MAP) { continue }
  $d = [Math]::Max([Math]::Max(-$i, $i - $MAP + 1), [Math]::Max(-$j, $j - $MAP + 1))
  $t = if ($ROAD.ContainsKey($i)) { $ROAD[$i] } else { $CONCRETE[$rng.Next($CONCRETE.Count)] }
  $floorList += ,@($i, $j, $t, ((-not $ROAD.ContainsKey($i)) -and ($rng.NextDouble() -lt 0.5)), $d)
} }
$tileNo = 0
foreach ($f in ($floorList | Sort-Object { $_[0] + $_[1] }, { $_[0] })) {
  $i, $j, $t, $flip, $ring = $f
  $folder = if ($t -like "puddles_*") { "puddles" } else { "floor" }
  $src = "$tiles\$folder\$t.png"
  $sz = [MapTools]::Size($src)
  $b = Bake $src ("floor_" + $t + $(if ($flip) { "_m" } else { "" })) $FLOOR_S $FLOOR_Q 0 $flip
  $c = BakedPoint $b ($sz[0] / 2.0) (2 + 0.295 * $sz[0])      # center of the tile's top face
  $p = TilePos $i $j
  $tileNo++
  [void]$floorNodes.AppendLine("[node name=`"T$tileNo`" type=`"Sprite2D`" parent=`"Floor`"]")
  [void]$floorNodes.AppendLine("position = $(V $p[0] $p[1])")
  if ($ring -gt 0) { $dk = [Math]::Max(0.12, 0.62 - 0.22 * $ring); [void]$floorNodes.AppendLine("modulate = Color($(F $dk), $(F $dk), $(F ($dk * 1.05)), 1)") }
  [void]$floorNodes.AppendLine("use_parent_material = true")
  [void]$floorNodes.AppendLine("texture = $(TexRes $b.name)")
  [void]$floorNodes.AppendLine("centered = false")
  [void]$floorNodes.AppendLine("offset = $(V (-$c[0]) (-$c[1]))")
  [void]$floorNodes.AppendLine("")
}

# ================================================================== 2+3. buildings (walls, then roofs)
foreach ($bd in $BUILDINGS) { Building $bd }

# ================================================================== 4. fences and other terrain
# ---- the border: tall chain-link fence on the two back edges, low concrete wall on the two
# camera-side edges, pillars at the corners, a gate where the street leaves the map.
# Every panel is scaled to the same height and placed post-to-post; the last one on each side
# is trimmed so it ends exactly at the corner (no overlaps, no gaps).
function EdgeRun($pieces, $folder, $A, $B, [double]$targetH, [int]$crop, [double]$overlapSrc, [string]$group, [double]$fitScale = 0) {
  $pieces = @($pieces)
  if ($A[1] -lt $B[1]) { $tmp = $A; $A = $B; $B = $tmp }     # always work upward from the lower end
  $flip = $B[0] -lt $A[0]                                    # going up-left: mirrored pieces
  $len = [Math]::Abs($B[0] - $A[0]); $cur = @($A[0], $A[1]); $done = 0.0; $n = 0
  while ($len - $done -gt 16) {
    $pn = $pieces[$n % $pieces.Count]; $n++
    $src = "$root\art\tiles\$folder\$pn.png"
    $bse = [MapTools]::FitEdge($src, 0.08, 0.8, $true); $tp = [MapTools]::FitEdge($src, 0.08, 0.8, $false)
    $s = if ($fitScale -gt 0) { $fitScale } else { $targetH / ($bse[0] - $tp[0]) }
    $w = WallInfo $src $s $flip $crop ("_e" + [int]($s * 100) + "_" + $crop)
    $run = [Math]::Abs($w.p2[0] - $w.p1[0])
    $left = $len - $done
    if ($run -gt $left + 2) {
      $sz = [MapTools]::Size($src)
      $c2 = [int][Math]::Min($sz[0] - 30, $crop + ($run - $left) / $s)
      $w = WallInfo $src $s $flip $c2 ("_e" + [int]($s * 100) + "_" + $c2)
      $run = [Math]::Abs($w.p2[0] - $w.p1[0])
    }
    $script:edgeNo++
    PlaceLong $w $cur[0] $cur[1] "$group$($script:edgeNo)"     # each panel fades on its own
    $ov = if ($EDGE_OVERLAP.ContainsKey($pn)) { $EDGE_OVERLAP[$pn] } else { $overlapSrc }
    $adv = $run - $ov * $s
    if ($adv -lt 8) { break }      # a trimmed last panel that's mostly overlap: the side is done
    if ($flip) { $cur = @(($cur[0] - $adv), ($cur[1] - $adv / 2.0)) } else { $cur = @(($cur[0] + $adv), ($cur[1] - $adv / 2.0)) }
    $done += $adv
  }
}
function Pillar($at, [double]$height, [string]$group) {
  $src = "$tiles\walls\walls_12.png"; $sz = [MapTools]::Size($src)
  $ps = $height / ($sz[1] - 30)
  $bk = Bake $src ("pillar_edge_" + [int]$height) $ps 1.0 0 $false
  $fp = [MapTools]::Footprint($bk.path, 0.6)
  $script:edgeNo++
  Strip $bk 0 ([int]$bk.off[2]) $fp[2] $fp[3] $at[0] ($at[1] + 4) "Border$($script:edgeNo)"
}
$FENCE_H = 250; $LOW_H = 125
$edgeNo = 0
# how far in from each end a panel's post stands (art pixels): neighbouring panels overlap by
# this much so their posts sit exactly on top of each other
$EDGE_OVERLAP = @{ "fences_chain" = 32; "fences_chain_rust" = 40 }
$cTop = TilePos -0.5 -0.5; $cRight = TilePos ($MAP - 0.5) -0.5; $cBottom = TilePos ($MAP - 0.5) ($MAP - 0.5); $cLeft = TilePos -0.5 ($MAP - 0.5)
$roadI = @($ROAD.Keys | Sort-Object); $gate0 = $roadI[0] - 0.5; $gate1 = $roadI[-1] + 0.5
# back edges: fence (north-west side), fence + gate over the street (north-east side)
EdgeRun @("fences_chain", "fences_chain", "fences_chain_rust") "fences" $cLeft $cTop $FENCE_H 0 14 "Border"
EdgeRun @("fences_chain", "fences_chain_rust", "fences_chain") "fences" $cRight (TilePos $gate1 -0.5) $FENCE_H 0 14 "Border"
EdgeRun @("fences_chain_rust", "fences_chain", "fences_chain") "fences" (TilePos $gate0 -0.5) $cTop $FENCE_H 0 14 "Border"
$gsrc = "$tiles\fences\fences_double_gate.png"
$gw = WallInfo $gsrc 1.0 $true 0 "_gate1"
$gs = ([Math]::Abs((TilePos $gate1 -0.5)[0] - (TilePos $gate0 -0.5)[0]) + 12) / [Math]::Abs($gw.p2[0] - $gw.p1[0])
EdgeRun @("fences_double_gate") "fences" (TilePos $gate1 -0.5) (TilePos $gate0 -0.5) 0 0 0 "Border" $gs
# camera-side edges: low wall, open where the street leaves (jersey barriers across it)
EdgeRun @("walls_16") "walls" $cBottom $cRight $LOW_H 12 10 "Border"
EdgeRun @("walls_16") "walls" $cBottom (TilePos $gate1 ($MAP - 0.5)) $LOW_H 12 10 "Border"
EdgeRun @("walls_16") "walls" (TilePos $gate0 ($MAP - 0.5)) $cLeft $LOW_H 12 10 "Border"
foreach ($bi in @(($gate0 + 0.75), ($gate0 + 2.25))) { $p = TilePos $bi ($MAP - 0.85); Structure "$tiles\fences\fences_jersey_red.png" "RoadBlock" 0.5 $p[0] $p[1] $true $true }
# pillars at the corners and where the low wall stops for the street
Pillar $cTop ($FENCE_H + 20) ; Pillar $cLeft ($FENCE_H + 20); Pillar $cRight ($FENCE_H + 20); Pillar $cBottom ($LOW_H + 25)
Pillar (TilePos $gate1 ($MAP - 0.5)) ($LOW_H + 25); Pillar (TilePos $gate0 ($MAP - 0.5)) ($LOW_H + 25)
Pillar (TilePos $gate1 -0.5) ($FENCE_H + 20); Pillar (TilePos $gate0 -0.5) ($FENCE_H + 20)
foreach ($s in $STRUCTURES) {
  $p = TilePos $s[2] $s[3]; $title = (Get-Culture).TextInfo.ToTitleCase($s[0].Replace("_", " ")).Replace(" ", "")
  $body = $null
  if ($BUILDING_LAYOUT.ContainsKey($s[0])) {
    $bl = $BUILDING_LAYOUT[$s[0]].body
    $body = @($bl[0], $bl[1], $bl[2], @(($bl[0][0] + $bl[2][0] - $bl[1][0]), ($bl[0][1] + $bl[2][1] - $bl[1][1])))
  }
  Structure "$root\art\props\$($s[0]).png" $title $s[1] $p[0] $p[1] $s[4] $true $s[5] $s[6] $(if ($s.Count -gt 7) { $s[7] } else { 0.95 }) $body
}
foreach ($s in $BARRIERS) { $p = TilePos $s[2] $s[3]; $title = (Get-Culture).TextInfo.ToTitleCase($s[0].Replace("_", " ")).Replace(" ", ""); Structure "$tiles\fences\fences_$($s[0]).png" $title $s[1] $p[0] $p[1] $s[4] $true }
$blocked = New-Object System.Collections.Generic.List[object]     # circles (x, y, r) rubbish shouldn't land on
foreach ($pp in $PROPS) {
  $nm, $pi, $pj = $pp; $pos = TilePos $pi $pj
  $title = NextName ((Get-Culture).TextInfo.ToTitleCase($nm.Replace("_", " ")).Replace(" ", ""))
  W "[node name=`"$title`" parent=`"World`" instance=$(Ext 'PackedScene' "res://scenes/props/$nm.tscn")]"
  W "position = $(V $pos[0] $pos[1])"
  W ""
  $blocked.Add(@($pos[0], $pos[1], 100))
}
foreach ($wl in $WALL_LIGHTS) {
  $wp = TilePos $wl[0] $wl[1]; $dir = if ($wl[2]) { -1 } else { 1 }
  $pos = @(($wp[0] + $dir * $WALL_LIGHT_ARM[0]), ($wp[1] + $WALL_LIGHT_ARM[1]))
  W "[node name=`"$(NextName 'WallLight')`" parent=`"World`" instance=$(Ext 'PackedScene' 'res://scenes/props/tripline.tscn')]"
  W "position = $(V $pos[0] $pos[1])"
  if ($wl[2]) { W "mirrored = true" }
  W ""
  $blocked.Add(@($pos[0], $pos[1], 60)); $blocked.Add(@(($pos[0] + $dir * 90), ($pos[1] + 55), 70))
}
foreach ($fl in $FLOOR_LIGHTS) {
  $wp = TilePos $fl[0] $fl[1]; $dir = if ($fl[2]) { -1 } else { 1 }
  $pos = @(($wp[0] + $dir * $FLOOR_LIGHT_GAP[0]), ($wp[1] + $FLOOR_LIGHT_GAP[1]))
  W "[node name=`"$(NextName 'FloorLight')`" parent=`"World`" instance=$(Ext 'PackedScene' 'res://scenes/props/floorlight.tscn')]"
  W "position = $(V $pos[0] $pos[1])"
  if ($fl[2]) { W "mirrored = true" }
  W ""
  $blocked.Add(@($pos[0], $pos[1], 130)); $blocked.Add(@(($pos[0] + $dir * 60), ($pos[1] + 50), 90))
}
foreach ($hw in $HALF_WALLS) {
  $pos = TilePos $hw[0] $hw[1]
  W "[node name=`"$(NextName 'HalfWall')`" parent=`"World`" instance=$(Ext 'PackedScene' 'res://scenes/props/halfwall.tscn')]"
  W "position = $(V $pos[0] $pos[1])"
  if ($hw[2]) { W "mirrored = true" }
  W ""
  $blocked.Add(@($pos[0], $pos[1], 170))
}
# ---- the whole buildings' stairs and landings: walkable pieces (scripts/walkable.gd)
$climbNo = 0
$upDoors = New-Object System.Collections.Generic.List[object]
foreach ($bn in $UPSTAIRS) {
  $lay = $BUILDING_LAYOUT[$bn]
  $title = (Get-Culture).TextInfo.ToTitleCase($bn.Replace("_", " ")).Replace(" ", "") + "1"
  $pl = $structPlace[$title]; if ($null -eq $pl) { Write-Host "no building $title for stairs"; continue }
  $s = $pl.scale; $H = [double]$lay.height
  $toW = { param($x, $y) $bp = BakedPoint $pl.b $x $y; ,@(($bp[0] + $pl.ox), ($bp[1] + $pl.oy)) }
  $stairs = @((& $toW $lay.bottom[0][0] $lay.bottom[0][1]), (& $toW $lay.bottom[1][0] $lay.bottom[1][1]),
              (& $toW $lay.top[1][0] ($lay.top[1][1] + $H)), (& $toW $lay.top[0][0] ($lay.top[0][1] + $H)))
  $flat = @($lay.landing | ForEach-Object { ,(& $toW $_[0] ($_[1] + $H)) })
  $bm = @((($stairs[0][0] + $stairs[1][0]) / 2), (($stairs[0][1] + $stairs[1][1]) / 2))
  $tm = @((($stairs[2][0] + $stairs[3][0]) / 2), (($stairs[2][1] + $stairs[3][1]) / 2))
  $lo = @(($bm[0] + ($tm[0] - $bm[0]) * 0.08), ($bm[1] + ($tm[1] - $bm[1]) * 0.08))
  $climbNo++
  W "[node name=`"Stairs$climbNo`" type=`"Node2D`" parent=`"World`"]"
  W "script = $(Ext 'Script' 'res://scripts/walkable.gd')"
  W "stairs_outline = $(PolyStr $stairs)"
  W "building_path = NodePath(`"../$title`")"
  W "flat_outline = $(PolyStr $flat)"
  W "low_point = $(V $lo[0] $lo[1])"
  W "high_point = $(V $tm[0] $tm[1])"
  W "height = $(F ($H * $s))"
  if ($lay.open) { W "open_below = true" }
  W ""
  # keep rubbish off the stairs and landing
  foreach ($pt in ($stairs + $flat)) { $blocked.Add(@($pt[0], $pt[1], 60)) }
  $solids.Add($stairs); $solids.Add($flat)
  # the upstairs door
  $dw = & $toW $lay.door[0] ($lay.door[1] + $H)
  $upDoors.Add(@{ base = $dw; normal = @(0, 0); height = $H * $s })
}
foreach ($h in $HENCH) { $p = TilePos $h[0] $h[1]; $blocked.Add(@($p[0], $p[1], 60)) }
$pp0 = TilePos $PLAYER[0] $PLAYER[1]; $blocked.Add(@($pp0[0], $pp0[1], 80))

# ================================================================== 5. rubbish
function InPoly($x, $y, $poly, $pad) {
  $inside = $false; $n = $poly.Count
  for ($a = 0; $a -lt $n; $a++) { $p1 = $poly[$a]; $p2 = $poly[($a + 1) % $n]
    if ((($p1[1] -gt $y) -ne ($p2[1] -gt $y)) -and ($x -lt ($p2[0] - $p1[0]) * ($y - $p1[1]) / ($p2[1] - $p1[1]) + $p1[0])) { $inside = -not $inside } }
  if ($inside) { return $true }
  for ($a = 0; $a -lt $n; $a++) { $p1 = $poly[$a]; $p2 = $poly[($a + 1) % $n]
    $dx = $p2[0] - $p1[0]; $dy = $p2[1] - $p1[1]; $l2 = $dx * $dx + $dy * $dy
    $t = [Math]::Max(0, [Math]::Min(1, (($x - $p1[0]) * $dx + ($y - $p1[1]) * $dy) / [Math]::Max(1e-6, $l2)))
    $qx = $p1[0] + $t * $dx - $x; $qy = ($p1[1] + $t * $dy - $y) * 2
    if ([Math]::Sqrt($qx * $qx + $qy * $qy) -lt $pad) { return $true } }
  return $false
}
$wallSpots = @()      # spots along the buildings' front walls, where rubbish piles up
for ($bi = 0; $bi -lt $BUILDINGS.Count; $bi++) { $L, $B, $R, $T = $solids[$bi]
  for ($a = 0; $a -lt 30; $a++) { $t = $rng.NextDouble()
    $wallSpots += ,@(($B[0] + ($R[0] - $B[0]) * $t + 30 + $rng.NextDouble() * 70), ($B[1] + ($R[1] - $B[1]) * $t + 30 + $rng.NextDouble() * 45))
    $t = $rng.NextDouble()
    $wallSpots += ,@(($B[0] + ($L[0] - $B[0]) * $t - 30 - $rng.NextDouble() * 70), ($B[1] + ($L[1] - $B[1]) * $t + 30 + $rng.NextDouble() * 45)) } }
function FreeSpot($r, $tries, $nearWall) {
  for ($n = 0; $n -lt $tries; $n++) {
    if ($nearWall -and $rng.NextDouble() -lt 0.65) { $sp = $wallSpots[$rng.Next($wallSpots.Count)]; $x = $sp[0] + $rng.NextDouble() * 20 - 10; $y = $sp[1] + $rng.NextDouble() * 10 - 5 }
    else {
      $ti = 1.0 + $rng.NextDouble() * ($MAP - 2.0); $tj = 1.0 + $rng.NextDouble() * ($MAP - 2.0); $p = TilePos $ti $tj; $x = $p[0]; $y = $p[1]
      $ri = [int][Math]::Floor($ti + 0.5)
      if ($ROAD.ContainsKey($ri) -and $rng.NextDouble() -lt 0.8) { continue }   # keep the road mostly clear
    }
    $ok = $true
    foreach ($poly in $solids) { if (InPoly $x $y $poly ($r + 8)) { $ok = $false; break } }
    if (-not $ok) { continue }
    foreach ($c in $blocked) { $dx = $x - $c[0]; $dy = ($y - $c[1]) * 2; if ([Math]::Sqrt($dx * $dx + $dy * $dy) -lt $r + $c[2]) { $ok = $false; break } }
    if ($ok) { return @($x, $y) }
  }
  return $null
}
$trashNo = 0
for ($round = 1; $round -le $SOLID_TRASH_ROUNDS; $round++) { foreach ($tn in $SOLID_TRASH) {
  if ($round -gt 1 -and $rng.NextDouble() -lt 0.4) { continue }
  $src = "$tiles\trash\trash_$tn.png"; $sz = [MapTools]::Size($src)
  $flip = $rng.NextDouble() -lt 0.5
  $b = Bake $src ("trash_" + $tn + $(if ($flip) { "_m" } else { "" })) $TRASH_SCALE 1.0 0 $flip
  $r = $sz[0] * $TRASH_SCALE * 0.4
  $spot = FreeSpot $r 80 $true; if ($null -eq $spot) { continue }
  $blocked.Add(@($spot[0], $spot[1], $r))
  $anchor = BakedPoint $b ($sz[0] / 2.0) ($sz[1] - $sz[1] * 0.22)
  $trashNo++
  W "[node name=`"Rubbish$trashNo`" type=`"StaticBody2D`" parent=`"World`"]"
  W "position = $(V $spot[0] $spot[1])"
  W ""
  W "[node name=`"Sprite`" type=`"Sprite2D`" parent=`"World/Rubbish$trashNo`"]"
  W "texture_filter = 4"
  W "texture = $(TexRes $b.name)"
  W "centered = false"
  W "offset = $(V (-$anchor[0]) (-$anchor[1]))"
  W ""
  $pts = @(); for ($a = 0; $a -lt 8; $a++) { $ang = $a / 8.0 * 2 * [Math]::PI; $pts += ,@(($r * 0.85 * [Math]::Cos($ang)), ($r * 0.42 * [Math]::Sin($ang))) }
  W "[node name=`"Footprint`" type=`"CollisionPolygon2D`" parent=`"World/Rubbish$trashNo`"]"
  W "polygon = $(PolyStr $pts)"
  W ""
} }
$decals = New-Object System.Text.StringBuilder
$decalNo = 0
function Decal($src, $bakeName, $s, $q, $flip, $spot) {
  $b = Bake $src $bakeName $s $q 0 $flip
  $script:decalNo++
  [void]$decals.AppendLine("[node name=`"D$($script:decalNo)`" type=`"Sprite2D`" parent=`"Decals`"]")
  [void]$decals.AppendLine("position = $(V $spot[0] $spot[1])")
  [void]$decals.AppendLine("texture_filter = 4")
  [void]$decals.AppendLine("use_parent_material = true")
  [void]$decals.AppendLine("texture = $(TexRes $b.name)")
  [void]$decals.AppendLine("")
}
$puddleNo = 0
for ($round = 1; $round -le $PUDDLE_ROUNDS; $round++) { foreach ($pn in $PUDDLES) {
  $spot = FreeSpot 60 80 $false; if ($null -eq $spot) { continue }
  $flip = $rng.NextDouble() -lt 0.5
  $puddleNo++; if ($puddleNo % $PUDDLE_SKIP -eq 0) { continue }
  Decal "$tiles\puddles\$pn.png" ("puddle_" + $pn + $(if ($flip) { "_m" } else { "" })) ($FLOOR_S * 0.9) $FLOOR_Q $flip $spot
} }
for ($round = 1; $round -le $FLAT_TRASH_ROUNDS; $round++) { foreach ($tn in $FLAT_TRASH) {
  $spot = FreeSpot 25 60 ($rng.NextDouble() -lt 0.5); if ($null -eq $spot) { continue }
  $flip = $rng.NextDouble() -lt 0.5
  Decal "$tiles\trash\trash_$tn.png" ("trash_" + $tn + $(if ($flip) { "_m" } else { "" })) $TRASH_SCALE 1.0 $flip $spot
} }

# ================================================================== 6. doors and rooms
foreach ($bdr in $BUILDING_DOORS) {
  $pl = $structPlace[$bdr[0]]; if ($null -eq $pl) { Write-Host "no building $($bdr[0]) for a door"; continue }
  $bp = BakedPoint $pl.b ($bdr[1] * $pl.size[0]) ($bdr[2] * $pl.size[1])
  $nx = if ($bdr[3] -eq "left") { -0.45 } else { 0.45 }
  $outDoors.Add(@{ base = @(($bp[0] + $pl.ox), ($bp[1] + $pl.oy)); normal = @($nx, 0.9) })
}
foreach ($u in $upDoors) { $outDoors.Add($u) }     # upstairs doors come after the ground floor ones
$doorText = New-Object System.Text.StringBuilder
$roomText = New-Object System.Text.StringBuilder
[void]$doorText.AppendLine("[node name=`"Doors`" type=`"Node2D`" parent=`".`"]`n")
[void]$roomText.AppendLine("[node name=`"Interiors`" type=`"Node2D`" parent=`".`"]`n")
$doorScript = Ext "Script" "res://scripts/door.gd"
$nRooms = [Math]::Min($outDoors.Count, $ROOMS.Count)
for ($k = 0; $k -lt $nRooms; $k++) {
  $od = $outDoors[$k]; $room = $ROOMS[$k]; $no = $k + 1
  # outside: stand a little way out from the door
  $sx = $od.base[0] + $od.normal[0] * 45; $sy = $od.base[1] + $od.normal[1] * 45
  [void]$doorText.AppendLine("[node name=`"Door$no`" type=`"Node2D`" parent=`"Doors`"]`nposition = $(V $sx $sy)`nscript = $doorScript`ntarget_path = NodePath(`"../../Interiors/Room$no/Door`")`nprompt = `"Enter`"$(if ($od.height) { "`nheight = $(F $od.height)" })`n")
  # the room: far away from the map, on its own dark background
  $rsrc = "$root\art\props\$($room[0]).png"; $rsz = [MapTools]::Size($rsrc)
  $rx = 12000 + $k * 1500; $ry = 1500
  $rw = $rsz[0] * $ROOM_SCALE; $rh = $rsz[1] * $ROOM_SCALE
  Copy-Item $rsrc "$out\$($room[0]).png" -Force; WriteImport "$out\$($room[0]).png"
  $toW = { param($fx, $fy) ,@(($rx + $fx * $rw), ($ry + $fy * $rh)) }
  # walkable floor: the room's floor, kept away from the back walls (where the furniture is)
  $fF = & $toW 0.5 0.935; $fL = & $toW 0.06 0.71; $fR = & $toW 0.94 0.71
  $at = { param($a, $b2) ,@(($fF[0] + $a * ($fL[0] - $fF[0]) + $b2 * ($fR[0] - $fF[0])), ($fF[1] + $a * ($fL[1] - $fF[1]) + $b2 * ($fR[1] - $fF[1]))) }
  $walk = @((& $at 0.06 0.06), (& $at 0.82 0.06), (& $at 0.82 0.82), (& $at 0.06 0.82))
  $ring = PolyStr ($walk + ,$walk[0])
  $ds = & $toW $room[1] $room[2]
  [void]$roomText.AppendLine("[node name=`"Room$no`" type=`"Node2D`" parent=`"Interiors`"]`n")
  [void]$roomText.AppendLine("[node name=`"Backdrop`" type=`"Polygon2D`" parent=`"Interiors/Room$no`"]`nz_index = -12`ncolor = Color(0.03, 0.02, 0.04, 1)`npolygon = PackedVector2Array($(F ($rx - 900)), $(F ($ry - 700)), $(F ($rx + $rw + 900)), $(F ($ry - 700)), $(F ($rx + $rw + 900)), $(F ($ry + $rh + 700)), $(F ($rx - 900)), $(F ($ry + $rh + 700)))`n")
  [void]$roomText.AppendLine("[node name=`"Art`" type=`"Sprite2D`" parent=`"Interiors/Room$no`"]`nz_index = -8`nposition = $(V $rx $ry)`nscale = Vector2($(F $ROOM_SCALE), $(F $ROOM_SCALE))`ntexture_filter = 4`ntexture = $(TexRes $room[0])`ncentered = false`n")
  [void]$roomText.AppendLine("[node name=`"Walls`" type=`"StaticBody2D`" parent=`"Interiors/Room$no`"]`n")
  [void]$roomText.AppendLine("[node name=`"Edge`" type=`"CollisionPolygon2D`" parent=`"Interiors/Room$no/Walls`"]`nbuild_mode = 1`npolygon = $ring`n")
  [void]$roomText.AppendLine("[node name=`"Door`" type=`"Node2D`" parent=`"Interiors/Room$no`"]`nposition = $(V $ds[0] $ds[1])`nscript = $doorScript`ntarget_path = NodePath(`"../../../Doors/Door$no`")`nprompt = `"Leave`"`n")
  if ($k -lt $ROOM_BUFFS.Count -and $ROOM_BUFFS[$k] -ne "") {
    # this room's buff, in the middle of the floor
    $bs = & $at 0.5 0.42
    [void]$roomText.AppendLine("[node name=`"Buff`" parent=`"Interiors/Room$no`" instance=$(Ext 'PackedScene' 'res://scenes/pickups/buff.tscn')]`nposition = $(V $bs[0] $bs[1])`nkind = `"$($ROOM_BUFFS[$k])`"`n")
  }
}
Write-Host "doors: $($outDoors.Count) found, $nRooms connected to rooms"

# ================================================================== write the scene
$edge = 34
$outline = @((TilePos -0.5 -0.5), (TilePos ($MAP - 0.5) -0.5), (TilePos ($MAP - 0.5) ($MAP - 0.5)), (TilePos -0.5 ($MAP - 0.5)))
$inset = @(@($outline[0][0], ($outline[0][1] + $edge)), @(($outline[1][0] - 2 * $edge), $outline[1][1]), @($outline[2][0], ($outline[2][1] - $edge)), @(($outline[3][0] + 2 * $edge), $outline[3][1]))
$sb = New-Object System.Text.StringBuilder
$gameScript = Ext "Script" "res://scripts/game.gd"
$faderScript = Ext "Script" "res://scripts/occlusion_fader.gd"
$glareShader = Ext "Shader" "res://scripts/shaders/soft_glare.gdshader"
$navScript = Ext "Script" "res://scripts/enemy_navigation.gd"
$lightFxScript = Ext "Script" "res://scripts/light_effects.gd"
$hudScript = Ext "Script" "res://scripts/debug_hud.gd"
$healthScript = Ext "Script" "res://scripts/player_hud.gd"
$crossScript = Ext "Script" "res://scripts/crosshair.gd"
$minimapScript = Ext "Script" "res://scripts/minimap.gd"
$playerScene = Ext "PackedScene" "res://scenes/player.tscn"
$henchScene = Ext "PackedScene" "res://scenes/characters/guard_h1.tscn"
$addictScene = Ext "PackedScene" "res://scenes/characters/light_addict.tscn"
$hench2Scene = Ext "PackedScene" "res://scenes/characters/guard_h2.tscn"
$hench3Scene = Ext "PackedScene" "res://scenes/characters/guard_h3.tscn"
$hench4Scene = Ext "PackedScene" "res://scenes/characters/guard_h4.tscn"
$overseerScene = Ext "PackedScene" "res://scenes/characters/overseer.tscn"
$directorScript = Ext "Script" "res://scripts/run/round_director.gd"
[void]$sb.AppendLine("[gd_scene format=3]")
[void]$sb.AppendLine("")
foreach ($x in $ext) { [void]$sb.AppendLine($x) }
[void]$sb.AppendLine("")
[void]$sb.AppendLine("[sub_resource type=`"ShaderMaterial`" id=`"soft_glare`"]`nshader = $glareShader`n")
[void]$sb.AppendLine("[node name=`"Alley`" type=`"Node2D`"]`ny_sort_enabled = true`nscript = $gameScript`n")
[void]$sb.AppendLine("[node name=`"Backdrop`" type=`"Polygon2D`" parent=`".`"]`nz_index = -12`ncolor = Color(0.03, 0.02, 0.04, 1)`npolygon = PackedVector2Array(-5000, -3000, 5000, -3000, 5000, 5500, -5000, 5500)`n")
[void]$sb.AppendLine("[node name=`"Darken`" type=`"CanvasModulate`" parent=`".`"]`ncolor = Color($(F $BRIGHTNESS), $(F $BRIGHTNESS), $(F $BRIGHTNESS), 1)`n")
[void]$sb.AppendLine("[node name=`"Floor`" type=`"Node2D`" parent=`".`"]`nz_index = -10`nmaterial = SubResource(`"soft_glare`")`n")
[void]$sb.Append($floorNodes.ToString())
[void]$sb.AppendLine("[node name=`"Decals`" type=`"Node2D`" parent=`".`"]`nz_index = -9`nmaterial = SubResource(`"soft_glare`")`n")
[void]$sb.Append($decals.ToString())
[void]$sb.AppendLine("[node name=`"World`" type=`"Node2D`" parent=`".`"]`ny_sort_enabled = true`nscript = $faderScript`n")
[void]$sb.Append($world.ToString())
[void]$sb.AppendLine("[node name=`"Player`" parent=`".`" instance=$playerScene]`nposition = $(V $pp0[0] $pp0[1])`n")
# The roguelike places enemies itself, round by round (scripts/run/round_director.gd). Set this
# to $true for the old fixed enemies (testing).
$PLACE_ENEMIES = $false
if ($PLACE_ENEMIES) {
$hn = 0
foreach ($h in $HENCH) { $hn++; $p = TilePos $h[0] $h[1]
  [void]$sb.AppendLine("[node name=`"Henchman$hn`" parent=`".`" instance=$henchScene]`nposition = $(V $p[0] $p[1])`ndisplay_name = `"Henchman $hn`"")
  if ($h[2]) { [void]$sb.AppendLine("wander_running = true") }
  [void]$sb.AppendLine("") }
foreach ($h in $HENCH2) { $hn++; $p = TilePos $h[0] $h[1]
  [void]$sb.AppendLine("[node name=`"Henchman$hn`" parent=`".`" instance=$hench2Scene]`nposition = $(V $p[0] $p[1])`ndisplay_name = `"Henchman $hn`"")
  if ($h[2]) { [void]$sb.AppendLine("wander_running = true") }
  [void]$sb.AppendLine("") }
foreach ($h in $HENCH3) { $hn++; $p = TilePos $h[0] $h[1]
  [void]$sb.AppendLine("[node name=`"Henchman$hn`" parent=`".`" instance=$hench3Scene]`nposition = $(V $p[0] $p[1])`ndisplay_name = `"Henchman $hn`"`n") }
foreach ($h in $HENCH4) { $hn++; $p = TilePos $h[0] $h[1]
  [void]$sb.AppendLine("[node name=`"Henchman$hn`" parent=`".`" instance=$hench4Scene]`nposition = $(V $p[0] $p[1])`ndisplay_name = `"Henchman $hn`"`n") }
$on = 0
foreach ($o in $OVERSEERS) { $on++; $p = TilePos $o[0] $o[1]
  [void]$sb.AppendLine("[node name=`"Overseer$on`" parent=`".`" instance=$overseerScene]`nposition = $(V $p[0] $p[1])`ndisplay_name = `"Overseer`"`n") }
$an = 0
foreach ($la in $LIGHT_ADDICTS) { $an++; $p = TilePos $la[0] $la[1]
  [void]$sb.AppendLine("[node name=`"LightAddict$an`" parent=`".`" instance=$addictScene]`nposition = $(V $p[0] $p[1])`ndisplay_name = `"Light Addict $an`"`n") }
}
$ring = PolyStr ($inset + ,$inset[0])
[void]$sb.AppendLine("[node name=`"Boundary`" type=`"StaticBody2D`" parent=`".`"]`n")
[void]$sb.AppendLine("[node name=`"Edge`" type=`"CollisionPolygon2D`" parent=`"Boundary`"]`nbuild_mode = 1`npolygon = $ring`n")
[void]$sb.AppendLine("[node name=`"EnemyNavigation`" type=`"NavigationRegion2D`" parent=`".`"]`nscript = $navScript`nprops_path = NodePath(`"../World`")`nfloor_outline = $(PolyStr $inset)`n")
[void]$sb.AppendLine("[node name=`"LightEffects`" type=`"Node`" parent=`".`"]`nscript = $lightFxScript`n")
[void]$sb.AppendLine("[node name=`"RoundDirector`" type=`"Node2D`" parent=`".`"]`nscript = $directorScript`n")
[void]$sb.Append($doorText.ToString())
[void]$sb.Append($roomText.ToString())
[void]$sb.AppendLine("[node name=`"HUD`" type=`"CanvasLayer`" parent=`".`"]`n")
[void]$sb.AppendLine("[node name=`"DebugInfo`" type=`"Label`" parent=`"HUD`"]`noffset_left = 24.0`noffset_top = 18.0`noffset_right = 1000.0`noffset_bottom = 90.0`ntheme_override_colors/font_color = Color(1, 0.75, 0.9, 1)`ntheme_override_font_sizes/font_size = 22`nscript = $hudScript`n")
[void]$sb.AppendLine("[node name=`"PlayerHealth`" type=`"Node2D`" parent=`"HUD`"]`nscript = $healthScript`n")
[void]$sb.AppendLine("[node name=`"Minimap`" type=`"Node2D`" parent=`"HUD`"]`nscript = $minimapScript`n")
[void]$sb.AppendLine("[node name=`"Crosshair`" type=`"Node2D`" parent=`"HUD`"]`nscript = $crossScript")
New-Item -ItemType Directory -Force "$root\scenes\levels" | Out-Null
[IO.File]::WriteAllText("$root\scenes\levels\alley.tscn", $sb.ToString().Replace("`r`n", "`n"))
Write-Output ("Alley: {0} floor tiles, {1} strips, {2} buildings, {3} big pieces, {4} barriers, {5} props, {6} solid rubbish, {7} flat rubbish/puddles, {8} baked images" -f $tileNo, $nodeNo["Piece"], $BUILDINGS.Count, $STRUCTURES.Count, $BARRIERS.Count, $PROPS.Count, $trashNo, $decalNo, $baked.Count)
