# Cuts a terrain piece / prop out of its flat black background and saves it as a transparent PNG.
#
#  - The black background is found by flooding in from the image border, so dark parts *inside*
#    the object (shadows, outlines) are kept.
#  - Soft glows on the background (like a street lamp's light) become see-through glow instead
#    of a dark blob: their brightness turns into transparency.
#  - The result is trimmed to the object (plus a small margin).
#
# Usage:  powershell -File tools\import_prop.ps1 -Image "C:\...\dumpster.png" -Name dumpster
# Output: art\props\<name>.png
param(
  [Parameter(Mandatory)] [string] $Image,
  [Parameter(Mandatory)] [string] $Name,
  [int] $Black = 26,      # background pixels are at most this bright (0-255)
  [int] $Glow = 0,        # >0: also treat dim colored glow on the background (up to this bright) as see-through light
  [int] $Margin = 6,
  [int] $MatchCorner = 0  # >0: the background is one flat color (taken from the corner); only pixels this close to it count
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$outDir = "$root\art\props"
New-Item -ItemType Directory -Force $outDir | Out-Null
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Collections.Generic; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class PropCutter {
  public static string Cut(string inPath, string outPath, int black, int glow, int margin, int matchCorner) {
    var src = new Bitmap(inPath); int W = src.Width, H = src.Height;
    var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb);
    using (var g = Graphics.FromImage(bmp)) g.DrawImage(src, 0, 0, W, H);
    src.Dispose();
    var d = bmp.LockBits(new Rectangle(0,0,W,H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
    int S = d.Stride; var B = new byte[S*H]; Marshal.Copy(d.Scan0, B, 0, B.Length);
    Func<int,int,int> mx = (x,y) => { int i=y*S+x*4; return Math.Max(B[i], Math.Max(B[i+1], B[i+2])); };
    int cb=B[4*4+4*S], cg=B[4*4+4*S+1], cr=B[4*4+4*S+2];
    Func<int,int,bool> passable = (x,y) => {
      int i=y*S+x*4; int b=B[i], gg=B[i+1], r=B[i+2]; int m = Math.Max(r, Math.Max(gg, b));
      if (matchCorner > 0) return Math.Max(Math.Abs(b-cb), Math.Max(Math.Abs(gg-cg), Math.Abs(r-cr))) <= matchCorner;
      if (m <= black) return true;
      // Dim, clearly colored (not grey) light on the background = glow.
      if (glow > 0 && m <= glow && (Math.Max(r,b) - gg) > 18 + m / 6) return true;
      return false;
    };
    var bg = new bool[W*H]; var q = new Queue<int>();
    Action<int,int> push = (x,y) => { int k=y*W+x; if (!bg[k] && passable(x,y)) { bg[k]=true; q.Enqueue(k); } };
    for (int x=0;x<W;x++) { push(x,0); push(x,H-1); }
    for (int y=0;y<H;y++) { push(0,y); push(W-1,y); }
    while (q.Count > 0) { int k=q.Dequeue(); int x=k%W, y=k/W;
      if (x>0) push(x-1,y); if (x<W-1) push(x+1,y); if (y>0) push(x,y-1); if (y<H-1) push(x,y+1); }
    // Background pixels: brightness becomes transparency (black = fully clear, glow = see-through light).
    int glowTop = Math.Max(glow, 1);
    for (int y=0;y<H;y++) for (int x=0;x<W;x++) { int k=y*W+x; if (!bg[k]) continue;
      int i=y*S+x*4; int m=mx(x,y);
      double a = matchCorner > 0 ? 0 : m <= black * 0.6 ? 0 : (glow > 0 ? Math.Min(1.0, (m - black*0.6) / (double)glowTop) : Math.Min(1.0, (m - black*0.6) / (black*0.4+1)) * 0.5);
      if (a <= 0) { B[i]=B[i+1]=B[i+2]=B[i+3]=0; continue; }
      // un-premultiply so the glow keeps its color when see-through
      double s = Math.Min(255.0 / Math.Max(m,1), 1.0 / a);
      B[i]=(byte)Math.Min(255, B[i]*s); B[i+1]=(byte)Math.Min(255, B[i+1]*s); B[i+2]=(byte)Math.Min(255, B[i+2]*s);
      B[i+3]=(byte)(a*255); }
    // Trim.
    int x0=W, y0=H, x1=-1, y1=-1;
    for (int y=0;y<H;y++) for (int x=0;x<W;x++) if (B[y*S+x*4+3] > 8) { if (x<x0) x0=x; if (x>x1) x1=x; if (y<y0) y0=y; if (y>y1) y1=y; }
    Marshal.Copy(B, 0, d.Scan0, B.Length); bmp.UnlockBits(d);
    x0=Math.Max(0,x0-margin); y0=Math.Max(0,y0-margin); x1=Math.Min(W-1,x1+margin); y1=Math.Min(H-1,y1+margin);
    var crop = bmp.Clone(new Rectangle(x0,y0,x1-x0+1,y1-y0+1), PixelFormat.Format32bppArgb);
    crop.Save(outPath, ImageFormat.Png); crop.Dispose(); bmp.Dispose();
    return String.Format("{0}x{1} (cropped from {2},{3} of the original)", x1-x0+1, y1-y0+1, x0, y0);
  }
}
'@
$out = "$outDir\$Name.png"
$info = [PropCutter]::Cut((Resolve-Path $Image).Path, $out, $Black, $Glow, $Margin, $MatchCorner)
Write-Output "$Name.png: $info"
