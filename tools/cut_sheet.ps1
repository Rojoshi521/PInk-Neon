# Cuts every piece out of an asset sheet (many objects on a soft, dark, smooth background).
#
#  1. The background is found by flooding in from the edges through smooth areas (the background
#     is a soft gradient; objects have sharp outlines that stop the flood).
#  2. Background showing through gaps (between fence bars, railings...) is found too: smooth
#     patches that match the surrounding background color.
#  3. What's left is split into pieces; little bits close to a bigger piece (puddle splashes,
#     loose rubbish) stay with it.
#  4. Each piece is saved as art\tiles\<name>\<name>_NN.png (numbered left-to-right, top-to-bottom)
#     and a numbered overview is saved as art\tiles\<name>\_index.png.
#
# Usage: powershell -File tools\cut_sheet.ps1 -Sheet "C:\...\walls.png" -Name walls
param(
  [Parameter(Mandatory)] [string] $Sheet,
  [Parameter(Mandatory)] [string] $Name,
  [int] $Smooth = 7,       # max color step between neighboring background pixels
  [int] $Match = 14,       # how close a see-through gap must be to the background color
  [int] $Group = 3,        # bits closer than about twice this (pixels) belong to the same piece
  [int] $MinPiece = 500,   # pieces smaller than this many pixels are dropped
  [string] $SplitX = "",   # optional: comma-separated cut lines "x" or "x@top-bottom" where touching pieces get cut apart
  [int] $Peel = 18,        # peel soft shadows/glows off the edges: edge pixels this close to the background color (0 = off)
  [string] $Boxes = "",    # optional: hand-picked pieces instead of automatic ones: "name:x0,y0,x1,y1;name2:..." (sheet pixels)
  [switch] $KeepMain       # with -Boxes: drop small stray bits (from neighbors) inside each box
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$outDir = "$root\art\tiles\$Name"
if (Test-Path $outDir) { Get-ChildItem $outDir -Filter "*.png*" | Remove-Item -Force }
New-Item -ItemType Directory -Force $outDir | Out-Null
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Collections.Generic; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class SheetCutter {
  static int W, H, S; static byte[] B;
  static int D(int a, int b) { return Math.Max(Math.Abs(B[a]-B[b]), Math.Max(Math.Abs(B[a+1]-B[b+1]), Math.Abs(B[a+2]-B[b+2]))); }
  public static List<string> Cut(string inPath, string outDir, string indexPath, string name, int smooth, int match, int group, int minPiece, int[] splitX, int[] splitY0, int[] splitY1, int peel, string boxes, bool keepMain) {
    var src = new Bitmap(inPath); W = src.Width; H = src.Height;
    var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb);
    using (var g = Graphics.FromImage(bmp)) g.DrawImage(src, 0, 0, W, H);
    src.Dispose();
    var d = bmp.LockBits(new Rectangle(0,0,W,H), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
    S = d.Stride; B = new byte[S*H]; Marshal.Copy(d.Scan0, B, 0, B.Length); bmp.UnlockBits(d);
    var bg = new bool[W*H]; var q = new Queue<int>();
    // 1. flood from the border through smooth steps
    for (int x=0;x<W;x++) { bg[x]=true; q.Enqueue(x); bg[(H-1)*W+x]=true; q.Enqueue((H-1)*W+x); }
    for (int y=0;y<H;y++) { bg[y*W]=true; q.Enqueue(y*W); bg[y*W+W-1]=true; q.Enqueue(y*W+W-1); }
    int[] dx = {1,-1,0,0}, dy = {0,0,1,-1};
    while (q.Count>0) { int k=q.Dequeue(); int x=k%W, y=k/W; int a=y*S+x*4;
      for (int i=0;i<4;i++) { int nx=x+dx[i], ny=y+dy[i]; if (nx<0||ny<0||nx>=W||ny>=H) continue; int nk=ny*W+nx; if (bg[nk]) continue;
        if (D(a, ny*S+nx*4) <= smooth) { bg[nk]=true; q.Enqueue(nk); } } }
    // 2. background color estimate on a coarse grid
    int C = 16, gw = (W+C-1)/C, gh = (H+C-1)/C;
    var est = new double[gw*gh*3]; var cnt = new int[gw*gh];
    for (int y=0;y<H;y++) for (int x=0;x<W;x++) if (bg[y*W+x]) { int c=(y/C)*gw+x/C; int a=y*S+x*4; est[c*3]+=B[a]; est[c*3+1]+=B[a+1]; est[c*3+2]+=B[a+2]; cnt[c]++; }
    var have = new bool[gw*gh];
    for (int c=0;c<gw*gh;c++) if (cnt[c]>8) { est[c*3]/=cnt[c]; est[c*3+1]/=cnt[c]; est[c*3+2]/=cnt[c]; have[c]=true; }
    for (int pass=0; pass<200; pass++) { bool any=false; var nh=(bool[])have.Clone();
      for (int cy=0;cy<gh;cy++) for (int cx=0;cx<gw;cx++) { int c=cy*gw+cx; if (have[c]) continue; double r=0,g2=0,b2=0; int n=0;
        for (int j=-1;j<=1;j++) for (int i=-1;i<=1;i++) { int xx=cx+i, yy=cy+j; if (xx<0||yy<0||xx>=gw||yy>=gh) continue; int cc=yy*gw+xx; if (!have[cc]) continue; r+=est[cc*3]; g2+=est[cc*3+1]; b2+=est[cc*3+2]; n++; }
        if (n>0) { est[c*3]=r/n; est[c*3+1]=g2/n; est[c*3+2]=b2/n; nh[c]=true; any=true; } }
      have=nh; if (!any) break; }
    // 3. see-through gaps: smooth patches close to the background color
    var cand = new bool[W*H];
    for (int y=1;y<H-1;y++) for (int x=1;x<W-1;x++) { int k=y*W+x; if (bg[k]) continue; int a=y*S+x*4;
      double fx = Math.Min(Math.Max((x+0.5)/C-0.5,0),gw-1), fy = Math.Min(Math.Max((y+0.5)/C-0.5,0),gh-1);
      int x0=(int)fx, y0=(int)fy, x1=Math.Min(x0+1,gw-1), y1=Math.Min(y0+1,gh-1); double tx=fx-x0, ty=fy-y0; bool ok=true;
      for (int ch=0; ch<3 && ok; ch++) { double e = (est[(y0*gw+x0)*3+ch]*(1-tx)+est[(y0*gw+x1)*3+ch]*tx)*(1-ty) + (est[(y1*gw+x0)*3+ch]*(1-tx)+est[(y1*gw+x1)*3+ch]*tx)*ty;
        if (Math.Abs(B[a+ch] - e) > match) ok=false; }
      if (!ok) continue;
      bool sm=true; for (int i=0;i<4;i++) if (D(a,(y+dy[i])*S+(x+dx[i])*4) > smooth) { sm=false; break; }
      if (sm) cand[k]=true; }
    var seen = new bool[W*H]; var region = new List<int>();
    for (int s0=0;s0<W*H;s0++) { if (!cand[s0] || seen[s0]) continue; region.Clear(); seen[s0]=true; q.Enqueue(s0);
      while (q.Count>0) { int k=q.Dequeue(); region.Add(k); int x=k%W, y=k/W;
        for (int i=0;i<4;i++) { int nx=x+dx[i], ny=y+dy[i]; if (nx<0||ny<0||nx>=W||ny>=H) continue; int nk=ny*W+nx; if (cand[nk] && !seen[nk]) { seen[nk]=true; q.Enqueue(nk); } } }
      if (region.Count >= 12) foreach (int k in region) bg[k]=true; }
    // grow the gap regions by one pixel into their soft edges
    var bg2 = (bool[])bg.Clone();
    for (int y=1;y<H-1;y++) for (int x=1;x<W-1;x++) { int k=y*W+x; if (bg[k]) continue; int a=y*S+x*4;
      for (int i=0;i<4;i++) { int nk=(y+dy[i])*W+x+dx[i]; if (bg[nk] && D(a,(y+dy[i])*S+(x+dx[i])*4) <= smooth*2) { bg2[k]=true; break; } } }
    bg = bg2;
    // peel soft shadows / glows: edge pixels close to the background color, working inward
    if (peel > 0) {
      Func<int,int,bool> nearBg = (x, y) => {
        double fx = Math.Min(Math.Max((x+0.5)/C-0.5,0),gw-1), fy = Math.Min(Math.Max((y+0.5)/C-0.5,0),gh-1);
        int x0=(int)fx, y0=(int)fy, x1=Math.Min(x0+1,gw-1), y1=Math.Min(y0+1,gh-1); double tx=fx-x0, ty=fy-y0; int a=y*S+x*4;
        for (int ch=0; ch<3; ch++) { double e = (est[(y0*gw+x0)*3+ch]*(1-tx)+est[(y0*gw+x1)*3+ch]*tx)*(1-ty) + (est[(y1*gw+x0)*3+ch]*(1-tx)+est[(y1*gw+x1)*3+ch]*tx)*ty;
          if (Math.Abs(B[a+ch] - e) > peel) return false; }
        return true; };
      for (int y=1;y<H-1;y++) for (int x=1;x<W-1;x++) { int k=y*W+x; if (bg[k]) continue;
        if ((bg[k-1]||bg[k+1]||bg[k-W]||bg[k+W]) && nearBg(x,y)) { bg[k]=true; q.Enqueue(k); } }
      while (q.Count>0) { int k=q.Dequeue(); int x=k%W, y=k/W;
        for (int i=0;i<4;i++) { int nx=x+dx[i], ny=y+dy[i]; if (nx<1||ny<1||nx>=W-1||ny>=H-1) continue; int nk=ny*W+nx; if (!bg[nk] && nearBg(nx,ny)) { bg[nk]=true; q.Enqueue(nk); } } }
    }
    // remove specks: little islands of leftover noise in the background
    { var sl = new int[W*H]; var comp = new List<int>(); int[] ex = {1,-1,0,0,1,1,-1,-1}, ey = {0,0,1,-1,1,-1,1,-1};
      for (int s0=0;s0<W*H;s0++) { if (bg[s0] || sl[s0]!=0) continue; comp.Clear(); sl[s0]=1; q.Enqueue(s0);
        while (q.Count>0) { int k=q.Dequeue(); comp.Add(k); int x=k%W, y=k/W;
          for (int i=0;i<8;i++) { int nx=x+ex[i], ny=y+ey[i]; if (nx<0||ny<0||nx>=W||ny>=H) continue; int nk=ny*W+nx; if (!bg[nk] && sl[nk]==0) { sl[nk]=1; q.Enqueue(nk); } } }
        if (comp.Count < 60) foreach (int k in comp) bg[k]=true; } }
    if (System.Environment.GetEnvironmentVariable("CUT_DEBUG") == "1") { var mb = new Bitmap(W,H); for (int y=0;y<H;y++) for (int x=0;x<W;x++) mb.SetPixel(x,y, bg[y*W+x] ? Color.Black : Color.White); mb.Save(indexPath + ".mask.png"); mb.Dispose(); }
    for (int si=0; si<splitX.Length; si++) { int sx=splitX[si]; for (int y=Math.Max(0,splitY0[si]); y<=Math.Min(H-1,splitY1[si]); y++) for (int x=Math.Max(0,sx-group-1); x<=Math.Min(W-1,sx+group+1); x++) bg[y*W+x]=true; }
    // 4. group foreground into pieces (dilate, label)
    var lab = new int[W*H]; int nlab=0;
    var near = new bool[W*H];
    for (int y=0;y<H;y++) for (int x=0;x<W;x++) if (!bg[y*W+x]) {
      for (int j=-group;j<=group;j+=Math.Max(1,group/3)) for (int i=-group;i<=group;i+=Math.Max(1,group/3)) { int xx=x+i, yy=y+j; if (xx>=0&&yy>=0&&xx<W&&yy<H) near[yy*W+xx]=true; } }
    for (int s0=0;s0<W*H;s0++) { if (!near[s0] || lab[s0]!=0) continue; nlab++; lab[s0]=nlab; q.Enqueue(s0);
      while (q.Count>0) { int k=q.Dequeue(); int x=k%W, y=k/W;
        for (int i=0;i<4;i++) { int nx=x+dx[i], ny=y+dy[i]; if (nx<0||ny<0||nx>=W||ny>=H) continue; int nk=ny*W+nx; if (near[nk] && lab[nk]==0) { lab[nk]=nlab; q.Enqueue(nk); } } } }
    var minX=new int[nlab+1]; var minY=new int[nlab+1]; var maxX=new int[nlab+1]; var maxY=new int[nlab+1]; var npx=new int[nlab+1];
    for (int i=1;i<=nlab;i++) { minX[i]=W; minY[i]=H; maxX[i]=-1; maxY[i]=-1; }
    for (int y=0;y<H;y++) for (int x=0;x<W;x++) { int k=y*W+x; if (bg[k]) continue; int l=lab[k]; npx[l]++; if (x<minX[l]) minX[l]=x; if (x>maxX[l]) maxX[l]=x; if (y<minY[l]) minY[l]=y; if (y>maxY[l]) maxY[l]=y; }
    if (boxes != "") {
      // Hand-picked boxes: everything that isn't background inside each box.
      var binfo = new List<string>();
      var bidx = new Bitmap(W, H, PixelFormat.Format32bppArgb);
      using (var g = Graphics.FromImage(bidx)) { g.Clear(Color.FromArgb(40,90,110));
        foreach (string entry in boxes.Split(new[]{';'}, StringSplitOptions.RemoveEmptyEntries)) {
          var parts = entry.Split(':'); var c = parts[1].Split(',');
          int x0=Math.Max(0,int.Parse(c[0])), y0=Math.Max(0,int.Parse(c[1])), x1=Math.Min(W-1,int.Parse(c[2])), y1=Math.Min(H-1,int.Parse(c[3]));
          var inPiece = new bool[W*H];
          for (int y=y0;y<=y1;y++) for (int x=x0;x<=x1;x++) if (!bg[y*W+x]) inPiece[y*W+x]=true;
          if (keepMain) {
            var cl = new int[W*H]; var sizes = new List<int>(); sizes.Add(0); var qq = new Queue<int>();
            for (int y=y0;y<=y1;y++) for (int x=x0;x<=x1;x++) { int s0=y*W+x; if (!inPiece[s0] || cl[s0]!=0) continue; int id=sizes.Count; int cnt2=0; cl[s0]=id; qq.Enqueue(s0);
              while (qq.Count>0) { int k=qq.Dequeue(); cnt2++; int kx=k%W, ky=k/W;
                for (int j2=-1;j2<=1;j2++) for (int i2=-1;i2<=1;i2++) { int nx=kx+i2, ny=ky+j2; if (nx<x0||ny<y0||nx>x1||ny>y1) continue; int nk=ny*W+nx; if (inPiece[nk] && cl[nk]==0) { cl[nk]=id; qq.Enqueue(nk); } } }
              sizes.Add(cnt2); }
            int big=0; foreach (int sz in sizes) big=Math.Max(big,sz);
            for (int y=y0;y<=y1;y++) for (int x=x0;x<=x1;x++) { int k=y*W+x; if (inPiece[k] && sizes[cl[k]] < big*0.05) inPiece[k]=false; }
          }
          int bx0=x1, by0=y1, bx1=x0, by1=y0;
          for (int y=y0;y<=y1;y++) for (int x=x0;x<=x1;x++) if (inPiece[y*W+x]) { if (x<bx0) bx0=x; if (x>bx1) bx1=x; if (y<by0) by0=y; if (y>by1) by1=y; }
          if (bx1 < bx0) continue;
          int pw=bx1-bx0+1, ph=by1-by0+1; var piece = new Bitmap(pw, ph, PixelFormat.Format32bppArgb);
          var pd = piece.LockBits(new Rectangle(0,0,pw,ph), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb); var PB = new byte[pd.Stride*ph];
          for (int y=by0;y<=by1;y++) for (int x=bx0;x<=bx1;x++) { if (!inPiece[y*W+x]) continue; int a=y*S+x*4, o=(y-by0)*pd.Stride+(x-bx0)*4; PB[o]=B[a]; PB[o+1]=B[a+1]; PB[o+2]=B[a+2]; PB[o+3]=255; }
          Marshal.Copy(PB,0,pd.Scan0,PB.Length); piece.UnlockBits(pd);
          string fn = name + "_" + parts[0] + ".png"; piece.Save(System.IO.Path.Combine(outDir, fn), ImageFormat.Png); g.DrawImage(piece, bx0, by0); piece.Dispose();
          using (var f = new Font("Arial", 11, FontStyle.Bold)) { g.DrawRectangle(Pens.Yellow, bx0, by0, pw, ph); g.DrawString(parts[0], f, Brushes.Yellow, bx0+1, by0+1); }
          binfo.Add(String.Format("{0}: {1}x{2} at {3},{4}", fn, pw, ph, bx0, by0)); } }
      bidx.Save(indexPath, ImageFormat.Png); bidx.Dispose(); bmp.Dispose(); return binfo;
    }
    var pieces = new List<int>(); for (int i=1;i<=nlab;i++) if (npx[i] >= minPiece) pieces.Add(i);
    // order: rows (by center y, bands of 1/12 height), then x
    double band = H/12.0;
    pieces.Sort((a2,b3) => { int ra=(int)(((minY[a2]+maxY[a2])/2)/band), rb=(int)(((minY[b3]+maxY[b3])/2)/band); if (Math.Abs(ra-rb)>1) return ra.CompareTo(rb); int ca=(minY[a2]+maxY[a2])/2, cb=(minY[b3]+maxY[b3])/2; if (Math.Abs(ca-cb) > band*1.5) return ca.CompareTo(cb); return minX[a2].CompareTo(minX[b3]); });
    var info = new List<string>(); int num=0;
    var idx = new Bitmap(W, H, PixelFormat.Format32bppArgb);
    using (var g = Graphics.FromImage(idx)) {
      g.Clear(Color.FromArgb(40,90,110));
      foreach (int l in pieces) { num++;
        int x0=Math.Max(0,minX[l]-2), y0=Math.Max(0,minY[l]-2), x1=Math.Min(W-1,maxX[l]+2), y1=Math.Min(H-1,maxY[l]+2);
        int pw=x1-x0+1, ph=y1-y0+1;
        var piece = new Bitmap(pw, ph, PixelFormat.Format32bppArgb);
        var pd = piece.LockBits(new Rectangle(0,0,pw,ph), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
        var PB = new byte[pd.Stride*ph];
        for (int y=y0;y<=y1;y++) for (int x=x0;x<=x1;x++) { int k=y*W+x; if (bg[k] || lab[k]!=l) continue; int a=y*S+x*4, o=(y-y0)*pd.Stride+(x-x0)*4;
          PB[o]=B[a]; PB[o+1]=B[a+1]; PB[o+2]=B[a+2]; PB[o+3]=255; }
        Marshal.Copy(PB,0,pd.Scan0,PB.Length); piece.UnlockBits(pd);
        string fn = String.Format("{0}_{1:D2}.png", name, num);
        piece.Save(System.IO.Path.Combine(outDir, fn), ImageFormat.Png);
        g.DrawImage(piece, x0, y0);
        piece.Dispose();
        using (var f = new Font("Arial", 18, FontStyle.Bold)) { g.FillRectangle(Brushes.Black, x0, y0, 34, 24); g.DrawString(num.ToString(), f, Brushes.Yellow, x0+1, y0+1); }
        info.Add(String.Format("{0}: {1}x{2} at {3},{4}", fn, pw, ph, x0, y0));
      }
    }
    idx.Save(indexPath, ImageFormat.Png); idx.Dispose(); bmp.Dispose();
    return info;
  }
}
'@
New-Item -ItemType Directory -Force "$root\art_reference\tile_index" | Out-Null
$sx = @(); $sy0 = @(); $sy1 = @()
foreach ($e in $SplitX.Split(",", [StringSplitOptions]::RemoveEmptyEntries)) {
  if ($e -match '^(\d+)@(\d+)-(\d+)$') { $sx += [int]$Matches[1]; $sy0 += [int]$Matches[2]; $sy1 += [int]$Matches[3] } else { $sx += [int]$e; $sy0 += 0; $sy1 += 100000 } }
$info = [SheetCutter]::Cut((Resolve-Path $Sheet).Path, $outDir, "$root\art_reference\tile_index\$Name.png", $Name, $Smooth, $Match, $Group, $MinPiece, [int[]]$sx, [int[]]$sy0, [int[]]$sy1, $Peel, $Boxes, $KeepMain.IsPresent)
Write-Output "$Name : $($info.Count) pieces"
$info | ForEach-Object { "  $_" }
