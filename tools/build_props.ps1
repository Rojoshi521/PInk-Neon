# Builds a Godot scene for each terrain piece in art\props\ (cut out first with import_prop.ps1).
#
# Each scene (scenes\props\<name>.tscn) is a StaticBody2D whose origin is the CENTER OF THE
# OBJECT'S BASE ON THE FLOOR (so y-sorting puts characters in front of / behind it correctly):
#   Sprite    - the art, scaled to game size
#   Shadow    - a soft dark patch on the floor under it
#   Footprint - the base on the floor; characters bump into it (physics layer 1)
#   Hitbox    - the object's body as drawn; bullets stop on it with sparks (physics layer 2)
#   Light     - (street lamp only) a pool of colored light on the floor
#
# All points below are pixels in the cut-out PNG.  L/F/R = the left, front (lowest) and right
# corners of the base; the back corner is worked out from those.  Height = how far the body
# rises above the back corner (for the bullet hitbox).
#
# Usage: powershell -File tools\build_props.ps1
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
New-Item -ItemType Directory -Force "$root\scenes\props" | Out-Null
$inv = [Globalization.CultureInfo]::InvariantCulture

$props = @(
  @{ Name="streetlamp"; Title="StreetLamp"; Scale=0.40; L=@(6,1075); F=@(153,1178); R=@(302,1097); Collide=0.55
     Hitbox=@(@(64,1075),@(153,1130),@(244,1075),@(244,960),@(190,900),@(190,40),@(115,40),@(110,900),@(64,960))
     Light=@{ At=@(464,1044); Color="Color(1, 0.14, 0.6, 1)"; Energy=1.1; Size=2.4 }
     # Colour changing (scripts/lamp_colors.gd) + the beam of light from the videos
     # (art/props/lamp_colors/beam_*.png: lightpole.png squeezed to 512x768; the lamp art was
     # cut out of lightpole.png at Crop). SortY: where the beam sorts against characters.
     Script="res://scripts/lamp_colors.gd"
     Beam=@{ Source=@(1254,1254); Video=@(512,768); Crop=@(406,18); SortY=24; Texture="res://art/props/lamp_colors/beam_pink.png" } },
  @{ Name="boxes";          Title="Boxes";         Scale=0.21; L=@(7,905);  F=@(294,1026); R=@(1147,794); Extra=@(590,990); Collide=0.9 },
  @{ Name="dumpster";       Title="Dumpster";      Scale=0.21; L=@(104,950); F=@(362,1090); R=@(990,830); Collide=0.92 },
  @{ Name="electrical_box"; Title="ElectricalBox"; Scale=0.20; L=@(7,1007); F=@(260,1147); R=@(980,904); Collide=0.92 },
  @{ Name="barrier";        Title="Barrier";       Scale=0.18; L=@(6,726);  F=@(242,825);  R=@(1107,461); Collide=0.9 },
  @{ Name="barrel";         Title="Barrel";        Scale=0.12; Round=@{ Center=@(335,925); Rx=320; Ry=150 }; Collide=0.85 }
)

function Fmt([double]$v) { [Math]::Round($v, 1).ToString($inv) }
function PArr($pts) { "PackedVector2Array(" + (($pts | ForEach-Object { (Fmt $_[0]) + ", " + (Fmt $_[1]) }) -join ", ") + ")" }

