using System;
using System.Drawing;
using System.Drawing.Drawing2D;

// Lumi shares the skeletal pose, foot targets, tail motion and interaction
// timing with the classic cat. This renderer only changes the silhouette.
internal sealed partial class Cat
{
    static readonly Color LumiFur = Color.FromArgb(10, 8, 12);
    static readonly Color LumiLine = Color.FromArgb(38, 34, 42);
    static readonly Color LumiIris = Color.FromArgb(255, 247, 223);
    static readonly Color LumiPupil = Color.FromArgb(9, 7, 10);

    static PointF XY(V q) => new((float)q.x, (float)q.y);
    static PointF XY(double x, double y) => new((float)x, (float)y);
    static Pen RoundPen(Color color, float width) => new(color, width)
    {
        StartCap = LineCap.Round, EndCap = LineCap.Round, LineJoin = LineJoin.Round
    };

    static void Quadratic(GraphicsPath path, V a, V control, V b)
    {
        path.AddBezier(XY(a), XY(V.Mix(a, control, 2.0 / 3)), XY(V.Mix(b, control, 2.0 / 3)), XY(b));
    }

    static void Disk(Graphics g, Color color, double x, double y, double rx, double ry)
    {
        using var fill = new SolidBrush(color);
        g.FillEllipse(fill, (float)(x - rx), (float)(y - ry), (float)(2 * rx), (float)(2 * ry));
    }

    static void Cord(Graphics g, GraphicsPath path, float width, double opacity = 1)
    {
        if (opacity <= 0) return;
        using var edge = RoundPen(FadeColor(LumiLine, opacity), width + 1.5f);
        using var ink = RoundPen(FadeColor(LumiFur, opacity), width);
        g.DrawPath(edge, path);
        g.DrawPath(ink, path);
    }

