# Makes the wall-mounted "tripline" light (a neon pole on a wall bracket that throws a line of
# light across the floor) in every colour, from the "<colour> tripline.mp4" videos.
#
# Every video starts on the same pink picture and then lights up in its own colour, so:
#   art\props\tripline_colors\tripline_<colour>.png - the fixture (cut from the first frame, the
#                                                      light line on the floor removed), neon recoloured
#   art\props\tripline_colors\beam_<colour>.png     - just the light: frames with the light on, minus
#                                                      the first frame with its floor line blacked out
# and writes scenes\props\tripline.tscn (uses scripts\lamp_colors.gd, like the street lamp).
#
# The videos are a square picture stretched to 512x768, so the sprites are drawn 1.5x wider than tall.
#
# Usage: powershell -File tools\import_tripline_colors.ps1 -Videos "C:\folder\with\videos"
param(
  [Parameter(Mandatory)] [string] $Videos,
  [double] $OffTime = 0.05,
  [string] $OnTimes = "1.2,1.5,1.8",
  [int] $CutY = 487,            # video row where the pole ends and the floor line starts
  [double[]] $Base = @(236, 488),  # pole bottom (video px): the scene's origin
  [double[]] $Wall = @(121, 402),  # floor point under the wall plate (video px): where the wall is
  [double] $Size = 0.6,         # on-screen pixels per video pixel (height); width is 1.5x this
  [double[]] $LineStart = @(236, 500), [double[]] $LineEnd = @(410, 662),  # the light line on the floor in the video
  [double] $Stretch = 2.2       # how much longer than in the video the line is drawn
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$outDir = "$root\art\props\tripline_colors"
New-Item -ItemType Directory -Force $outDir | Out-Null
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("tripframes_" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force $tmp | Out-Null
$inv = [Globalization.CultureInfo]::InvariantCulture

# --- 1. frames ---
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
foreach ($v in (Get-ChildItem $Videos -Filter "*tripline*.mp4")) {
  $name = ($v.BaseName -split ' ')[0].ToLower()
  if ($name -eq "puple") { $name = "purple" }
  $file = Wait-Op ([Windows.Storage.StorageFile]::GetFileFromPathAsync($v.FullName)) ([Windows.Storage.StorageFile])
  $clip = Wait-Op ([Windows.Media.Editing.MediaClip]::CreateFromFileAsync($file)) ([Windows.Media.Editing.MediaClip])
  $comp = New-Object Windows.Media.Editing.MediaComposition
  [System.Collections.Generic.ICollection[Windows.Media.Editing.MediaClip]].GetMethod("Add").Invoke($comp.Clips, @($clip)) | Out-Null
  $props = $clip.GetVideoEncodingProperties(); $dur = $clip.OriginalDuration.TotalSeconds; $k = 0
  foreach ($ts in (@($OffTime) + ($OnTimes -split ','))) {
    $t = [TimeSpan]::FromSeconds([Math]::Min([double]$ts, $dur - 0.05))
    $img = Wait-Op ($comp.GetThumbnailAsync($t, [int]$props.Width, [int]$props.Height, [Windows.Media.Editing.VideoFramePrecision]::NearestFrame)) ([Windows.Graphics.Imaging.ImageStream])
    $s = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($img)
    $bmp = [System.Drawing.Bitmap]::FromStream($s)
    $bmp.Save("$tmp\${name}_$k.png", [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose(); $s.Dispose(); $k++
  }
  $colours += $name
}

# --- 2. fixture + beams ---
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Collections.Generic; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class Tripline {
  public static byte[] Load(string path, out int W, out int H, out int S) {
    var src = new Bitmap(path); W = src.Width; H = src.Height;
    var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb);
    using (var g = Graphics.FromImage(bmp)) g.DrawImage(src, 0, 0, W, H);
    src.Dispose();
    var d = bmp.LockBits(new Rectangle(0,0,W,H), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
    S = d.Stride; var B = new byte[S*H]; Marshal.Copy(d.Scan0, B, 0, B.Length); bmp.UnlockBits(d); bmp.Dispose();
    return B;
  }
  public static void Save(string path, byte[] B, int W, int H) {
    var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb);
    var d = bmp.LockBits(new Rectangle(0,0,W,H), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
    Marshal.Copy(B, 0, d.Scan0, Math.Min(B.Length, d.Stride*H)); bmp.UnlockBits(d);
    bmp.Save(path, ImageFormat.Png); bmp.Dispose();
  }
  static double Below(int y, int cutY) { return y <= cutY - 4 ? 1 : y >= cutY + 4 ? 0 : (cutY + 4 - y) / 8.0; }

  // The fixture from the first frame: black background flooded from the border (dim coloured
  // glow becomes see-through light), floor line below cutY removed.
  public static void Fixture(string offPath, string outPath, int cutY) {
    int W, H, S; var B = Load(offPath, out W, out H, out S);
    int black = 22, glow = 170;
    Func<int,int,bool> passable = (x,y) => {
      int i=y*S+x*4; int b=B[i], gg=B[i+1], r=B[i+2]; int m = Math.Max(r, Math.Max(gg, b));
      if (m <= black) return true;
      if (m <= glow && (Math.Max(r,b) - gg) > 18 + m / 6) return true;
      return y > cutY;
    };
    var bg = new bool[W*H]; var q = new Queue<int>();
    Action<int,int> push = (x,y) => { int k=y*W+x; if (!bg[k] && passable(x,y)) { bg[k]=true; q.Enqueue(k); } };
    for (int x=0;x<W;x++) { push(x,0); push(x,H-1); }
    for (int y=0;y<H;y++) { push(0,y); push(W-1,y); }
    while (q.Count > 0) { int k=q.Dequeue(); int x=k%W, y=k/W;
      if (x>0) push(x-1,y); if (x<W-1) push(x+1,y); if (y>0) push(x,y-1); if (y<H-1) push(x,y+1); }
    var O = new byte[W*4*H];
    for (int y=0;y<H;y++) for (int x=0;x<W;x++) {
      int i=y*S+x*4, o=(y*W+x)*4; int m=Math.Max(B[i],Math.Max(B[i+1],B[i+2]));
      double a = bg[y*W+x] ? (m <= black*0.6 ? 0 : Math.Min(1.0, (m - black*0.6) / glow)) : 1.0;
      a *= Below(y, cutY);
      if (a <= 0.01) continue;
      double s = bg[y*W+x] ? Math.Min(255.0 / Math.Max(m,1), 1.0 / a) : 1.0;
      O[o]=(byte)Math.Min(255,B[i]*s); O[o+1]=(byte)Math.Min(255,B[i+1]*s); O[o+2]=(byte)Math.Min(255,B[i+2]*s); O[o+3]=(byte)(a*255);
    }
    Save(outPath, O, W, H);
  }

  // beam = average(on frames) - first frame (with its floor line blacked out), as see-through light.
  // The line is made longer: everything past the line's start point (lx0,ly0), measured along the
  // line (towards lx1,ly1), is stretched by `stretch`, then faded out after `stretch` x the line's
  // length. The picture grows to the right and down (W2 x H2) to fit it.
  public static string Beam(string offPath, string[] onPaths, string outPath, int cutY,
                            double lx0, double ly0, double lx1, double ly1, double stretch, int W2, int H2) {
    int W, H, S; var off = Load(offPath, out W, out H, out S);
    var light = new double[W*H*3];
    foreach (var p in onPaths) { int w, h, s; var on = Load(p, out w, out h, out s);
      for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) for (int c = 0; c < 3; c++) light[(y*W+x)*3+c] += on[y*S+x*4+c] / (double)onPaths.Length; }
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
      int k = (y*W+x)*3, i = y*S+x*4; double keep = Below(y, cutY);
      double ex = Math.Min(Math.Min(x, W-1-x), Math.Min(y, H-1-y)) / 40.0;
      ex = ex >= 1 ? 1 : ex * ex * (3 - 2 * ex);
      for (int c = 0; c < 3; c++) light[k+c] = Math.Max(0, light[k+c] - off[i+c] * keep - 4) * ex;
    }
    double len = Math.Sqrt((lx1-lx0)*(lx1-lx0) + (ly1-ly0)*(ly1-ly0)), ux = (lx1-lx0)/len, uy = (ly1-ly0)/len;
    double reach = len * stretch;
    var outB = new byte[W2*4*H2]; double cr = 0, cg = 0, cb = 0;
    for (int y = 0; y < H2; y++) for (int x = 0; x < W2; x++) {
      double s = (x - lx0) * ux + (y - ly0) * uy, n = -(x - lx0) * uy + (y - ly0) * ux;
      double sx = x, sy = y, fade = 1;
      if (s > 0) {
        double s0 = s / stretch; sx = lx0 + s0 * ux - n * uy; sy = ly0 + s0 * uy + n * ux;
        if (s > reach - 60) fade = Math.Max(0, (reach - s) / 60.0);
      }
      if (sx < 0 || sy < 0 || sx > W - 2 || sy > H - 2 || fade <= 0) continue;
      int x0 = (int)sx, y0 = (int)sy; double fx = sx - x0, fy = sy - y0;
      double[] v = new double[3];
      for (int c = 0; c < 3; c++)
        v[c] = fade * ((light[(y0*W+x0)*3+c] * (1-fx) + light[(y0*W+x0+1)*3+c] * fx) * (1-fy) + (light[((y0+1)*W+x0)*3+c] * (1-fx) + light[((y0+1)*W+x0+1)*3+c] * fx) * fy);
      double b = v[0], g = v[1], r = v[2], m = Math.Max(r, Math.Max(g, b)); if (m < 1) continue;
      cr += r; cg += g; cb += b; int o = (y*W2+x)*4;
      outB[o] = (byte)Math.Min(255, b / m * 255); outB[o+1] = (byte)Math.Min(255, g / m * 255); outB[o+2] = (byte)Math.Min(255, r / m * 255);
      outB[o+3] = (byte)(Math.Min(1.0, m / 255.0) * 255);
    }
    Save(outPath, outB, W2, H2);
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
  // Pink neon -> the new colour's hue (same idea as the street lamp).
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
$pinkOff = "$tmp\pink_0.png"; if (-not (Test-Path $pinkOff)) { $pinkOff = "$tmp\$($colours[0])_0.png" }
$fixture = "$tmp\fixture_pink.png"
[Tripline]::Fixture($pinkOff, $fixture, $CutY)
$n = ($OnTimes -split ',').Count
$lightColours = @{}
# where the longer line ends, and how big the beam picture must be to hold it
$lineTip = @(($LineStart[0] + ($LineEnd[0] - $LineStart[0]) * $Stretch), ($LineStart[1] + ($LineEnd[1] - $LineStart[1]) * $Stretch))
$img = [System.Drawing.Image]::FromFile($fixture); $vidW = $img.Width; $vidH = $img.Height; $img.Dispose()
$W2 = [int][Math]::Max($vidW, [Math]::Ceiling($lineTip[0] + 90)); $H2 = [int][Math]::Max($vidH, [Math]::Ceiling($lineTip[1] + 90))
foreach ($c in $colours) {
  $on = @(1..$n | ForEach-Object { "$tmp\${c}_$_.png" })
  $rgb = [Tripline]::Beam("$tmp\${c}_0.png", $on, "$outDir\beam_$c.png", $CutY, $LineStart[0], $LineStart[1], $LineEnd[0], $LineEnd[1], $Stretch, $W2, $H2)
  $p = $rgb -split ','
  [Tripline]::Recolor($fixture, "$outDir\tripline_$c.png", [double]$p[0], [double]$p[1], [double]$p[2])
  $lightColours[$c] = $rgb
  Write-Output "${c}: light colour $rgb"
}
Remove-Item -Recurse -Force $tmp
foreach ($f in (Get-ChildItem $outDir -Filter *.png)) {
  $imp = "$($f.FullName).import"
  if (-not (Test-Path $imp)) {
    [IO.File]::WriteAllText($imp, "[remap]`n`nimporter=`"texture`"`ntype=`"CompressedTexture2D`"`n`n[params]`n`ncompress/mode=0`nmipmaps/generate=true`nprocess/fix_alpha_border=true`n")
  }
}

# --- 3. the scene ---
$sx = $Size * 1.5; $sy = $Size
function Fm([double]$v) { [Math]::Round($v, 2).ToString($inv) }
$toScene = { param($vx, $vy) @((($vx - $Base[0]) * $sx), (($vy - $Base[1]) * $sy)) }
$wallPt = & $toScene $Wall[0] $Wall[1]
# footprint: under the arm, from the pole back to the wall, so nobody walks behind the pole
$foot = @(@(-14, -2), @(4, 8), @(14, 0), @(($wallPt[0] + 14), ($wallPt[1] - 4)), @(($wallPt[0] - 6), ($wallPt[1] - 10)))
$footStr = ($foot | ForEach-Object { "$(Fm $_[0]), $(Fm $_[1])" }) -join ", "
# light on the floor: an oval along the floor line (start just past the pole, end at the line's tip)
$l0 = & $toScene $LineStart[0] $LineStart[1]; $l1 = & $toScene $lineTip[0] $lineTip[1]
$mid = @((($l0[0] + $l1[0]) / 2), (($l0[1] + $l1[1]) / 2))
$len = [Math]::Sqrt([Math]::Pow($l1[0] - $l0[0], 2) + [Math]::Pow($l1[1] - $l0[1], 2))
$ang = [Math]::Atan2($l1[1] - $l0[1], $l1[0] - $l0[0])
$first = if ($colours -contains "pink") { "pink" } else { $colours[0] }
$scene = @"
[gd_scene format=3]

[ext_resource type="Script" path="res://scripts/lamp_colors.gd" id="1"]
[ext_resource type="Texture2D" path="res://art/props/tripline_colors/tripline_$first.png" id="2"]
[ext_resource type="Texture2D" path="res://art/props/tripline_colors/beam_$first.png" id="3"]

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

[node name="Tripline" type="StaticBody2D"]
y_sort_enabled = true
script = ExtResource("1")
art_path = "res://art/props/tripline_colors/tripline_%s.png"
beam_path = "res://art/props/tripline_colors/beam_%s.png"
beam_strength = 0.7
light_energy = 0.9

[node name="Light" type="PointLight2D" parent="."]
position = Vector2($(Fm $mid[0]), $(Fm $mid[1]))
rotation = $(Fm $ang)
scale = Vector2($(Fm ($len * 1.5 / 256)), $(Fm (110 / 256.0)))
color = Color(1, 0.15, 0.6, 1)
energy = 0.9
texture = SubResource("glow_texture")

[node name="Sprite" type="Sprite2D" parent="."]
texture_filter = 4
scale = Vector2($(Fm $sx), $(Fm $sy))
texture = ExtResource("2")
centered = false
offset = Vector2($(Fm (-$Base[0])), $(Fm (-$Base[1])))

[node name="Beam" type="Sprite2D" parent="."]
material = SubResource("add_light")
modulate = Color(1, 1, 1, 0.7)
scale = Vector2($(Fm $sx), $(Fm $sy))
texture = ExtResource("3")
centered = false
offset = Vector2($(Fm (-$Base[0])), $(Fm (-$Base[1])))

[node name="Footprint" type="CollisionPolygon2D" parent="."]
polygon = PackedVector2Array($footStr)
"@
[IO.File]::WriteAllText("$root\scenes\props\tripline.tscn", $scene.Replace("`r`n", "`n"))
Write-Output "scenes\props\tripline.tscn written; the wall is at $(Fm $wallPt[0]), $(Fm $wallPt[1]) from the pole (place the scene that far out from a wall)"
