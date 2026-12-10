# ScriptWidget runtime API 1.10

The public JavaScript/JSX host contract is versioned independently from the app. Scripts can read `$runtime.apiVersion` and must feature-detect optional device capabilities.

## Global API

Version 1.10 adds [`$system.audioOutput()`](audio-api.md): the current audio output device as `{ name, kind, volume, muted }`, or `null` when there is none, read-only and without a permission. Device identifiers and addresses are never returned. The Mac reads CoreAudio's default output device, iPhone and iPad the current audio route (`muted` is always `null` there), Android the device media plays on, Linux PipeWire's default sink through `wpctl`, Windows the default output device from Core Audio. `$system.supports("audioOutput")` tells a script whether it can call it. Runtime versions compare as numbers: 1.10 is newer than 1.9, so a widget that calls it should declare `minimumRuntimeVersion` 1.10.

Version 1.9 adds the read-only [`$bluetooth`](bluetooth-api.md) namespace and the `bluetooth` package permission: `devices()` returns the battery levels of connected accessories (name, kind, level and charging, never an address). The Mac reads Apple keyboards, mice and trackpads, Android reads external input devices, Linux reads `/sys/class/power_supply`; iPhone, iPad and Windows answer `[unsupported_platform]`.

Version 1.8 adds two read-only measurements of the whole machine to `$system`: `cpuUsage()` returns the CPU busy share from 0 to 1, and `networkThroughput()` returns `{ receivedBytesPerSecond, sentBytesPerSecond }` summed over every network interface except the loopback. The host takes two samples about 200 ms apart when the script asks, and reuses the result for a second. They need no permission. The Mac, Windows and Linux measure them; iPhone, iPad and Android throw `[unsupported_platform]`. `$system.supports("cpuUsage")` and `$system.supports("networkThroughput")` tell a script which it can call, so it can show something else without a `try`/`catch`. A widget that calls them should declare `minimumRuntimeVersion` 1.8.

Version 1.7 adds read-only `$settings` and the `settings` manifest field: a widget declares settings, the app draws a form, and the script reads the chosen values. See [Widget settings](settings-api.md).

Version 1.4 adds `$reminders`, `$photos`, expanded Health summaries, `$services` and read-only playback snapshots (iPhone, iPad and Android) through [`$music`](music-api.md). [Connected Services](services-api.md) starts with authenticated GitHub profiles through native account approval; Web samples do not grant real access. The additive `backgroundMaterial` JSX property supplies bounded public SwiftUI frosted material with accessibility fallbacks; see [Visual effects](visual-effects.md).

Version 1.3 adds the read-only `$calendar` API, explicit `calendar` package permission and bounded queries/cache. See [Calendar API](calendar-api.md). This describes the current source contract; earlier uploaded builds do not contain these additions.

Version 1.1 adds `$xml` to the 1.0 globals: `$component`, `$console`, `$dataSource`, `$device`, `$dynamic_island`, `$element`, `$error`, `$fetch`, `$file`, `$getenv`, `$health`, `$http`, `$import`, `$location`, `$render`, `$runtime`, `$storage`, `$system`, `console`, and `fetch`.

`$dataSource.request(pluginID, operationID, parameters)` calls an installed declarative connector. It is available only to Package 2.0 widgets that declare the plugin identifier, `network` permission, and the connector host. See [Data Source Plugins](data-source-plugins.md).

Removing or changing the meaning of a 1.0 global requires a new major API version. Additive properties may ship in a minor version.

### Which systems each API runs on

A widget package installs on every system, but not every API has something behind it everywhere. An API a system lacks answers `false` from `isAvailable()` and rejects its calls with `[unsupported_platform]`; `$system.platform()` tells a script where it runs. [Platform support](platform-support.md) explains each limit and lists the widget features by system; each API's own page repeats its line of this table. The same for the JSX components is at the top of the [component reference](scriptwidget-runtime-api.md).

<!-- platforms:start -->
| API | iPhone and iPad | Mac | Android | Windows | Linux |
| --- | --- | --- | --- | --- | --- |
| `$device`, `$system`, `$storage`, `$file`, `fetch`, `$http`, `$xml` | Yes | Yes | Yes | Yes | Yes |
| `$system.cpuUsage()`, `$system.networkThroughput()` (runtime 1.8) | No | Yes | No | Yes | Yes |
| `$system.audioOutput()` (runtime 1.10) | The current route and its volume; mute state unknown | Yes | The device media plays on and the media volume | Core Audio's default output device | PipeWire's default sink, through wpctl |
| `$settings` (Settings 1.0) | Yes | Yes | Yes | The declared defaults; the management window has no settings form yet | The declared defaults; the management window has no settings form yet |
| `$dataSource` (Data Source Plugins) | Yes | Yes | Yes | Yes | Yes |
| `$weather` | Yes | Yes | Yes | Yes | Yes |
| `$calendar` | Yes | Yes | Yes, for calendars selected in the app | No | No |
| `$photos` | Yes | Yes | Individual photos picked in the app, no albums | No | Pictures picked for the widget in the management window, no albums |
| `$contacts` | Yes | Yes | Yes, for contacts picked in the app | No | No |
| `$documents` | Yes | Yes | Yes, for files picked in the app | No | Files picked for the widget in the management window |
| `$maps` | Yes | Yes | Geocoding and place search; no `snapshot` | No | No |
| `$notifications` | Yes | Yes | Yes, delivery is inexact | No | Yes, shown by the background service; delivery is inexact |
| `$services` (GitHub) | Yes | Yes | With a fine-grained token, no OAuth sign-in | No | With a fine-grained token kept in the system keyring, no OAuth sign-in |
| `$icloud` | Yes | Yes | A sync folder the user picks; cannot exchange data with an iPhone | No | No |
| `$location` | Yes | No | Yes; widgets see the position saved while the app was open | No | No |
| `$health` | Yes | No | Health Connect; no ring goals or stand time | No | No |
| `$music` | Yes | No | The active media session of any app | No | The active MPRIS player, read only |
| `$bluetooth` (runtime 1.9) | No | Apple keyboards, mice and trackpads; no AirPods | External input devices that report a battery; no headphones | No | Accessories in /sys/class/power_supply; headphones only when their driver publishes a battery there |
| `$alarms` | Yes | No | Yes, inexact, no system alarm UI | No | No |
| `$reminders` | Yes | Yes | No | No | No |
| `$home` | Yes | No | No | No | No |
<!-- platforms:end -->

