# Imports an animation from a ComfyUI image-to-video clip (character on a flat green background,
# animating in place, camera not moving).
#
#  1. Pulls every frame out of the .mp4 (uses Windows' built-in video decoder).
#  2. Removes the green background.
#  3. Finds the stretch of frames that loops most cleanly (one full cycle, e.g. two running steps).
#  4. Sizes it to match the reference pose (the image you gave ComfyUI), feet on the shared
#     baseline, hips lined up with the idle pose, colors matched to the idle sheet.
#  5. Writes art/<character>/<action>_<dir>/<action>_<dir>_<n>.png
#
# Usage:  powershell -File tools\import_video.ps1 -Video "C:\...\ComfyUI_00082_.mp4" -Action run -Dir e
# Then:   powershell -File tools\build_sprite_frames.ps1
param(
  [Parameter(Mandatory)] [string] $Video,
  [Parameter(Mandatory)] [string] $Action,
  [Parameter(Mandatory)] [ValidateSet("n","ne","e","se","s","sw","w","nw")] [string] $Dir,
  [int] $Frames = 12,          # how many frames the finished loop gets
  [int] $MinCycle = 10,        # shortest loop to consider, in video frames
  [int] $MaxCycle = 30,        # longest loop to consider
  [string] $Ref = "",          # reference pose image; defaults to art_reference\comfy_inputs\<action>_<dir>.png
  [double] $Scale = 0,         # 0 = work it out from the reference pose
  [switch] $NoColorMatch,
  [string] $Character = "protagonist", # which character's folder under art\
  [int] $CanvasHeight = 560,           # taller for taller characters
  [int] $CanvasWidth = 480,            # wider for wide poses (stays centered, so alignment is unchanged)
  [switch] $OneShot,                   # a one-time move (an attack, an ability), not a loop: uses the whole clip
  [switch] $DistanceKey,               # remove only colours close to the background green (keeps green lights on the character)
  [int] $ClipPad = 0,                  # >0: keep only what's within this many pixels of the character (drops beams, sparks)
  [switch] $PickAim,                   # make a single still pose: the frame with the arms/gun stretched out furthest and no flash
  [switch] $PickStand,                 # make a single still pose from a walk: the frame with the feet closest together
  [switch] $Vanish                     # the character disappears during the clip (a teleport): empty frames are fine, and size/colour come from the first frame
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
if ($Ref -eq "") { $Ref = "$root\art_reference\comfy_inputs\${Action}_$Dir.png" }

# ---------- 1. Extract frames ----------
$cache = Join-Path $env:TEMP ("pinkneon_frames\" + [IO.Path]::GetFileNameWithoutExtension($Video))
if (-not (Test-Path "$cache\done.txt")) {
  Add-Type -AssemblyName System.Runtime.WindowsRuntime
  Add-Type -AssemblyName System.Drawing
  $null = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
  $null = [Windows.Media.Editing.MediaComposition, Windows.Media.Editing, ContentType = WindowsRuntime]
  $null = [Windows.Media.Editing.MediaClip, Windows.Media.Editing, ContentType = WindowsRuntime]
  $null = [Windows.Graphics.Imaging.ImageStream, Windows.Graphics, ContentType = WindowsRuntime]
  $asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
  function Wait-Op($op, [Type]$t) { $task = $asTask.MakeGenericMethod($t).Invoke($null, @($op)); $task.Wait() | Out-Null; $task.Result }
  $file = Wait-Op ([Windows.Storage.StorageFile]::GetFileFromPathAsync((Resolve-Path $Video).Path)) ([Windows.Storage.StorageFile])
  $clip = Wait-Op ([Windows.Media.Editing.MediaClip]::CreateFromFileAsync($file)) ([Windows.Media.Editing.MediaClip])
  $p = $clip.GetVideoEncodingProperties()
  $fps = $p.FrameRate.Numerator / $p.FrameRate.Denominator
  $comp = New-Object Windows.Media.Editing.MediaComposition
  [System.Collections.Generic.ICollection[Windows.Media.Editing.MediaClip]].GetMethod("Add").Invoke($comp.Clips, @($clip)) | Out-Null
  $n = [int][Math]::Floor($clip.OriginalDuration.TotalSeconds * $fps)
  New-Item -ItemType Directory -Force $cache | Out-Null
  for ($i = 0; $i -lt $n; $i++) {
    $t = [TimeSpan]::FromSeconds(($i + 0.5) / $fps)
    $img = Wait-Op ($comp.GetThumbnailAsync($t, [int]$p.Width, [int]$p.Height, [Windows.Media.Editing.VideoFramePrecision]::NearestFrame)) ([Windows.Graphics.Imaging.ImageStream])
    $s = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($img)
    $bmp = [System.Drawing.Bitmap]::FromStream($s)
    $bmp.Save(("{0}\f{1:D3}.png" -f $cache, $i), [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose(); $s.Dispose()
  }
  Set-Content "$cache\done.txt" "$n frames at $fps fps"
  Write-Output "Extracted $n frames"
}

# ---------- 2-5. Key, find loop, place ----------
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Collections.Generic; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public class KeyedFrame {
  public byte[] B; public int W, H, S;
  public int MinX, MaxX, MinY, MaxY; public double HipX;
  public float[] Thumb; public int TW, TH;
  public bool Empty;
  public static bool AllowEmpty = false;    // -Vanish

  public KeyedFrame(string path, bool key) {
    var bmp = new Bitmap(path); W = bmp.Width; H = bmp.Height;
    var d = bmp.LockBits(new Rectangle(0,0,W,H), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
    S = d.Stride; B = new byte[S*H]; Marshal.Copy(d.Scan0, B, 0, B.Length); bmp.UnlockBits(d); bmp.Dispose();
    if (key) Key();
    KeepMainShapes();
    Measure();
  }

  public static bool UseDistance = false;   // -DistanceKey
  public static int KR, KG, KB;             // the background colour (for -DistanceKey)

  // Green screen removal: "greenness" = how much green beats the stronger of red/blue.
  // With -DistanceKey: only colours close to the background's own colour go (green lights on
  // the character are much brighter/paler than the backdrop, so they stay).
  void Key() {
    if (UseDistance) {
      for (int i = 0; i < B.Length; i += 4) {
        int b = B[i], g = B[i+1], r = B[i+2];
        double dist = Math.Sqrt((r-KR)*(r-KR) + (g-KG)*(g-KG) + (b-KB)*(b-KB));
        int a = dist <= 35 ? 0 : dist >= 95 ? 255 : (int)(255 * (dist - 35) / 60.0);
        a = Math.Min(a, (int)B[i+3]);
        if (a == 0) { B[i]=B[i+1]=B[i+2]=B[i+3]=0; continue; }
        if (a < 255 && g > Math.Max(r, b)) B[i+1] = (byte)Math.Max(r, b);   // green fringe on the edges
        B[i+3] = (byte)a;
      }
      return;
    }
    for (int i = 0; i < B.Length; i += 4) {
      int b = B[i], g = B[i+1], r = B[i+2];
      int other = Math.Max(r, b), d = g - other;
      int a = d <= 20 ? 255 : d >= 60 ? 0 : (int)(255 * (60 - d) / 40.0);
      a = Math.Min(a, (int)B[i+3]);         // already see-through stays see-through
      if (a == 0) { B[i]=B[i+1]=B[i+2]=B[i+3]=0; continue; }
      if (g > other) B[i+1] = (byte)other;   // remove green fringe on the edges
      B[i+3] = (byte)a;
    }
  }

  // Drops specks of noise: keeps the biggest shape plus any shape at least 1/20 its size.
  void KeepMainShapes() {
    var label = new int[W*H]; var sizes = new List<int>{0}; var stack = new Stack<int>();
    for (int p = 0; p < W*H; p++) {
      if (label[p] != 0 || B[(p/W)*S + (p%W)*4 + 3] < 128) continue;
      int id = sizes.Count, count = 0; label[p] = id; stack.Push(p);
      while (stack.Count > 0) {
        int q = stack.Pop(); count++; int x = q % W, y = q / W;
        for (int k = 0; k < 4; k++) {
          int nx = x + (k==0?1:k==1?-1:0), ny = y + (k==2?1:k==3?-1:0);
          if (nx<0||ny<0||nx>=W||ny>=H) continue; int nq = ny*W+nx;
          if (label[nq]==0 && B[ny*S+nx*4+3] >= 128) { label[nq]=id; stack.Push(nq); }
        }
      }
      sizes.Add(count);
    }
    int biggest = 0; foreach (var s in sizes) biggest = Math.Max(biggest, s);
    // Faint pixels (alpha < 128) next to a kept shape are kept too; everything else goes.
    var keep = new bool[W*H];
    for (int p = 0; p < W*H; p++) if (label[p] != 0 && sizes[label[p]] * 20 >= biggest) keep[p] = true;
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
      int p = y*W+x; if (keep[p]) continue;
      int i = y*S+x*4; if (B[i+3] == 0) continue;
      bool near = false;
      if (B[i+3] < 128) for (int dy=-2; dy<=2 && !near; dy++) for (int dx=-2; dx<=2 && !near; dx++) {
        int nx=x+dx, ny=y+dy; if (nx>=0&&ny>=0&&nx<W&&ny<H && label[ny*W+nx]!=0 && keep[ny*W+nx]) near = true; }
      if (!near) B[i]=B[i+1]=B[i+2]=B[i+3]=0;
    }
  }

  // Clears everything outside a box (keeps the character, drops beams/sparks flying off).
  public void Clip(int x0, int y0, int x1, int y1) {
    for (int y=0;y<H;y++) for (int x=0;x<W;x++) if (x<x0||x>x1||y<y0||y>y1) { int i=y*S+x*4; B[i]=B[i+1]=B[i+2]=B[i+3]=0; }
    Measure();
  }

  // How much is outside the character's columns (a beam, sparks, a changed background)...
  public int CountOutside(int x0, int x1) {
    int n=0; for (int y=0;y<H;y++) for (int x=0;x<W;x++) if ((x<x0||x>x1) && B[y*S+x*4+3] >= 128) n++; return n;
  }
  // ...and how much near-white glare there is in a box (a blinding flash).
  public int CountWhite(int x0, int y0, int x1, int y1) {
    int n=0; for (int y=Math.Max(0,y0);y<=Math.Min(H-1,y1);y++) for (int x=Math.Max(0,x0);x<=Math.Min(W-1,x1);x++) {
      int i=y*S+x*4; if (B[i+3]==255 && B[i]>225 && B[i+1]>225 && B[i+2]>225) n++; } return n;
  }

  // Bright pixels in a box (any colour): a flare or starburst makes this jump.
  public int CountBright(int x0, int y0, int x1, int y1) {
    int n=0; for (int y=Math.Max(0,y0);y<=Math.Min(H-1,y1);y++) for (int x=Math.Max(0,x0);x<=Math.Min(W-1,x1);x++) {
      int i=y*S+x*4; if (B[i+3]>=200 && Math.Max(B[i],Math.Max(B[i+1],B[i+2]))>230) n++; } return n;
  }

  // How wide the character is across a band of rows (the feet, for -PickStand).
  public int BandWidth(int y0, int y1) {
    int a=int.MaxValue, b=-1;
    for (int y=Math.Max(0,y0);y<=Math.Min(H-1,y1);y++) for (int x=0;x<W;x++) if (B[y*S+x*4+3] >= 128) { if(x<a)a=x; if(x>b)b=x; }
    return b < 0 ? 0 : b - a;
  }

  public void Measure() {
    MinX=int.MaxValue; MinY=int.MaxValue; MaxX=-1; MaxY=-1;
    for (int y=0;y<H;y++) for (int x=0;x<W;x++) if (B[y*S+x*4+3] >= 128) {
      if(x<MinX)MinX=x; if(x>MaxX)MaxX=x; if(y<MinY)MinY=y; if(y>MaxY)MaxY=y; }
    Empty = MaxX < 0;
    if (Empty && !AllowEmpty) throw new Exception("No character found in frame");
    if (Empty) { MinX=MinY=MaxX=MaxY=0; HipX=0; TW=W/4; TH=H/4; Thumb=new float[TW*TH]; return; }
    long sx=0,n=0; int mid=(MinY+MaxY)/2;
    for (int y=mid;y<=MaxY;y++) for (int x=MinX;x<=MaxX;x++) if (B[y*S+x*4+3] >= 128) { sx+=x; n++; }
    HipX = (double)sx/n;
    // Small grayscale copy (on black) used to compare frames with each other.
    TW = W/4; TH = H/4; Thumb = new float[TW*TH];
    for (int ty=0;ty<TH;ty++) for (int tx=0;tx<TW;tx++) { float sum=0;
      for (int yy=0;yy<4;yy++) for (int xx=0;xx<4;xx++) { int i=(ty*4+yy)*S+(tx*4+xx)*4;
        sum += (B[i]+B[i+1]+B[i+2]) / 3f * B[i+3] / 255f; }
      Thumb[ty*TW+tx] = sum/16f; }
  }

  public static double Diff(KeyedFrame a, KeyedFrame b) {
    double s=0; for (int i=0;i<a.Thumb.Length;i++) s += Math.Abs(a.Thumb[i]-b.Thumb[i]); return s / a.Thumb.Length;
  }

  public static double[] ColorStats(IEnumerable<KeyedFrame> frames) {
    double[] s=new double[3], s2=new double[3]; long n=0;
    foreach (var f in frames) for (int y=0;y<f.H;y++) for (int x=0;x<f.W;x++) { int i=y*f.S+x*4; if (f.B[i+3]<200) continue;
      for (int c=0;c<3;c++) { double v=f.B[i+2-c]; s[c]+=v; s2[c]+=v*v; } n++; }
    var r=new double[6]; for (int c=0;c<3;c++) { r[c]=s[c]/n; r[3+c]=Math.Sqrt(Math.Max(1e-6,s2[c]/n-r[c]*r[c])); } return r;
  }

  // Draws this frame onto a new canvas: source pixel (x,y) lands at (x*scale+offX, y*scale+offY).
  public Bitmap Render(int outW, int outH, double scale, double offX, double offY, double[] from, double[] to) {
    if (Empty) return new Bitmap(outW, outH, PixelFormat.Format32bppArgb);
    int sw=MaxX-MinX+1, sh=MaxY-MinY+1;
    var crop = new Bitmap(sw, sh, PixelFormat.Format32bppArgb);
    var cd = crop.LockBits(new Rectangle(0,0,sw,sh), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
    var cb = new byte[cd.Stride*sh];
    for (int y=0;y<sh;y++) for (int x=0;x<sw;x++) {
      int si=(MinY+y)*S+(MinX+x)*4, di=y*cd.Stride+x*4;
      for (int c=0;c<4;c++) cb[di+c]=B[si+c];
      if (from != null && cb[di+3] > 0) for (int c=0;c<3;c++) {
        double v=(cb[di+2-c]-from[c])/from[3+c]*to[3+c]+to[c]; cb[di+2-c]=(byte)Math.Max(0,Math.Min(255,Math.Round(v))); }
    }
    Marshal.Copy(cb,0,cd.Scan0,cb.Length); crop.UnlockBits(cd);
    var dst = new Bitmap(outW, outH, PixelFormat.Format32bppArgb);
    using (var g = Graphics.FromImage(dst)) {
      g.InterpolationMode = System.Drawing.Drawing2D.InterpolationMode.HighQualityBicubic;
      g.PixelOffsetMode = System.Drawing.Drawing2D.PixelOffsetMode.Half;
      var attr = new ImageAttributes(); attr.SetWrapMode(System.Drawing.Drawing2D.WrapMode.TileFlipXY);
      g.DrawImage(crop, new Rectangle((int)Math.Round(MinX*scale+offX), (int)Math.Round(MinY*scale+offY), (int)Math.Round(sw*scale), (int)Math.Round(sh*scale)),
        0, 0, sw, sh, GraphicsUnit.Pixel, attr);
    }
    crop.Dispose(); return dst;
  }
}
'@

$files = Get-ChildItem $cache -Filter "f*.png" | Sort-Object Name
if ($DistanceKey) {
  # the backdrop colour, from the corner of the first frame
  $first = [System.Drawing.Bitmap]::FromFile($files[0].FullName); $kc = $first.GetPixel(8, 8); $first.Dispose()
  [KeyedFrame]::UseDistance = $true; [KeyedFrame]::KR = $kc.R; [KeyedFrame]::KG = $kc.G; [KeyedFrame]::KB = $kc.B
  Write-Output ("Background colour {0},{1},{2}" -f $kc.R, $kc.G, $kc.B)
}
if ($Vanish) { [KeyedFrame]::AllowEmpty = $true }
$all = foreach ($f in $files) { New-Object KeyedFrame $f.FullName, $true }
$N = $all.Count
$dirty = New-Object bool[] $N
if ($ClipPad -gt 0) {
  # the character's box in frame 1 (before any effects), padded; what's outside goes
  $c0 = $all[1]
  $bx0 = $c0.MinX - $ClipPad; $bx1 = $c0.MaxX + $ClipPad; $by0 = $c0.MinY - $ClipPad; $by1 = $c0.H - 1
  $headY1 = $c0.MinY + [int](($c0.MaxY - $c0.MinY) * 0.3)
  $nd = 0
  # how bright the head usually is in this clip (the helmet lights), to spot flares
  $bright = for ($k = 0; $k -lt $N; $k++) { $all[$k].CountBright($bx0, $by0, $bx1, $headY1) }
  # (from the first few frames, before the move gets going - effects can fill most of the clip)
  $median = (@($bright[1..([Math]::Min(8, $N - 1))]) | Sort-Object)[4]
  for ($k = 0; $k -lt $N; $k++) {
    # frames full of effects (a beam leaving the frame, a flash or flare, the backdrop changing colour)
    $out = $all[$k].CountOutside($bx0, $bx1); $white = $all[$k].CountWhite($bx0, $by0, $bx1, $headY1)
    $flare = $bright[$k] -gt [Math]::Max(2.0 * $median, $median + 400)
    if ($out -gt 400 -or $white -gt 900 -or $flare) { $dirty[$k] = $true; $nd++ }
    $all[$k].Clip($bx0, $by0, $bx1, $by1)
  }
  Write-Output "$nd of $N frames had effects in them (replaced by the nearest clean frame)"
}

if ($PickAim) {
  # A still pose from a firing clip: among the frames with the least flash (bright pixels),
  # the one where he's stretched out widest (gun raised and pointed).
  $from0 = [int]($N / 4)
  $bright = @{}; $minB = [int]::MaxValue
  for ($k = $from0; $k -lt $N; $k++) { $b = $all[$k].CountBright(0, 0, $all[$k].W - 1, $all[$k].H - 1); $bright[$k] = $b; if ($b -lt $minB) { $minB = $b } }
  # only frames before the shot (the first big flash): after it there can be smoke/backblast
  $until = $N
  for ($k = $from0; $k -lt $N; $k++) { if ($bright[$k] -gt $minB + 250) { $until = $k; break } }
  if ($until - $from0 -lt 3) { $until = $N }
  $best = $from0; $bestW = -1
  for ($k = $from0; $k -lt $until; $k++) {
    if ($bright[$k] -gt $minB + 40) { continue }
    $w = $all[$k].MaxX - $all[$k].MinX
    if ($w -gt $bestW) { $bestW = $w; $best = $k }
  }
  $Frames = 1; $P = 1
  $cycle = @($all[$best])
  Write-Output "Aim pose: frame $best of $N (width $bestW, flash pixels $($bright[$best]))"
} elseif ($PickStand) {
  # A still pose from a walking clip: the frame where the feet are closest together.
  $best = [int]($N / 4); $bestW = [int]::MaxValue
  for ($k = [int]($N / 4); $k -lt $N; $k++) {
    $fr = $all[$k]; $band = [int](($fr.MaxY - $fr.MinY) * 0.12)
    $bw = $fr.BandWidth($fr.MaxY - $band, $fr.MaxY)
    if ($bw -lt $bestW) { $bestW = $bw; $best = $k }
  }
  $Frames = 1; $P = 1
  $cycle = @($all[$best])
  Write-Output "Stand pose: frame $best of $N (feet $bestW px apart)"
} elseif ($OneShot) {
  # A one-time move: the whole clip (after the still first frame), spread over -Frames frames.
  # Frames full of effects are swapped for the nearest clean one.
  $P = $N - 1
  $cycle = for ($k = 0; $k -lt $Frames; $k++) {
    $idx = 1 + [int][Math]::Round($k * ($N - 2) / [Math]::Max(1, $Frames - 1))
    for ($d = 0; $d -lt $N -and $dirty[$idx]; $d++) {
      if ($idx - $d -ge 1 -and -not $dirty[$idx - $d]) { $idx = $idx - $d; break }
      if ($idx + $d -lt $N -and -not $dirty[$idx + $d]) { $idx = $idx + $d; break }
    }
    $all[$idx]
  }
  Write-Output "One-shot: $N video frames -> $Frames frames"
} else {
# Find the loop: the cycle length P and start s where frame s and frame s+P look most alike.
# Each candidate P is judged by how alike frames P apart are across the whole clip (a true cycle
# repeats everywhere), then the best start is picked within it. Frame 0 is skipped (it's the
# still image ComfyUI was given, not part of the motion).
$best = $null
$curve = @()
for ($P = $MinCycle; $P -le [Math]::Min($MaxCycle, $N - 3); $P++) {
  $sum = 0.0; $cnt = 0
  for ($s = 1; $s + $P -lt $N; $s++) { $sum += [KeyedFrame]::Diff($all[$s], $all[$s + $P]); $cnt++ }
  $curve += [pscustomobject]@{ P = $P; Score = $sum / $cnt }
}
$minScore = ($curve | Measure-Object Score -Minimum).Minimum
# The shortest cycle that's nearly as good as the best (so we don't pick two cycles when one will do).
$P = ($curve | Where-Object { $_.Score -le $minScore * 1.15 } | Select-Object -First 1).P
$bestS = 1; $bestD = [double]::MaxValue
for ($s = 1; $s + $P -lt $N; $s++) {
  $d = [KeyedFrame]::Diff($all[$s], $all[$s + $P])
  if ($d -lt $bestD) { $bestD = $d; $bestS = $s }
}
Write-Output ("Loop: {0} video frames long, starting at frame {1} (seam difference {2:N1}, typical {3:N1})" -f $P, $bestS, $bestD, $minScore)
$cycle = for ($k = 0; $k -lt $Frames; $k++) { $all[$bestS + [int][Math]::Floor($k * $P / $Frames)] }
}

# Size: the reference pose's height vs. the same pose in the video's first frame.
if ($Scale -le 0) {
  $refFrame = New-Object KeyedFrame $Ref, $true
  $Scale = ($refFrame.MaxY - $refFrame.MinY + 1) / ($all[0].MaxY - $all[0].MinY + 1)
}
# Where the feet touch the ground = the average lowest point over the loop. (Using the very
# lowest point made characters float when walking toward the camera: the front foot reaches
# far down the screen on one frame and lifts every other frame.)
$placeBy = if ($Vanish) { @($all[1]) } else { @($cycle | Where-Object { -not $_.Empty }) }
$ground = [int](($placeBy | Measure-Object MaxY -Average).Average)
$hip = ($placeBy | Measure-Object HipX -Average).Average
$idle = New-Object KeyedFrame "$root\art\$Character\idle_$Dir.png", $false
$idleHipOffset = $idle.HipX - $idle.W / 2

# Canvas: a bit taller than the other poses so jumps don't get cut off. The baseline sits
# 210 px below the canvas center, same as every other frame, so they all line up in Godot.
$W = $CanvasWidth; $H = $CanvasHeight; $baseline = $H / 2 + 210
$offX = ($W / 2 + $idleHipOffset) - $hip * $Scale
$offY = $baseline - ($ground + 1) * $Scale

$from = $null; $to = $null
if (-not $NoColorMatch) {
  $from = [KeyedFrame]::ColorStats([KeyedFrame[]]$placeBy)
  $sheet = New-Object KeyedFrame "$root\art\$Character\source\${Character}_sheet.png", $false
  $to = [KeyedFrame]::ColorStats([KeyedFrame[]]@($sheet))
}

$outDir = "$root\art\$Character\${Action}_$Dir"
New-Item -ItemType Directory -Force $outDir | Out-Null
Get-ChildItem $outDir -Filter "*.png*" | Remove-Item
$clipped = $false
for ($k = 0; $k -lt $Frames; $k++) {
  $f = $cycle[$k]
  if (-not $f.Empty -and $f.MinX*$Scale+$offX -lt 0 -or ($f.MaxX+1)*$Scale+$offX -gt $W -or $f.MinY*$Scale+$offY -lt 0) { $clipped = $true }
  $bmp = $f.Render($W, $H, $Scale, $offX, $offY, $from, $to)
  $name = "${Action}_${Dir}_$($k+1).png"
  $bmp.Save("$outDir\$name", [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
  Set-Content -Encoding ascii "$outDir\$name.import" "[remap]`r`n`r`nimporter=`"texture`"`r`ntype=`"CompressedTexture2D`"`r`n`r`n[params]`r`n`r`nmipmaps/generate=true`r`n"
}
if ($clipped) { Write-Warning "Some frames go past the canvas edge and got cut off" }
Write-Output ("{0}_{1}: {2} frames, scale {3:N3}, loop plays in {4:N2}s at 24 fps" -f $Action, $Dir, $Frames, $Scale, ($P / 24))
