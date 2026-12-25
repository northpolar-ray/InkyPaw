using System;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Numerics;
using System.Runtime.InteropServices;
using System.Text.Json;
using System.Threading;
using System.Windows.Forms;

internal sealed class Settings
{
    public int Size { get; set; } = 1;
    public int Color { get; set; }
    public bool Lumi { get; set; } = true;
    public bool ShowBall { get; set; } = true;
    public bool Gestures { get; set; }
    public bool Calls { get; set; } = true;
    static string FileName => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "InkyPaw", "settings.json");
    public static Settings Load()
    {
        try
        {
            var s = JsonSerializer.Deserialize<Settings>(File.ReadAllText(FileName));
            if (s != null && s.Size >= 0 && s.Size < 4 && s.Color >= 0 && s.Color < 4) return s;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or JsonException) { }
        return new();
    }
    public void Save()
    {
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(FileName));
            File.WriteAllText(FileName, JsonSerializer.Serialize(this));
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
    }
}

internal sealed class Desktop : Layer
{
    [StructLayout(LayoutKind.Sequential)]
    struct Device { public ushort page, usage; public uint flags; public IntPtr target; }
    [StructLayout(LayoutKind.Sequential)]
    struct CursorState { public int size, flags; public IntPtr cursor; public Point pos; }
    [DllImport("user32.dll")] static extern bool RegisterRawInputDevices(Device[] dev, uint n, uint size);
    [DllImport("user32.dll")] static extern uint GetRawInputData(IntPtr h, uint command, byte[] data, ref uint length, uint header);
    [DllImport("user32.dll")] static extern bool GetCursorInfo(ref CursorState c);
    [DllImport("user32.dll")] static extern IntPtr MonitorFromPoint(Point pt, int mode);
    [DllImport("shcore.dll")] static extern int GetDpiForMonitor(IntPtr m, int type, out uint x, out uint y);

    readonly byte[] raw = new byte[64];
    int wheel, press;
    protected override void WndProc(ref Message m)
    {
        if (m.Msg == 0xff && raw != null && !paused)
        {
            uint size = 64, offset = (uint)(8 + 2 * IntPtr.Size);
            var bytes = GetRawInputData(m.LParam, 0x10000003, raw, ref size, offset);
            if (bytes != uint.MaxValue && bytes >= offset + 8 && raw[0] == 0)
            {
                var pos = (int)offset + 4;
                var flags = BitConverter.ToUInt16(raw, pos);
                if ((flags & 0x400) != 0) wheel -= BitConverter.ToInt16(raw, pos + 2);
                if ((flags & 1) != 0) press |= 1;
                if ((flags & 4) != 0) press |= 2;
                if ((flags & 16) != 0) press |= 3;
            }
        }
        base.WndProc(ref m);
    }
    readonly Layer ball = new(true), thread = new();
    readonly Wool wool = new();
    readonly Yarn toy = new();
    readonly Kitten cat = new();
    readonly Cat model = new(2);
    readonly Stopwatch clock = Stopwatch.StartNew();
    readonly System.Windows.Forms.Timer timer = new() { Interval = 8 };
    readonly OutputLevel level = new();
    readonly Sounds sounds;
    readonly Settings prefs;
    readonly NotifyIcon tray = new();
    readonly Icon badge;
    readonly ContextMenuStrip menu = new();
    readonly bool test;
    static readonly float[] Sizes = [.64f, .94f, 1.2f, 1.5f];
    Vector2 origin;
    float toyDpi = 1;
    string demo = "";
    bool paused, reset = true;
    double last, redrawUntil;
    IntPtr monitor;
    float dpi = 1;
    public const string Home = "https://inkypaw.ragcodes.com/";

