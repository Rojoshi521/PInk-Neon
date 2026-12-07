# Cuts a 4x2 animation sheet (8 frames, left-to-right, top-to-bottom) into frames
# that match the idle pose for that direction:
#   - feet on the same baseline, head lined up with the idle pose (no jump when switching)
#   - size: matches idle height, then shrinks partway toward matching the idle head size
#     (AI sheets often draw a bigger head/chunkier build at the same height)
#   - color: brightness, contrast and tint matched to the idle pose
#
# Usage:  powershell -File tools\import_walk_sheet.ps1 -Sheet "C:\path\walk.png" -Dir e
#   -ProportionMatch 0 = match height only, 1 = match head size fully. Default 0 (shrinking looked worse than the bigger head).
#   -NoColorMatch to keep the sheet's original colors.
param(
  [Parameter(Mandatory)] [string] $Sheet,
  [Parameter(Mandatory)] [ValidateSet("n","ne","e","se","s","sw","w","nw")] [string] $Dir,
  [int] $Cols = 4,
  [int] $Rows = 2,
  [string] $Action = "walk",
  [double] $ProportionMatch = 0.0,
  [switch] $NoColorMatch
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public class Px {
  public byte[] B; public int W, H, S;
  public Px(Bitmap bmp) {
    W = bmp.Width; H = bmp.Height;
    var d = bmp.LockBits(new Rectangle(0,0,W,H), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
    S = d.Stride; B = new byte[S*H]; Marshal.Copy(d.Scan0, B, 0, B.Length); bmp.UnlockBits(d);
  }
  public int A(int x, int y) { return B[y*S + x*4 + 3]; }
}
public static class SheetTools {
  // Per cell: minx, maxx, miny, maxy, anchorX (mean x of opaque pixels in the top 30%), headWidth*100
  public static int[][] Measure(string path, int cols, int rows, int aMin) {
    var bmp = new Bitmap(path); var p = new Px(bmp); bmp.Dispose();
    var res = new int[cols*rows][]; double cw=(double)p.W/cols, ch=(double)p.H/rows;
    for (int r=0;r<rows;r++) for (int c=0;c<cols;c++) {
      int x0=(int)(c*cw), x1=(int)((c+1)*cw), y0=(int)(r*ch), y1=(int)((r+1)*ch);
      int minx=int.MaxValue,miny=int.MaxValue,maxx=-1,maxy=-1;
      for (int y=y0;y<y1;y++) for (int x=x0;x<x1;x++) if (p.A(x,y)>=aMin) {
        if(x<minx)minx=x; if(x>maxx)maxx=x; if(y<miny)miny=y; if(y>maxy)maxy=y; }
      if (maxx < 0) throw new Exception("Cell " + (r*cols+c+1) + " is empty");
      int h = maxy-miny+1;
      int topEnd = miny + (int)(h*0.3); long sx=0, n=0;
      for (int y=miny;y<=topEnd;y++) for (int x=minx;x<=maxx;x++) if (p.A(x,y)>=aMin) { sx+=x; n++; }
      // Average opaque pixels per row across the head (3%-12% of height from the top).
      double hw=0; int rowsN=0;
      for (int y=miny+(int)(h*0.03); y<=miny+(int)(h*0.12); y++) { int cnt=0; for (int x=minx;x<=maxx;x++) if (p.A(x,y)>=aMin) cnt++; hw+=cnt; rowsN++; }
      res[r*cols+c] = new int[]{minx,maxx,miny,maxy,(int)(sx/n),(int)(hw/rowsN*100)};
    }
    return res;
  }
  // Mean and standard deviation of R,G,B over solid pixels: [mR,mG,mB,sR,sG,sB]
  public static double[] ColorStats(string path) {
    var bmp = new Bitmap(path); var p = new Px(bmp); bmp.Dispose();
    double[] s = new double[3], s2 = new double[3]; long n = 0;
    for (int y=0;y<p.H;y++) for (int x=0;x<p.W;x++) { int i=y*p.S+x*4; if (p.B[i+3] < 200) continue;
      for (int c=0;c<3;c++) { double v=p.B[i+2-c]; s[c]+=v; s2[c]+=v*v; } n++; }
    var r = new double[6];
    for (int c=0;c<3;c++) { r[c]=s[c]/n; r[3+c]=Math.Sqrt(Math.Max(1e-6, s2[c]/n - r[c]*r[c])); }
    return r;
  }
  // Shift each channel so its mean/std match the target.
  public static void MatchColor(Bitmap bmp, double[] from, double[] to) {
    var d = bmp.LockBits(new Rectangle(0,0,bmp.Width,bmp.Height), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
    var b = new byte[d.Stride*bmp.Height]; Marshal.Copy(d.Scan0, b, 0, b.Length);
    for (int y=0;y<bmp.Height;y++) for (int x=0;x<bmp.Width;x++) { int i=y*d.Stride+x*4; if (b[i+3]==0) continue;
      for (int c=0;c<3;c++) { double v=(b[i+2-c]-from[c])/from[3+c]*to[3+c]+to[c]; b[i+2-c]=(byte)Math.Max(0,Math.Min(255,Math.Round(v))); } }
    Marshal.Copy(b, 0, d.Scan0, b.Length); bmp.UnlockBits(d);
  }
}
'@

# Check for a transparent background (corner pixel).
$probe = [System.Drawing.Bitmap]::FromFile($Sheet)
if ($probe.GetPixel(2,2).A -ne 0) { $probe.Dispose(); throw "Sheet background isn't transparent (corner pixel is $($probe.GetPixel(2,2))). Remove the background first." }
$probe.Dispose()

$idlePath = "$root\art\protagonist\idle_$Dir.png"
$idle = [SheetTools]::Measure($idlePath, 1, 1, 40)[0]
$idleImg = [System.Drawing.Bitmap]::FromFile($idlePath); $idleCanvasW = $idleImg.Width; $idleImg.Dispose()
$idleH = $idle[3] - $idle[2] + 1
$idleHead = $idle[5] / 100.0
$idleAnchorOffset = $idle[4] - $idleCanvasW / 2

$cells = [SheetTools]::Measure($Sheet, $Cols, $Rows, 40)
$maxH = ($cells | ForEach-Object { $_[3] - $_[2] + 1 } | Measure-Object -Maximum).Maximum
$heightScale = $idleH / $maxH
$sheetHead = ($cells | ForEach-Object { $_[5] / 100.0 } | Measure-Object -Average).Average
$headRatio = ($sheetHead * $heightScale) / $idleHead   # >1 means the sheet draws a bigger head
$scale = $heightScale / [Math]::Pow($headRatio, $ProportionMatch)
Write-Output ("{0}_{1}: head {2:P0} of idle at matched height; final scale {3:N3} (height {4:P0} of idle)" -f $Action, $Dir, $headRatio, $scale, ($scale / $heightScale))

$colorFrom = $null; $colorTo = $null
if (-not $NoColorMatch) {
  $colorFrom = [SheetTools]::ColorStats($Sheet)
  $colorTo = [SheetTools]::ColorStats($idlePath)
}

$W = 320; $H = 432; $baseline = 426   # same height/baseline as the idle frames
$outDir = "$root\art\protagonist\${Action}_$Dir"
New-Item -ItemType Directory -Force $outDir | Out-Null
Get-ChildItem $outDir -Filter "${Action}_${Dir}_*.png*" | Remove-Item
$src = [System.Drawing.Bitmap]::FromFile($Sheet)
$attr = New-Object System.Drawing.Imaging.ImageAttributes
$attr.SetWrapMode([System.Drawing.Drawing2D.WrapMode]::TileFlipXY)
for ($i = 0; $i -lt $cells.Count; $i++) {
  $c = $cells[$i]; $sw = $c[1]-$c[0]+1; $sh = $c[3]-$c[2]+1
  $dw = $sw*$scale; $dh = $sh*$scale
  $dx = ($W/2 + $idleAnchorOffset) - ($c[4]-$c[0])*$scale
  $dy = $baseline - $dh
  $dst = New-Object System.Drawing.Bitmap $W, $H, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [System.Drawing.Graphics]::FromImage($dst)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.DrawImage($src, (New-Object System.Drawing.Rectangle ([int]$dx), ([int]$dy), ([int]$dw), ([int]$dh)), $c[0], $c[2], $sw, $sh, [System.Drawing.GraphicsUnit]::Pixel, $attr)
  $g.Dispose()
  if ($colorFrom) { [SheetTools]::MatchColor($dst, $colorFrom, $colorTo) }
  if ($dx -lt 0 -or $dx + $dw -gt $W) { Write-Warning "Frame $($i+1) is wider than the canvas and got clipped" }
  $name = "{0}_{1}_{2}.png" -f $Action, $Dir, ($i+1)
  $dst.Save("$outDir\$name", [System.Drawing.Imaging.ImageFormat]::Png); $dst.Dispose()
  # Ask Godot to build mipmaps so the large art scales down smoothly.
  Set-Content -Encoding ascii "$outDir\$name.import" "[remap]`r`n`r`nimporter=`"texture`"`r`ntype=`"CompressedTexture2D`"`r`n`r`n[params]`r`n`r`nmipmaps/generate=true`r`n"
}
$src.Dispose()
Write-Output "Wrote $($cells.Count) frames to $outDir"