Add-Type -AssemblyName System.Drawing
foreach ($p in $props) {
  $img = [System.Drawing.Image]::FromFile("$root\art\props\$($p.Name).png"); $texW = $img.Width; $texH = $img.Height; $img.Dispose()
  $s = $p.Scale
  # Base outline (texture pixels) and its center.
  if ($p.Round) {
    $c = $p.Round.Center; $base = @()
    for ($k = 0; $k -lt 12; $k++) { $a = $k / 12.0 * 2 * [Math]::PI; $base += ,@(($c[0] + $p.Round.Rx * [Math]::Cos($a)), ($c[1] + $p.Round.Ry * [Math]::Sin($a))) }
    $center = $c
    $topY = 6
    $hit = @(@(($c[0]-$p.Round.Rx), $c[1]), @($c[0], ($c[1]+$p.Round.Ry)), @(($c[0]+$p.Round.Rx), $c[1]), @(($c[0]+$p.Round.Rx), $topY+60), @($c[0], $topY), @(($c[0]-$p.Round.Rx), $topY+60))
  } else {
    $L = $p.L; $F = $p.F; $R = $p.R
    $B = @(($L[0] + $R[0] - $F[0]), ($L[1] + $R[1] - $F[1]))
    $base = if ($p.Extra) { @($L, $F, $p.Extra, $R, $B) } else { @($L, $F, $R, $B) }
    $center = @((($L[0] + $R[0]) / 2.0), (($F[1] + $B[1]) / 2.0))
    $h = $B[1] - 6
    $hit = if ($p.Hitbox) { $p.Hitbox } else { @($L, $F, $R, @($R[0], ($R[1]-$h)), @($B[0], ($B[1]-$h)), @($L[0], ($L[1]-$h))) }
  }
  # Convert texture pixels -> scene units (origin = base center).
  $toScene = { param($pt, $shrink) @(((($pt[0] - $center[0]) * $shrink) * $s), ((($pt[1] - $center[1]) * $shrink) * $s)) }
  $foot   = $base | ForEach-Object { ,(& $toScene $_ $p.Collide) }
  $shadow = $base | ForEach-Object { ,(& $toScene $_ 1.12) }
  $hitbox = $hit  | ForEach-Object { ,(& $toScene $_ 1.0) }

  $sb = New-Object System.Text.StringBuilder
  $null = $sb.AppendLine("[gd_scene format=3]`n")
  $null = $sb.AppendLine("[ext_resource type=`"Texture2D`" path=`"res://art/props/$($p.Name).png`" id=`"1`"]`n")
  if ($p.Script) { $null = $sb.AppendLine("[ext_resource type=`"Script`" path=`"$($p.Script)`" id=`"2`"]`n") }
  if ($p.Beam) {
    $null = $sb.AppendLine("[ext_resource type=`"Texture2D`" path=`"$($p.Beam.Texture)`" id=`"3`"]`n")
    $null = $sb.AppendLine("[sub_resource type=`"CanvasItemMaterial`" id=`"add_light`"]")
    $null = $sb.AppendLine("blend_mode = 1`n")
  }
  if ($p.Light) {
    $null = $sb.AppendLine("[sub_resource type=`"Gradient`" id=`"glow_gradient`"]")
    $null = $sb.AppendLine("offsets = PackedFloat32Array(0, 0.35, 1)")
    $null = $sb.AppendLine("colors = PackedColorArray(1, 1, 1, 1, 1, 1, 1, 0.45, 1, 1, 1, 0)`n")
    $null = $sb.AppendLine("[sub_resource type=`"GradientTexture2D`" id=`"glow_texture`"]")
    $null = $sb.AppendLine("gradient = SubResource(`"glow_gradient`")")
    $null = $sb.AppendLine("width = 256`nheight = 256`nfill = 1`nfill_from = Vector2(0.5, 0.5)`nfill_to = Vector2(1, 0.5)`n")
  }
  $null = $sb.AppendLine("[node name=`"$($p.Title)`" type=`"StaticBody2D`"]")
  if ($p.Beam) { $null = $sb.AppendLine("y_sort_enabled = true") }
  if ($p.Script) { $null = $sb.AppendLine("script = ExtResource(`"2`")") }
  $null = $sb.AppendLine("")
  $null = $sb.AppendLine("[node name=`"Shadow`" type=`"Polygon2D`" parent=`".`"]")
  $null = $sb.AppendLine("color = Color(0, 0, 0, 0.35)")
  $null = $sb.AppendLine("polygon = $(PArr $shadow)`n")
  if ($p.Light) {
    $lp = & $toScene $p.Light.At 1.0
    $null = $sb.AppendLine("[node name=`"Light`" type=`"PointLight2D`" parent=`".`"]")
    $null = $sb.AppendLine("position = Vector2($(Fmt $lp[0]), $(Fmt $lp[1]))")
    $null = $sb.AppendLine("scale = Vector2(1, 0.55)")
    $null = $sb.AppendLine("color = $($p.Light.Color)")
    $null = $sb.AppendLine("energy = $($p.Light.Energy.ToString($inv))")
    $null = $sb.AppendLine("texture = SubResource(`"glow_texture`")")
    $null = $sb.AppendLine("texture_scale = $($p.Light.Size.ToString($inv))`n")
  }
  $null = $sb.AppendLine("[node name=`"Sprite`" type=`"Sprite2D`" parent=`".`"]")
  $null = $sb.AppendLine("texture_filter = 4")
  $null = $sb.AppendLine("scale = Vector2($($s.ToString($inv)), $($s.ToString($inv)))")
  $null = $sb.AppendLine("texture = ExtResource(`"1`")")
  $null = $sb.AppendLine("centered = false")
  $null = $sb.AppendLine("offset = Vector2($(Fmt (-$center[0])), $(Fmt (-$center[1])))`n")
  if ($p.Beam) {
    # Beam texture pixel (0,0) = source picture (0,0) = lamp-art pixel (-Crop).
    $bm = $p.Beam
    $bsx = $s * $bm.Source[0] / $bm.Video[0]; $bsy = $s * $bm.Source[1] / $bm.Video[1]
    $topLeft = & $toScene @((-$bm.Crop[0]), (-$bm.Crop[1])) 1.0
    $null = $sb.AppendLine("[node name=`"Beam`" type=`"Sprite2D`" parent=`".`"]")
    $null = $sb.AppendLine("material = SubResource(`"add_light`")")
    $null = $sb.AppendLine("modulate = Color(1, 1, 1, 0.55)")
    $null = $sb.AppendLine("position = Vector2(0, $(Fmt $bm.SortY))")
    $null = $sb.AppendLine("scale = Vector2($($bsx.ToString($inv)), $($bsy.ToString($inv)))")
    $null = $sb.AppendLine("texture = ExtResource(`"3`")")
    $null = $sb.AppendLine("centered = false")
    $null = $sb.AppendLine("offset = Vector2($(Fmt ($topLeft[0] / $bsx)), $(Fmt (($topLeft[1] - $bm.SortY) / $bsy)))`n")
  }
  $null = $sb.AppendLine("[node name=`"Footprint`" type=`"CollisionPolygon2D`" parent=`".`"]")
  $null = $sb.AppendLine("polygon = $(PArr $foot)`n")
  $null = $sb.AppendLine("[node name=`"Hitbox`" type=`"Area2D`" parent=`".`"]")
  $null = $sb.AppendLine("collision_layer = 2`ncollision_mask = 0`nmonitoring = false`n")
  $null = $sb.AppendLine("[node name=`"Shape`" type=`"CollisionPolygon2D`" parent=`"Hitbox`"]")
  $null = $sb.AppendLine("polygon = $(PArr $hitbox)")
  [IO.File]::WriteAllText("$root\scenes\props\$($p.Name).tscn", $sb.ToString().Replace("`r`n", "`n"))

  # Import settings: smooth scaling with mipmaps, like the characters.
  $imp = "$root\art\props\$($p.Name).png.import"
  if (-not (Test-Path $imp)) {
    [IO.File]::WriteAllText($imp, "[remap]`n`nimporter=`"texture`"`ntype=`"CompressedTexture2D`"`n`n[params]`n`ncompress/mode=0`nmipmaps/generate=true`nprocess/fix_alpha_border=true`n")
  }
  Write-Output ("{0}: {1}x{2} px on screen" -f $p.Name, [int]($texW * $s), [int]($texH * $s))
}
