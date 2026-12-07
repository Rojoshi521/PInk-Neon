# Makes the neon half wall (a low freestanding barrier: two pillars, a pipe rail on top and a neon
# tube along its front; it lights an oval of ground around it) in every colour, from the
# "<colour> wall.mp4" videos.
#
# The wall's outline is traced by hand (-Outline, video pixels). For each colour, frames with the
# light fully on are averaged and split:
#   art\props\half_wall_colors\halfwall_<colour>.png - inside the outline: the wall (lit by its colour)
#   art\props\half_wall_colors\glow_<colour>.png     - outside it: the light on the ground
# Between the rail and the wall's body (GapX0..GapX1, above the GapLine) only metal counts as
# wall: the background and the glow seen through the gaps don't.
# Writes scenes\props\halfwall.tscn (uses scripts\lamp_colors.gd, like the other lights).
#
# Usage: powershell -File tools\import_half_wall_colors.ps1 -Videos "C:\folder\with\videos"
param(
  [Parameter(Mandatory)] [string] $Videos,
  [string] $OnTimes = "1.0,1.4,1.8,2.2",
  [double[]] $Outline = @(66,650, 101,636, 101,515, 125,503, 133,499, 133,462, 150,428, 190,414, 700,148, 722,146, 760,168, 760,204, 790,216,
                          792,352, 822,360, 820,374, 748,413, 705,393, 240,656, 160,713, 66,662),
  [double[]] $Left = @(66, 652), [double[]] $Front = @(160, 712), [double[]] $Right = @(822, 362),   # base corners
  [double] $GapX0 = 150, [double] $GapX1 = 718,
  [double[]] $GapLine = @(170, 497, 717, 250),   # the top of the wall's body (two points)
  [double] $Size = 0.38,
  [double] $Squash = 0.92
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$outDir = "$root\art\props\half_wall_colors"
New-Item -ItemType Directory -Force $outDir | Out-Null
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("wallframes_" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force $tmp | Out-Null
$inv = [Globalization.CultureInfo]::InvariantCulture

Add-Type -AssemblyName System.Runtime.WindowsRuntime
Add-Type -AssemblyName System.Drawing
$null = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
$null = [Windows.Media.Editing.MediaComposition, Windows.Media.Editing, ContentType = WindowsRuntime]
$null = [Windows.Media.Editing.MediaClip, Windows.Media.Editing, ContentType = WindowsRuntime]
$null = [Windows.Graphics.Imaging.ImageStream, Windows.Graphics, ContentType = WindowsRuntime]
$asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
  $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
function Wait-Op($op, [Type]$t) { $task = $asTask.MakeGenericMethod($t).Invoke($null, @($op)); $task.Wait() | Out-Null; $task.Result }
$colours = @()
foreach ($v in (Get-ChildItem $Videos -Filter "* wall.mp4")) {
  $name = ($v.BaseName -split ' ')[0].ToLower()
  if ($name -eq "puple") { $name = "purple" }
  $file = Wait-Op ([Windows.Storage.StorageFile]::GetFileFromPathAsync($v.FullName)) ([Windows.Storage.StorageFile])
  $clip = Wait-Op ([Windows.Media.Editing.MediaClip]::CreateFromFileAsync($file)) ([Windows.Media.Editing.MediaClip])
  $comp = New-Object Windows.Media.Editing.MediaComposition
  [System.Collections.Generic.ICollection[Windows.Media.Editing.MediaClip]].GetMethod("Add").Invoke($comp.Clips, @($clip)) | Out-Null
  $props = $clip.GetVideoEncodingProperties(); $dur = $clip.OriginalDuration.TotalSeconds; $k = 0
  foreach ($ts in ($OnTimes -split ',')) {
    $t = [TimeSpan]::FromSeconds([Math]::Min([double]$ts, $dur - 0.05))
    $img = Wait-Op ($comp.GetThumbnailAsync($t, [int]$props.Width, [int]$props.Height, [Windows.Media.Editing.VideoFramePrecision]::NearestFrame)) ([Windows.Graphics.Imaging.ImageStream])
    $s = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($img)
    $bmp = [System.Drawing.Bitmap]::FromStream($s)
    $bmp.Save("$tmp\${name}_$k.png", [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose(); $s.Dispose(); $k++
  }
  $colours += $name
}

Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Drawing2D; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class HalfWall {
  static byte[] Load(string path, out int W, out int H, out int S) {
    var src = new Bitmap(path); W = src.Width; H = src.Height;
    var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb);
    using (var g = Graphics.FromImage(bmp)) g.DrawImage(src, 0, 0, W, H);
    src.Dispose();
    var d = bmp.LockBits(new Rectangle(0,0,W,H), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
    S = d.Stride; var B = new byte[S*H]; Marshal.Copy(d.Scan0, B, 0, B.Length); bmp.UnlockBits(d); bmp.Dispose();
    return B;
  }
  static void Save(string path, byte[] B, int W, int H) {
    var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb);
    var d = bmp.LockBits(new Rectangle(0,0,W,H), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
    Marshal.Copy(B, 0, d.Scan0, Math.Min(B.Length, d.Stride*H)); bmp.UnlockBits(d);
    bmp.Save(path, ImageFormat.Png); bmp.Dispose();
  }
  public static string Split(string[] frames, double[] outline, double gx0, double gx1, double[] gl, string fixturePath, string glowPath) {
    int W, H, S; Load(frames[0], out W, out H, out S);
    var sum = new double[W*H*3];
    foreach (var f in frames) { int w, h, s; var B = Load(f, out w, out h, out s);
      for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) for (int c = 0; c < 3; c++) sum[(y*W+x)*3+c] += B[y*s+x*4+c] / (double)frames.Length; }
    var mask = new Bitmap(W, H, PixelFormat.Format32bppArgb);
    using (var g = Graphics.FromImage(mask)) {
      g.Clear(Color.Black); g.SmoothingMode = SmoothingMode.AntiAlias;
      var pts = new PointF[outline.Length / 2];
      for (int i = 0; i < pts.Length; i++) pts[i] = new PointF((float)outline[2*i], (float)outline[2*i+1]);
      g.FillPolygon(Brushes.White, pts);
    }
    var md = mask.LockBits(new Rectangle(0,0,W,H), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
    int ms = md.Stride; var M = new byte[ms*H]; Marshal.Copy(md.Scan0, M, 0, M.Length); mask.UnlockBits(md); mask.Dispose();
    var F = new byte[W*4*H]; var G = new byte[W*4*H]; double cr = 0, cg = 0, cb = 0;
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
      int k = (y*W+x)*3, o = (y*W+x)*4; double a = M[y*ms+x*4] / 255.0;
      double b = sum[k], g = sum[k+1], r = sum[k+2];
      if (a > 0 && x > gx0 && x < gx1) {
        // between the rail and the body: only metal (not dark background, not coloured light)
        double lineY = gl[1] + (gl[3] - gl[1]) * (x - gl[0]) / (gl[2] - gl[0]);
        if (y < lineY - 2) {
          double mx = Math.Max(r, Math.Max(g, b)), mn = Math.Min(r, Math.Min(g, b));
          double sat = mx <= 0 ? 0 : (mx - mn) / mx;
          if (mx < 34 || (sat >= 0.55 && mx >= 40)) a = 0;
        }
      }
      if (a > 0) { F[o] = (byte)b; F[o+1] = (byte)g; F[o+2] = (byte)r; F[o+3] = (byte)(a*255); }
      double ex = Math.Min(Math.Min(x, W-1-x), Math.Min(y, H-1-y)) / 40.0; ex = ex >= 1 ? 1 : ex * ex * (3 - 2 * ex);
      double l = (1 - a) * ex; b *= l; g *= l; r *= l;
      double m = Math.Max(r, Math.Max(g, b)) - 6; if (m < 1) continue;
      double s2 = m / Math.Max(r, Math.Max(g, b)); b *= s2; g *= s2; r *= s2;
      cr += r; cg += g; cb += b;
      G[o] = (byte)Math.Min(255, b / m * 255); G[o+1] = (byte)Math.Min(255, g / m * 255); G[o+2] = (byte)Math.Min(255, r / m * 255);
      G[o+3] = (byte)Math.Min(255, m);
    }
    Save(fixturePath, F, W, H); Save(glowPath, G, W, H);
    double top = Math.Max(cr, Math.Max(cg, cb));
    return String.Format(System.Globalization.CultureInfo.InvariantCulture, "{0:0.00},{1:0.00},{2:0.00}", cr/top, cg/top, cb/top);
  }
}
'@
$n = ($OnTimes -split ',').Count
foreach ($c in $colours) {
  $frames = @(0..($n - 1) | ForEach-Object { "$tmp\${c}_$_.png" })
  $rgb = [HalfWall]::Split($frames, $Outline, $GapX0, $GapX1, $GapLine, "$outDir\halfwall_$c.png", "$outDir\glow_$c.png")
  Write-Output "${c}: light colour $rgb"
}
Remove-Item -Recurse -Force $tmp
foreach ($f in (Get-ChildItem $outDir -Filter *.png)) {
  $imp = "$($f.FullName).import"
  if (-not (Test-Path $imp)) {
    [IO.File]::WriteAllText($imp, "[remap]`n`nimporter=`"texture`"`ntype=`"CompressedTexture2D`"`n`n[params]`n`ncompress/mode=0`nmipmaps/generate=true`nprocess/fix_alpha_border=true`n")
  }
}

# --- the scene ---
$sx = $Size; $sy = $Size * $Squash
function Fm([double]$v) { [Math]::Round($v, 2).ToString($inv) }
$back = @(($Left[0] + $Right[0] - $Front[0]), ($Left[1] + $Right[1] - $Front[1]))
$ctr = @((($Left[0] + $Right[0]) / 2), (($Front[1] + $back[1]) / 2))
$toScene = { param($p, [double]$k) @((($p[0] - $ctr[0]) * $sx * $k), (($p[1] - $ctr[1]) * $sy * $k)) }
$base = @($Left, $Front, $Right, $back)
$foot = ($base | ForEach-Object { $q = & $toScene $_ 1.0; "$(Fm $q[0]), $(Fm $q[1])" }) -join ", "
$shadow = ($base | ForEach-Object { $q = & $toScene $_ 1.08; "$(Fm $q[0]), $(Fm $q[1])" }) -join ", "
# light on the ground: an oval around the wall, along it
$along = @(($Right[0] - $Front[0]), ($Right[1] - $Front[1]))
$len = [Math]::Sqrt([Math]::Pow($along[0] * $sx, 2) + [Math]::Pow($along[1] * $sy, 2))
$ang = [Math]::Atan2($along[1] * $sy, $along[0] * $sx)
$first = if ($colours -contains "pink") { "pink" } else { $colours[0] }
# drawn as slices, each sorting at the floor line under it (the wall is long)
$slices = New-Object System.Text.StringBuilder
$x0s = 60; $x1s = 830; $nS = 8; $wS = ($x1s - $x0s) / $nS
$img = [System.Drawing.Image]::FromFile("$outDir\halfwall_$first.png"); $imgH = $img.Height; $img.Dispose()
for ($k = 0; $k -lt $nS; $k++) {
  $a = $x0s + $k * $wS; $mid = $a + $wS / 2
  $mx = [Math]::Min([Math]::Max($mid, $Left[0]), $Right[0])
  $by = if ($mx -le $Front[0]) { $Left[1] + ($Front[1] - $Left[1]) * ($mx - $Left[0]) / ($Front[0] - $Left[0]) } else { $Front[1] + ($Right[1] - $Front[1]) * ($mx - $Front[0]) / ($Right[0] - $Front[0]) }
  $nm = if ($k -eq 0) { "Sprite" } else { "Sprite$($k + 1)" }
  [void]$slices.AppendLine("[node name=`"$nm`" type=`"Sprite2D`" parent=`".`"]")
  [void]$slices.AppendLine("texture_filter = 4")
  [void]$slices.AppendLine("position = Vector2($(Fm (($a - $ctr[0]) * $sx)), $(Fm (($by - $ctr[1]) * $sy)))")
  [void]$slices.AppendLine("scale = Vector2($(Fm $sx), $(Fm $sy))")
  [void]$slices.AppendLine("texture = ExtResource(`"2`")")
  [void]$slices.AppendLine("centered = false")
  [void]$slices.AppendLine("offset = Vector2(0, $(Fm (-$by)))")
  [void]$slices.AppendLine("region_enabled = true")
  [void]$slices.AppendLine("region_rect = Rect2($(Fm $a), 0, $(Fm $wS), $imgH)")
  [void]$slices.AppendLine("")
}
$scene = @"
[gd_scene format=3]

[ext_resource type="Script" path="res://scripts/lamp_colors.gd" id="1"]
[ext_resource type="Texture2D" path="res://art/props/half_wall_colors/halfwall_$first.png" id="2"]
[ext_resource type="Texture2D" path="res://art/props/half_wall_colors/glow_$first.png" id="3"]

[sub_resource type="CanvasItemMaterial" id="add_light"]
blend_mode = 1

[sub_resource type="Gradient" id="glow_gradient"]
offsets = PackedFloat32Array(0, 0.4, 1)
colors = PackedColorArray(1, 1, 1, 1, 1, 1, 1, 0.4, 1, 1, 1, 0)

[sub_resource type="GradientTexture2D" id="glow_texture"]
gradient = SubResource("glow_gradient")
width = 256
height = 256
fill = 1
fill_from = Vector2(0.5, 0.5)
fill_to = Vector2(1, 0.5)

[node name="HalfWall" type="StaticBody2D"]
y_sort_enabled = true
script = ExtResource("1")
art_path = "res://art/props/half_wall_colors/halfwall_%s.png"
beam_path = "res://art/props/half_wall_colors/glow_%s.png"
beam_strength = 0.45
light_energy = 0.8

[node name="Shadow" type="Polygon2D" parent="."]
z_index = -1
color = Color(0, 0, 0, 0.35)
polygon = PackedVector2Array($shadow)

[node name="Light" type="PointLight2D" parent="."]
rotation = $(Fm $ang)
scale = Vector2($(Fm ($len * 1.5 / 256)), $(Fm (220 / 256.0)))
color = Color(1, 0.15, 0.6, 1)
energy = 0.8
texture = SubResource("glow_texture")

[node name="Beam" type="Sprite2D" parent="."]
z_index = -1
material = SubResource("add_light")
modulate = Color(1, 1, 1, 0.45)
scale = Vector2($(Fm $sx), $(Fm $sy))
texture = ExtResource("3")
centered = false
offset = Vector2($(Fm (-$ctr[0])), $(Fm (-$ctr[1])))

$($slices.ToString())[node name="Footprint" type="CollisionPolygon2D" parent="."]
polygon = PackedVector2Array($foot)
"@
[IO.File]::WriteAllText("$root\scenes\props\halfwall.tscn", $scene.Replace("`r`n", "`n"))
$lenTiles = [Math]::Round($len / 143.1, 2)
Write-Output "scenes\props\halfwall.tscn written; the wall is about $lenTiles tiles long"
