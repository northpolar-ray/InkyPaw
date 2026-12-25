using System;
using System.Collections.Generic;
using System.IO;
using System.Media;
using System.Runtime.InteropServices;
using System.Text;
using NLayer;

// Read-only master-volume observation. No keyboard hooks, microphone access,
// synthetic input or writes to the user's volume settings.
internal sealed class OutputLevel : IDisposable
{
    [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")]
    private class Enumerator { }
    [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IDevices
    {
        void Skip0();
        void GetDefaultAudioEndpoint(int flow, int role, out IDevice device);
    }
    [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IDevice
    {
        void Activate(ref Guid iid, uint context, IntPtr options, [MarshalAs(UnmanagedType.IUnknown)] out object value);
        void Skip1();
        void GetId([MarshalAs(UnmanagedType.LPWStr)] out string id);
    }
    [ComImport, Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface ILevel
    {
        void Skip0(); void Skip1(); void Skip2(); void Skip3(); void Skip4(); void Skip5();
        void GetMasterVolumeLevelScalar(out float level);
        void Skip7(); void Skip8(); void Skip9(); void Skip10(); void Skip11();
        void GetMute([MarshalAs(UnmanagedType.Bool)] out bool muted);
    }
    IDevices devices;
    ILevel current;
    string id;
    double poll, rebind;
    public float Value { get; private set; } = 0.6f;
    public bool Muted { get; private set; }

    static void Release(object rcw) { if (rcw != null) Marshal.ReleaseComObject(rcw); }
    public int Read(double now)
    {
        if (now < poll) return 0;
        poll = now + .042;
        bool fresh = false;
        try
        {
            if (current == null || now >= rebind)
            {
                devices ??= (IDevices)new Enumerator();
                devices.GetDefaultAudioEndpoint(0, 0, out var device);
                try
                {
                    device.GetId(out string newId);
                    if (newId != id || current == null)
                    {
                        var iid = typeof(ILevel).GUID;
                        device.Activate(ref iid, 23, IntPtr.Zero, out var endpoint);
                        Release(current);
                        current = (ILevel)endpoint;
                        id = newId;
                        fresh = true;
                    }
                }
                finally { Release(device); }
                rebind = now + 1.5;
            }
            current.GetMasterVolumeLevelScalar(out float level);
            current.GetMute(out bool mute);
            var changed = Math.Abs(Value - level) > .0001 || (mute || level == 0) != Muted;
            Value = level; Muted = mute || level == 0;
            return !fresh && changed ? Muted ? -2 : Value <= .50f ? -1 : 1 : 0;
        }
        catch (COMException)
        {
            Dispose(); poll = now + 2; return 0;
        }
    }
    public void Dispose()
    {
        Release(current); Release(devices); current = null; devices = null; id = null;
    }
}

internal sealed class Sounds : IDisposable
{
    public static readonly string[] Cues = [
        "call-1","call-2","call-3","call-4","mew-1","mew-2",
        "drop","fall","pat","pats","purr","roll","rub","sleep"];
    readonly Dictionary<string, SoundPlayer> loaded = new();
    string previous = "", playing = "";
    int calls;
    double lastVoice = -1, lastPat = -1;
    public bool Gestures, Enabled = true;
    public Sounds(bool test)
    {
        foreach (string cue in Cues)
        {
            using Stream mp3 = typeof(Sounds).Assembly.GetManifestResourceStream(cue + ".mp3")
                ?? throw new FileNotFoundException(cue);
            byte[] pcm = Decode(mp3);
            if (pcm.Length <= 44) throw new InvalidDataException(cue);
            if (!test)
            {
                var player = new SoundPlayer(new MemoryStream(pcm, false));
                player.Load();
                loaded.Add(cue, player);
            }
        }
    }
    internal static byte[] Decode(Stream mp3)
    {
        using var decoder = new MpegFile(mp3);
        using var output = new MemoryStream();
        using var w = new BinaryWriter(output, Encoding.ASCII, true);
        w.Write("RIFF"u8); w.Write(0); w.Write("WAVEfmt "u8); w.Write(16);
        w.Write((short)1); w.Write((short)decoder.Channels);
        w.Write(decoder.SampleRate); w.Write(decoder.SampleRate * decoder.Channels * 2);
        w.Write((short)(2 * decoder.Channels)); w.Write((short)16);
        w.Write("data"u8); w.Write(0);
        float[] chunk = new float[4096];
        int n;
        while ((n = decoder.ReadSamples(chunk, 0, chunk.Length)) > 0)
        {
            for (int i = 0; i < n; i++) w.Write((short)(Math.Clamp(chunk[i], -1f, 1f) * 20200));
        }
        output.Position = 4; w.Write((int)output.Length - 8);
        output.Position = 40; w.Write((int)output.Length - 44);
        return output.ToArray();
    }
    void Play(string cue)
    {
        if (loaded.TryGetValue(cue, out var sound))
        {
            try { sound.Play(); playing = cue; }
            catch (InvalidOperationException) { playing = ""; }
        }
    }
    public void Foley(string cue) { if (Gestures) Play(cue); }
    public void Update(Kitten cat, OutputLevel volume, double now, bool preview)
    {
        if (playing != "" && volume.Muted) Stop();
        if (previous != cat.state)
        {
            if (playing == "purr" || playing == "roll" || playing == "sleep") Stop();
            previous = cat.state;
            if (!volume.Muted && Gestures)
            {
                switch (cat.state)
                {
                    case "purr360": case "pet": Play("purr"); break;
                    case "roll": case "sleep": Play(cat.state); break;
                    case "spinFall": Play("fall"); break;
                }
            }
        }
        if (volume.Muted) return;
        if (cat.hit > 0 && now - lastPat > .105) { Foley(cat.hit == 3 ? "pats" : "pat"); lastPat = now; }
        if ((cat.voice && Enabled || preview) && now - lastVoice > .34)
        {
            Play(volume.Value <= .5f ? "mew-" + (1 + calls++ % 2) : "call-" + (1 + calls++ % 4));
            lastVoice = now;
        }
    }
    public void Stop()
    {
        if (playing != "") loaded[playing].Stop();
        playing = "";
    }
    public void Dispose()
    {
        Stop();
        foreach (var player in loaded.Values) { player.Stream?.Dispose(); player.Dispose(); }
        loaded.Clear();
    }
}
