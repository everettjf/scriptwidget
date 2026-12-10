using ScriptWidget.Core.Hosting;
using ScriptWidget.Core.Runtime;

namespace ScriptWidget.Core.Tests.Api;

/// <summary>
/// <c>$bluetooth</c> (runtime 1.9) is not implemented on Windows: Windows has no
/// public API that reports the battery of a paired accessory to a desktop app.
/// The shared android-apis.js answers for it.
/// </summary>
public sealed class BluetoothTests(ScriptRuntimeFixture runtime) : IClassFixture<ScriptRuntimeFixture>
{
    private const string Source = """
        $bluetooth.devices().then(
          () => $render(<text>read</text>),
          (error) => $render(<text>{[$bluetooth.isAvailable(), $bluetooth.authorizationStatus(), String(error)].join("|")}</text>));
        """;

    private string Run(string permissions)
    {
        var manifest = $$"""
            {"entry":"main.jsx","formatVersion":2,"id":"com.example.bluetooth","name":"Bluetooth","minimumRuntimeVersion":"1.9","networkDomains":[],"permissions":{{permissions}},"runtimeVersion":"1.0","supportedFamilies":["systemSmall"],"version":"1.0.0"}
            """;
        var files = new MemoryPackageFiles(new Dictionary<string, string> { ["main.jsx"] = Source, ["widget.json"] = manifest });
        var request = new ExecutionRequest { Files = files, Prepared = runtime.Compiler.Prepare(files), TimeoutMilliseconds = 5000 };
        var result = runtime.Executor.Execute(request);
        Assert.Null(result.Error);
        return Json.ParseObject(result.Tree!)["children"]![0]!.GetValue<string>();
    }

    [Fact]
    public void ADeclaringPackageIsToldThePlatformIsUnsupported() =>
        Assert.Equal("false|unavailable|[unsupported_platform] $bluetooth.devices is not supported on Windows in this release", Run("""["bluetooth"]"""));

    [Fact]
    public void AnUndeclaredPackageIsDenied() =>
        Assert.Equal("false|undeclared|[permission_denied] Declare bluetooth in widget.json", Run("[]"));

    [Fact]
    public void TemplatesThatNeedItAreNotListed() => Assert.True(Library.IsUnsupportedApi("bluetooth"));
}
