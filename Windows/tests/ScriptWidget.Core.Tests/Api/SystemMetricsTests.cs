using System.Text.Json.Nodes;
using ScriptWidget.Core.Api;
using ScriptWidget.Core.Runtime;

namespace ScriptWidget.Core.Tests.Api;

public sealed class SystemMetricsTests(ScriptRuntimeFixture runtime) : IClassFixture<ScriptRuntimeFixture>
{
    [Fact]
    public void CpuUsageIsTheBusyShareOfKernelAndUserTime()
    {
        var before = new SystemMetrics.CpuTimes(Idle: 700, Kernel: 1000, User: 200);
        // 100 idle of 200 kernel and 50 user: 150 busy of 250. Kernel time includes idle time.
        Assert.Equal(0.6, SystemMetrics.CpuUsageBetween(before, new SystemMetrics.CpuTimes(800, 1200, 250)), 12);
        Assert.Equal(0, SystemMetrics.CpuUsageBetween(before, before));
        // Counters that went back count as no time, and the share never leaves 0…1.
        Assert.Equal(0, SystemMetrics.CpuUsageBetween(before, new SystemMetrics.CpuTimes(600, 900, 100)));
        Assert.Equal(1, SystemMetrics.CpuUsageBetween(before, new SystemMetrics.CpuTimes(700, 1100, 300)));
        Assert.Equal(0, SystemMetrics.CpuUsageBetween(before, new SystemMetrics.CpuTimes(900, 1100, 200)));
    }

    [Fact]
    public void ThroughputSumsTheInterfacesInBothSamples()
    {
        var before = new Dictionary<string, SystemMetrics.InterfaceBytes>
        {
            ["ethernet"] = new(1000, 500), ["wifi"] = new(70, 30), ["gone"] = new(1, 1),
        };
        var after = new Dictionary<string, SystemMetrics.InterfaceBytes>
        {
            // wifi was reset: its step back is no traffic. An interface in one sample only is left out.
            ["ethernet"] = new(1600, 700), ["wifi"] = new(10, 10), ["vpn"] = new(5000, 5000),
        };
        Assert.Equal((1200.0, 400.0), SystemMetrics.NetworkThroughputBetween(before, after, 0.5)!.Value);
        Assert.Null(SystemMetrics.NetworkThroughputBetween(before, after, 0));
        Assert.Null(SystemMetrics.NetworkThroughputBetween(before, after, double.NaN));
    }

    [Fact]
    public void ScriptsMeasureThisMachine()
    {
        const string source = """
            const read = (call) => { try { return call(); } catch (error) { return String(error.message); } };
            $render(<text>{JSON.stringify({
              cpu: read(() => $system.cpuUsage()), again: read(() => $system.cpuUsage()), network: read(() => $system.networkThroughput()),
              supports: ["cpuUsage", "networkThroughput", "battery", "constructor"].map((name) => $system.supports(name)),
            })}</text>);
            """;
        var files = new MemoryPackageFiles(new Dictionary<string, string> { ["main.jsx"] = source });
        var request = new ExecutionRequest { Files = files, Prepared = runtime.Compiler.Prepare(files), TimeoutMilliseconds = 5000 };
        var result = runtime.Executor.Execute(request);
        Assert.Null(result.Error);
        var tree = Json.ParseObject(result.Tree!);
        var values = Json.ParseObject(tree["children"]![0]!.GetValue<string>());
        var cpu = values["cpu"]!.GetValue<double>();
        Assert.InRange(cpu, 0, 1);
        // A second call within a second reuses the measurement.
        Assert.Equal(cpu, values["again"]!.GetValue<double>());
        var network = values["network"]!.AsObject();
        Assert.Equal(["receivedBytesPerSecond", "sentBytesPerSecond"], network.Select(pair => pair.Key).OrderBy(key => key, StringComparer.Ordinal));
        foreach (var (_, rate) in network) Assert.True(double.IsFinite(rate!.GetValue<double>()) && rate.GetValue<double>() >= 0, network.ToJsonString());
        Assert.Equal("[true,true,false,false]", values["supports"]!.ToJsonString());
    }

    /// <summary>
    /// <c>$system.audioOutput()</c> (runtime 1.10) is not implemented on Windows yet (see
    /// docs/windows/TODO.md); the shared android-apis.js answers for it.
    /// </summary>
    [Fact]
    public void TheAudioOutputIsUnsupported()
    {
        const string source = """
            const read = (call) => { try { return call(); } catch (error) { return String(error.message); } };
            $render(<text>{JSON.stringify({ output: read(() => $system.audioOutput()), supports: $system.supports("audioOutput") })}</text>);
            """;
        var files = new MemoryPackageFiles(new Dictionary<string, string> { ["main.jsx"] = source });
        var request = new ExecutionRequest { Files = files, Prepared = runtime.Compiler.Prepare(files), TimeoutMilliseconds = 5000 };
        var result = runtime.Executor.Execute(request);
        Assert.Null(result.Error);
        var values = Json.ParseObject(Json.ParseObject(result.Tree!)["children"]![0]!.GetValue<string>());
        Assert.Equal("[unsupported_platform] $system.audioOutput is not supported on Windows in this release", values["output"]!.GetValue<string>());
        Assert.False(values["supports"]!.GetValue<bool>());
    }

    [Fact]
    public void RuntimeVersionsCompareAsNumbers()
    {
        // 1.10 is newer than 1.9 and 1.2: never compared as text or as decimals.
        Assert.True(SystemGate.SupportsRuntime("1.9", "1.10"));
        Assert.True(SystemGate.SupportsRuntime("1.2", "1.10"));
        Assert.False(SystemGate.SupportsRuntime("1.10", "1.9"));
        Assert.False(SystemGate.SupportsRuntime("1.10", "1.2"));
    }
}
