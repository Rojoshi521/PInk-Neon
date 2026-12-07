# Builds a playable level scene from a background picture + level data file.
#
# Usage: powershell -File tools\build_level.ps1 -Data tools\levels\transit_yard.ps1
# Makes: scenes\levels\<name>.tscn
#
# The scene has: the background (enlarged), invisible walls around the walkable area,
# cut-out pieces of the picture that the player can walk behind, the player, and the HUD.
param([Parameter(Mandatory)][string]$Data)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
. (Resolve-Path $Data)
$S = [double]$Level.Scale
$inv = [System.Globalization.CultureInfo]::InvariantCulture
function N($v) { ([double]$v).ToString("0.###", $inv) }
function Vec($pts, [double]$k = 1.0, [double]$ox = 0, [double]$oy = 0) {
  "PackedVector2Array(" + (($pts | ForEach-Object { "$(N (($_[0] - $ox) * $k)), $(N (($_[1] - $oy) * $k))" }) -join ", ") + ")"
}

Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Image]::FromFile((Join-Path $root $Level.ImagePath))
$W = $img.Width; $H = $img.Height; $img.Dispose()

$L = New-Object System.Collections.Generic.List[string]
$L.Add('[gd_scene format=3]')
$L.Add('')
$L.Add("[ext_resource type=`"Texture2D`" path=`"$($Level.Image)`" id=`"bg`"]")
$L.Add('[ext_resource type="Script" path="res://scripts/game.gd" id="game"]')
$L.Add('[ext_resource type="PackedScene" path="res://scenes/player.tscn" id="player"]')
$L.Add('[ext_resource type="Script" path="res://scripts/debug_hud.gd" id="hud"]')
$L.Add('[ext_resource type="Script" path="res://scripts/crosshair.gd" id="crosshair"]')
$L.Add('')
$L.Add("[node name=`"$($Level.Name)`" type=`"Node2D`"]")
$L.Add('y_sort_enabled = true')
$L.Add('script = ExtResource("game")')
$L.Add("level_size = Vector2($(N ($W * $S)), $(N ($H * $S)))")
$L.Add('')
$L.Add('[node name="Background" type="Sprite2D" parent="."]')
$L.Add('z_index = -10')
$L.Add('texture_filter = 2')
$L.Add("scale = Vector2($(N $S), $(N $S))")
$L.Add('texture = ExtResource("bg")')
$L.Add('centered = false')
$L.Add('')
# Walls: the walkable outline as solid edges (layer 1 = blocks walking, layer 2 = stops bullets).
$L.Add('[node name="Walls" type="StaticBody2D" parent="."]')
$L.Add('collision_layer = 3')
$L.Add('collision_mask = 0')
$L.Add('')
$L.Add('[node name="WalkableEdge" type="CollisionPolygon2D" parent="Walls"]')
$L.Add('build_mode = 1')
$L.Add("polygon = $(Vec $Level.Walkable $S)")
$i = 0
foreach ($ob in $Level.Obstacles) {
  $i++
  $L.Add('')
  $L.Add("[node name=`"Obstacle$i`" type=`"CollisionPolygon2D`" parent=`"Walls`"]")
  $L.Add("polygon = $(Vec $ob $S)")
}
# Occluders: pieces of the picture re-drawn on top of the player when he's behind them.
foreach ($oc in $Level.Occluders) {
  $cx = ($oc.Points | ForEach-Object { $_[0] } | Measure-Object -Average).Average
  $L.Add('')
  $L.Add("[node name=`"$($oc.Name)`" type=`"Polygon2D`" parent=`".`"]")
  $L.Add('texture_filter = 2')
  $L.Add("position = Vector2($(N ($cx * $S)), $(N ($oc.Base * $S)))")
  $L.Add("scale = Vector2($(N $S), $(N $S))")
  $L.Add('texture = ExtResource("bg")')
  $L.Add("polygon = $(Vec $oc.Points 1 $cx $oc.Base)")
  $L.Add("uv = $(Vec $oc.Points)")
}
foreach ($fg in $Level.Foreground) {
  $L.Add('')
  $L.Add("[node name=`"$($fg.Name)`" type=`"Polygon2D`" parent=`".`"]")
  $L.Add('z_index = 5')
  $L.Add('texture_filter = 2')
  $L.Add("scale = Vector2($(N $S), $(N $S))")
  $L.Add('texture = ExtResource("bg")')
  $L.Add("polygon = $(Vec $fg.Points)")
  $L.Add("uv = $(Vec $fg.Points)")
}
$L.Add('')
$L.Add('[node name="Player" parent="." instance=ExtResource("player")]')
$L.Add("position = Vector2($(N ($Level.PlayerStart[0] * $S)), $(N ($Level.PlayerStart[1] * $S)))")
$L.Add('')
$L.Add('[node name="HUD" type="CanvasLayer" parent="."]')
$L.Add('')
$L.Add('[node name="DebugInfo" type="Label" parent="HUD"]')
$L.Add('offset_left = 24.0')
$L.Add('offset_top = 18.0')
$L.Add('offset_right = 1400.0')
$L.Add('offset_bottom = 90.0')
$L.Add('theme_override_colors/font_color = Color(1, 0.75, 0.9, 1)')
$L.Add('theme_override_font_sizes/font_size = 22')
$L.Add('script = ExtResource("hud")')
$L.Add('')
$L.Add('[node name="Crosshair" type="Node2D" parent="HUD"]')
$L.Add('script = ExtResource("crosshair")')

$out = Join-Path $root "scenes\levels\$($Level.Name).tscn"
New-Item -ItemType Directory -Force (Split-Path $out) | Out-Null
[System.IO.File]::WriteAllText($out, ($L -join "`n") + "`n")
Write-Output "Wrote $out ($($Level.Occluders.Count) walk-behind pieces, $($Level.Foreground.Count) foreground pieces, $($Level.Obstacles.Count) obstacles)"