    public Desktop(bool smoke = false)
    {
        test = smoke;
        prefs = test ? new() : Settings.Load();
        sounds = new Sounds(test) { Enabled = prefs.Calls, Gestures = prefs.Gestures };
        using var source = typeof(Desktop).Assembly.GetManifestResourceStream("icon.ico");
        using var master = new Icon(source);
        badge = (Icon)master.Clone();
        UpdateTitle();
        tray.Icon = badge;
        BuildMenu();
        tray.ContextMenuStrip = menu;
        tray.MouseClick += (_, e) => { if (e.Button == MouseButtons.Left) menu.Show(Cursor.Position); };
        if (test) return;
        ResetToy(false);
        ball.Cursor = Cursors.Hand;
        ball.MouseDown += (_, e) =>
        {
            if (e.Button == MouseButtons.Right) { ShowBall(false); return; }
            if (e.Button != MouseButtons.Left) return;
            press = 0;
            ball.Capture = true;
            toy.Grab(ToVector(Cursor.Position), clock.Elapsed.TotalSeconds);
            sounds.Foley("rub");
        };
        ball.MouseMove += (_, e) => { if (toy.Held) toy.Drag(ToVector(Cursor.Position), clock.Elapsed.TotalSeconds, toyDpi); };
        ball.MouseUp += (_, e) => { if (e.Button == MouseButtons.Left) Drop(); };
        ball.MouseCaptureChanged += (_, e) => { if (!ball.Capture) Drop(); };
        timer.Tick += (_, e) => Tick();
        RegisterRawInputDevices([new Device { page = 1, usage = 2, flags = 0x100, target = Handle }], 1, (uint)Marshal.SizeOf<Device>());
        tray.Visible = true;
        timer.Start();
    }
    static Vector2 ToVector(Point point) => new(point.X, point.Y);
    static float ReadDpi(IntPtr mon) => GetDpiForMonitor(mon, 0, out uint scale, out _) == 0 ? Math.Max(1, scale / 96f) : 1;
    void Drop()
    {
        if (!toy.Held) return;
        toyDpi = ReadDpi(MonitorFromPoint(toy.Center, 2));
        toy.Drop(clock.Elapsed.TotalSeconds, Screen.FromPoint(toy.Center).WorkingArea, toyDpi);
        ball.Capture = false;
        sounds.Foley("drop");
        redrawUntil = clock.Elapsed.TotalSeconds + 1;
    }
    void ResetToy(bool nearby)
    {
        var p = Cursor.Position;
        var r = Screen.FromPoint(p).WorkingArea;
        toyDpi = ReadDpi(MonitorFromPoint(p, 2));
        float pad = 24 * toyDpi;
        var v = nearby ? new Vector2(p.X - 90 * toyDpi, p.Y + 75 * toyDpi) : new Vector2(r.Right - 85 * toyDpi, r.Bottom - 85 * toyDpi);
        toy.Place(Vector2.Clamp(v, new Vector2(r.Left + pad, r.Top + pad), new Vector2(r.Right - pad, r.Bottom - pad)));
        redrawUntil = clock.Elapsed.TotalSeconds + .12;
    }
    void ShowBall(bool on)
    {
        prefs.ShowBall = on;
        if (on) { ResetToy(true); paused = false; reset = true; }
        else { toy.Place(toy.Position); ball.Hide(); thread.Hide(); }
        prefs.Save();
    }
    void Navigate(string anchor)
    {
        try { Process.Start(new ProcessStartInfo(Home + anchor) { UseShellExecute = true }); }
        catch (System.ComponentModel.Win32Exception) { MessageBox.Show(Home + anchor, Text); }
    }
    void UpdateTitle()
    {
        Text = tray.Text = prefs.Lumi ? "Lumi · InkyPaw" : "墨团 · InkyPaw";
    }

    void ChooseCat(bool lumi)
    {
        if (prefs.Lumi == lumi) return;
        prefs.Lumi = lumi;
        if (!test) prefs.Save();
        UpdateTitle();
    }

