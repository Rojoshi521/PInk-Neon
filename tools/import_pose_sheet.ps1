# Imports a sheet of ONE pose drawn from 8 directions (4 columns x 2 rows), laid out like the
# original protagonist sheet:  top row NE, E, SE, S   /   bottom row SW, W, NW, N
# Each pose becomes art/<character>/<action>_<dir>/<action>_<dir>_1.png
#
# - Figures are found by looking for the empty gaps between them (they don't have to sit
#   neatly inside an even grid).
# - Kept at the sheet's own scale (these sheets are drawn at the same size as the idle sheet),
#   feet on the shared baseline, hips lined up with the idle pose.
# - Colors matched to the idle sheet.
#
# Usage:  powershell -File tools\import_pose_sheet.ps1 -Sheet "C:\path\p running.png" -Action run
param(
  [Parameter(Mandatory)] [string] $Sheet,
  [Parameter(Mandatory)] [string] $Action,
  [double] $Scale = 1.0,
  [switch] $NoColorMatch,
  [string] $Character = "protagonist", # which character's folder under art\
  [int] $CanvasHeight = 432            # taller for taller characters
)
# -Action idle makes a character's standing poses (art/<character>/idle_<dir>.png), centered.
# A new character needs these first: every other action lines up with them.
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$order = "ne","e","se","s","sw","w","nw","n"
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Collections.Generic; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public class PoseTools {
  public byte[] B; public int W, H, S;
  public PoseTools(string path) {
    var bmp = new Bitmap(path); W = bmp.Width; H = bmp.Height;
    var d = bmp.LockBits(new Rectangle(0,0,W,H), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
    S = d.Stride; B = new byte[S*H]; Marshal.Copy(d.Scan0, B, 0, B.Length); bmp.UnlockBits(d); bmp.Dispose();
  }
  public int A(int x, int y) { return B[y*S + x*4 + 3]; }
  bool Solid(int x, int y) { return A(x,y) >= 40; }

  // Finds the emptiest line near 'target' (between lo and hi): center of the longest run of minimum count.
  static int BestGap(int[] counts, int lo, int hi) {
    int min = int.MaxValue; for (int i=lo;i<=hi;i++) if (counts[i] < min) min = counts[i];
    int bestStart=-1, bestLen=0, runStart=-1;
    for (int i=lo;i<=hi+1;i++) {
      bool m = i<=hi && counts[i] <= min + 2;
      if (m && runStart < 0) runStart = i;
      if (!m && runStart >= 0) { int len=i-runStart; if (len>bestLen) { bestLen=len; bestStart=runStart; } runStart=-1; }
    }
    return bestStart + bestLen/2;
  }

  // Returns 8 boxes [x0,x1,y0,y1] (exclusive ends), row-major, top row then bottom row.
  public int[][] Cells() {
    var rowCounts = new int[H];
    for (int y=0;y<H;y++) for (int x=0;x<W;x++) if (Solid(x,y)) rowCounts[y]++;
    int split = BestGap(rowCounts, (int)(H*0.3), (int)(H*0.7));
    var res = new List<int[]>();
    foreach (var band in new[]{ new[]{0, split}, new[]{split, H} }) {
      var colCounts = new int[W];
      for (int y=band[0];y<band[1];y++) for (int x=0;x<W;x++) if (Solid(x,y)) colCounts[x]++;
      int[] cuts = new int[5]; cuts[0]=0; cuts[4]=W;
      for (int k=1;k<=3;k++) cuts[k] = BestGap(colCounts, (int)(W*(k/4.0-0.12)), (int)(W*(k/4.0+0.12)));
      for (int k=0;k<4;k++) res.Add(new[]{cuts[k], cuts[k+1], band[0], band[1]});
    }
    return res.ToArray();
  }

  // Inside a box: [minx,maxx,miny,maxy, hipX] where hipX = mean x of solid pixels in the lower half.
  public int[] Measure(int[] box) {
    int minx=int.MaxValue,miny=int.MaxValue,maxx=-1,maxy=-1;
    for (int y=box[2];y<box[3];y++) for (int x=box[0];x<box[1];x++) if (Solid(x,y)) {
      if(x<minx)minx=x; if(x>maxx)maxx=x; if(y<miny)miny=y; if(y>maxy)maxy=y; }
    if (maxx < 0) throw new Exception("Empty cell");
    long sx=0,n=0; int mid=(miny+maxy)/2;
    for (int y=mid;y<=maxy;y++) for (int x=minx;x<=maxx;x++) if (Solid(x,y)) { sx+=x; n++; }
    return new[]{minx,maxx,miny,maxy,(int)(sx/n)};
  }

  public double[] ColorStats() {
    double[] s=new double[3], s2=new double[3]; long n=0;
    for (int y=0;y<H;y++) for (int x=0;x<W;x++) { int i=y*S+x*4; if (B[i+3]<200) continue;
      for (int c=0;c<3;c++) { double v=B[i+2-c]; s[c]+=v; s2[c]+=v*v; } n++; }
    var r=new double[6]; for (int c=0;c<3;c++) { r[c]=s[c]/n; r[3+c]=Math.Sqrt(Math.Max(1e-6,s2[c]/n-r[c]*r[c])); } return r;
  }

  // Copies only this box's pixels (so neighbors that stray into the box aren't included... they are
  // outside the box by construction) into a new bitmap, placed and scaled, with optional color match.
  public Bitmap Render(int[] box, int[] m, int outW, int outH, double scale, double dx, double dy, double[] from, double[] to) {
    int sw=m[1]-m[0]+1, sh=m[3]-m[2]+1;
    var crop = new Bitmap(sw, sh, PixelFormat.Format32bppArgb);
    var cd = crop.LockBits(new Rectangle(0,0,sw,sh), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
    var cb = new byte[cd.Stride*sh];
    for (int y=0;y<sh;y++) for (int x=0;x<sw;x++) {
      int si=(m[2]+y)*S+(m[0]+x)*4, di=y*cd.Stride+x*4;
      for (int c=0;c<4;c++) cb[di+c]=B[si+c];
      if (from != null && cb[di+3] > 0) for (int c=0;c<3;c++) {
        double v=(cb[di+2-c]-from[c])/from[3+c]*to[3+c]+to[c]; cb[di+2-c]=(byte)Math.Max(0,Math.Min(255,Math.Round(v))); }
    }
    Marshal.Copy(cb,0,cd.Scan0,cb.Length); crop.UnlockBits(cd);
    var dst = new Bitmap(outW, outH, PixelFormat.Format32bppArgb);
    using (var g = Graphics.FromImage(dst)) {
      g.InterpolationMode = scale == 1.0 ? System.Drawing.Drawing2D.InterpolationMode.NearestNeighbor : System.Drawing.Drawing2D.InterpolationMode.HighQualityBicubic;
      g.PixelOffsetMode = System.Drawing.Drawing2D.PixelOffsetMode.Half;
      g.DrawImage(crop, new Rectangle((int)Math.Round(dx), (int)Math.Round(dy), (int)Math.Round(sw*scale), (int)Math.Round(sh*scale)));
    }
    crop.Dispose(); return dst;
  }
}
'@

$sheetPx = New-Object PoseTools $Sheet
if ($sheetPx.A(2,2) -ne 0) { throw "Sheet background isn't transparent. Remove the background first." }
$isIdle = $Action -eq "idle"
$sourceSheet = "$root\art\$Character\source\${Character}_sheet.png"
if ($isIdle) {
  # The idle sheet IS this character's reference: keep a copy, and don't recolor it.
  New-Item -ItemType Directory -Force (Split-Path $sourceSheet) | Out-Null
  if ((Resolve-Path $Sheet).Path -ne $sourceSheet) { Copy-Item $Sheet $sourceSheet -Force }
  $NoColorMatch = $true
}

$from = $null; $to = $null
if (-not $NoColorMatch) { $idleSheet = New-Object PoseTools $sourceSheet; $from = $sheetPx.ColorStats(); $to = $idleSheet.ColorStats() }

$cells = $sheetPx.Cells()
$W = 480; $H = $CanvasHeight; $baseline = $H / 2 + 210
for ($i = 0; $i -lt 8; $i++) {
  $dir = $order[$i]
  $m = $sheetPx.Measure($cells[$i])
  # Where the idle pose's hips sit, relative to its canvas center (idle itself: centered).
  $idleHipOffset = 0
  if (-not $isIdle) {
    $idle = New-Object PoseTools "$root\art\$Character\idle_$dir.png"
    $im = $idle.Measure(@(0, $idle.W, 0, $idle.H))
    $idleHipOffset = $im[4] - $idle.W / 2
  }
  $sh = ($m[3]-$m[2]+1) * $Scale
  $dx = ($W/2 + $idleHipOffset) - ($m[4]-$m[0]) * $Scale
  $dy = $baseline - $sh
  $bmp = $sheetPx.Render($cells[$i], $m, $W, $H, $Scale, $dx, $dy, $from, $to)
  if ($dx -lt 0 -or $dx + ($m[1]-$m[0]+1)*$Scale -gt $W -or $dy -lt 0) { Write-Warning "$dir pose doesn't fit the canvas and got clipped" }
  if ($isIdle) {
    $outDir = "$root\art\$Character"
    $name = "idle_$dir.png"
    New-Item -ItemType Directory -Force $outDir | Out-Null
  } else {
    $outDir = "$root\art\$Character\${Action}_$dir"
    New-Item -ItemType Directory -Force $outDir | Out-Null
    Get-ChildItem $outDir -Filter "*.png*" | Remove-Item
    $name = "${Action}_${dir}_1.png"
  }
  $bmp.Save("$outDir\$name", [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
  Set-Content -Encoding ascii "$outDir\$name.import" "[remap]`r`n`r`nimporter=`"texture`"`r`ntype=`"CompressedTexture2D`"`r`n`r`n[params]`r`n`r`nmipmaps/generate=true`r`n"
  Write-Output ("{0}_{1}: {2}x{3}" -f $Action, $dir, ($m[1]-$m[0]+1), ($m[3]-$m[2]+1))
}
