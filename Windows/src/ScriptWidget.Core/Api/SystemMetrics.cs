using System.Diagnostics;
using System.Net.NetworkInformation;
using System.Runtime.InteropServices;

namespace ScriptWidget.Core.Api;

/// <summary>
/// <c>$system.cpuUsage()</c> and <c>$system.networkThroughput()</c> (runtime 1.8).
/// Unlike the <see cref="DeviceInfo"/> snapshot they are measured when a
/// script asks: two samples of the machine's cumulative counters a short
/// window apart. Read-only and without a permission; interface names never
/// leave this class.
/// </summary>
public static class SystemMetrics
{
    /// <summary>The time between the two samples.</summary>
    public const int WindowMilliseconds = 200;
    /// <summary>A measurement is reused for this long, so a script that asks again is not slowed down again.</summary>
    private const long ReuseMilliseconds = 1000;

    private static readonly object Gate = new();
    private static (long At, double Value)? lastCpu;
    private static (long At, double Received, double Sent)? lastNetwork;

    /// <summary>Cumulative idle, kernel and user time of all processors, as GetSystemTimes reports it.</summary>
    public readonly record struct CpuTimes(ulong Idle, ulong Kernel, ulong User);

    /// <summary>Received and sent bytes of one interface.</summary>
    public readonly record struct InterfaceBytes(long Received, long Sent);

    /// <summary>The whole machine's busy share, 0…1, or null when Windows does not answer.</summary>
    public static double? CpuUsage()
    {
        lock (Gate)
        {
            if (lastCpu is { } last && Environment.TickCount64 - last.At < ReuseMilliseconds) return last.Value;
            if (ReadCpuTimes() is not { } before) return null;
            Thread.Sleep(WindowMilliseconds);
            if (ReadCpuTimes() is not { } after) return null;
            var value = CpuUsageBetween(before, after);
            lastCpu = (Environment.TickCount64, value);
            return value;
        }
    }

    /// <summary>Bytes per second received and sent over every interface but the loopback, or null when Windows does not answer.</summary>
    public static (double Received, double Sent)? NetworkThroughput()
    {
        lock (Gate)
        {
            if (lastNetwork is { } last && Environment.TickCount64 - last.At < ReuseMilliseconds) return (last.Received, last.Sent);
            if (ReadInterfaceBytes() is not { } before) return null;
            var started = Stopwatch.GetTimestamp();
            Thread.Sleep(WindowMilliseconds);
            if (ReadInterfaceBytes() is not { } after) return null;
            if (NetworkThroughputBetween(before, after, Stopwatch.GetElapsedTime(started).TotalSeconds) is not { } value) return null;
            lastNetwork = (Environment.TickCount64, value.Received, value.Sent);
            return value;
        }
    }

    /// <summary>
    /// Busy share between two samples, clamped to 0…1. Kernel time includes
    /// idle time on Windows. A counter that went back counts as no time.
    /// </summary>
    public static double CpuUsageBetween(CpuTimes before, CpuTimes after)
    {
        var idle = Delta(before.Idle, after.Idle);
        var total = Delta(before.Kernel, after.Kernel) + Delta(before.User, after.User);
        if (total == 0) return 0;
        var busy = total > idle ? total - idle : 0;
        return Math.Clamp((double)busy / total, 0, 1);
    }

    /// <summary>
    /// Bytes per second over <paramref name="seconds"/>, summed over the
    /// interfaces present in both samples. A counter that went back (an
    /// interface that was reset) counts as no traffic.
    /// </summary>
    public static (double Received, double Sent)? NetworkThroughputBetween(IReadOnlyDictionary<string, InterfaceBytes> before, IReadOnlyDictionary<string, InterfaceBytes> after, double seconds)
    {
        if (!double.IsFinite(seconds) || seconds <= 0) return null;
        double received = 0, sent = 0;
        foreach (var (name, now) in after)
        {
            if (!before.TryGetValue(name, out var then)) continue;
            received += Math.Max(0, now.Received - then.Received);
            sent += Math.Max(0, now.Sent - then.Sent);
        }
        return (received / seconds, sent / seconds);
    }

    private static ulong Delta(ulong before, ulong after) => after > before ? after - before : 0;

    private static CpuTimes? ReadCpuTimes() =>
        GetSystemTimes(out var idle, out var kernel, out var user) != 0 ? new CpuTimes(idle, kernel, user) : null;

    private static Dictionary<string, InterfaceBytes>? ReadInterfaceBytes()
    {
        NetworkInterface[] interfaces;
        try { interfaces = NetworkInterface.GetAllNetworkInterfaces(); }
        catch (NetworkInformationException) { return null; }
        var counters = new Dictionary<string, InterfaceBytes>(StringComparer.Ordinal);
        foreach (var item in interfaces)
        {
            if (item.NetworkInterfaceType == NetworkInterfaceType.Loopback) continue;
            try
            {
                var statistics = item.GetIPStatistics();
                counters[item.Id] = new InterfaceBytes(statistics.BytesReceived, statistics.BytesSent);
            }
            catch (Exception error) when (error is NetworkInformationException or PlatformNotSupportedException) { }
        }
        return counters;
    }

    // FILETIME is two 32-bit halves, low first: the same bytes as a little-endian 64-bit count.
    [DllImport("kernel32.dll")] private static extern int GetSystemTimes(out ulong idle, out ulong kernel, out ulong user);
}