### Built-in text and data handling

JavaScript already provides `String.prototype.includes`, `indexOf`, `match`, and `replace` for text search, plus `JSON.parse` and `JSON.stringify` for JSON. `$json(value)` remains a shorthand for `JSON.stringify(value)` when a JSX property needs a JSON string.

`$xml.parse(source)` parses an XML string into a node with `name`, `attributes`, `text`, and `children`. `text` contains only direct text in that node; child text stays in its child node. Whitespace is preserved. The result is a plain JavaScript object, not a DOM or XPath interface.

```jsx
const feed = $xml.parse('<feed><title>News</title></feed>');
const title = feed.children.find(child => child.name === 'title')?.text ?? 'Untitled';
$render(<text>{title}</text>);
```

XML input is limited to 256 KiB, 2,048 elements, 32 levels, and 256 KiB of decoded text. DTDs and entity declarations are rejected, and external entities are never resolved. Invalid or oversized XML throws an `Error`. This parser requires no package permission and cannot read files or make network requests. Package 2.0 network permissions still apply when the XML comes from a URL.

## Local record updates

Runtime 1.3 adds package-scoped `$storage.compareAndSetString` and `$storage.compareAndSetJSON`. Use them for concurrent application/widget updates; a separate read followed by an ordinary set does not prevent lost records. See [package storage](storage-api.md).

## Health permission privacy

Runtime 1.3 adds `$health.authorizationStatus()`, which returns `notDisclosed` on devices with HealthKit data availability and `unavailable` elsewhere. It does not report individual read grants. `requestAuthorization()` completes the consent flow; its Boolean is not proof that every read type was shared. Empty or zero-valued results can mean no records or data the person chose not to share. Settings reports review status without probing private samples to infer consent. This follows [Apple’s HealthKit read-permission privacy rule](https://developer.apple.com/documentation/healthkit/hkhealthstore/authorizationstatus%28for%3A%29). Web Mock Data provides a matching **No shared data** scenario.

Packages may declare an optional `minimumRuntimeVersion` public API floor, independently of their Package 2.0 `runtimeVersion` ABI. Incompatible packages are rejected before compilation, rendering or actions. See [Package 2.0 compatibility](package-format.md#compatibility).

## Resource limits

- Source text: 512 KiB per execution.
- Transpiled JavaScript: 2 MiB per execution.
- Execution: 5 seconds, including unresolved asynchronous work. Compiler-inserted checks at loops, function entries, catch and finally blocks unwind synchronous scripts after cancellation. Cancellation is sticky, so catching an exception cannot resume another guarded loop. Native built-ins and the trusted Babel parser cannot be forcibly interrupted using public JavaScriptCore APIs.
- Legacy dynamic JavaScript is supported: direct `eval` retains caller scope; indirect eval and `Function`, async/generator constructors retain global scope. Compiler-recognized eval calls and dynamic constructor bodies receive cancellation checks, including nested source. Reflectively obtained intrinsic eval, dynamic `with` scopes, and native built-ins cannot be guaranteed to unwind synchronously using public JavaScriptCore APIs. Dynamic source uses the same source/compile budgets as package source. Legacy non-strict `with` statements are supported. The internal `__scriptWidgetCheckExecution`, `__scriptWidgetPrepareEval`, `__scriptWidgetIndirectEval`, and `__scriptWidgetResolveEval` identifiers remain reserved.
- Old compiled artifacts are rebuilt with compiler fingerprint `scriptwidget-babel-v5` before execution; authored package files remain unchanged.

Limits are available under `$runtime.limits`. Exceeding one produces a visible resource-limit error instead of a blank widget. Widget extensions remain subject to stricter operating-system CPU and memory budgets.

Bundled templates are contract-tested against the source limit. New examples must keep `main.jsx` UTF-8 encoded and runnable without undocumented globals.

## Frame and appearance

A finite, nonnegative numeric `frame` or a numeric string sets a square size: `frame={64}` and `frame="64"` both mean 64 × 64 points. Existing `frame="64,48"`, `frame="max"`, and alignment forms remain supported. Leave space around stroked shapes for their line width.

`$device.isdarkmode()` uses the appearance captured when its runtime is created, so JavaScript worker threads preserve the rendering context's light/dark choice. On macOS this resolves the native drawing appearance instead of always reporting dark mode.

Location authorization, snapshots, and limits: [Location API](location-api.md).

Scheduled dates, slot environments and future-entry restrictions: [Scheduled widget states](timeline-api.md).