    void DrawLumi(Graphics g)
    {
        // The larger head sits a little higher on the same neck.
        head = Place(p.head + V.Y * 2);
        double low = head.Dot(Axes.Camera.up) - p.offset.y;
        head += Axes.Camera.up * Math.Max(0, 20 - low);
        Shadow(g);
        double sit = Ease.Ramp(p.hips.y, 22, 14) * Ease.Ramp(p.chest.y, 19, 30);
        double lengthScale = .71 + .34 * sit;
        // Rest the wide face against the forepaws without turning the far eyelid edge-on.
        double yaw = p.yaw + p.look.x * (1 - .82 * p.snooze) - .24 * Math.Sin(2 * p.yaw) * sit;
        double reach = Math.Cos(yaw), profile = Math.Sin(yaw);
        double tilt = Math.Atan2(body.up.x, -body.up.y) - p.look.z;
        double width = Math.Sqrt(31.1 * 31.1 * reach * reach + 28.3 * 28.3 * profile * profile);
        using var contour = new GraphicsPath();
        using var spinePath = new GraphicsPath();
        using var tailPath = new GraphicsPath();
        using var limb = new GraphicsPath();
        using var halo = RoundPen(Color.FromArgb(112, 255, 255, 255), 2.55f);
        using var furBrush = new SolidBrush(LumiFur);

        var top = XY(0, -25.6);
        var right = XY(width, 1);
        var chin = XY(0, 25.7);
        var left = XY(-width, 1);
        contour.AddBezier(top, XY(width * .65, -25.6), XY(width, -15.5), right);
        contour.AddBezier(right, XY(width, 18.1), XY(width * .76, 25.7), chin);
        contour.AddBezier(chin, XY(-width * .76, 25.7), XY(-width, 18.1), left);
        contour.AddBezier(left, XY(-width, -15.5), XY(-width * .65, -25.6), top);
        contour.CloseFigure();
        var outlineState = g.Save();
        g.TranslateTransform((float)head.x, (float)head.y);
        g.RotateTransform((float)(tilt * 180 / Math.PI));
        g.DrawPath(halo, contour);
        g.Restore(outlineState);

        V last = hips;
        for (int i = 1; i <= Segments; i++)
        {
            var control = V.Mix(hips, tail[i - 1], lengthScale);
            var tip = V.Mix(hips, tail[i], lengthScale);
            var mid = V.Mix(control, tip, .5);
            Quadratic(tailPath, last, control, mid);
            last = mid;
        }
        tailPath.AddLine(XY(last), XY(V.Mix(hips, tail[Segments], lengthScale)));
        spinePath.AddLine(XY(hips), XY(chest));
        spinePath.AddLine(XY(chest), XY(head));
        float trunkWidth = (float)(28.4 + sit * 2);

        // Draw the pale outline first, so it never crosses a moving joint.
        halo.Width = 15.6f;
        g.DrawPath(halo, tailPath);
        halo.Width = trunkWidth + 3;
        g.DrawPath(halo, spinePath);
        Span<int> order = stackalloc int[4];
        for (int i = 0; i < 4; i++)
        {
            int j = i;
            while (j > 0 && paws[order[j - 1]].z > paws[i].z)
            {
                order[j] = order[j - 1];
                j--;
            }
            order[j] = i;
            MakeLimb(limb, i);
            halo.Width = (i < 2 ? 12.7f : 13.2f) + 3;
            g.DrawPath(halo, limb);
        }
        Cord(g, tailPath, 12.5f);
        for (int j = 0; j < 4; j++)
        {
            int i = order[j];
            if (j == 2) Cord(g, spinePath, trunkWidth);
            MakeLimb(limb, i);
            Cord(g, limb, i < 2 ? 12.7f : 13.2f);
        }

        var saved = g.Save();
        g.TranslateTransform((float)head.x, (float)head.y);
        g.RotateTransform((float)(tilt * 180 / Math.PI));
        DrawLumiEar(g, -1, reach, profile, furBrush);
        DrawLumiEar(g, 1, reach, profile, furBrush);
        using var edge = RoundPen(LumiLine, .95f);
        g.FillPath(furBrush, contour);
        g.DrawPath(edge, contour);
        g.SetClip(contour, CombineMode.Intersect);
        DrawLumiEye(g, -1, yaw, profile, width);
        DrawLumiEye(g, 1, yaw, profile, width);
        if (p.mouth > .02 && reach > .001)
        {
            double x = width * profile * .88, y = 13.7 + p.look.y * 8;
            Disk(g, Color.FromArgb(179, 69, 84), x, y, 4.8 * reach, p.mouth * 4.6);
            Disk(g, Color.FromArgb(255, 161, 170), x, y + 2.2 * p.mouth, 3.1 * reach, p.mouth * 1.9);
        }
        if (p.spinner > .01)
        {
            for (int i = 0; i < 9; i++)
            {
                double angle = i * Ease.Tau / 9;
                int gray = (int)(142 + 106 * Math.Cos(angle - 7.5 * beat));
                var dot = FadeColor(Color.FromArgb(gray, gray, gray), p.spinner);
                Disk(g, dot, 7 * profile + 5 * Math.Cos(angle), -18 + 3.5 * Math.Sin(angle), 1.5, 1.1);
            }
        }
        g.Restore(saved);

        // Depth blending prevents a pop when the tail or a raised paw crosses the cheek.
        Cord(g, tailPath, 12.5f, Ease.Limit((tail[Segments / 2].z - chest.z) / 8));
        for (int j = 0; j < 4; j++)
        {
            int i = order[j];
            if (i >= 2 || p.Foot(i).y <= 21) continue;
            double lift = Ease.Limit((p.Foot(i).y - 21) / 16) * Ease.Limit((paws[i].z - head.z + 8) / 10);
            limb.Reset();
            limb.AddLine(XY(V.Mix(paws[i], knees[i], .54)), XY(paws[i]));
            Cord(g, limb, 12.7f, lift);
        }
        Accents(g, true);
    }

    void MakeLimb(GraphicsPath limb, int i)
    {
        limb.Reset();
        var knee = knees[i] * .7 + (mounts[i] + paws[i]) * .15;
        Quadratic(limb, mounts[i], knee, paws[i]);
    }