    void BuildMenu()
    {
        ToolStripMenuItem Item(string title, Action action, Func<bool> check = null, ToolStripItemCollection parent = null)
        {
            var item = new ToolStripMenuItem(title);
            item.Click += (_, e) => action();
            if (check != null) menu.Opening += (_, e) => item.Checked = check();
            (parent ?? menu.Items).Add(item); return item;
        }
        menu.Items.Add(new ToolStripMenuItem("InkyPaw") { Enabled = false });
        Item("Lumi · 圆眼黑猫", () => ChooseCat(true), () => prefs.Lumi);
        Item("墨团 · 经典黑猫", () => ChooseCat(false), () => !prefs.Lumi);
        menu.Items.Add(new ToolStripSeparator());
        var sizes = Item("黑猫大小", () => { }).DropDownItems;
        var colors = Item("毛线球颜色", () => { }).DropDownItems;
        for (int i = 0; i < 4; i++)
        {
            int j = i;
            Item(new[] { "迷你", "标准", "大号", "超大" }[i], () => { prefs.Size = j; prefs.Save(); reset = true; }, () => prefs.Size == j, sizes);
            Item(new[] { "莓果粉", "蜂蜜金", "薄荷青", "鸢尾紫" }[i], () => { prefs.Color = j; prefs.Save(); redrawUntil = clock.Elapsed.TotalSeconds + .12; }, () => prefs.Color == j, colors);
        }
        Item("显示毛线球", () => ShowBall(!prefs.ShowBall), () => prefs.ShowBall);
        Item("把毛线球放到鼠标旁", () => ShowBall(true));
        menu.Items.Add(new ToolStripSeparator());
        Item("调节系统音量时叫一声", () => { sounds.Enabled = prefs.Calls = !prefs.Calls; prefs.Save(); sounds.Stop(); }, () => prefs.Calls);
        Item("点击、翻滚和呼噜音效", () => { sounds.Gestures = prefs.Gestures = !prefs.Gestures; prefs.Save(); sounds.Stop(); }, () => prefs.Gestures);
        var demos = Item("演示动作", () => { }).DropDownItems;
        foreach (var (title, key) in new[] { ("喵一声", "meow"), ("蓄力飞扑", "pounce"), ("双爪拍击", "pawBoth"), ("打滚", "roll"), ("伸懒腰", "stretch"), ("洗脸", "wash"), ("踩奶", "knead"), ("挠耳朵", "earScratch"), ("打盹", "sleep"), ("开心转圈", "purr360") })
            Item(title, () => { paused = false; demo = key; toy.Cancel(); }, null, demos);
        menu.Items.Add(new ToolStripSeparator());
        Item("官网与使用说明", () => Navigate(""));
        Item("请喝咖啡", () => Navigate("#coffee"));
        Item("暂停并隐藏", () =>
        {
            paused = !paused; reset = true; sounds.Stop(); toy.Cancel();
            if (paused) { Hide(); ball.Hide(); thread.Hide(); }
            timer.Interval = paused ? 180 : 8;
        }, () => paused);
        Item("退出 InkyPaw", () => Close());
    }
    void DrawToy(double dt)
    {
        int side = (int)Math.Ceiling(48 * toyDpi), span = (int)Math.Ceiling(128 * toyDpi);
        ball.ResizeSurface(side); thread.ResizeSurface(span);
        foreach (var layer in new[] { thread, ball })
        {
            int half = layer.Canvas.Width / 2;
            using (var g = Graphics.FromImage(layer.Canvas))
            {
                g.Clear(Color.Transparent); g.SmoothingMode = SmoothingMode.AntiAlias;
                g.TranslateTransform(half, half); g.ScaleTransform(toyDpi, toyDpi);
                if (layer == thread) wool.Thread(g, toy, prefs.Color, toyDpi, dt); else wool.Draw(g, toy, prefs.Color);
            }
            layer.Present(new Point(toy.Center.X - half, toy.Center.Y - half), test);
        }
    }
    void Render(FrameInput f, Rectangle area)
    {
        cat.Step(f);
        float unit = (float)f.unit;
        int side = (int)Math.Ceiling(238 * unit);
        ResizeSurface(side);
        double fx = Math.Clamp(cat.x, Math.Min(38 * unit, area.Width * .5), Math.Max(area.Width - 38 * unit, area.Width * .5));
        double fy = Math.Clamp(cat.y, Math.Min(86 * unit, area.Height * .5), Math.Max(area.Height - 19 * unit, area.Height * .5));
        origin = new((float)(area.Left + fx), (float)(area.Top + fy));
        var corner = new Point((int)Math.Round(origin.X - side * .5), (int)Math.Round(origin.Y - side * .70));
        using (var g = Graphics.FromImage(Canvas))
        {
            g.Clear(Color.Transparent);
            g.TranslateTransform(origin.X - corner.X, origin.Y - corner.Y); g.ScaleTransform(unit, unit);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.InterpolationMode = InterpolationMode.HighQualityBilinear;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            model.Draw(g, cat.pose, f.time, prefs.Lumi);
        }
        Present(corner, test);
    }
    void Tick()
    {
        if (paused) return;
        var cursor = new CursorState { size = Marshal.SizeOf<CursorState>() };
        double now = clock.Elapsed.TotalSeconds;
        double dt = Math.Clamp(now - last, .001, .06); last = now;
        int delta = level.Read(now);
        if (!GetCursorInfo(ref cursor) || (cursor.flags & 1) == 0)
        {
            if (Visible) Hide();
            thread.Hide(); ball.Hide(); sounds.Stop(); wheel = press = 0;
            reset = true; timer.Interval = 80; return;
        }
        if (menu.Visible) { wheel = press = 0; return; }
        int button = press; press = 0;
        if (toy.Held || (ball.Visible && ball.Bounds.Contains(cursor.pos))) button = 0;
        if (button != 0) toy.Cancel();
        if (prefs.ShowBall && !Screen.FromPoint(toy.Center).Bounds.Contains(toy.Center) && !toy.Held) ResetToy(false);
        var bounds = Screen.FromPoint(toy.Center).WorkingArea;
        if (prefs.ShowBall && (toy.Moving || toy.Pursuing(now)))
        {
            button |= toy.Tick(now, dt, bounds, toyDpi, origin);
            redrawUntil = now + .42;
        }
        bool chasing = prefs.ShowBall && toy.Pursuing(now);
        Point p = chasing ? toy.Center : cursor.pos;
        IntPtr screen = MonitorFromPoint(p, 2);
        if (monitor != screen) { monitor = screen; dpi = ReadDpi(screen); reset = true; }
        var area = Screen.FromPoint(p).Bounds;
        var input = new FrameInput
        {
            time = now,
            dt = dt,
            unit = dpi * Sizes[prefs.Size],
            x = p.X - area.Left,
            y = p.Y - area.Top,
            width = area.Width,
            height = area.Height,
            reset = reset,
            grab = toy.Held,
            toy = chasing,
            demo = demo,
            busy = cursor.cursor == Cursors.WaitCursor.Handle || cursor.cursor == Cursors.AppStarting.Handle,
            press = button,
            volume = prefs.Calls ? delta : 0,
            scroll = chasing ? 0 : wheel
        };
        wheel = 0; demo = ""; reset = false;
        Render(input, area);
        if (chasing && cat.hit != 0) toy.Hit(cat.hit, now, bounds, toyDpi);
        if (prefs.ShowBall && (!ball.Visible || now < redrawUntil)) DrawToy(dt);
        sounds.Update(cat, level, now, input.demo == "meow");
        timer.Interval = cat.state == "sleep" && !chasing ? 45 : 8;
    }
    protected override void Dispose(bool disposing)
    {
        if (disposing && !IsDisposed)
        {
            timer.Dispose(); tray.Visible = false; tray.Dispose(); menu.Dispose();
            badge.Dispose(); ball.Dispose(); thread.Dispose(); level.Dispose();
            sounds.Dispose(); wool.Dispose(); model.Dispose();
        }
        base.Dispose(disposing);
    }
    void Smoke()
    {
        var legacy = JsonSerializer.Deserialize<Settings>("{\"Size\":2,\"ShowBall\":false}");
        if (!legacy.Lumi || legacy.Size != 2 || legacy.ShowBall || !prefs.Lumi)
            throw new InvalidDataException("Upgrade settings");
        using var preview = new Bitmap(1200, 720);
        using (var g = Graphics.FromImage(preview))
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.Clear(Color.FromArgb(246, 244, 240));
            using var dark = new SolidBrush(Color.FromArgb(38, 38, 47));
            g.FillRectangle(dark, 0, 240, 1200, 240);
            for (int i = 0; i < 15; i++)
            {
                var pose = i switch
                {
                    8 => Moves.Sleep(.5),
                    9 => Moves.Sit(.8, true),
                    10 => Moves.Sit(.7, false),
                    _ => Moves.Idle(.2)
                };
                if (i < 8) pose.yaw = -i * Math.PI / 4;
                if (i == 10) { pose.mouth = .8; pose.happy = 1; }
                if (i == 11) { pose.fl.y = 47; pose.fl.x = 27; pose.fl.z = 32; }
                if (i == 12) pose.dizzy = 1;
                if (i == 13) pose.open = .4;
                var previous = g.Save();
                g.TranslateTransform(120 + 240 * (i % 5), 188 + 240 * (i / 5));
                g.ScaleTransform(2, 2);
                model.Draw(g, pose, .2, prefs.Lumi);
                g.Restore(previous);
                if (i == 13) ChooseCat(false);
            }
        }
        int cream = 0, gold = 0;
        for (int y = 0; y < 240; y++)
            for (int x = 0; x < 240; x++)
            {
                var a = preview.GetPixel(x, y);
                if (a.R == 255 && a.G == 247 && a.B == 223) cream++;
                var b = preview.GetPixel(960 + x, 480 + y);
                if (b.R > 245 && b.G > 180 && b.B < 145) gold++;
            }
        if (cream < 500 || gold < 25) throw new InvalidDataException($"Missing irises. Lumi {cream}, classic {gold}");
        preview.Save("InkyPaw-preview.png", System.Drawing.Imaging.ImageFormat.Png);
        if (JsonSerializer.Deserialize<Settings>(JsonSerializer.Serialize(prefs)).Lumi)
            throw new InvalidDataException("Classic preference not retained");
        ChooseCat(true);
        if (!JsonSerializer.Deserialize<Settings>(JsonSerializer.Serialize(prefs)).Lumi)
            throw new InvalidDataException("Lumi preference not retained");

