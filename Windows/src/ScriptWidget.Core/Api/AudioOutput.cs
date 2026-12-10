using System.Globalization;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.Json.Nodes;
using ScriptWidget.Core.Runtime;

namespace ScriptWidget.Core.Api;

/// <summary>
/// What Windows says about the default render endpoint, before the rules of
/// <c>$system.audioOutput()</c> are applied. The enumerator name ("BTHENUM",
/// "USB", "HDAUDIO") is only looked at to tell the kind; like the endpoint ID
/// it never leaves this file.
/// </summary>
/// <param name="FriendlyName">PKEY_Device_FriendlyName, or null.</param>
/// <param name="FormFactor">PKEY_AudioEndpoint_FormFactor (an EndpointFormFactor value), or null.</param>
/// <param name="Enumerator">PKEY_Device_EnumeratorName, or null.</param>
/// <param name="Volume">IAudioEndpointVolume::GetMasterVolumeLevelScalar, or null.</param>
/// <param name="Muted">IAudioEndpointVolume::GetMute, or null.</param>
public readonly record struct AudioEndpoint(string? FriendlyName, int? FormFactor, string? Enumerator, double? Volume, bool? Muted);

/// <summary>One output device as a script sees it.</summary>
public sealed record AudioOutput(string Name, string Kind, double? Volume, bool? Muted);

/// <summary>Reads the default output endpoint. Tests use a fake.</summary>
public interface IAudioEndpointReader
{
    /// <summary>Whether this machine can be asked at all; false lists no API.</summary>
    bool IsAvailable { get; }

    /// <summary>The default render endpoint, or null when there is no output device. Throws when Windows does not answer.</summary>
    AudioEndpoint? ReadDefault();
}

/// <summary>Pure rules of <c>$system.audioOutput()</c>, the same on every platform.</summary>
public static class AudioOutputRules
{
    public static readonly IReadOnlyList<string> Kinds = ["speaker", "headphones", "bluetooth", "usb", "hdmi", "airplay", "other"];
    public const int MaximumNameCharacters = 64;

    // EndpointFormFactor (mmdeviceapi.h).
    private const int RemoteNetworkDevice = 0, Speakers = 1, LineLevel = 2, Headphones = 3, Headset = 5, Handset = 6,
        UnknownDigitalPassthrough = 7, Spdif = 8, DigitalAudioDisplayDevice = 9;

    /// <summary>
    /// The kind from the endpoint's bus (Bluetooth and USB first: a Bluetooth
    /// headset also says Headphones) and then its form factor.
    /// </summary>
    public static string Kind(int? formFactor, string? enumerator)
    {
        var bus = (enumerator ?? "").Trim().ToUpperInvariant();
        if (bus.StartsWith("BTH", StringComparison.Ordinal)) return "bluetooth"; // BTHENUM, BTHHFENUM, BTHLEDEVICE, BTHLE
        if (bus == "USB") return "usb";
        return formFactor switch
        {
            Speakers or LineLevel => "speaker",
            Headphones or Headset or Handset => "headphones",
            UnknownDigitalPassthrough or Spdif or DigitalAudioDisplayDevice => "hdmi",
            RemoteNetworkDevice => "other",
            _ => "other",
        };
    }

    public static string FallbackName(string kind) => kind switch
    {
        "speaker" => "Speaker",
        "headphones" => "Headphones",
        "bluetooth" => "Bluetooth Audio",
        "usb" => "USB Audio",
        "hdmi" => "Display Audio",
        "airplay" => "AirPlay",
        _ => "Audio Output",
    };

    /// <summary>
    /// The name without control or format characters, trimmed, at most 64
    /// Unicode scalars (what the Web preview and the other hosts count); the
    /// kind's own name when nothing is left.
    /// </summary>
    public static string Name(string? raw, string kind)
    {
        var builder = new StringBuilder();
        foreach (var rune in (raw ?? "").EnumerateRunes())
        {
            var category = Rune.GetUnicodeCategory(rune);
            if (category is UnicodeCategory.Control or UnicodeCategory.Format) continue;
            builder.Append(rune.ToString());
        }
        var cleaned = builder.ToString().Trim();
        var runes = cleaned.EnumerateRunes().ToArray();
        if (runes.Length > MaximumNameCharacters) cleaned = string.Concat(runes.Take(MaximumNameCharacters).Select(rune => rune.ToString())).Trim();
        return cleaned.Length == 0 ? FallbackName(kind) : cleaned;
    }

    /// <summary>A level as 0…1 rounded to hundredths; null when unknown or not a number.</summary>
    public static double? Level(double? value) =>
        value is { } level && double.IsFinite(level) ? Math.Round(Math.Clamp(level, 0, 1) * 100, MidpointRounding.AwayFromZero) / 100 : null;

    public static AudioOutput? Output(AudioEndpoint? endpoint)
    {
        if (endpoint is not { } value) return null;
        var kind = Kind(value.FormFactor, value.Enumerator);
        return new AudioOutput(Name(value.FriendlyName, kind), kind, Level(value.Volume), value.Muted);
    }

