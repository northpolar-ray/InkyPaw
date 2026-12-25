using System;
using System.ComponentModel;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Windows.Forms;

// Win32 DIB/UpdateLayeredWindow pattern adapted from PawCursor's Desktop.cs.
// Copyright (c) 2026 miniongk. See licenses/PawCursor-MIT.txt.
internal class Layer : Form
{
    [StructLayout(LayoutKind.Sequential)]
    struct Header
    {
        public int size, width, height;
        public short planes, depth;
        public int format, length, x, y, used, important;
    }
    [StructLayout(LayoutKind.Sequential, Pack = 1)]
    struct Blend { public byte operation, flags, opacity, alpha; }
    [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr dc);
    [DllImport("gdi32.dll")] static extern IntPtr CreateDIBSection(IntPtr dc, ref Header info, uint usage, out IntPtr bits, IntPtr file, int offset);
    [DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr dc, IntPtr obj);
    [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr obj);
    [DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr dc);
    [DllImport("user32.dll", SetLastError = true)] static extern bool UpdateLayeredWindow(IntPtr window, IntPtr target, ref Point origin, ref Size size, IntPtr dc, ref Point source, uint key, ref Blend blend, uint mode);

    readonly bool interactive;
    IntPtr dc, dib, old;
    public Bitmap Canvas { get; private set; }
    public Layer(bool interactive = false)
    {
        this.interactive = interactive;
        FormBorderStyle = FormBorderStyle.None;
        ShowInTaskbar = false;
        StartPosition = FormStartPosition.Manual;
        AutoScaleMode = AutoScaleMode.None;
        TopMost = true;
        Size = new Size(1, 1);
        Text = "墨团 · InkyPaw";
    }
    protected override bool ShowWithoutActivation => true;
    protected override CreateParams CreateParams
    {
        get
        {
            var p = base.CreateParams;
            // Layered, tool window, no activation. Only the yarn ball handles clicks.
            p.ExStyle |= 0x80000 | 0x80 | 0x08000000 | (interactive ? 0 : 0x20);
            return p;
        }
    }
    protected override void WndProc(ref Message m)
    {
        if (m.Msg == 0x84 && !interactive) { m.Result = new IntPtr(-1); return; }
        if (m.Msg == 0x21) { m.Result = new IntPtr(3); return; }
        base.WndProc(ref m);
    }
    public void ResizeSurface(int edge)
    {
        if (Canvas?.Width == edge) return;
        Free();
        dc = CreateCompatibleDC(IntPtr.Zero);
        var h = new Header { size = 40, width = edge, height = -edge, planes = 1, depth = 32 };
        dib = CreateDIBSection(dc, ref h, 0, out var bits, IntPtr.Zero, 0);
        if (dib == IntPtr.Zero) throw new Win32Exception();
        old = SelectObject(dc, dib);
        Canvas = new Bitmap(edge, edge, 4 * edge, PixelFormat.Format32bppPArgb, bits);
    }
    public void Present(Point origin, bool test = false)
    {
        var size = Canvas.Size;
        var source = Point.Empty;
        var blend = new Blend { opacity = (byte)(test ? 0 : 255), alpha = 1 };
        if (!UpdateLayeredWindow(Handle, IntPtr.Zero, ref origin, ref size, dc, ref source, 0, ref blend, 2))
            throw new Win32Exception(Marshal.GetLastWin32Error());
        if (!Visible && !test) Show();
    }
    void Free()
    {
        Canvas?.Dispose();
        Canvas = null;
        if (dc != IntPtr.Zero)
        {
            if (old != IntPtr.Zero) SelectObject(dc, old);
            if (dib != IntPtr.Zero) DeleteObject(dib);
            DeleteDC(dc);
            dc = dib = old = IntPtr.Zero;
        }
    }
    protected override void Dispose(bool disposing)
    {
        if (disposing) Free();
        base.Dispose(disposing);
    }
}
