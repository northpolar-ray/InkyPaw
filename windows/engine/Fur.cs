// Adapted from PawCursor, copyright (c) 2026 miniongk. See licenses/PawCursor-MIT.txt.
using System;

internal sealed partial class Cat
{
    static int RGB(int c) { return c | unchecked((int)0xff000000); }
    static int Blend(int a, int b, double f)
    {
        int w = (int)(255 * Ease.Limit(f) + .5);
        int r = ((a >> 16 & 255) * (255 - w) + (b >> 16 & 255) * w + 127) / 255;
        int g = ((a >> 8 & 255) * (255 - w) + (b >> 8 & 255) * w + 127) / 255;
        int v = ((a & 255) * (255 - w) + (b & 255) * w + 127) / 255;
        return RGB(r << 16 | g << 8 | v);
    }
    static readonly int fur = RGB(0x100f15), seam = RGB(0x34303b), iris = RGB(0xffcb49),
        lid = iris, border = RGB(0xfcfbf7), pupil = RGB(0x08070f), peach = RGB(0xff918b),
        shadeHi = RGB(0x29263a), shadeLo = RGB(0x050409);
    V leftEye, rightEye;
    double eyeSize;
    void Palette()
    {
        eyeSize = 5.32 + .25 * p.spark;
        double turn = p.gazeX * .12;
        double eyeY = 1.94 + Ease.Bound(p.gazeY, -1, 1) * 1.43;
        double h = Math.Sqrt(1 - eyeY * eyeY / 256);
        leftEye = new V(20.8 * h * Math.Sin(.485 + turn), eyeY, 17.2 * h * Math.Cos(.485 + turn));
        rightEye = new V(20.8 * h * Math.Sin(turn - .485), eyeY, 17.2 * h * Math.Cos(turn - .485));
    }
    static int Velvet(int color, double shade)
    {
        return shade > 0 ? Blend(color, shadeHi, shade * .46) : Blend(color, shadeLo, -shade * .18);
    }
    int Pigment(V q, int id, double shade)
    {
        if (id == Skull) return Mask(face.Inverse(q - head) / headSize, shade);
        if (id == Ear)
        {
            V t = face.Inverse(q - head) / headSize;
            if (t.y > 16 && t.y < 28.5 && t.z > 1.7 && Math.Abs(Math.Abs(t.x) - 12.4) < (28.6 - t.y) * .34 && (Math.Abs(t.x) - 12.4) * (Math.Abs(t.x) - 12.4) + (t.y - 20) * (t.y - 20) * .23 < 13)
                return Blend(fur, peach, .7);
        }
        if (id >= Tip && id < Tail)
        {
            int leg = (id - Leg) % 4;
            // Toe beans only appear when the sole of the lifted paw faces the viewer.
            double sole = -pawAxes[leg].up.z;
            if (sole > .12)
            {
                V local = pawAxes[leg].Inverse(q - pawCenters[leg]) / 1.055;
                if (local.y < -.9)
                {
                    double mainPad = local.x * local.x / 5.2 + (local.z + .5) * (local.z + .5) / 4.2;
                    double toeC = local.x * local.x / 1.45 + (local.z - 3.3) * (local.z - 3.3) / 1.65;
                    double toeL = (local.x - 2.3) * (local.x - 2.3) / 1.35 + (local.z - 2.2) * (local.z - 2.2) / 1.55;
                    double toeR = (local.x + 2.3) * (local.x + 2.3) / 1.35 + (local.z - 2.2) * (local.z - 2.2) / 1.55;
                    if (mainPad < 1 || toeC < 1 || toeL < 1 || toeR < 1)
                    {
                        int pad = RGB(0xe28d9e);
                        return Blend(Velvet(fur, shade), pad, Ease.Ramp(sole, .12, .45));
                    }
                }
            }
        }
        return Velvet(fur, shade);
    }
    int Mask(V t, double shade)
    {
        int baseColor = Velvet(fur, shade);
        if (t.z < 4.5) return baseColor;
        double ax = Math.Abs(t.x);
        V eye = t.x > 0 ? leftEye : rightEye;
        double u = (t.x - eye.x) * 1.035, v = t.y - eye.y;
        double r = eyeSize;
        if (Math.Abs(u) < r + 1.0 && Math.Abs(v) < r + 1.0)
        {
            if (p.dizzy > .12)
            {
                double d = Math.Sqrt(u * u + v * v);
                if (d < r && Math.Cos(Math.Atan2(v, u) - d * 3.05 + p.phase * Ease.Tau) > .05) return lid;
            }
            else if (p.open < .19 || p.happy > .67)
            {
                double k = p.happy > .5 ? 1 : -1;
                double arc = (1.15 - 2.1 * u * u / (r * r)) * k;
                if (Math.Abs(u) < r * .96 && Math.Abs(v - arc) < 1.03) return lid;
            }
            else
            {
                double open = Ease.Bound(p.open * (1 - .65 * p.happy), .14, 1.1);
                double y = v / open;
                double d = u * u + y * y;
                if (d < r * r)
                {
                    double pVal = Ease.Bound(p.pupil, -.6, 1.0);
                    double pupilRadius = r - 1.54 + .64 * pVal;
                    double narrow = 1 + .22 * Math.Max(0, -pVal);
                    double pd = (u * narrow) * (u * narrow) + y * y;
                    double glow = (u + 1.32) * (u + 1.32) + (v - 1.6) * (v - 1.6);
                    double glint = (1.46 + .24 * Math.Max(0, pVal)) * open;
                    if (glow < glint || (u - 1.37) * (u - 1.37) + (v + .98) * (v + .98) < .38 * open) return RGB(0xfffefc);
                    if (pd >= pupilRadius * pupilRadius) return Blend(iris, RGB(0xfff7d7), Ease.Limit(-v / r) * .58);
                    return pupil;
                }
            }
        }
        if (p.mouth > .08 && ax < 6 && t.y < -2)
        {
            double y = (t.y + 6.75) / p.mouth;
            double m = t.x * t.x / 19 + y * y / 16;
            if (m < 1)
            {
                if (y > 1.55 && Math.Abs(ax - 2.25) < .58 * (y - 1.55)) return RGB(0xfff6e6);
                return y < -.35 + .12 * t.x * t.x ? peach : RGB(0xa32a38);
            }
        }
        if (t.y < -.8 && t.y > -9 && ax > 7.7)
        {
            double d = (ax - 12.65) * (ax - 12.65) / 17 + (t.y + 4.15) * (t.y + 4.15) / 4.5;
            if (d < 1) return Blend(baseColor, RGB(0xff8c92), (.36 + .46 * p.blush) * (1 - d * d));
        }
        if (ax < 3.5 && t.y < -1.5 && t.y > -6.7)
        {
            if (t.y > -3.95 && t.y < -1.96 && ax < (t.y + 4.08) * .94 && ax < 1.65)
                return RGB(0xfca6a1);
            if (p.mouth < .13 && Math.Abs(t.y + 4.1 + p.smile * .58 - .44 * (ax - 1.5) * (ax - 1.5)) < .48 && ax < 2.94)
                return RGB(0xf7b6a4);
        }
        return baseColor;
    }
}
