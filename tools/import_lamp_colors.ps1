# Makes the colour versions of the street lamp from the "<colour> lightpole.mp4" videos.
#
# For every video it saves:
#   art\props\lamp_colors\streetlamp_<colour>.png  - the lamp art with its neon strips recoloured
#   art\props\lamp_colors\beam_<colour>.png        - just the light (beam + pool on the ground),
#                                                    taken as "lamp on" minus "lamp off" from the video
# and prints the light colour (used for the PointLight2D).
#
# The videos are lightpole.png (the art art\props\streetlamp.png was cut from) stretched to
# 512x768, so the beam lines up with the lamp art once that stretch is undone.
#
# Usage: powershell -File tools\import_lamp_colors.ps1 -Videos "C:\folder\with\videos" -Source "C:\...\lightpole.png"
param(
  [Parameter(Mandatory)] [string] $Videos,
  [Parameter(Mandatory)] [string] $Source,      # lightpole.png (the full picture the lamp was cut from)
  [double] $OffTime = 0.05,                     # a moment when the lamp is still off
  [string] $OnTimes = "1.6,2.0,2.4,2.8,3.2,3.6" # moments with the light fully on (averaged)
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$outDir = "$root\art\props\lamp_colors"
New-Item -ItemType Directory -Force $outDir | Out-Null
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("lampframes_" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force $tmp | Out-Null

# --- 1. pull frames out of the videos (Windows' own video decoder) ---
Add-Type -AssemblyName System.Runtime.WindowsRuntime
Add-Type -AssemblyName System.Drawing
$null = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
$null = [Windows.Media.Editing.MediaComposition, Windows.Media.Editing, ContentType = WindowsRuntime]
$null = [Windows.Media.Editing.MediaClip, Windows.Media.Editing, ContentType = WindowsRuntime]
$null = [Windows.Graphics.Imaging.ImageStream, Windows.Graphics, ContentType = WindowsRuntime]
$asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
  $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
function Wait-Op($op, [Type]$t) { $task = $asTask.MakeGenericMethod($t).Invoke($null, @($op)); $task.Wait() | Out-Null; $task.Result }

$fix = @{ "puple" = "purple" }
$colours = @()
foreach ($v in (Get-ChildItem $Videos -Filter "*lightpole*.mp4")) {
  $name = ($v.BaseName -split ' ')[0].ToLower()
  if ($fix.ContainsKey($name)) { $name = $fix[$name] }
  $file = Wait-Op ([Windows.Storage.StorageFile]::GetFileFromPathAsync($v.FullName)) ([Windows.Storage.StorageFile])
  $clip = Wait-Op ([Windows.Media.Editing.MediaClip]::CreateFromFileAsync($file)) ([Windows.Media.Editing.MediaClip])
  $comp = New-Object Windows.Media.Editing.MediaComposition
  [System.Collections.Generic.ICollection[Windows.Media.Editing.MediaClip]].GetMethod("Add").Invoke($comp.Clips, @($clip)) | Out-Null
  $props = $clip.GetVideoEncodingProperties()
  $dur = $clip.OriginalDuration.TotalSeconds
  $k = 0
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

# --- 2. beams + recoloured lamps ---
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class LampColors {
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

  // Where streetlamp.png sits inside lightpole.png (it was cut out of it without scaling).
  public static int[] FindCrop(string lampPath, string sourcePath) {
    int pw, ph, ps, lw, lh, ls;
    var P = Load(lampPath, out pw, out ph, out ps); var L = Load(sourcePath, out lw, out lh, out ls);
    long best = long.MaxValue; int bx = 0, by = 0;
    for (int cy = 0; cy + ph <= lh; cy++) for (int cx = 0; cx + pw <= lw; cx++) {
      long e = 0;
      for (int y = 0; y < ph && e < best; y += 7) for (int x = 0; x < pw; x += 7) {
        int i = y*ps + x*4; if (P[i+3] < 250) continue;
        int j = (y+cy)*ls + (x+cx)*4;
        for (int c = 0; c < 3; c++) { int df = P[i+c] - L[j+c]; e += df*df; }
      }
      if (e < best) { best = e; bx = cx; by = cy; }
    }
    return new int[] { bx, by };
  }

  // How far the video frame is shifted from lightpole.png squeezed to the video size.
  public static int[] FindShift(string offPath, string sourcePath) {
    int vw, vh, vs, lw, lh, ls;
    var V = Load(offPath, out vw, out vh, out vs); var L = Load(sourcePath, out lw, out lh, out ls);
    double sx = lw / (double)vw, sy = lh / (double)vh;
    long best = long.MaxValue; int bx = 0, by = 0;
    for (int dy = -10; dy <= 10; dy++) for (int dx = -10; dx <= 10; dx++) {
      long e = 0;
      for (int y = 20; y < vh - 20; y += 3) for (int x = 20; x < vw - 20; x += 3) {
        int i = (y+dy)*vs + (x+dx)*4; int j = (int)(y*sy)*ls + (int)(x*sx)*4;
        for (int c = 0; c < 3; c++) { int df = V[i+c] - L[j+c]; e += df*df; }
      }
      if (e < best) { best = e; bx = dx; by = dy; }
    }
    return new int[] { bx, by };
  }

  // beam = average(on frames) - off frame, stored as "see-through light" (alpha = brightness).
  // Returns the beam's average colour as "r,g,b" (0-1, brightest channel = 1).
  public static string Beam(string offPath, string[] onPaths, string outPath, int dx, int dy) {
    int W, H, S;
    var off = Load(offPath, out W, out H, out S);
    var sum = new double[W*H*3];
    foreach (var p in onPaths) { int w, h, s; var on = Load(p, out w, out h, out s);
      for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) for (int c = 0; c < 3; c++) sum[(y*W+x)*3+c] += on[y*S+x*4+c]; }
    var outB = new byte[W*4*H];
    double cr = 0, cg = 0, cb = 0;
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
      int sxp = x + dx, syp = y + dy;          // undo the video's shift
      int o = (y*W+x)*4;
      if (sxp < 0 || syp < 0 || sxp >= W || syp >= H) continue;
      int k = (syp*W+sxp)*3, i = syp*S+sxp*4;
      double b = Math.Max(0, sum[k] / onPaths.Length - off[i] - 4);
      double g = Math.Max(0, sum[k+1] / onPaths.Length - off[i+1] - 4);
      double r = Math.Max(0, sum[k+2] / onPaths.Length - off[i+2] - 4);
      // fade the picture's edges out so the light never ends in a hard line
      // (the pool on the ground runs off the bottom and sides of the video, so fade those widely)
      double ex = Math.Min(Math.Min(x / 70.0, (W-1-x) / 70.0), Math.Min(y / 12.0, (H-1-y) / 130.0));
      if (ex < 1) { ex = Math.Max(0, ex); ex = ex * ex * (3 - 2 * ex); r *= ex; g *= ex; b *= ex; }
      double m = Math.Max(r, Math.Max(g, b)); if (m < 1) continue;
      cr += r; cg += g; cb += b;
      double a = Math.Min(1.0, m / 255.0);
      outB[o] = (byte)Math.Min(255, b / m * 255); outB[o+1] = (byte)Math.Min(255, g / m * 255); outB[o+2] = (byte)Math.Min(255, r / m * 255);
      outB[o+3] = (byte)(a * 255);
    }
    Save(outPath, outB, W, H);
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
    double c = v * s, x = c * (1 - Math.Abs((h / 60) % 2 - 1)), m = v - c;
    double r1 = 0, g1 = 0, b1 = 0;
    if (h < 60) { r1 = c; g1 = x; } else if (h < 120) { r1 = x; g1 = c; } else if (h < 180) { g1 = c; b1 = x; }
    else if (h < 240) { g1 = x; b1 = c; } else if (h < 300) { r1 = x; b1 = c; } else { r1 = c; b1 = x; }
    r = r1 + m; g = g1 + m; b = b1 + m;
  }

  // The lamp's neon is pink (hue ~300-355). Turn those pixels to the new colour's hue; the
  // less coloured a pixel is (grey metal with a pink tint), the less it changes.
  public static void Recolor(string lampPath, string outPath, double tr, double tg, double tb) {
    int W, H, S; var B = Load(lampPath, out W, out H, out S);
    double th, ts, tv; ToHsv(tr, tg, tb, out th, out ts, out tv);
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
      int i = y*S + x*4; if (B[i+3] == 0) continue;
      double r = B[i+2] / 255.0, g = B[i+1] / 255.0, b = B[i] / 255.0, h, s, v;
      ToHsv(r, g, b, out h, out s, out v);
      double hd = h < 200 ? h + 360 : h;                 // pink band 270..375 (wraps through red)
      if (hd < 270 || hd > 375 || s < 0.08) continue;
      double inBand = hd < 290 ? (hd - 270) / 20 : hd > 360 ? (375 - hd) / 15 : 1;
      double w = Math.Min(1, (s - 0.08) / 0.25) * inBand;
      double nh = th, ns = Math.Min(1, s * (0.75 + 0.35 * ts)), nv = v;
      double nr, ng, nb; FromHsv(nh, ns, nv, out nr, out ng, out nb);
      // keep perceived brightness about the same (green/yellow read brighter than pink)
      double l0 = 0.3*r + 0.59*g + 0.11*b, l1 = 0.3*nr + 0.59*ng + 0.11*nb;
      if (l1 > 0.001) { double k = Math.Min(1.6, Math.Max(0.6, l0 / l1)); k = 1 + (k - 1) * 0.6; nr *= k; ng *= k; nb *= k; }
      r = r + (nr - r) * w; g = g + (ng - g) * w; b = b + (nb - b) * w;
      B[i+2] = (byte)Math.Max(0, Math.Min(255, r * 255)); B[i+1] = (byte)Math.Max(0, Math.Min(255, g * 255)); B[i] = (byte)Math.Max(0, Math.Min(255, b * 255));
    }
    Save(outPath, B, W, H);
  }
}
'@
$lamp = "$root\art\props\streetlamp.png"
$crop = [LampColors]::FindCrop($lamp, (Resolve-Path $Source).Path)
Write-Output "streetlamp.png sits at $($crop[0]),$($crop[1]) inside the source picture"
$img = [System.Drawing.Image]::FromFile((Resolve-Path $Source).Path); $srcW = $img.Width; $srcH = $img.Height; $img.Dispose()
$img = [System.Drawing.Image]::FromFile("$tmp\$($colours[0])_0.png"); $vidW = $img.Width; $vidH = $img.Height; $img.Dispose()
Write-Output "videos are ${vidW}x${vidH}; source is ${srcW}x${srcH}"
$n = ($OnTimes -split ',').Count
foreach ($c in $colours) {
  $shift = [LampColors]::FindShift("$tmp\${c}_0.png", (Resolve-Path $Source).Path)
  $on = @(1..$n | ForEach-Object { "$tmp\${c}_$_.png" })
  $rgb = [LampColors]::Beam("$tmp\${c}_0.png", $on, "$outDir\beam_$c.png", $shift[0], $shift[1])
  $p = $rgb -split ','
  [LampColors]::Recolor($lamp, "$outDir\streetlamp_$c.png", [double]$p[0], [double]$p[1], [double]$p[2])
  Write-Output "${c}: light colour $rgb (video shifted $($shift[0]),$($shift[1]))"
}
Remove-Item -Recurse -Force $tmp
# Import settings: smooth scaling with mipmaps, like the lamp itself.
foreach ($f in (Get-ChildItem $outDir -Filter *.png)) {
  $imp = "$($f.FullName).import"
  if (-not (Test-Path $imp)) {
    [IO.File]::WriteAllText($imp, "[remap]`n`nimporter=`"texture`"`ntype=`"CompressedTexture2D`"`n`n[params]`n`ncompress/mode=0`nmipmaps/generate=true`nprocess/fix_alpha_border=true`n")
  }
}
