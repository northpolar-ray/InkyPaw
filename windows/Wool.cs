using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Drawing.Drawing2D;
using System.Numerics;
using System.Runtime.InteropServices;

// Match the macOS material. Orthographic samples rotate in ball coordinates
// while the key light and the soft contact shadow stay in screen space.
internal sealed class Wool : IDisposable
{
    const int Size = 112;
    readonly int[] rgba = new int[Size * Size];
    readonly Bitmap texture = new(Size, Size, PixelFormat.Format32bppPArgb);
    Quaternion last;
    int color = -1;
    static readonly int[][] stops = [
        [0x801f40,0xc5355d,0xf4607c,0xffa295,0xffe1c8],
        [0x8e4218,0xcf741c,0xf9ad33,0xffda77,0xffefbf],
        [0x105462,0x198a91,0x41beb7,0x87e4cd,0xd5ffea],
        [0x462b76,0x7253ac,0x9c7ce4,0xd6affb,0xfde4ff]];
    readonly record struct Band(Vector3 Axis, float Center, float Pitch, int Count, float Tone)
    {
        public readonly Vector3 N = Vector3.Normalize(Axis);
        public readonly Vector3 Arc = Vector3.Normalize(Vector3.Cross(Vector3.Normalize(Axis), new(.23f, .04f, 1)));
    }
    static readonly Band[] bands = [
        new(new(-.55f,.76f,-.34f),.04f,.193f,4,.035f),
        new(new(.88f,.41f,.23f),.022f,.184f,5,.01f),
        new(new(.2f,.91f,.58f),-.06f,.18f,6,-.018f),
        new(new(-.92f,.22f,.61f),.1f,.184f,6,-.035f),
        new(new(.84f,.17f,-.36f),0,.19f,14,-.08f)];
    static readonly Vector3 key = Vector3.Normalize(new(-.48f, -.72f, .62f));
    static float Sample(Vector3 p, Vector3 light, float diffuse, float z)
    {
        float ambient = 0;
        foreach (var band in bands)
        {
            float h = Vector3.Dot(p, band.N), along = Vector3.Dot(p, band.Arc);
            float lane = (h - band.Center) / band.Pitch + .19f * along * along + band.Count * .5f;
            float gap = Math.Max(-lane, lane - band.Count);
            if (gap >= 0) { ambient = Math.Max(ambient, .18f * (1 - gap / .55f)); continue; }
            float f = (lane - MathF.Floor(lane)) * 2 - 1;
            float crown = MathF.Sqrt(Math.Max(0, 1 - f * f));
            float rim = (Vector3.Dot(light, band.N) - h * diffuse) / MathF.Sqrt(Math.Max(.05f, 1 - h * h));
            float twist = MathF.Atan2(along, Vector3.Dot(p, Vector3.Cross(band.Arc, band.N))) * 63 + lane * 4.7f;
            float valley = .4f * (1 - crown) + Math.Max(0, Math.Abs(f) - .83f) * .65f;
            float ridge = .095f * f * rim + .034f * MathF.Sin(f * 5 - .5f) + .025f * MathF.Cos(twist);
            return .52f + .27f * diffuse + band.Tone + .04f * z + (ridge - valley) * Math.Min(1, .2f + z * 1.6f) - ambient;
        }
        return .3f;
    }
    int Pigment(float amount)
    {
        float v = Math.Clamp(amount * 4, 0, 3.9999f);
        int i = (int)v, a = stops[color][i], b = stops[color][i + 1];
        int Mix(int shift)
        {
            int x = (a >> shift) & 255, y = (b >> shift) & 255;
            return (int)(x + (v - i) * (y - x));
        }
        return unchecked((int)0xff000000) | (Mix(16) << 16) | (Mix(8) << 8) | Mix(0);
    }
    public void Draw(Graphics g, Yarn toy, int shade)
    {
        if (color != shade || Math.Abs(Quaternion.Dot(last, toy.Spin)) < .999998f)
        {
            last = toy.Spin; color = shade;
            var inv = Quaternion.Inverse(last);
            var light = Vector3.Transform(key, inv);
            for (int j = 0; j < Size; j++) for (int i = 0; i < Size; i++)
            {
                float x = (i + .5f) * 2 / Size - 1, y = (j + .5f) * 2 / Size - 1;
                float d = 1 - x * x - y * y;
                if (d < -.08f) continue;
                var v = new Vector3(x, y, MathF.Sqrt(Math.Max(0, d)));
                rgba[j * Size + i] = Pigment(Sample(Vector3.Transform(v, inv), light, Vector3.Dot(key, v), v.Z));
            }
            var bits = texture.LockBits(new Rectangle(0, 0, Size, Size), ImageLockMode.WriteOnly, PixelFormat.Format32bppPArgb);
            try { Marshal.Copy(rgba, 0, bits.Scan0, rgba.Length); } finally { texture.UnlockBits(bits); }
        }
        float squash = toy.Squash + (toy.Held ? .07f : 0);
        float w = 19.5f * (1 + .6f * squash), h = 19.5f * (1 - squash);
        var r = new RectangleF(-w, (toy.Held ? -1.45f : 0) + 19 * squash - h, w * 2, h * 2);
        using var rim = new Pen(Color.FloralWhite, 3.4f);
        g.DrawEllipse(rim, r);
        using var path = new GraphicsPath();
        path.AddEllipse(r); g.SetClip(path);
        g.DrawImage(texture, r);
        g.ResetClip();
    }
    float sway = 1;
    public void Thread(Graphics g, Yarn ball, int shade, float dpi, double dt)
    {
        float u = Math.Clamp(-ball.Velocity.X / (150 * dpi), -1, 1);
        if (Math.Abs(u) < .25f) u = sway < 0 ? -1 : 1;
        sway += (u - sway) * (1 - MathF.Exp(-13 * (float)dt));
        using var shadow = new SolidBrush(Color.FromArgb(28, 46, 28, 38));
        g.FillEllipse(shadow, -16, 16, 33, 8);
        using var path = new GraphicsPath();
        float tug = Math.Clamp(-ball.Velocity.Y / (95 * dpi), -13, 13);
        path.AddBezier(4, 10, 11, 27, 26, 25, 32, 12 + tug);
        path.AddBezier(32, 12 + tug, 35, 3 + tug, 22, 5 + tug, 26, 15 + tug);
        path.AddBezier(26, 15 + tug, 32, 28 + tug, 43, 19 + tug, 50, 18 + tug);
        using var matrix = new Matrix();
        matrix.Scale(sway, 1); path.Transform(matrix);
        void Stroke(float width, Color tint)
        {
            using var p = new Pen(tint, width) { StartCap = LineCap.Round, EndCap = LineCap.Round, LineJoin = LineJoin.Round };
            g.DrawPath(p, path);
        }
        Stroke(4.6f, Color.FloralWhite);
        Stroke(2.65f, Color.FromArgb(stops[shade][1] | unchecked((int)0xff000000)));
        g.TranslateTransform(0, -.35f);
        Stroke(1.65f, Color.FromArgb(stops[shade][2] | unchecked((int)0xff000000)));
        Stroke(.7f, Color.FromArgb(stops[shade][3] | unchecked((int)0xff000000)));
    }
    public void Dispose() => texture.Dispose();
}