    /// <summary>Exactly <c>{name, kind, volume, muted}</c>, or null when there is no output device.</summary>
    public static string Reply(AudioOutput? output) => output is null ? "null" : Json.Stringify(new JsonObject
    {
        ["name"] = output.Name,
        ["kind"] = output.Kind,
        ["volume"] = output.Volume is { } volume ? JsonValue.Create(volume) : null,
        ["muted"] = output.Muted is { } muted ? JsonValue.Create(muted) : null,
    });
}

/// <summary>
/// <c>$system.audioOutput()</c> (runtime 1.10): the default output device and
/// its volume, read-only and without a permission. Listed in the supported
/// APIs only when the reader is available; otherwise the shared
/// android-apis.js answers <c>[unsupported_platform]</c>.
/// </summary>
public sealed class AudioOutputModule(IAudioEndpointReader? reader = null) : INativeModule
{
    public const string Operation = "system.audioOutput";
    public const string Unavailable = "[unavailable] The audio output could not be read";
    private static readonly IReadOnlySet<string> Listed = new HashSet<string> { "$system.audioOutput" };
    private static readonly IReadOnlySet<string> Nothing = new HashSet<string>();
    private readonly IAudioEndpointReader reader = reader ?? new CoreAudioEndpointReader();

    public bool Handles(string operation) => operation == Operation;

    public IReadOnlySet<string> Apis => reader.IsAvailable ? Listed : Nothing;

    public string? Call(ExecutionRequest request, string operation, string? payload)
    {
        if (operation != Operation) throw new ArgumentException($"Unsupported operation {operation}");
        if (!reader.IsAvailable) throw new InvalidOperationException("[unsupported_platform] $system.audioOutput is not supported on this system");
        AudioEndpoint? endpoint;
        try { endpoint = reader.ReadDefault(); }
        catch (Exception error) when (error is not OutOfMemoryException) { throw new InvalidOperationException(Unavailable); }
        var reply = AudioOutputRules.Reply(AudioOutputRules.Output(endpoint));
        SystemLog.Call(operation, "ok");
        return reply;
    }
}

/// <summary>
/// The default render endpoint from Windows Core Audio:
/// IMMDeviceEnumerator::GetDefaultAudioEndpoint(eRender, eMultimedia), its
/// property store and IAudioEndpointVolume.
///
/// The calls go through the COM vtables directly, so nothing depends on the
/// built-in COM interop that a native AOT build does not have. Each read runs
/// on its own short-lived thread that joins the multithreaded apartment, so
/// the caller's apartment does not matter, and gives up after a second.
/// Every interface is released on that thread.
/// </summary>
internal sealed unsafe class CoreAudioEndpointReader : IAudioEndpointReader
{
    private const int DeadlineMilliseconds = 1000;

    public bool IsAvailable => OperatingSystem.IsWindows();

    public AudioEndpoint? ReadDefault()
    {
        if (!IsAvailable) throw new PlatformNotSupportedException();
        AudioEndpoint? result = null;
        Exception? failure = null;
        var thread = new Thread(() =>
        {
            try { result = ReadOnThisThread(); }
            catch (Exception error) { failure = error; }
        }) { IsBackground = true, Name = "ScriptWidget audio output" };
        thread.SetApartmentState(ApartmentState.MTA);
        thread.Start();
        // A thread that never answers is left behind as a background thread; the script is told the output is unavailable.
        if (!thread.Join(DeadlineMilliseconds)) throw new TimeoutException();
        if (failure is not null) throw failure;
        return result;
    }

    private static AudioEndpoint? ReadOnThisThread()
    {
        var initialized = CoInitializeEx(0, COINIT_MULTITHREADED);
        // S_OK and S_FALSE are balanced by CoUninitialize; RPC_E_CHANGED_MODE leaves the thread's own apartment alone.
        var balance = initialized >= 0;
        if (initialized < 0 && initialized != RPC_E_CHANGED_MODE) throw new COMException("CoInitializeEx failed", initialized);
        nint enumerator = 0, device = 0, store = 0, volume = 0;
        try
        {
            var clsid = CLSID_MMDeviceEnumerator;
            var iid = IID_IMMDeviceEnumerator;
            Check(CoCreateInstance(&clsid, 0, CLSCTX_INPROC_SERVER, &iid, &enumerator));

            // IMMDeviceEnumerator::GetDefaultAudioEndpoint is slot 4.
            var getDefault = (delegate* unmanaged[Stdcall]<nint, int, int, nint*, int>)Slot(enumerator, 4);
            var found = getDefault(enumerator, eRender, eMultimedia, &device);
            if (found == E_NOTFOUND || device == 0) return null;
            Check(found);

            string? name = null, bus = null;
            int? formFactor = null;
            // IMMDevice::OpenPropertyStore is slot 4.
            var openStore = (delegate* unmanaged[Stdcall]<nint, uint, nint*, int>)Slot(device, 4);
            if (openStore(device, STGM_READ, &store) >= 0 && store != 0)
            {
                name = ReadString(store, PKEY_Device_FriendlyName);
                bus = ReadString(store, PKEY_Device_EnumeratorName);
                formFactor = ReadUInt32(store, PKEY_AudioEndpoint_FormFactor) is { } value && value <= int.MaxValue ? (int)value : null;
            }

            double? level = null;
            bool? muted = null;
            // IMMDevice::Activate is slot 3.
            var activate = (delegate* unmanaged[Stdcall]<nint, Guid*, uint, nint, nint*, int>)Slot(device, 3);
            var volumeIid = IID_IAudioEndpointVolume;
            if (activate(device, &volumeIid, CLSCTX_ALL, 0, &volume) >= 0 && volume != 0)
            {
                // IAudioEndpointVolume::GetMasterVolumeLevelScalar is slot 9, GetMute slot 15.
                float scalar;
                if (((delegate* unmanaged[Stdcall]<nint, float*, int>)Slot(volume, 9))(volume, &scalar) >= 0) level = scalar;
                int mute;
                if (((delegate* unmanaged[Stdcall]<nint, int*, int>)Slot(volume, 15))(volume, &mute) >= 0) muted = mute != 0;
            }
            return new AudioEndpoint(name, formFactor, bus, level, muted);
        }
        finally
        {
            Release(volume);
            Release(store);
            Release(device);
            Release(enumerator);
            if (balance) CoUninitialize();
        }
    }

