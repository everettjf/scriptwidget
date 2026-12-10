using ScriptWidget.Core.Api;
using ScriptWidget.Core.Runtime;

namespace ScriptWidget.Core.Tests.Api;

/// <summary>An endpoint reader that answers from a function instead of Core Audio.</summary>
internal sealed class FakeAudioEndpointReader(Func<AudioEndpoint?> read, bool available = true) : IAudioEndpointReader
{
    public int Reads { get; private set; }
    public bool IsAvailable => available;
    public AudioEndpoint? ReadDefault() { Reads++; return read(); }
}

/// <summary>
/// The pure rules of <c>$system.audioOutput()</c> (runtime 1.10). They need
/// neither QuickJS nor Windows.
/// </summary>
public sealed class AudioOutputRulesTests
{
    [Theory]
    [InlineData(1, null, "speaker")]
    [InlineData(2, null, "speaker")]
    [InlineData(3, null, "headphones")]
    [InlineData(5, "HDAUDIO", "headphones")]
    [InlineData(6, null, "headphones")]
    [InlineData(7, null, "hdmi")]
    [InlineData(8, null, "hdmi")]
    [InlineData(9, "HDAUDIO", "hdmi")]
    [InlineData(0, null, "other")]
    [InlineData(10, null, "other")]
    [InlineData(null, null, "other")]
    // The bus wins over the form factor: a Bluetooth headset also says Headset.
    [InlineData(5, "BTHENUM", "bluetooth")]
    [InlineData(3, "BTHHFENUM", "bluetooth")]
    [InlineData(3, "bthledevice", "bluetooth")]
    [InlineData(1, "USB", "usb")]
    [InlineData(3, "USB", "usb")]
    public void KindsComeFromTheBusAndTheFormFactor(int? formFactor, string? enumerator, string kind) =>
        Assert.Equal(kind, AudioOutputRules.Kind(formFactor, enumerator));

    [Fact]
    public void NamesAreCleanedAndBounded()
    {
        Assert.Equal("Speakers (Realtek(R) Audio)", AudioOutputRules.Name("  Speakers (Realtek(R) Audio)​\n", "speaker"));
        Assert.Equal("Speaker", AudioOutputRules.Name(null, "speaker"));
        Assert.Equal("Display Audio", AudioOutputRules.Name(" \u0007 ", "hdmi"));
        Assert.Equal("Audio Output", AudioOutputRules.Name("", "other"));
        // 64 scalars: a character outside the basic plane counts once.
        var headphones = string.Concat(Enumerable.Repeat("\U0001F3A7", 70));
        Assert.Equal(64, AudioOutputRules.Name(headphones, "headphones").EnumerateRunes().Count());
        // A cut that ends in a space is trimmed again.
        Assert.Equal(new string('a', 63), AudioOutputRules.Name(new string('a', 63) + " b", "speaker"));
    }

    [Fact]
    public void TheApiIsListedOnlyWhenTheReaderIsAvailable()
    {
        var module = new AudioOutputModule(new FakeAudioEndpointReader(() => null));
        Assert.Equal(["$system.audioOutput"], module.Apis);
        Assert.True(module.Handles("system.audioOutput"));
        Assert.Empty(new AudioOutputModule(new FakeAudioEndpointReader(() => null, available: false)).Apis);
    }

    [Fact]
    public void LevelsAreRoundedAndClamped()
    {
        Assert.Equal(0.43, AudioOutputRules.Level(0.426));
        Assert.Equal(1, AudioOutputRules.Level(1.2));
        Assert.Equal(0, AudioOutputRules.Level(-0.1));
        Assert.Null(AudioOutputRules.Level(double.NaN));
        Assert.Null(AudioOutputRules.Level(null));
    }

    [Fact]
    public void TheReplyHasExactlyFourFields()
    {
        Assert.Equal("null", AudioOutputRules.Reply(AudioOutputRules.Output(null)));
        var output = AudioOutputRules.Output(new AudioEndpoint("Anna's Headphones", 3, "BTHENUM", 0.4999, false));
        Assert.Equal("""{"name":"Anna's Headphones","kind":"bluetooth","volume":0.5,"muted":false}""", AudioOutputRules.Reply(output));
        Assert.Equal("""{"name":"Display Audio","kind":"hdmi","volume":null,"muted":null}""",
            AudioOutputRules.Reply(AudioOutputRules.Output(new AudioEndpoint(null, 9, null, null, null))));
    }
}

/// <summary>
/// <c>$system.audioOutput()</c> from a script, against a fake endpoint reader,
/// never this machine's Core Audio.
/// </summary>
public sealed class AudioOutputTests(ScriptRuntimeFixture runtime) : IClassFixture<ScriptRuntimeFixture>
{
    private const string Source = """
        const read = (call) => { try { return call(); } catch (error) { return String(error.message); } };
        $render(<text>{JSON.stringify({ output: read(() => $system.audioOutput()), supports: $system.supports("audioOutput") })}</text>);
        """;

    private (string Output, bool Supports) Run(params INativeModule[] modules)
    {
        var files = new MemoryPackageFiles(new Dictionary<string, string> { ["main.jsx"] = Source });
        var request = new ExecutionRequest { Files = files, Prepared = runtime.Compiler.Prepare(files), TimeoutMilliseconds = 5000, Modules = modules };
        var result = runtime.Executor.Execute(request);
        Assert.Null(result.Error);
        var values = Json.ParseObject(Json.ParseObject(result.Tree!)["children"]![0]!.GetValue<string>());
        return (Json.Stringify(values["output"]), values["supports"]!.GetValue<bool>());
    }

    [Fact]
    public void ScriptsReadTheDefaultOutput()
    {
        var reader = new FakeAudioEndpointReader(() => new AudioEndpoint("Speakers (Realtek(R) Audio)", 1, "HDAUDIO", 0.42, true));
        var (output, supports) = Run(new AudioOutputModule(reader));
        Assert.Equal("""{"name":"Speakers (Realtek(R) Audio)","kind":"speaker","volume":0.42,"muted":true}""", output);
        Assert.True(supports);
        Assert.Equal(1, reader.Reads);
    }

    [Fact]
    public void NoOutputDeviceIsNull() =>
        Assert.Equal(("null", true), Run(new AudioOutputModule(new FakeAudioEndpointReader(() => null))));

    [Fact]
    public void AFailedReadIsUnavailable() =>
        Assert.Equal(("\"[unavailable] The audio output could not be read\"", true),
            Run(new AudioOutputModule(new FakeAudioEndpointReader(() => throw new TimeoutException()))));

    [Fact]
    public void WithoutAReaderTheApiIsUnsupported()
    {
        const string message = "\"[unsupported_platform] $system.audioOutput is not supported on Windows in this release\"";
        Assert.Equal((message, false), Run(new AudioOutputModule(new FakeAudioEndpointReader(() => throw new InvalidOperationException(), available: false))));
        Assert.Equal((message, false), Run());
    }
}