    void DrawLumiEar(Graphics g, double side, double reach, double profile, Brush furBrush)
    {
        double bend = (side < 0 ? p.earR : p.earL) * (1 + side * .14);
        double overlap = Ease.Limit(1 - Math.Abs(side * reach * 30 - profile * 19) / 17);
        PointF Q(double x, double y, double depth)
        {
            double high = Ease.Limit((-y - 4) / 24);
            double dy = side * profile * 2.6 + Math.Sin(beat + side * .8) * .48 + overlap * 11;
            return XY(side * reach * (x + 3.7 * high * bend) - profile * depth, y + high * (dy + 5.3 * bend));
        }
        using var ear = new GraphicsPath();
        var tip = Q(33.6, -27.4, 22);
        var root = Q(24, 5, 11);
        ear.AddBezier(Q(7, -20, 1), Q(14, -24, 6), Q(28, -30, 16), tip);
        ear.AddBezier(tip, Q(39, -25, 29), Q(36, -6, 29), root);
        ear.AddLine(root, Q(9, -5, 1));
        ear.CloseFigure();
        using var outer = RoundPen(Color.FromArgb(112, 255, 255, 255), 2.45f);
        using var seamPen = RoundPen(LumiLine, .85f);
        g.DrawPath(outer, ear);
        g.FillPath(furBrush, ear);
        g.DrawPath(seamPen, ear);
        double visible = Ease.Limit((reach - side * profile * .28) * 3.5);
        if (visible <= .001) return;
        ear.Reset();
        var inner = Q(31.2, -23.4, 20);
        ear.AddBezier(Q(15, -17.5, 6), Q(21, -21, 10), Q(28, -25, 17), inner);
        ear.AddBezier(inner, Q(34, -22, 24), Q(33, -8, 26), Q(28, 0, 18));
        ear.CloseFigure();
        using var lining = new SolidBrush(FadeColor(Color.FromArgb(233, 225, 185), visible));
        g.FillPath(lining, ear);
    }

    void DrawLumiEye(Graphics g, double side, double yaw, double profile, double width)
    {
        double angle = yaw + side * .566, facing = Math.Cos(angle);
        if (facing <= .001) return;
        double edge = Ease.Limit(1 - facing / .39);
        double x = width * (.85 + .075 * edge * edge) * Math.Sin(angle);
        double y = 1.7 + 1.6 * (facing - .88) + 8 * p.look.y + 1.5 * p.gazeY;
        double close = Ease.Limit(Math.Max(1 - p.open, p.happy));
        double arc = 5.1 - 11.6 * Ease.Limit(p.happy);
        var saved = g.Save();
        g.TranslateTransform((float)x, (float)y);
        g.ScaleTransform((float)(Math.Min(1, facing * 1.185) * width / 31.1), (float)(1 - edge * .15));
        if (p.dizzy > .08)
        {
            using var pen = RoundPen(LumiIris, 1.85f);
            using var spiral = new GraphicsPath();
            var previous = PointF.Empty;
            for (int i = 1; i <= 45; i++)
            {
                double a = i * .43 + 2 * beat;
                var next = XY(Math.Cos(a) * i * .239, Math.Sin(a) * i * .239);
                spiral.AddLine(previous, next);
                previous = next;
            }
            g.DrawPath(pen, spiral);
        }
        else if (close > .96)
        {
            using var lid = RoundPen(LumiIris, 1.84f);
            g.DrawBezier(lid, XY(-10.8, 0), XY(-3.6, 2 * arc / 3), XY(3.6, 2 * arc / 3), XY(10.8, 0));
        }
        else
        {
            if (close > .001)
            {
                // Clip the two eyelids across the iris, keeping the pupil round.
                double gap = 18.7 * (1 - close), bend = close * arc;
                using var mask = new GraphicsPath();
                Quadratic(mask, new V(-14, -gap, 0), new V(0, bend - gap, 0), new V(14, -gap, 0));
                Quadratic(mask, new V(14, gap, 0), new V(0, bend + gap, 0), new V(-14, gap, 0));
                mask.CloseFigure();
                g.SetClip(mask, CombineMode.Intersect);
            }
            double interest = Ease.Limit(p.slapL + p.slapR + p.spark * .12);
            double dx = Ease.Bound(profile * .75 + p.gazeX * .55, -1, 1);
            double dy = Ease.Bound(p.gazeY + p.look.y + interest * .56, -1, 1);
            Disk(g, LumiIris, 0, 0, 12.75 + .42 * interest, 15.53 + .7 * interest);
            Disk(g, LumiPupil, 1.82 * dx, 1.65 * dy, 7.78 + .43 * interest, 10.68 + .55 * interest);
        }
        g.Restore(saved);
    }
}
