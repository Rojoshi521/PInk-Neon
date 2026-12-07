// Helpers for building maps out of cut-out art pieces (used by tools\build_alley.ps1).
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class MapTools {
  // Re-draws a piece at game size and angle:
  //   x' = s * x            (or s * (W - x) when flipped)
  //   y' = s * q * y + k * x'   (q squashes vertically, k tilts so slanted edges match the game's 2:1 angle)
  // Returns {offsetX, offsetY, width, height}: a source point p lands at (x', y') + offset in the new image.
  public static double[] Bake(string src, string dst, double s, double q, double k, bool flip, int cropRight) {
    using (var img0 = new Bitmap(src)) {
      int W = img0.Width - Math.Max(0, cropRight), H = img0.Height;
      Bitmap img = img0.Clone(new Rectangle(0, 0, W, H), PixelFormat.Format32bppArgb);
      double[] xs = new double[4], ys = new double[4];
      double[,] c = { {0,0}, {W,0}, {0,H}, {W,H} };
      for (int i = 0; i < 4; i++) { double xp = flip ? s * (W - c[i,0]) : s * c[i,0]; xs[i] = xp; ys[i] = s * q * c[i,1] + k * xp; }
      double minX = Math.Min(Math.Min(xs[0], xs[1]), Math.Min(xs[2], xs[3])), minY = Math.Min(Math.Min(ys[0], ys[1]), Math.Min(ys[2], ys[3]));
      double maxX = Math.Max(Math.Max(xs[0], xs[1]), Math.Max(xs[2], xs[3])), maxY = Math.Max(Math.Max(ys[0], ys[1]), Math.Max(ys[2], ys[3]));
      int ow = (int)Math.Ceiling(maxX - minX) + 2, oh = (int)Math.Ceiling(maxY - minY) + 2;
      using (var outBmp = new Bitmap(ow, oh, PixelFormat.Format32bppArgb))
      using (var g = Graphics.FromImage(outBmp)) {
        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
        g.PixelOffsetMode = PixelOffsetMode.HighQuality;
        g.CompositingMode = CompositingMode.SourceCopy;
        // matrix: [m11 m12; m21 m22] with x' = m11 x + m21 y + dx, y' = m12 x + m22 y + dy
        double fx = flip ? -s : s, fdx = flip ? s * W : 0;
        var m = new Matrix((float)fx, (float)(k * fx), 0f, (float)(s * q), (float)(fdx - minX + 1), (float)(k * fdx - minY + 1));
        g.Transform = m;
        using (var ia = new ImageAttributes()) { ia.SetWrapMode(WrapMode.TileFlipXY);
          g.DrawImage(img, new Rectangle(0, 0, W, H), 0, 0, W, H, GraphicsUnit.Pixel, ia); }
        outBmp.Save(dst, ImageFormat.Png);
      }
      img.Dispose();
      return new double[] { -minX + 1, -minY + 1, ow, oh };
    }
  }

  static byte[] Load(string path, out int W, out int H, out int S) {
    using (var bmp = new Bitmap(path)) {
      W = bmp.Width; H = bmp.Height;
      var d = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
      S = d.Stride; var B = new byte[S * H]; Marshal.Copy(d.Scan0, B, 0, B.Length); bmp.UnlockBits(d); return B;
    }
  }

  // Straight line (y = a + b x) through the lowest (bottom=true) or highest opaque pixel of each
  // column between fractions f0..f1 of the width. Returns {a, b}.
  public static double[] FitEdge(string path, double f0, double f1, bool bottom) {
    int W, H, S; var B = Load(path, out W, out H, out S);
    var px = new List<double>(); var py = new List<double>();
    for (int x = (int)(W * f0); x <= (int)(W * f1); x++) {
      int found = -1;
      if (bottom) { for (int y = H - 1; y >= 0; y--) if (B[y * S + x * 4 + 3] > 128) { found = y; break; } }
      else { for (int y = 0; y < H; y++) if (B[y * S + x * 4 + 3] > 128) { found = y; break; } }
      if (found >= 0) { px.Add(x); py.Add(found); }
    }
    // fit, then refit ignoring the worst 20% (pipes, boxes sticking out)
    double[] ab = Fit(px, py);
    var res = new List<KeyValuePair<double,int>>();
    for (int i = 0; i < px.Count; i++) res.Add(new KeyValuePair<double,int>(Math.Abs(py[i] - (ab[0] + ab[1] * px[i])), i));
    res.Sort((p1, p2) => p1.Key.CompareTo(p2.Key));
    var qx = new List<double>(); var qy = new List<double>();
    for (int i = 0; i < res.Count * 8 / 10; i++) { qx.Add(px[res[i].Value]); qy.Add(py[res[i].Value]); }
    return Fit(qx, qy);
  }

  static double[] Fit(List<double> x, List<double> y) {
    int n = x.Count; double sx = 0, sy = 0, sxx = 0, sxy = 0;
    for (int i = 0; i < n; i++) { sx += x[i]; sy += y[i]; sxx += x[i] * x[i]; sxy += x[i] * y[i]; }
    double b = (n * sxy - sx * sy) / Math.Max(1e-9, n * sxx - sx * sx), a = (sy - b * sx) / n;
    return new double[] { a, b };
  }

  public static int[] Size(string path) { using (var b = new Bitmap(path)) return new int[] { b.Width, b.Height }; }

  // Paints several images into one (each at its x, y), keeping only what's inside a polygon, and
  // tints the result (r, g, b multipliers). Used to make a roof surface from floor slabs.
  public static void Composite(string dst, int w, int h, string[] imgs, double[] xs, double[] ys, double[] polyX, double[] polyY, double tr, double tg, double tb) {
    using (var outBmp = new Bitmap(w, h, PixelFormat.Format32bppArgb))
    using (var g = Graphics.FromImage(outBmp)) {
      g.Clear(Color.Transparent);
      var pts = new PointF[polyX.Length];
      for (int i = 0; i < pts.Length; i++) pts[i] = new PointF((float)polyX[i], (float)polyY[i]);
      using (var path = new GraphicsPath()) {
        path.AddPolygon(pts);
        g.SetClip(path);
        var cm = new ColorMatrix(new float[][] {
          new float[] { (float)tr, 0, 0, 0, 0 }, new float[] { 0, (float)tg, 0, 0, 0 }, new float[] { 0, 0, (float)tb, 0, 0 },
          new float[] { 0, 0, 0, 1, 0 }, new float[] { 0, 0, 0, 0, 1 } });
        using (var ia = new ImageAttributes()) {
          ia.SetColorMatrix(cm);
          for (int i = 0; i < imgs.Length; i++) using (var im = new Bitmap(imgs[i]))
            g.DrawImage(im, new Rectangle((int)Math.Round(xs[i]), (int)Math.Round(ys[i]), im.Width, im.Height), 0, 0, im.Width, im.Height, GraphicsUnit.Pixel, ia);
        }
      }
      outBmp.Save(dst, ImageFormat.Png);
    }
  }

  // Base corners of an object standing on the floor, from its outline: left, front (lowest) and
  // right corners, looking only at columns whose bottom is in the lower part of the image.
  // Returns {Lx, Ly, Fx, Fy, Rx, Ry, top}.
  public static double[] Footprint(string path, double lower) {
    int W, H, S; var B = Load(path, out W, out H, out S);
    var bottom = new int[W]; int top = H;
    for (int x = 0; x < W; x++) { bottom[x] = -1; for (int y = H - 1; y >= 0; y--) if (B[y * S + x * 4 + 3] > 128) { bottom[x] = y; break; } }
    for (int y = 0; y < H && top == H; y++) for (int x = 0; x < W; x++) if (B[y * S + x * 4 + 3] > 128) { top = y; break; }
    int lx = -1, rx = -1, fx = 0;
    for (int x = 0; x < W; x++) if (bottom[x] > H * lower) { if (lx < 0) lx = x; rx = x; }
    for (int x = 0; x < W; x++) if (bottom[x] > bottom[fx]) fx = x;
    if (lx < 0) { lx = 0; rx = W - 1; }
    return new double[] { lx, bottom[lx], fx, bottom[fx], rx, bottom[rx], top };
  }
}