    private static string? ReadString(nint store, PropertyKey key)
    {
        var value = default(PropVariant);
        try
        {
            if (GetValue(store, key, &value) < 0 || value.Type != VT_LPWSTR || value.Pointer == 0) return null;
            return Marshal.PtrToStringUni(value.Pointer);
        }
        finally { PropVariantClear(&value); }
    }

    private static uint? ReadUInt32(nint store, PropertyKey key)
    {
        var value = default(PropVariant);
        try { return GetValue(store, key, &value) >= 0 && value.Type == VT_UI4 ? value.UInt32 : null; }
        finally { PropVariantClear(&value); }
    }

    // IPropertyStore::GetValue is slot 5.
    private static int GetValue(nint store, PropertyKey key, PropVariant* value) =>
        ((delegate* unmanaged[Stdcall]<nint, PropertyKey*, PropVariant*, int>)Slot(store, 5))(store, &key, value);

    private static nint Slot(nint instance, int index) => (*(nint**)instance)[index];

    private static void Release(nint instance)
    {
        // IUnknown::Release is slot 2.
        if (instance != 0) ((delegate* unmanaged[Stdcall]<nint, uint>)Slot(instance, 2))(instance);
    }

    private static void Check(int result)
    {
        if (result < 0) throw new COMException("Core Audio call failed", result);
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct PropertyKey(Guid format, uint id)
    {
        public Guid Format = format;
        public uint Id = id;
    }

    /// <summary>PROPVARIANT: the type, three reserved words, then a union large enough for two pointers.</summary>
    [StructLayout(LayoutKind.Explicit, Size = 24)]
    private struct PropVariant
    {
        [FieldOffset(0)] public ushort Type;
        [FieldOffset(8)] public nint Pointer;
        [FieldOffset(8)] public uint UInt32;
    }

    private const uint COINIT_MULTITHREADED = 0;
    private const int RPC_E_CHANGED_MODE = unchecked((int)0x80010106);
    private const int E_NOTFOUND = unchecked((int)0x80070490);
    private const uint CLSCTX_INPROC_SERVER = 0x1;
    private const uint CLSCTX_ALL = 0x17;
    private const uint STGM_READ = 0;
    private const int eRender = 0, eMultimedia = 1;
    private const ushort VT_UI4 = 19, VT_LPWSTR = 31;

    private static readonly Guid CLSID_MMDeviceEnumerator = new("BCDE0395-E52F-467C-8E3D-C4579291692E");
    private static readonly Guid IID_IMMDeviceEnumerator = new("A95664D2-9614-4F35-A746-DE8DB63617E6");
    private static readonly Guid IID_IAudioEndpointVolume = new("5CDF2C82-841E-4546-9722-0CF74078229A");
    private static readonly PropertyKey PKEY_Device_FriendlyName = new(new Guid("A45C254E-DF1C-4EFD-8020-67D146A850E0"), 14);
    private static readonly PropertyKey PKEY_Device_EnumeratorName = new(new Guid("A45C254E-DF1C-4EFD-8020-67D146A850E0"), 24);
    private static readonly PropertyKey PKEY_AudioEndpoint_FormFactor = new(new Guid("1DA5D803-D492-4EDD-8C23-E0C0FFEE7F0E"), 0);

    [DllImport("ole32.dll")] private static extern int CoInitializeEx(nint reserved, uint flags);
    [DllImport("ole32.dll")] private static extern void CoUninitialize();
    [DllImport("ole32.dll")] private static extern int CoCreateInstance(Guid* clsid, nint outer, uint context, Guid* iid, nint* instance);
    [DllImport("ole32.dll")] private static extern int PropVariantClear(PropVariant* value);
}
