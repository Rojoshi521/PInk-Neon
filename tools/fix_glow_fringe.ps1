# Fixes the olive/khaki fringe that a pink glow picks up from the green screen (pink light mixed
# with the green backdrop, then the green removed, leaves a muddy yellow-brown halo).
# For each frame of an animation: olive pixels outside the character's body (the body = the
# first frame's shape), or anywhere once the body has dissolved, are recoloured to the glow colour.
# The character's own beige/khaki details (coat trim) are inside the body, so they're left alone.
#
# Usage: powershell -File tools\fix_glow_fringe.ps1 -Folder art\overseer\teleport_se [-R 255 -G 90 -B 210]
param(
  [Parameter(Mandatory)] [string] $Folder,
  [int] $R = 255, [int] $G = 90, [int] $B = 210
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class GlowFix {
  static byte[] Load(string p, out int w, out int h, out int s) {
    using (var bmp = new Bitmap(p)) { w = bmp.Width; h = bmp.Height;
      var d = bmp.LockBits(new Rectangle(0,0,w,h), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
      s = d.Stride; var b = new byte[s*h]; Marshal.Copy(d.Scan0, b, 0, b.Length); bmp.UnlockBits(d); return b; }
  }
  public static bool[] Body(string p) {
    int w, h, s; var b = Load(p, out w, out h, out s); var m = new bool[w*h];
    for (int y=0;y<h;y++) for (int x=0;x<w;x++) if (b[y*s+x*4+3] >= 128) m[y*w+x] = true;
    return m;
  }
  public static int Fix(string p, bool[] body, int R, int G, int B) {
    int w, h, s; var b = Load(p, out w, out h, out s);
    // dissolved = a quarter of the body is gone
    int bodyN = 0, still = 0;
    for (int i=0;i<w*h;i++) if (body[i]) { bodyN++; if (b[(i/w)*s+(i%w)*4+3] >= 128) still++; }
    bool dissolved = still < bodyN * 3 / 4;
    int n = 0;
    for (int y=0;y<h;y++) for (int x=0;x<w;x++) {
      int i = y*s+x*4; int a = b[i+3]; if (a == 0) continue;
      if (!dissolved && body[y*w+x]) continue;
      int bb = b[i], gg = b[i+1], rr = b[i+2];
      if (Math.Abs(rr-gg) < 50 && rr - bb > 10 && gg >= bb && rr > 60) {
        double v = Math.Max(rr, gg) / 255.0;            // how bright the fringe is
        b[i+2] = (byte)Math.Min(255, R * (0.55 + 0.6*v));
        b[i+1] = (byte)Math.Min(255, G * (0.55 + 0.6*v));
        b[i]   = (byte)Math.Min(255, B * (0.55 + 0.6*v));
        b[i+3] = (byte)(a * 0.8);
        n++;
      }
    }
    using (var o = new Bitmap(w, h, PixelFormat.Format32bppArgb)) {
      var d = o.LockBits(new Rectangle(0,0,w,h), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
      Marshal.Copy(b, 0, d.Scan0, b.Length); o.UnlockBits(d); o.Save(p, ImageFormat.Png); }
    return n;
  }
}
'@
$files = Get-ChildItem $Folder -Filter *.png | Sort-Object { [int]([regex]::Match($_.BaseName, '(\d+)$').Groups[1].Value) }
$body = [GlowFix]::Body($files[0].FullName)
$total = 0
foreach ($f in $files) { $total += [GlowFix]::Fix($f.FullName, $body, $R, $G, $B) }
Write-Output ("{0}: recoloured {1} fringe pixels over {2} frames" -f (Split-Path $Folder -Leaf), $total, $files.Count)