        var desktop = new Rectangle(0, 0, 1280, 800);
        bool voice = false, roll = false;
        for (int i = 0; i < 160; i++)
        {
            var f = new FrameInput
            {
                time = 1 + i / 60.0,
                dt = 1.0 / 60,
                unit = 1,
                x = 280 + Math.Min(60, i) * 6,
                y = 420,
                width = desktop.Width,
                height = desktop.Height,
                fastRest = true,
                press = i == 65 ? 1 : 0,
                volume = i == 100 ? 1 : 0,
                scroll = i == 140 ? 120 : 0,
                demo = ""
            };
            if (i == 80) ChooseCat(false);
            if (i == 120) ChooseCat(true);
            Render(f, desktop);
            voice |= cat.voice; roll |= cat.state == "roll";
        }
        if (!voice || !roll) throw new InvalidDataException("No volume or rolling animation");
        int painted = 0;
        for (int y = 0; y < Canvas.Height; y += 3) for (int x = 0; x < Canvas.Width; x += 3)
            if (Canvas.GetPixel(x, y).A > 180) painted++;
        if (painted < 60) throw new InvalidDataException("Empty frame");
        var start = new Vector2(960, 520);
        toy.Place(start); toy.Grab(start, 4); toy.Drop(4, desktop, 1);
        int hits = 0;
        for (int i = 0; i < 240; i++)
        {
            double t = 4 + i / 120.0;
            int paw = toy.Tick(t, 1.0 / 120, desktop, 1, origin);
            var f = new FrameInput
            {
                time = t,
                dt = 1.0 / 120,
                unit = 1,
                x = toy.Center.X,
                y = toy.Center.Y,
                width = desktop.Width,
                height = desktop.Height,
                press = paw,
                toy = toy.Pursuing(t),
                demo = ""
            };
            Render(f, desktop);
            if (cat.hit != 0) { toy.Hit(cat.hit, t, desktop, 1); hits++; }
            if (i % 12 == 0) DrawToy(1.0 / 120);
        }
        if (hits != 2 || toy.Velocity != Vector2.Zero) throw new InvalidDataException("Toy not caught");
        File.WriteAllText("InkyPaw-smoke.txt", "PASS: layered rendering, Lumi and classic, settings, volume animation, 14 MP3 decodes, roll, yarn and catch.");
    }

    [STAThread]
    static int Main(string[] args)
    {
        bool smoke = args.Length == 1 && args[0] == "--smoke-test";
        try
        {
            ApplicationConfiguration.Initialize();
            Application.SetUnhandledExceptionMode(UnhandledExceptionMode.ThrowException);
            using var single = new Mutex(true, smoke ? null : @"Local\InkyPaw.Desktop", out bool first);
            if (!first) return 0;
            using var app = new Desktop(smoke);
            if (smoke) app.Smoke(); else Application.Run(app);
            return 0;
        }
        catch (Exception e)
        {
            if (smoke) File.WriteAllText("InkyPaw-smoke.txt", e.ToString());
            else MessageBox.Show(e.Message, "InkyPaw");
            return 1;
        }
    }
}
