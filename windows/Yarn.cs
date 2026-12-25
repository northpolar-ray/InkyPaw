using System;
using System.Drawing;
using System.Numerics;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

// Screen coordinates, y down. Contacts are resolved by the animation's actual
// footfall signal, never by guessing the Windows message timer's frame rate.
internal sealed class Yarn
{
    public Vector2 Position { get; private set; }
    public Vector2 Velocity { get; private set; }
    public Quaternion Spin { get; private set; } = Quaternion.Identity;
    public bool Held { get; private set; }
    public double Until { get; private set; }
    public bool Moving => Held || speed > 0 || Math.Abs(squash) > .001f;
    public float Squash => squash;
    float speed => Velocity.LengthSquared();
    Vector2 start, offset;
    double last, requestAt;
    float squash, spring;
    bool moved;
    int next;
    public Point Center => new((int)Math.Round(Position.X), (int)Math.Round(Position.Y));
    public bool Pursuing(double now) => Held || Until > now;
    public void Place(Vector2 point)
    {
        Position = point; Held = false; Velocity = Vector2.Zero; next = 0; Until = 0;
        squash = spring = 0; Spin = Quaternion.Identity;
    }
    public void Grab(Vector2 point, double time)
    {
        start = point; offset = Position - point; last = time; moved = false;
        Held = true; Velocity = Vector2.Zero; next = 0; Until = 0;
    }
    void Move(Vector2 delta, float dpi)
    {
        float length = delta.Length();
        if (length > .0001f)
        {
            var axis = new Vector3(-delta.Y, delta.X, 0) / length;
            Spin = Quaternion.Normalize(Quaternion.CreateFromAxisAngle(axis, length / (19.5f * dpi)) * Spin);
        }
        Position += delta;
    }
    public void Drag(Vector2 point, double time, float dpi)
    {
        if (!Held) return;
        float dt = Math.Clamp((float)(time - last), .006f, .08f);
        var delta = point + offset - Position;
        moved |= Vector2.Distance(start, point) > 3 * dpi;
        Velocity = Vector2.Lerp(Velocity, delta / dt, 1 - MathF.Exp(-36 * dt));
        Move(delta, dpi);
        last = time;
    }
    static Vector2 Inside(Vector2 p, Rectangle r, float scale)
    {
        var inset = new Vector2(24 * scale);
        return Vector2.Clamp(p, new Vector2(r.Left, r.Top) + inset, new Vector2(r.Right, r.Bottom) - inset);
    }
    Vector2 Inward(Rectangle r, float x, float y) =>
        new(Position.X < r.Left + r.Width * .5f ? x : -x, Position.Y < r.Top + r.Height * .5f ? y : -y);
    public void Drop(double now, Rectangle area, float dpi)
    {
        if (!Held) return;
        Held = false; Position = Inside(Position, area, dpi);
        if (!moved) Velocity = Inward(area, 605, 175) * dpi;
        else
        {
            Velocity *= MathF.Exp(-Math.Max(0, (float)(now - last) - .032f) * 20);
            if (now - last > .18 && Velocity.Length() < 42 * dpi) { Velocity = Vector2.Zero; return; }
            Velocity *= Math.Min(1, 1300 * dpi / Math.Max(.01f, Velocity.Length()));
        }
        next = 1; requestAt = now + .19; Until = now + 2.8; spring = 3.6f;
    }
    public void Cancel() { Until = 0; next = 0; }
    public int Tick(double now, double delta, Rectangle area, float dpi, Vector2 cat)
    {
        if (Held) return 0;
        float dt = Math.Clamp((float)delta, .001f, .06f);
        float decay = MathF.Exp(-3.45f * dt);
        var raw = Position + Velocity * ((1 - decay) / 3.45f);
        var clipped = Inside(raw, area, dpi);
        Move(clipped - Position, dpi);
        var v = Velocity * decay;
        if (raw.X != clipped.X) { v.X *= -.72f; spring = 4; }
        if (raw.Y != clipped.Y) { v.Y *= -.72f; spring = 4; }
        Velocity = v.Length() < 2 * dpi ? Vector2.Zero : v;
        float a = squash, b = (spring + 17 * a) / 32, y = MathF.Sin(dt * 32), x = MathF.Cos(dt * 32), d = MathF.Exp(-17 * dt);
        squash = Math.Clamp(d * (a * x + b * y), -.07f, .14f);
        spring = d * 32 * (b * x - a * y) - 17 * squash;
        if (!Pursuing(now)) { next = 0; return 0; }
        if (next != 0 && now >= requestAt && Vector2.Distance(cat, Position) < 105 * dpi)
        {
            requestAt = now + .62;
            return next;
        }
        return 0;
    }
    public void Hit(int paw, double now, Rectangle area, float dpi)
    {
        if (next == 0 || next != paw || !Pursuing(now)) return;
        if (paw == 1)
        {
            Velocity = Inward(area, 345, 122) * dpi;
            next = 3; requestAt = now + .34; spring = 5.3f;
        }
        else
        {
            Velocity = Vector2.Zero; spring = 7; next = 0; Until = now + .4;
        }
    }
}
