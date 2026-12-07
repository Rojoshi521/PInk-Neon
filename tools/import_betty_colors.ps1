# Makes the "light betty" (a short bollard light whose head pops up on a spring) in every colour,
# from the "<colour> betty.mp4" videos.
#
# For each colour, one frame with the light fully on is split into:
#   art\props\betty_colors\betty_<colour>.png - the bollard itself (lit by its own colour)
#   art\props\betty_colors\glow_<colour>.png  - the light around it (pool on the ground + glow),
#                                               cut to the same size for every colour
# and scenes\props\betty.tscn is written (uses scripts\lamp_colors.gd, like the other lights).
#
# The videos are a square picture squeezed to 864x1088, so the sprites are drawn 1.26x wider.
#
# Usage: powershell -File tools\import_betty_colors.ps1 -Videos "C:\folder\with\videos"
param(
  [Parameter(Mandatory)] [string] $Videos,
  [double] $OnTime = 1.5,
  [double[]] $Left = @(300, 630), [double[]] $Front = @(437, 745), [double[]] $Right = @(570, 625),  # base corners (video px)
  [double] $PoolRx = 330, [double] $PoolRy = 230,   # size of the light pool kept (video px, around the base centre)
  [double] $Size = 0.3                              # on-screen pixels per video pixel (height)
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$outDir = "$root\art\props\betty_colors"
New-Item -ItemType Directory -Force $outDir | Out-Null
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("bettyframes_" + [Guid]::NewGuid().ToString("N"))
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
foreach ($v in (Get-ChildItem $Videos -Filter "*betty*.mp4")) {
  $name = ($v.BaseName -split ' ')[0].ToLower()
  if ($name -eq "puple") { $name = "purple" }
  $file = Wait-Op ([Windows.Storage.StorageFile]::GetFileFromPathAsync($v.FullName)) ([Windows.Storage.StorageFile])
  $clip = Wait-Op ([Windows.Media.Editing.MediaClip]::CreateFromFileAsync($file)) ([Windows.Media.Editing.MediaClip])
  $comp = New-Object Windows.Media.Editing.MediaComposition
  [System.Collections.Generic.ICollection[Windows.Media.Editing.MediaClip]].GetMethod("Add").Invoke($comp.Clips, @($clip)) | Out-Null
  $props = $clip.GetVideoEncodingProperties(); $dur = $clip.OriginalDuration.TotalSeconds
  $t = [TimeSpan]::FromSeconds([Math]::Min($OnTime, $dur - 0.05))
  $img = Wait-Op ($comp.GetThumbnailAsync($t, [int]$props.Width, [int]$props.Height, [Windows.Media.Editing.VideoFramePrecision]::NearestFrame)) ([Windows.Graphics.Imaging.ImageStream])
  $s = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($img)
  $bmp = [System.Drawing.Bitmap]::FromStream($s)
  $bmp.Save("$tmp\$name.png", [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose(); $s.Dispose()
  # the first frame: the light off, head down (every video starts on the same pink picture)
  $img = Wait-Op ($comp.GetThumbnailAsync([TimeSpan]::FromSeconds(0.05), [int]$props.Width, [int]$props.Height, [Windows.Media.Editing.VideoFramePrecision]::NearestFrame)) ([Windows.Graphics.Imaging.ImageStream])
  $s = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($img)
  $bmp = [System.Drawing.Bitmap]::FromStream($s)
  $bmp.Save("$tmp\off_$name.png", [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose(); $s.Dispose()
  $colours += $name
}

Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Collections.Generic; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class Betty {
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
  // Light = dark background, or strongly coloured (the pool, the glow). The bollard is grey metal.
  // The bollard = the part that isn't light, connected to the seed point (specks in the pool are dropped).
  // Light is saved in two parts: the pool on the ground (glowPath, shrinks/spreads in the game)
  // and the lit head (headPath: the glass and its glow, a column above the base, stays put).
  public static string Split(string inPath, string fixturePath, string glowPath, string headPath, int seedX, int seedY, double cx, double cy, double rx, double ry) {
    int W, H, S; var B = Load(inPath, out W, out H, out S);
    var light = new bool[W*H];
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
      int i = y*S + x*4; int b = B[i], g = B[i+1], r = B[i+2];
      int mx = Math.Max(r, Math.Max(g, b)), mn = Math.Min(r, Math.Min(g, b));
      double sat = mx == 0 ? 0 : (mx - mn) / (double)mx;
      light[y*W+x] = mx <= 28 || (sat >= 0.55 && mx >= 40);
    }
    var keep = new bool[W*H]; var q = new Queue<int>();
    int s0 = seedY*W + seedX;
    if (light[s0]) { // find a metal pixel near the seed
      for (int d = 1; d < 60 && light[s0]; d++) for (int dy = -d; dy <= d; dy++) for (int dx = -d; dx <= d; dx++) {
        int k = (seedY+dy)*W + (seedX+dx); if (!light[k]) { s0 = k; dy = d+1; break; } }
    }
    keep[s0] = true; q.Enqueue(s0);
    while (q.Count > 0) { int k = q.Dequeue(); int x = k % W, y = k / W;
      int[] nb = { k-1, k+1, k-W, k+W };
      foreach (int n in nb) { if (n < 0 || n >= W*H) continue; if ((n == k-1 && x == 0) || (n == k+1 && x == W-1)) continue;
        if (!keep[n] && !light[n]) { keep[n] = true; q.Enqueue(n); } } }
    // fill small holes (lit glass, neon strips inside the bollard)
    var outside = new bool[W*H];
    for (int x = 0; x < W; x++) { q.Enqueue(x); q.Enqueue((H-1)*W + x); }
    for (int y = 0; y < H; y++) { q.Enqueue(y*W); q.Enqueue(y*W + W-1); }
    while (q.Count > 0) { int k = q.Dequeue(); if (outside[k] || keep[k]) continue; outside[k] = true; int x = k % W, y = k / W;
      if (x > 0) q.Enqueue(k-1); if (x < W-1) q.Enqueue(k+1); if (y > 0) q.Enqueue(k-W); if (y < H-1) q.Enqueue(k+W); }
    var F = new byte[W*4*H]; var G = new byte[W*4*H]; var HD = new byte[W*4*H]; double cr = 0, cg = 0, cb = 0;
    // the head column: the glass sits between the top of the picture and the bollard's body
    double headTop = 60, headBottom = cy - ry * 0.75, headHalf = rx * 0.25;
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
      int i = y*S + x*4, o = (y*W+x)*4;
      if (!outside[y*W+x]) { F[o] = B[i]; F[o+1] = B[i+1]; F[o+2] = B[i+2]; F[o+3] = 255; continue; }
      // pool: fades out past an oval around the base centre
      double ex = (x - cx) / rx, ey = (y - cy) / ry, dd = Math.Sqrt(ex*ex + ey*ey);
      double pool = dd < 0.7 ? 1 : dd > 1 ? 0 : (1 - dd) / 0.3; pool = pool * pool * (3 - 2 * pool);
      // head: a soft-edged column above the base
      double hxd = Math.Abs(x - cx) - headHalf, hyd = Math.Max(headTop - y, y - headBottom);
      double head = Math.Min(hxd <= 0 ? 1 : Math.Max(0, 1 - hxd / 45.0), hyd <= 0 ? 1 : Math.Max(0, 1 - hyd / 45.0));
      head = head * head * (3 - 2 * head);
      pool *= 1 - head;
      for (int part = 0; part < 2; part++) {
        double w = part == 0 ? pool : head; var D = part == 0 ? G : HD;
        double b = B[i] * w, g = B[i+1] * w, r = B[i+2] * w;
        double m = Math.Max(r, Math.Max(g, b)); if (m < 6) continue;
        if (part == 0) { cr += r; cg += g; cb += b; }
        D[o] = (byte)Math.Min(255, b / m * 255); D[o+1] = (byte)Math.Min(255, g / m * 255); D[o+2] = (byte)Math.Min(255, r / m * 255);
        D[o+3] = (byte)Math.Min(255, m);
      }
    }
    Save(fixturePath, F, W, H); Save(glowPath, G, W, H); Save(headPath, HD, W, H);
    double top = Math.Max(cr, Math.Max(cg, cb));
    return String.Format(System.Globalization.CultureInfo.InvariantCulture, "{0:0.00},{1:0.00},{2:0.00}", cr/top, cg/top, cb/top);
  }

  static void ToHsv(double r, double g, double b, out double h, out double s, out double v) {
    double mx = Math.Max(r, Math.Max(g, b)), mn = Math.Min(r, Math.Min(g, b)); v = mx; s = mx <= 0 ? 0 : (mx - mn) / mx;
    double d = mx - mn; if (d <= 0) { h = 0; return; }
    if (mx == r) h = 60 * (((g - b) / d) % 6); else if (mx == g) h = 60 * ((b - r) / d + 2); else h = 60 * ((r - g) / d + 4);
    if (h < 0) h += 360;
  }
  static void FromHsv(double h, double s, double v, out double r, out double g, out double b) {
    double c = v * s, x = c * (1 - Math.Abs((h / 60) % 2 - 1)), m = v - c; double r1 = 0, g1 = 0, b1 = 0;
    if (h < 60) { r1 = c; g1 = x; } else if (h < 120) { r1 = x; g1 = c; } else if (h < 180) { g1 = c; b1 = x; }
    else if (h < 240) { g1 = x; b1 = c; } else if (h < 300) { r1 = x; b1 = c; } else { r1 = c; b1 = x; }
    r = r1 + m; g = g1 + m; b = b1 + m;
  }
  // Pink -> the new colour's hue (for the head-down picture, which only exists in pink).
  public static void Recolor(string inPath, string outPath, double tr, double tg, double tb) {
    int W, H, S; var B = Load(inPath, out W, out H, out S);
    double th, ts, tv; ToHsv(tr, tg, tb, out th, out ts, out tv);
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
      int i = y*S + x*4; if (B[i+3] == 0) continue;
      double r = B[i+2] / 255.0, g = B[i+1] / 255.0, b = B[i] / 255.0, h, s, v;
      ToHsv(r, g, b, out h, out s, out v);
      double hd = h < 200 ? h + 360 : h;
      if (hd < 270 || hd > 375 || s < 0.08) continue;
      double inBand = hd < 290 ? (hd - 270) / 20 : hd > 360 ? (375 - hd) / 15 : 1;
      double w = Math.Min(1, (s - 0.08) / 0.25) * inBand;
      double nr, ng, nb; FromHsv(th, Math.Min(1, s * (0.75 + 0.35 * ts)), v, out nr, out ng, out nb);
      double l0 = 0.3*r + 0.59*g + 0.11*b, l1 = 0.3*nr + 0.59*ng + 0.11*nb;
      if (l1 > 0.001) { double k = Math.Min(1.6, Math.Max(0.6, l0 / l1)); k = 1 + (k - 1) * 0.6; nr *= k; ng *= k; nb *= k; }
      r += (nr - r) * w; g += (ng - g) * w; b += (nb - b) * w;
      B[i+2] = (byte)Math.Max(0, Math.Min(255, r * 255)); B[i+1] = (byte)Math.Max(0, Math.Min(255, g * 255)); B[i] = (byte)Math.Max(0, Math.Min(255, b * 255));
    }
    Save(outPath, B, W, H);
  }
}
'@
$B0 = @(($Left[0] + $Right[0] - $Front[0]), ($Left[1] + $Right[1] - $Front[1]))      # back corner
$ctr = @((($Left[0] + $Right[0]) / 2), (($Front[1] + $B0[1]) / 2))                       # base centre
# the head-down bollard (from the first frame), recoloured for each colour below
$offSrc = if (Test-Path "$tmp\off_pink.png") { "$tmp\off_pink.png" } else { "$tmp\off_$($colours[0]).png" }
$null = [Betty]::Split($offSrc, "$tmp\down_pink.png", "$tmp\down_glow.png", "$tmp\down_head.png", [int]$ctr[0], [int]($ctr[1] - 60), $ctr[0], $ctr[1], $PoolRx, $PoolRy)
foreach ($c in $colours) {
  $rgb = [Betty]::Split("$tmp\$c.png", "$outDir\betty_$c.png", "$outDir\glow_$c.png", "$outDir\head_$c.png", [int]$ctr[0], [int]($ctr[1] - 60), $ctr[0], $ctr[1], $PoolRx, $PoolRy)
  $p = $rgb -split ','
  [Betty]::Recolor("$tmp\down_pink.png", "$outDir\betty_down_$c.png", [double]$p[0], [double]$p[1], [double]$p[2])
  [Betty]::Recolor("$tmp\down_head.png", "$outDir\head_down_$c.png", [double]$p[0], [double]$p[1], [double]$p[2])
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
$sx = $Size * 1.26; $sy = $Size
function Fm([double]$v) { [Math]::Round($v, 2).ToString($inv) }
$toScene = { param($p, [double]$k) @((($p[0] - $ctr[0]) * $sx * $k), (($p[1] - $ctr[1]) * $sy * $k)) }
$base = @($Left, $Front, $Right, $B0)
$foot = ($base | ForEach-Object { $q = & $toScene $_ 0.85; "$(Fm $q[0]), $(Fm $q[1])" }) -join ", "
$shadow = ($base | ForEach-Object { $q = & $toScene $_ 1.15; "$(Fm $q[0]), $(Fm $q[1])" }) -join ", "
$first = if ($colours -contains "pink") { "pink" } else { $colours[0] }
$scene = @"
[gd_scene format=3]

[ext_resource type="Script" path="res://scripts/lamp_colors.gd" id="1"]
[ext_resource type="Texture2D" path="res://art/props/betty_colors/betty_$first.png" id="2"]
[ext_resource type="Texture2D" path="res://art/props/betty_colors/glow_$first.png" id="3"]
[ext_resource type="Texture2D" path="res://art/props/betty_colors/head_$first.png" id="4"]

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

[node name="Betty" type="StaticBody2D"]
y_sort_enabled = true
script = ExtResource("1")
art_path = "res://art/props/betty_colors/betty_%s.png"
beam_path = "res://art/props/betty_colors/glow_%s.png"
down_path = "res://art/props/betty_colors/betty_down_%s.png"
head_path = "res://art/props/betty_colors/head_%s.png"
head_down_path = "res://art/props/betty_colors/head_down_%s.png"
beam_strength = 0.45
light_energy = 0.9

[node name="Shadow" type="Polygon2D" parent="."]
color = Color(0, 0, 0, 0.35)
polygon = PackedVector2Array($shadow)

[node name="Light" type="PointLight2D" parent="."]
scale = Vector2(1, 0.6)
color = Color(1, 0.15, 0.6, 1)
energy = 0.9
texture = SubResource("glow_texture")
texture_scale = $(Fm ($PoolRx * 2 * $sx / 256))

[node name="Sprite" type="Sprite2D" parent="."]
texture_filter = 4
scale = Vector2($(Fm $sx), $(Fm $sy))
texture = ExtResource("2")
centered = false
offset = Vector2($(Fm (-$ctr[0])), $(Fm (-$ctr[1])))

[node name="Beam" type="Sprite2D" parent="."]
material = SubResource("add_light")
modulate = Color(1, 1, 1, 0.45)
position = Vector2(0, $(Fm ($PoolRy * $sy)))
scale = Vector2($(Fm $sx), $(Fm $sy))
texture = ExtResource("3")
centered = false
offset = Vector2($(Fm (-$ctr[0])), $(Fm (-$ctr[1] - $PoolRy)))

[node name="HeadGlow" type="Sprite2D" parent="."]
material = SubResource("add_light")
position = Vector2(0, 1)
scale = Vector2($(Fm $sx), $(Fm $sy))
texture = ExtResource("4")
centered = false
offset = Vector2($(Fm (-$ctr[0])), $(Fm (-$ctr[1] - 1 / $sy)))

[node name="Footprint" type="CollisionPolygon2D" parent="."]
polygon = PackedVector2Array($foot)
"@
[IO.File]::WriteAllText("$root\scenes\props\betty.tscn", $scene.Replace("`r`n", "`n"))
Write-Output "scenes\props\betty.tscn written"
