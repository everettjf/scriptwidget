# Data API capability catalog

> Generated from `Editor/editorfe/src/dataAPICatalog.js` and `Editor/editorfe/src/platformSupport.js`. Native JSExport protocols remain authoritative. This catalog is descriptive and grants no permissions.

This covers device, system, health, location, calendar, reminders, photos and connected-service data methods. Files, network, storage, rendering and runtime configuration retain their own contracts. Platforms list intended real-data support, not mocked browser execution; hardware and OS authorization still determine availability.

Existing data-method return formats are unchanged. Present manifests now undergo package and minimum-version validation before execution. In particular, HealthKit does not expose individual read-denial status, and location cache presence is not proof that permission is still granted. Default mock values are illustrative, never measurements from the current device.

## Which systems each API runs on

"Native platforms" in the method table below means the Apple systems. Android, Windows and Linux run the same scripts on another engine; what they support is per API, not per method, and [Platform support](platform-support.md) explains each limit. An API a system lacks answers `false` from `isAvailable()` and rejects with `[unsupported_platform]`.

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

## Methods

| API | Minimum native API | Native platforms | Execution | Authorization | Operation |
| --- | --- | --- | --- | --- | --- |
| `$music.isAvailable()` | 1.4 | ios | Synchronous | musicRead | availability |
| `$music.authorizationStatus()` | 1.4 | ios | Synchronous | musicRead | availability |
| `$music.current()` | 1.4 | ios | Promise | musicRead | read |
| `$bluetooth.isAvailable()` | 1.9 | macos | Synchronous | bluetoothRead | availability |
| `$bluetooth.authorizationStatus()` | 1.9 | macos | Synchronous | bluetoothRead | availability |
| `$bluetooth.devices()` | 1.9 | macos | Promise | bluetoothRead | read |
| `$services.status(service)` | 1.4 | ios, macos | Promise | serviceAccount | read |
| `$services.profile(service)` | 1.4 | ios, macos | Promise | serviceAccount | read |
| `$device.screen()` | 1.0 | ios, macos | Synchronous | none | read |
| `$device.language()` | 1.0 | ios, macos | Synchronous | none | read |
| `$device.model()` | 1.0 | ios, macos | Synchronous | none | read |
| `$device.name()` | 1.0 | ios, macos | Synchronous | none | read |
| `$device.battery()` | 1.0 | ios, macos | Synchronous | none | read |
| `$device.systemVersion()` | 1.0 | ios, macos | Synchronous | none | read |
| `$device.isdarkmode()` | 1.0 | ios, macos | Synchronous | none | read |
| `$device.totalDiskSpace()` | 1.0 | ios, macos | Synchronous | none | read |
| `$device.freeDiskSpace()` | 1.0 | ios, macos | Synchronous | none | read |
| `$system.appInfo()` | 1.0 | ios, macos | Synchronous | none | read |
| `$system.locale()` | 1.0 | ios, macos | Synchronous | none | read |
| `$system.preferredLanguages()` | 1.0 | ios, macos | Synchronous | none | read |
| `$system.timeZone()` | 1.0 | ios, macos | Synchronous | none | read |
| `$system.is24HourClock()` | 1.0 | ios, macos | Synchronous | none | read |
| `$system.calendarInfo()` | 1.0 | ios, macos | Synchronous | none | read |
| `$system.systemUptime()` | 1.0 | ios, macos | Synchronous | none | read |
| `$system.memory()` | 1.0 | ios, macos | Synchronous | none | read |
| `$system.thermalState()` | 1.0 | ios, macos | Synchronous | none | read |
| `$system.lowPowerMode()` | 1.0 | ios, macos | Synchronous | none | read |
| `$system.brightness()` | 1.0 | ios, macos | Synchronous | none | read |
| `$system.reduceMotionEnabled()` | 1.0 | ios, macos | Synchronous | none | read |
| `$system.platform()` | 1.0 | ios, macos | Synchronous | none | read |
| `$system.hostName()` | 1.0 | ios, macos | Synchronous | none | read |
| `$system.processName()` | 1.0 | ios, macos | Synchronous | none | read |
| `$system.osVersionString()` | 1.0 | ios, macos | Synchronous | none | read |
| `$system.processorCount()` | 1.0 | ios, macos | Synchronous | none | read |
| `$system.activeProcessorCount()` | 1.0 | ios, macos | Synchronous | none | read |
| `$system.cpuUsage()` | 1.8 | macos | Synchronous | none | read |
| `$system.networkThroughput()` | 1.8 | macos | Synchronous | none | read |
| `$system.supports(name)` | 1.8 | ios, macos | Synchronous | none | availability |
| `$system.audioOutput()` | 1.10 | ios, macos | Synchronous | none | read |
| `$photos.isAvailable()` | 1.4 | ios, macos | Synchronous | photosRead | availability |
| `$photos.authorizationStatus()` | 1.4 | ios, macos | Synchronous | photosRead | availability |
| `$photos.requestAuthorization()` | 1.4 | ios, macos | Promise | photosRead | authorization |
| `$photos.items(options?)` | 1.4 | ios, macos | Promise | photosRead | read |
| `$calendar.isAvailable()` | 1.3 | ios, macos | Synchronous | calendarRead | availability |
| `$calendar.authorizationStatus()` | 1.3 | ios, macos | Synchronous | calendarRead | availability |
| `$calendar.requestAuthorization()` | 1.3 | ios, macos | Promise | calendarRead | authorization |
| `$calendar.calendars()` | 1.3 | ios, macos | Promise | calendarRead | read |
| `$calendar.events(options?)` | 1.3 | ios, macos | Promise | calendarRead | read |
| `$reminders.isAvailable()` | 1.4 | ios, macos | Synchronous | remindersRead | availability |
| `$reminders.authorizationStatus()` | 1.4 | ios, macos | Synchronous | remindersRead | availability |
| `$reminders.requestAuthorization()` | 1.4 | ios, macos | Promise | remindersRead | authorization |
| `$reminders.lists()` | 1.4 | ios, macos | Promise | remindersRead | read |
| `$reminders.items(options?)` | 1.4 | ios, macos | Promise | remindersRead | read |
| `$reminders.create(options)` | 1.4 | ios, macos | Promise | remindersWrite | write |
| `$reminders.update(options)` | 1.4 | ios, macos | Promise | remindersWrite | write |
| `$reminders.setCompleted(options)` | 1.4 | ios, macos | Promise | remindersWrite | write |
| `$health.authorizationStatus()` | 1.3 | ios | Synchronous | healthRead | availability |
| `$health.sleepSummary(options?)` | 1.4 | ios | Promise | healthRead | read |
| `$health.activitySummary(options?)` | 1.4 | ios | Promise | healthRead | read |
| `$health.workouts(options?)` | 1.4 | ios | Promise | healthRead | read |
| `$health.isAvailable()` | 1.0 | ios | Synchronous | healthRead | availability |
| `$health.requestAuthorization()` | 1.0 | ios | Promise | healthRead | authorization |
| `$health.stepCountToday()` | 1.0 | ios | Promise | healthRead | read |
| `$health.activeEnergyToday()` | 1.0 | ios | Promise | healthRead | read |
| `$health.heartRateLatest()` | 1.0 | ios | Promise | healthRead | read |
| `$location.isAvailable()` | 1.0 | ios | Synchronous | locationWhenInUse | availability |
| `$location.authorizationStatus()` | 1.0 | ios | Synchronous | locationWhenInUse | availability |
| `$location.isAuthorizedForWidgetUpdates()` | 1.3 | ios | Synchronous | locationWhenInUse | availability |
| `$location.requestAuthorization(options?)` | 1.0 | ios | Promise | locationWhenInUse | authorization |
| `$location.current(options?)` | 1.0 | ios | Promise | locationWhenInUse | read |
| `$notifications.status()` | 1.6 | ios, macos | Promise | systemAccess | read |
| `$notifications.pending()` | 1.6 | ios, macos | Promise | systemAccess | read |
| `$notifications.schedule(options)` | 1.6 | ios, macos | Promise | systemAccess | write |
| `$notifications.cancel(key)` | 1.6 | ios, macos | Promise | systemAccess | write |
| `$health.dailyStatistics(options)` | 1.6 | ios | Promise | healthRead | read |
| `$calendar.create(options)` | 1.6 | ios, macos | Promise | systemAccess | write |
| `$calendar.update(options)` | 1.6 | ios, macos | Promise | systemAccess | write |
| `$weather.forecast(options)` | 1.6 | ios, macos | Promise | systemAccess | read |
| `$alarms.status()` | 1.6 | ios | Promise | systemAccess | read |
| `$alarms.pending()` | 1.6 | ios | Promise | systemAccess | read |
| `$alarms.schedule(options)` | 1.6 | ios | Promise | systemAccess | write |
| `$alarms.cancel(key)` | 1.6 | ios | Promise | systemAccess | write |
| `$alarms.stop(key)` | 1.6 | ios | Promise | systemAccess | write |
| `$alarms.pause(key)` | 1.6 | ios | Promise | systemAccess | write |
| `$alarms.resume(key)` | 1.6 | ios | Promise | systemAccess | write |
| `$documents.list()` | 1.6 | ios, macos | Promise | systemAccess | read |
| `$documents.readJSON(id)` | 1.6 | ios, macos | Promise | systemAccess | read |
| `$documents.readCSV(id)` | 1.6 | ios, macos | Promise | systemAccess | read |
| `$contacts.selected()` | 1.6 | ios, macos | Promise | systemAccess | read |
| `$maps.search(options)` | 1.6 | ios, macos | Promise | systemAccess | read |
| `$maps.geocode(address)` | 1.6 | ios, macos | Promise | systemAccess | read |
| `$maps.reverseGeocode(options)` | 1.6 | ios, macos | Promise | systemAccess | read |
| `$maps.snapshot(options)` | 1.6 | ios, macos | Promise | systemAccess | read |
| `$home.items()` | 1.6 | ios | Promise | systemAccess | read |
| `$home.setPower(options)` | 1.6 | ios | Promise | systemAccess | write |
| `$home.runScene(options)` | 1.6 | ios | Promise | systemAccess | write |

## music

Runtime 1.4. Read-only Music app playback, not every audio player. Requires an installed owner, music permission and Music library approval in native Settings. current() is asynchronous and returns provider, state, hasItem, nullable title/artist/album/duration/position and capturedAt. State may be playing while details are absent (Home Sharing). Native player access is main-thread-only: synchronous hosts prepare one snapshot before JSC waits; background previews capture on the main queue. No playback/queue mutation, scans, artwork, credential or subscription inference. No live queries in future entries/Live Activities. Main system-player API is unavailable on macOS; Web supplies editable samples, never actual device access.

**Runs on:** iPhone and iPad, Android (The active media session of any app), Linux (The active MPRIS player, read only). **Not on:** Mac, Windows.

### `$music.isAvailable`

Default editable preview sample:

```json
true
```

### `$music.authorizationStatus`

Default editable preview sample:

```json
"authorized"
```

### `$music.current`

Default editable preview sample:

```json
{
  "provider": "appleMusic",
  "state": "playing",
  "hasItem": true,
  "title": "Morning Light",
  "artist": "ScriptWidget Sessions",
  "album": "Focus",
  "duration": 224,
  "position": 86,
  "capturedAt": "2026-01-01T12:00:00Z"
}
```

## bluetooth

Runtime 1.9. Read-only battery levels of connected accessories. Requires bluetooth in widget.json (with minimumRuntimeVersion 1.9); without it isAvailable() is false, authorizationStatus() is undeclared and devices() rejects [permission_denied]. devices() resolves {status, items}: status is ok, or off when the platform reports the Bluetooth radio switched off; at most 16 items sorted by name, each exactly {name, kind, battery, charging}. name is at most 64 characters; kind is headphones, mouse, keyboard, trackpad or other; battery holds level, or left/right/case for headphones that report them, each 0 to 1; charging is true, false or null when unknown. Addresses, serial numbers and other identifiers are never returned. The Mac reads Apple keyboards, mice and trackpads from the I/O Registry (AirPods are not readable there); Android reads external input devices; Linux reads /sys/class/power_supply. iPhone, iPad and Windows reject [unsupported_platform]. Counts against the eight system-data queries and cannot run in future timeline entries or Live Activities. Web Studio returns editable samples, never this computer's accessories.

**Runs on:** Mac (Apple keyboards, mice and trackpads; no AirPods), Android (External input devices that report a battery; no headphones), Linux (Accessories in /sys/class/power_supply; headphones only when their driver publishes a battery there). **Not on:** iPhone and iPad, Windows.

### `$bluetooth.isAvailable`

Default editable preview sample:

```json
true
```

### `$bluetooth.authorizationStatus`

Default editable preview sample:

```json
"authorized"
```

### `$bluetooth.devices`

Default editable preview sample:

```json
{
  "status": "ok",
  "items": [
    {
      "name": "AirPods Pro",
      "kind": "headphones",
      "battery": {
        "left": 0.8,
        "right": 0.75,
        "case": 0.5
      },
      "charging": false
    },
    {
      "name": "Magic Mouse",
      "kind": "mouse",
      "battery": {
        "level": 0.62
      },
      "charging": null
    }
  ]
}
```

## services

Runtime 1.4: status(service) and profile(service) are asynchronous. Only provider: github. Unknown providers reject with service_operation. Requires an installed owner and services permission. profile additionally requires network and api.github.com in networkDomains, a native connected GitHub account and explicit owner grant. Native Settings handles credentials; scripts cannot log in or obtain tokens. profile returns service, subject, username, displayName, publicRepositories, privateRepositories, followers and following (missing values are null). No live queries in future entries or Live Activities. Eight shared data queries; native requests also share the eight concurrent/32 total network budget, while Web uses its existing preview network budget. Web uses editable best-state samples only; it never authenticates or sends these requests.

**Runs on:** iPhone and iPad, Mac, Android (With a fine-grained token, no OAuth sign-in), Linux (With a fine-grained token kept in the system keyring, no OAuth sign-in). **Not on:** Windows.

### `$services.status`

Default editable preview sample:

```json
"connected"
```

### `$services.profile`

Default editable preview sample:

```json
{
  "service": "github",
  "subject": "42",
  "username": "octocat",
  "displayName": "Mona",
  "publicRepositories": 32,
  "privateRepositories": 8,
  "followers": 128,
  "following": 24
}
```

## device

Device values depend on hardware. Some legacy Mac values are placeholders; inspect the API documentation before using them as measurements.

**Runs on:** iPhone and iPad, Mac, Android, Windows, Linux.

### `$device.screen`

Default editable preview sample:

```json
{
  "width": 390,
  "height": 844,
  "scale": 3
}
```

### `$device.language`

Default editable preview sample:

```json
"en"
```

### `$device.model`

Default editable preview sample:

```json
"iPhone"
```

### `$device.name`

Default editable preview sample:

```json
"My iPhone"
```

### `$device.battery`

Default editable preview sample:

```json
{
  "level": 0.8,
  "state": "unplugged"
}
```

### `$device.systemVersion`

Default editable preview sample:

```json
"26.0"
```

### `$device.isdarkmode`

Default editable preview sample:

```json
false
```

### `$device.totalDiskSpace`

Default editable preview sample:

```json
128000000000
```

### `$device.freeDiskSpace`

Default editable preview sample:

```json
64000000000
```

## system

System metadata. Hardware-specific values may be unavailable. Runtime 1.8 cpuUsage() and networkThroughput() measure the whole machine on the Mac, Windows and Linux only. Runtime 1.10 audioOutput() reads the current output device and its volume.

**Runs on:** iPhone and iPad, Mac, Android, Windows, Linux.

### `$system.appInfo`

Default editable preview sample:

```json
{
  "name": "ScriptWidget",
  "bundleId": "com.everettjf.scriptwidget",
  "version": "27.1.2",
  "build": "27012"
}
```

### `$system.locale`

Default editable preview sample:

```json
"en_US"
```

### `$system.preferredLanguages`

Default editable preview sample:

```json
[
  "en-US"
]
```

### `$system.timeZone`

Default editable preview sample:

```json
{
  "identifier": "UTC",
  "abbreviation": "GMT",
  "offsetSeconds": 0
}
```

### `$system.is24HourClock`

Default editable preview sample:

```json
false
```

### `$system.calendarInfo`

Default editable preview sample:

```json
{
  "identifier": "gregorian",
  "firstWeekday": 1,
  "minimumDaysInFirstWeek": 1
}
```

### `$system.systemUptime`

Default editable preview sample:

```json
3600
```

### `$system.memory`

Default editable preview sample:

```json
{
  "physical": 8589934592
}
```

### `$system.thermalState`

Default editable preview sample:

```json
"nominal"
```

### `$system.lowPowerMode`

Default editable preview sample:

```json
false
```

### `$system.brightness`

Default editable preview sample:

```json
0.5
```

### `$system.reduceMotionEnabled`

Default editable preview sample:

```json
false
```

### `$system.platform`

Default editable preview sample:

```json
"ios"
```

### `$system.hostName`

Default editable preview sample:

```json
"My iPhone"
```

### `$system.processName`

Default editable preview sample:

```json
"ScriptWidgetWidget"
```

### `$system.osVersionString`

Default editable preview sample:

```json
"Version 26.0"
```

### `$system.processorCount`

Default editable preview sample:

```json
6
```

### `$system.activeProcessorCount`

Default editable preview sample:

```json
6
```

### `$system.cpuUsage`

Runtime 1.8. Whole-machine CPU busy share, a number from 0 to 1. Read-only, no permission. Two samples of the machine's cumulative counters about 200 ms apart, taken when the script asks; a second call within a second reuses the result. iPhone, iPad and Android throw [unsupported_platform]: check $system.supports("cpuUsage") first.

**Runs on:** Mac, Windows, Linux. **Not on:** iPhone and iPad, Android.

Default editable preview sample:

```json
0.32
```

### `$system.networkThroughput`

Runtime 1.8. {receivedBytesPerSecond, sentBytesPerSecond} summed over every network interface except the loopback (a VPN's traffic also counts on the interface it runs over). Read-only, no permission. Two samples of the machine's cumulative counters about 200 ms apart, taken when the script asks; a second call within a second reuses the result. iPhone, iPad and Android throw [unsupported_platform]: check $system.supports("networkThroughput") first.

**Runs on:** Mac, Windows, Linux. **Not on:** iPhone and iPad, Android.

Default editable preview sample:

```json
{
  "receivedBytesPerSecond": 1250000,
  "sentBytesPerSecond": 240000
}
```

### `$system.supports`

Default editable preview sample:

```json
true
```

### `$system.audioOutput`

Runtime 1.10. The current audio output device, read-only, no permission: {name, kind, volume, muted}, or null when there is no output device. name is at most 64 characters; kind is speaker, headphones, bluetooth, usb, hdmi, airplay or other; volume is 0 to 1, or null when the device has no volume the system reports; muted is true, false or null when unknown (always null on iPhone and iPad). Device identifiers and addresses are never returned. The Mac reads the default output device (CoreAudio); iPhone and iPad the current audio route without activating a session; Android the device media plays on and the media volume; Linux PipeWire's default sink through wpctl; Windows the default output device (Core Audio). Where it cannot be read it throws [unsupported_platform]: check $system.supports("audioOutput") first. To switch the device or mute, link to the system's own controls; a widget cannot change them. Values are read when the entry is built, also for future timeline entries.

**Runs on:** iPhone and iPad (The current route and its volume; mute state unknown), Mac, Android (The device media plays on and the media volume), Windows (Core Audio's default output device), Linux (PipeWire's default sink, through wpctl).

Default editable preview sample:

```json
{
  "name": "MacBook Pro Speakers",
  "kind": "speaker",
  "volume": 0.5,
  "muted": false
}
```

## photos

Requires photos permission and explicit native photo/album selection (none by default). Limited Photos authorization is supported. items({limit:1..4,offset:0..63,maxAgeSeconds:0..86400}) returns bounded, metadata-stripped JPEG thumbnails as image data URLs. Four 768px / 128KiB thumbnails at most; private snapshots expire after 24h and are rechecked against current access, selected sources and asset revisions. Cloud-only items report unavailableCount; download them in Photos first. Future timeline/Live Activity presentations read matching snapshots only. Web uses editable sample data and photosSelection IDs; no actual library access.

**Runs on:** iPhone and iPad, Mac, Android (Individual photos picked in the app, no albums), Linux (Pictures picked for the widget in the management window, no albums). **Not on:** Windows.

### `$photos.isAvailable`

Default editable preview sample:

```json
true
```

### `$photos.authorizationStatus`

Default editable preview sample:

```json
"authorized"
```

### `$photos.requestAuthorization`

Default editable preview sample:

```json
true
```

### `$photos.items`

Default editable preview sample:

```json
{
  "status": "ready",
  "items": [
    {
      "id": "sample.photo",
      "image": "data:image/jpeg;base64,/9j/4AAQSkZJRgABAQAASABIAAD/4QBARXhpZgAATU0AKgAAAAgAAYdpAAQAAAABAAAAGgAAAAAAAqACAAQAAAABAAABgKADAAQAAAABAAABAAAAAAD/7QA4UGhvdG9zaG9wIDMuMAA4QklNBAQAAAAAAAA4QklNBCUAAAAAABDUHYzZjwCyBOmACZjs+EJ+/8AAEQgBAAGAAwEiAAIRAQMRAf/EAB8AAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//EALUQAAIBAwMCBAMFBQQEAAABfQECAwAEEQUSITFBBhNRYQcicRQygZGhCCNCscEVUtHwJDNicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1tfY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/EAB8BAAMBAQEBAQEBAQEAAAAAAAABAgMEBQYHCAkKC//EALURAAIBAgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKBCBRCkaGxwQkjM1LwFWJy0QoWJDThJfEXGBkaJicoKSo1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdoaWpzdHV2d3h5eoKDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uLj5OXm5+jp6vLz9PX29/j5+v/bAEMAAgICAgICBAICBAYEBAQGCAYGBgYICggICAgICgwKCgoKCgoMDAwMDAwMDA4ODg4ODhAQEBAQEhISEhISEhISEv/bAEMBAwMDBQQFCAQECBMNCw0TExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTE//dAAQAGP/aAAwDAQACEQMRAD8A/biiiiu08cKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigD//Q/biiiiu08cKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKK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8ZPqjNpumMVthwzdC/8A9j/OnGNzOpUUFdkvjHxm2oFtL0psQdHcdX9h/s/z+leb0UVslY86c3N3YUUUUyAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACvePgx8bNT+Gl8NN1Hdc6PM2ZIurRE9Xjz39V6H2PNeD0UjSlWlSkpwdmftNo+saZr+mQ6xo0y3FtcLvjkQ5BH9COhB5B4NaVflf8IPjJrHww1LyZN1zpU7Znt88g9N8eejDuOjDg9iP038P+INH8UaRDrmhTrcWs67kdf1BHUEdCDyDUNWPrsFjo4mPZ9Uf//S+tKKKK6z8/CiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACmSSRwxtLKwVVGSTwABSTTRW8TTzsERBkseABXhHi3xfLrchsrIlLVT9C5Hc+3oPz9nGNzOpVUFdkvi/xjJrDmw08lbVTyehkI7n29B+ftwNFFbJWPNnNyd2FFFFMkKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACvWvhP8W9b+F+r+bBm40+dh9otieG7bk/uuB379D2x5LRSLp1JU5KcHZo//0/rSiiius/PwooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACobi4gtYWublgiIMsx6AU26ureyt3urpwkaDJY14H4q8V3GvzeTDmO1Q/Kvdvdv8O1OMbmVWqoIk8WeLZtdlNrbZS1Q8Du59T/AEFcXRRWyVjzpScndhRRRTJCiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKAP/9T60ooorrPz8KKKKACiiigAooooAKKKKACiiigAooooAKKKKACq15eW2n2z3d44SNBkk0y/v7XTbV7y9cJGg5J/kPU18/eJfE114hucnKW6H5I/6n1P8qqMbmVWqoLzJPFHim58QXGxcx2yH5E9fdvf+VcpRRWqVjzpScndhRRRTJCiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigD/9X60ooorrPz8KKKKACiiigAooooAKKKKACiiigAooooAKo6jqNppVo17etsRfzJ9B6mm6pqlnpFm17ettReg7k+gHrXz34h8Q3niC786c7Y1+5GOij+p9TVRjcxq1lBeY/xH4ku/EN1vk+SFD8kfYe59TXOUUVqedKTbuwooopiCiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooA//9b60oqRYZX+4pP0FWV03UX+5byH6Kf8K6z4CzKVFay6Drj/AHLKc/SNv8KsJ4V8Tv8Ac026P0hf/CgfJLsYNFdOngvxc/TTbn8Y2H8xVhPAHjN+mnTfiMfzoH7KfZnIUV3C/Dbxu/TT3/FkH82qyvws8dt/y44+skf/AMVQV7Cp/K/uPPqK9JT4S+OG62yL9ZE/oTVlfg94zbqkK/WQf0BosP6vU/lZ5bRXra/Bjxc3V7Zfq7f0U1YX4JeKD9+4tR/wJz/7JRYf1Wr/ACnjlZmravZaLZte3rYUcADqx9BXpXjnwZH8PNCfXPEeoQKv3Y4k3GSV/wC6gIH4noB1r4t1vXL3Xrw3V2cAcIg6KPQf1PeqjG5y4mTo+7Jaj9e1+91+8NzcnCDhEHRR/j6msOiitTy223dhRRRTEFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAf/Z",
      "width": 384,
      "height": 256
    },
    {
      "id": "sample.photo.2",
      "image": "data:image/jpeg;base64,/9j/4AAQSkZJRgABAQAASABIAAD/4QBARXhpZgAATU0AKgAAAAgAAYdpAAQAAAABAAAAGgAAAAAAAqACAAQAAAABAAABgKADAAQAAAABAAABAAAAAAD/7QA4UGhvdG9zaG9wIDMuMAA4QklNBAQAAAAAAAA4QklNBCUAAAAAABDUHYzZjwCyBOmACZjs+EJ+/8AAEQgBAAGAAwEiAAIRAQMRAf/EAB8AAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//EALUQAAIBAwMCBAMFBQQEAAABfQECAwAEEQUSITFBBhNRYQcicRQygZGhCCNCscEVUtHwJDNicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1tfY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/EAB8BAAMBAQEBAQEBAQEAAAAAAAABAgMEBQYHCAkKC//EALURAAIBAgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKBCBRCkaGxwQkjM1LwFWJy0QoWJDThJfEXGBkaJicoKSo1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdoaWpzdHV2d3h5eoKDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uLj5OXm5+jp6vLz9PX29/j5+v/bAEMAAgICAgICBAICBAYEBAQGCAYGBgYICggICAgICgwKCgoKCgoMDAwMDAwMDA4ODg4ODhAQEBAQEhISEhISEhISEv/bAEMBAwMDBQQFCAQECBMNCw0TExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTE//dAAQAGP/aAAwDAQACEQMRAD8A/ayiiivVAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigD/9D9rKKKK9UAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoooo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AKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigApGZUUu5wBySe1NkkSJDJIQqqMkngADua+f8Axv46fWGbStJYrag4Zuhk/wDsf51dOm5uyJbsT+OPHbamX0jR2xbDh5B1k9h/s/z+leV0UV6UIKKsjJu4UUUVYgooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACvoL4IfHTVfhdfjTNS3XWiztmSHq0RPWSPPf1Xo3sea+faKzq0o1IuE1oVGbi+aJ+5Gi61pXiLS4Na0SdLm1uF3xyIcgj+hHQg8g8HmtSvyU+DHxs1r4Vap5Em660i4bM9tnkHp5keeA47jow4PYj9UPDviPRfFmjQa/4fnW5tbhdyOv6gjqCDwQeQa+ZxeElQl5Hq0ayqLzP//S+oKKKK+zPKCiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACo5ZYoI2mmYIiDLMTgADuaSeeG2ha4uGCIgyzHgACvnbxp42m1+Q2NgSlmp+hkI7n29B+J9tKVJzdkTKViXxt44k1x203TSUtFPJ6GQjuf9n0H4n284oor0oxUVZGLdwoooqgCiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAr2H4QfGLXvhTrPm2+bjTZ2H2m1J4btvT+64Hfv0PbHj1FROEZxcZrQcZOLuj//T+oKKKK+zPKCiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKgubm3s7d7q6cRxxjLMegFNu7y2sLZ7y8cRxxjLMe1fN/jDxlc+JJ/IgzHaIflTux/vN7+g7VpSpObJlKxL4y8aXHiKY2lpmOzQ8L0Lkd2/oK4OiivSjFRVkYt3CiiiqAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooA//1PqCiiivszygooooAKKKKACiiigAooooAKKKKACiiigAooooAKqX19aabave3riOKMZJP+etN1HUbPSrN76/cRxoOSf5D1J9K+afFfiy88TXeTmO2Q/u4/6t6n+XataVJzfkTKViXxd4vu/EtzsTMdrGfkj9f9pvf+VcbRRXoxioqyMW7hRRRVAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFAH//V+oKKKK+zPKCiiigAooooAKKKKACiiigAooooAKKKKACs/VNUstHsnv799kafmT2AHcmmavq9jolk1/qD7UXoO7HsAO5NfM3iXxNfeJb3z7j5Il/1cY6KP6k9zW1Ki5vyJlKxL4o8VXvia78yX5IEP7uMdB7n1PvXLUUV6EYpKyMW7hRRRVAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQB//1vqCipFhlf7ik/QVZTTdRk+5byH6IT/SvsrnlWKVFay6Drr/AHLKc/SNv8Ksp4U8UP8Ac026P0hf/ClzLuOzMCiuoXwT4vfpplz+MbD+Yqynw/8AGj9NNm/EY/nS549x8j7HHUV3K/DXxy/TT3/FkH82qyvwq8ev/wAuGPrLEP8A2al7WHdByS7HntFelp8I/HLdbZF+sif0NWU+DnjRuqQr9ZB/QGl7aH8w/Zy7HldFeur8FfGDdXtl+rt/Rasr8D/FR+/c2o/4E5/9kpe3h3H7KXY8ZrJ1rWrDQbFr+/bCjhVHVj6AetemePvB0Xw20B9f8TajAq/diiTcZJX/ALqAgZ9z0A5NfCviDxBf+Ir43l6cAcIg+6g9B/U966sPBVfeWxlUvDRkniPxHf8AiS9N1dnai8Rxjoo/x9TXP0UV6aSSsjAKKKKYBRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFAH//Z",
      "width": 384,
      "height": 256
    },
    {
      "id": "sample.photo.3",
      "image": "data:image/jpeg;base64,/9j/4AAQSkZJRgABAQAASABIAAD/4QBARXhpZgAATU0AKgAAAAgAAYdpAAQAAAABAAAAGgAAAAAAAqACAAQAAAABAAABgKADAAQAAAABAAABAAAAAAD/7QA4UGhvdG9zaG9wIDMuMAA4QklNBAQAAAAAAAA4QklNBCUAAAAAABDUHYzZjwCyBOmACZjs+EJ+/8AAEQgBAAGAAwEiAAIRAQMRAf/EAB8AAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//EALUQAAIBAwMCBAMFBQQEAAABfQECAwAEEQUSITFBBhNRYQcicRQygZGhCCNCscEVUtHwJDNicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1tfY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/EAB8BAAMBAQEBAQEBAQEAAAAAAAABAgMEBQYHCAkKC//EALURAAIBAgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKBCBRCkaGxwQkjM1LwFWJy0QoWJDThJfEXGBkaJicoKSo1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdoaWpzdHV2d3h5eoKDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uLj5OXm5+jp6vLz9PX29/j5+v/bAEMAAgICAgICBAICBAYEBAQGCAYGBgYICggICAgICgwKCgoKCgoMDAwMDAwMDA4ODg4ODhAQEBAQEhISEhISEhISEv/bAEMBAwMDBQQFCAQECBMNCw0TExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTE//dAAQAGP/aAAwDAQACEQMRAD8A/byiiiu09MKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigD//Q/byiiiu09MKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigD//R/byiiiu09MKKKKACiiigAooooAKKKKACiiigAooooAKKrXl5a6fave3sgiijG5mY4AFOtbq3vbZLu0cSRSAMrLyCDTt1AnooopAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAf/9L9vKKKK7T0wooooAKKKKACiiigAooooAKKKKACs/VNUsNGsX1HUpBFDGMkn+Q9Sewqtruvab4c099S1STYi8AfxMeyqO5NfInjDxnqfi++865PlwIf3UIPCj1Pq3qa3o0XUfkXCHMX/HHjy/8AF115SZhsoz+7iz1/2m9T+g/U6/w38fv4buRpWqMTYSnr18pj3H+ye4/Ed8+U0V6DpR5eS2h0cqtY/QJHSVBJGQysMgjkEHuKdXzT8MPiF/Zjp4c1t/8ARmOIZGP+rJ/hP+ye3p9On0tXmVKbg7M5pR5XYKKKKzJCiiigAooooAKKKKACiiigAooooAKKKKACiiigApkkiRIZJDtUckmn1xXiK/aSb7DGflTlvc//AFqmcuVXPJzrNYZbhpYiau9ku7C/8RTSMY7H5F/vHqf8K52SeaY5ldmPuc1FRXHKTe5+LY/NsVjpOeIm35dF6IljnmhOYnZT7HFdFYeIpo2Ed986/wB4dR/jXMUURk1sGAzbFYGSnh5teXR+qPWY5ElQSRncp5BFPrivDt+0c32GQ/K/K+x/+vXa12QlzK5+05LmsMyw0cRBWezXZhRRRVHrBRRRQAUUUUAf/9P9vKKKK7T0wooooAKKKKACiiigAooooAK5vxP4p0vwpp5vtRbLHiOMfec+g/qe1U/GHjPTfCFj51yfMuHH7qEHlj6n0X1NfIeu69qXiPUH1LVJN8jcAfwqOyqOwH+ea6KNBz1expCnfVlvxP4o1TxXqBvtRbAHEcY+6i+g/qe9c5RRXpJJKyOlK2wUUUUwCvoj4XfEPzRH4Y1yT5x8tvK3f0Rj6/3T36elfO9KCQcjgioqU1NWZMoqSsz9A6K8c+GfxBGtxLoWsv8A6ZGP3bn/AJaqP/Zh39Rz617HXlTg4PlZyyjZ2YUUUVAgooooAKKKKACiiigAooooAKKKKACiiigAryieQzTPKerMT+der15RPGYZniPVWI/KsK/Q/O/EDm5KFtry+/S36kVFFFcx+ZhRRRQBLBIYZklHVWB/KvV68ogjM0yRDqzAfnXq9dNDqfpnh/zcle+14/frf9Aooorc/RAooooAKKKKAP/U/byiiiu09MKKKKACiiigAooooAK4Dxx49sPCNr5SYmvZB+7i9P8Aaf0H6n8zWd4++Itr4XibTtOIlv2HTqsYPdvf0H4njr8qXl5dahcve3shllkO5mY5JNdVDD83vS2NYU76sn1TVL/Wb59R1KQyzSHJY/yHoB2FZ9FFeilbY6AooooAKKKKACiiigCSGaW3lWeBijoQysDggjoQa+s/h349i8U2n2G/IW/hX5h08xR/EP6j+lfJFW7G+u9MvI7+xcxzRHcrDqDWVWkqisROPMj75orhvA3jW08X6duOI7uIATR/+zL/ALJ/TpXc15couLszlatowoooqQCiiigAooooAKKKKACiiigAoor5v+OXx2svh5av4f8ADzLPrUq/VbdSOGf1b+6v4njAOlOnKpLlgioU3N8sS58bfjlp/wANrJtH0crca1MvyJ1WEHo8nv8A3V79Tx14j4Z/GOx+IsK2eq7bfWEX94g4WbA++nv/AHl7dRx0+Ab+/vdUvZdR1GVp552LySOcszHkkk0y0u7mxuY7yykaKWJgyOpwykdCCK9eeWQlS5Hv3FnPDtLMsI8LN2e6fZ/5H6wUV4f8HfixB47iXw/rDLFq6D5QcKLgDunbeO6/iOMge6yQTQnEqMp9xivmq1CdGThNH4HmeS4vLqjpYqm1br0foyKipY4JpjiJGY+wzXRWHh2aRhJffIv90dT/AIVnGLexngMpxWOkoYeDfn0Xqw8O2DSTfbpB8qcL7n/61drTI40iQRxjao4AFPrshHlVj9pyXKoZbho4eDu92+7CiiiqPWCiiigAooooA//V/byiiiu09MKKKKACiiigArxz4h/EuLQw+jaEwe8PDydVi/xb+Xf0rK+InxPFr5mheGpMy8rLOv8AD6qh9fU9u3PT50JLEsxyTXbQw9/embU6fVj5ZZZ5WmnYu7klmY5JJ6kmo6KK7jcKKKKACiiigAooooAKKKKACiiigDU0bWL/AEHUY9U019ksZ/AjuCO4Pevsjwl4qsPFulrf2nyyLxLGTyjf4Hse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",
      "width": 384,
      "height": 256
    },
    {
      "id": "sample.photo.4",
      "image": "data:image/jpeg;base64,/9j/4AAQSkZJRgABAQAASABIAAD/4QBARXhpZgAATU0AKgAAAAgAAYdpAAQAAAABAAAAGgAAAAAAAqACAAQAAAABAAABgKADAAQAAAABAAABAAAAAAD/7QA4UGhvdG9zaG9wIDMuMAA4QklNBAQAAAAAAAA4QklNBCUAAAAAABDUHYzZjwCyBOmACZjs+EJ+/8AAEQgBAAGAAwEiAAIRAQMRAf/EAB8AAAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//EALUQAAIBAwMCBAMFBQQEAAABfQECAwAEEQUSITFBBhNRYQcicRQygZGhCCNCscEVUtHwJDNicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1tfY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/EAB8BAAMBAQEBAQEBAQEAAAAAAAABAgMEBQYHCAkKC//EALURAAIBAgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKBCBRCkaGxwQkjM1LwFWJy0QoWJDThJfEXGBkaJicoKSo1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdoaWpzdHV2d3h5eoKDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uLj5OXm5+jp6vLz9PX29/j5+v/bAEMAAgICAgICBAICBAYEBAQGCAYGBgYICggICAgICgwKCgoKCgoMDAwMDAwMDA4ODg4ODhAQEBAQEhISEhISEhISEv/bAEMBAwMDBQQFCAQECBMNCw0TExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTExMTE//dAAQAGP/aAAwDAQACEQMRAD8A/biiiiuc9UKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigD//Q/biiiiuc9UKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKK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0ooorI+1CiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigApGZUUu5wBySaR3SNDJIQqqMkngACvBvGnjZ9WZtM0titqDhm6GT/7H+dJuxrSpOo7Im8a+OG1ItpOkNi36O46v7D/Z/n9K8woorNu560IKC5YhRRRSLCiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAK98+Cvxw1T4ZXw0zUd1zo07Zki6tET1ePPf1XofrzXgdFMyq0o1YuE1oftro2s6X4h0yHWdFnW5tbhd8ciHII/oR0IPIPBrTr8o/g58Z9Z+Fup+TJuudJnbM9vnkHp5keeA47jow4PYj9QvD3iHRvFWjw69oE63NrcLuR1/UEdQQeCDyDTTPlMbgpYeXddGf/9L60ooorI+1CiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACmSyxwxtNMwVFGSTwAB3NNnnhtoWuLhgiIMsx4AAr5+8Y+M5tekNlYkpaKfoXI7n29B+J9k3Y2o0XUdkS+MvGsmtO2nacSlop5PQyEdz7eg/E155RRWbdz1YQUFyxCiiikWFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABXrvwk+L2ufCzWPNt83GnTsPtNqTw3ben91wO/foe2PIqKDOpTjUi4TV0f/T+tKKKKyPtQooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACobi4gtIHublwkaDLMegFNu7u2sbZ7u7cRxoMsx7V87+LfF9z4in8iHMdoh+VO7H+839B2pN2NqNF1H5EvjDxjP4gmNra5jtEPC93I7t/QVw1FFZtnqwgorliFFFFIsKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooA//9T60ooorI+1CiiigAooooAKKKKACiiigAooooAKKKKACiiigAqre3trp1q95euI40GST/nrTNQ1C00u0e9vnCRoOSf5D1Jr5y8U+KrvxJdZOY7dD+7j/qfU/wAqTdjejRdR+RL4r8WXXiO52LmO1Q/Inr/tN7/yrkKKKzPVjFRVkFFFFIoKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKAP//V+tKKKKyPtQooooAKKKKACiiigAooooAKKKKACiiigAqhqep2ekWb318+yNPzJ9AO5NM1XVrLRbJr6/fai9B3Y9gB3NfN/iPxJe+I7zz7j5Yl/wBXGOij+p9TUt2OihQdR+RJ4m8T3niO78yT5IEP7uPsPc+prmaKKg9SMVFWQUUUUigooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKAP/W+tKKkWKV/uKT9BVlNO1CT7kEjfRT/hWR9rcpUVqpoWuP9yznP0jb/CrK+FvE7/c066P0hf8AwoFzLuYNFdMvgvxc/TTbn8Y2H8xVlfAPjJ+mnTfiMfzoF7SPc5Ciu4X4b+N36ae/4sg/masL8LfHb/8ALjj6yR//ABVIXtYfzI8/or0lPhL44brbIv1kT+hqynwf8Zt1SFfrIP6A0C9tD+ZHltFetL8GPFzdXt1+rt/RTVlfgl4oP37i1H/AnP8A7JQL6xT/AJjxysrWNZsdDsmvr5sKOAB1Y+gHrXpXjvwfF8OdBfXfEmoQKv3Yok3GSV/7qAgZ9z0A618Q69r194gvTd3hwBwiDoo9B/U96TdjrwtNVveWw/xB4hvvEV6bm6O1F4SMdFH+PqawaKKg9dJJWQUUUUhhRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFABRRRQAUUUUAFFFFAH/9k=",
      "width": 384,
      "height": 256
    }
  ],
  "unavailableCount": 0,
  "fetchedAt": "2026-01-01T12:00:00Z",
  "source": "system",
  "stale": false
}
```

## calendar

Requires calendar in widget.json and full system Calendar access. The user's native Settings source selection limits metadata, events and cached snapshots; scripts cannot enlarge it. Use calendars() for permitted IDs and show setup when no sources are selected. Queries are read-only, limited to 31 days and 50 items. Preview calendarSelection simulates this scope without granting package permission.

**Runs on:** iPhone and iPad, Mac, Android (for calendars selected in the app). **Not on:** Windows, Linux.

### `$calendar.isAvailable`

Default editable preview sample:

```json
true
```

### `$calendar.authorizationStatus`

Default editable preview sample:

```json
"authorized"
```

### `$calendar.requestAuthorization`

Default editable preview sample:

```json
true
```

### `$calendar.calendars`

Default editable preview sample:

```json
[
  {
    "id": "sample.personal",
    "title": "Personal"
  }
]
```

### `$calendar.events`

Default editable preview sample:

```json
{
  "status": "ready",
  "items": [
    {
      "id": "sample.event",
      "calendarID": "sample.personal",
      "title": "Read and recharge",
      "start": "2026-01-01T15:00:00Z",
      "end": "2026-01-01T15:30:00Z",
      "allDay": false
    }
  ],
  "fetchedAt": "2026-01-01T12:00:00Z",
  "source": "system",
  "stale": false,
  "truncated": false
}
```

### `$calendar.create`

Default editable preview sample:

```json
{
  "id": "sample.event",
  "calendarID": "sample.calendar",
  "status": "applied",
  "replayed": false
}
```

### `$calendar.update`

Default editable preview sample:

```json
{
  "id": "sample.event",
  "calendarID": "sample.calendar",
  "status": "applied",
  "replayed": false
}
```

## reminders

Requires reminders in widget.json and full system Reminders access. Reads require native Settings selected lists. create/update/setCompleted additionally require remindersWrite and a native declared action, stable requestID, durable replay receipts and an unchanged selected list. Web writes update preview-only items/receipts; receipt identities are derived from that state, with configurable API errors. Use lists() for IDs. items() selects pending due dates or completed completion dates in a positive window of at most 31 days, up to 50 items. Undated pending reminders are excluded. remindersSelection mocks the user scope without granting permission.

**Runs on:** iPhone and iPad, Mac. **Not on:** Android, Windows, Linux.

### `$reminders.isAvailable`

Default editable preview sample:

```json
true
```

### `$reminders.authorizationStatus`

Default editable preview sample:

```json
"authorized"
```

### `$reminders.requestAuthorization`

Default editable preview sample:

```json
true
```

### `$reminders.lists`

Default editable preview sample:

```json
[
  {
    "id": "sample.reminders",
    "title": "Personal"
  }
]
```

### `$reminders.items`

Default editable preview sample:

```json
{
  "status": "ready",
  "items": [
    {
      "id": "sample.reminder",
      "listID": "sample.reminders",
      "title": "Read a chapter",
      "due": "2026-01-01T16:00:00Z",
      "hasTime": true,
      "completed": false,
      "completedAt": null,
      "priority": 0
    }
  ],
  "fetchedAt": "2026-01-01T12:00:00Z",
  "source": "system",
  "stale": false,
  "truncated": false
}
```

### `$reminders.create`

Default editable preview sample:

```json
{
  "id": "sample.reminder",
  "listID": "sample.reminders",
  "status": "applied",
  "replayed": false
}
```

### `$reminders.update`

Default editable preview sample:

```json
{
  "id": "sample.reminder",
  "listID": "sample.reminders",
  "status": "applied",
  "replayed": false
}
```

### `$reminders.setCompleted`

Default editable preview sample:

```json
{
  "id": "sample.reminder",
  "listID": "sample.reminders",
  "status": "applied",
  "replayed": false
}
```

## health

Read-only HealthKit. Request access in the app. Runtime 1.4 adds sleepSummary (up to 7 days / 256 samples, union with explicit stage-conflict precedence), activitySummary (one local Gregorian day including active-energy or move-time mode and optional goals), and workouts (up to 31 days / 50 fully-contained summaries, optional kcal/meters). These require an explicit health manifest; all share the query budget and cannot run in future/Live Activity presentations. No Health readings are persisted by the API. Authorization completion does not reveal whether individual read types were granted; empty results must not be labelled permission denied. API 1.3 readings add hasSamples: false means no readable samples, never a read-denial verdict. Existing value/unit/start/end fields remain.

**Runs on:** iPhone and iPad, Android (Health Connect; no ring goals or stand time). **Not on:** Mac, Windows, Linux.

### `$health.authorizationStatus`

Default editable preview sample:

```json
"notDisclosed"
```

### `$health.sleepSummary`

Default editable preview sample:

```json
{
  "start": "2026-01-01T00:00:00Z",
  "end": "2026-01-01T12:00:00Z",
  "timeZone": "UTC",
  "hasSamples": true,
  "totalSleepSeconds": 27000,
  "inBedSeconds": 30600,
  "awakeSeconds": 1800,
  "stages": {
    "unspecified": 0,
    "core": 16200,
    "deep": 5400,
    "rem": 5400
  },
  "sourceCount": 1,
  "truncated": false,
  "conflictSeconds": 0,
  "aggregation": "union-awake-rem-deep-core-unspecified"
}
```

### `$health.activitySummary`

Default editable preview sample:

```json
{
  "date": "2026-01-01",
  "timeZone": "UTC",
  "hasSamples": true,
  "moveMode": "activeEnergy",
  "move": {
    "value": 480,
    "goal": 600,
    "unit": "kcal"
  },
  "exercise": {
    "value": 26,
    "goal": 30,
    "unit": "min"
  },
  "stand": {
    "value": 9,
    "goal": 12,
    "unit": "count"
  }
}
```

### `$health.workouts`

Default editable preview sample:

```json
{
  "start": "2026-01-01T00:00:00Z",
  "end": "2026-01-01T12:00:00Z",
  "timeZone": "UTC",
  "hasSamples": true,
  "truncated": false,
  "items": [
    {
      "id": "550e8400-e29b-41d4-a716-446655440000",
      "activity": "running",
      "start": "2026-01-01T09:00:00.000Z",
      "end": "2026-01-01T09:45:00.000Z",
      "duration": 2700,
      "energyKcal": 285,
      "distanceMeters": 5200
    }
  ]
}
```

### `$health.isAvailable`

Default editable preview sample:

```json
true
```

### `$health.requestAuthorization`

Default editable preview sample:

```json
true
```

### `$health.stepCountToday`

Default editable preview sample:

```json
{
  "value": 6840,
  "unit": "count",
  "hasSamples": true,
  "start": "2026-01-01T00:00:00Z",
  "end": "2026-01-01T12:00:00Z"
}
```

### `$health.activeEnergyToday`

Default editable preview sample:

```json
{
  "value": 420,
  "unit": "kcal",
  "hasSamples": true,
  "start": "2026-01-01T00:00:00Z",
  "end": "2026-01-01T12:00:00Z"
}
```

### `$health.heartRateLatest`

Default editable preview sample:

```json
{
  "value": 72,
  "unit": "bpm",
  "hasSamples": true,
  "start": "2026-01-01T00:00:00Z",
  "end": "2026-01-01T12:00:00Z"
}
```

### `$health.dailyStatistics`

Default editable preview sample:

```json
{
  "metric": "steps",
  "unit": "count",
  "aggregation": "sum",
  "timeZone": "UTC",
  "items": [
    {
      "date": "2026-01-01",
      "value": 6840,
      "hasSamples": true
    }
  ]
}
```

## location

Package 2.0 requires location permission. Request system access in the app. Widgets also require isAuthorizedForWidgetUpdates. Cache is rechecked against authorization and precision, discarded after 24 hours or revocation, and reports age/isStale.

**Runs on:** iPhone and iPad, Android (widgets see the position saved while the app was open). **Not on:** Mac, Windows, Linux.

### `$location.isAvailable`

Default editable preview sample:

```json
true
```

### `$location.authorizationStatus`

Default editable preview sample:

```json
"authorizedWhenInUse"
```

### `$location.isAuthorizedForWidgetUpdates`

Default editable preview sample:

```json
true
```

### `$location.requestAuthorization`

Default editable preview sample:

```json
true
```

### `$location.current`

Default editable preview sample:

```json
{
  "latitude": 37.3349,
  "longitude": -122.009,
  "altitude": 0,
  "accuracy": 10,
  "verticalAccuracy": 10,
  "speed": -1,
  "course": -1,
  "timestamp": "2026-01-01T12:00:00Z",
  "accuracyAuthorization": "full",
  "age": 0,
  "isStale": false
}
```

## notifications

Runtime 1.6. Installed widgets require manifest permission, explicit native System Access, system authorization where applicable, an active installation and bounded queries. Writes require a user action; future timelines and Live Activities cannot call this API. Web and CLI fixtures never access real device data.

**Runs on:** iPhone and iPad, Mac, Android (delivery is inexact), Linux (shown by the background service; delivery is inexact). **Not on:** Windows.

### `$notifications.status`

Default editable preview sample:

```json
{
  "authorization": "authorized"
}
```

### `$notifications.pending`

Default editable preview sample:

```json
[]
```

### `$notifications.schedule`

Default editable preview sample:

```json
{
  "key": "daily",
  "status": "scheduled"
}
```

### `$notifications.cancel`

Default editable preview sample:

```json
{
  "key": "daily",
  "status": "cancellationRequested"
}
```

## weather

Runtime 1.6. Installed widgets require manifest permission, explicit native System Access, system authorization where applicable, an active installation and bounded queries. Writes require a user action; future timelines and Live Activities cannot call this API. Web and CLI fixtures never access real device data.

**Runs on:** iPhone and iPad, Mac, Android, Windows, Linux.

### `$weather.forecast`

Default editable preview sample:

```json
{
  "provider": "MET Norway",
  "attribution": {
    "text": "Weather data from MET Norway",
    "url": "https://www.met.no/en/free-meteorological-data/Download-services"
  },
  "latitude": 37.33,
  "longitude": -122.01,
  "fetchedAt": "2026-01-01T12:00:00Z",
  "isStale": false,
  "hours": [
    {
      "time": "2026-01-01T12:00:00Z",
      "temperatureC": 21,
      "windMetersPerSecond": 2,
      "precipitationMM": 0,
      "condition": "partlycloudy_day"
    }
  ]
}
```

## alarms

Runtime 1.6. Installed widgets require manifest permission, explicit native System Access, system authorization where applicable, an active installation and bounded queries. Writes require a user action; future timelines and Live Activities cannot call this API. Web and CLI fixtures never access real device data.

**Runs on:** iPhone and iPad, Android (inexact, no system alarm UI). **Not on:** Mac, Windows, Linux.

### `$alarms.status`

Default editable preview sample:

```json
{
  "authorization": "authorized"
}
```

### `$alarms.pending`

Default editable preview sample:

```json
[]
```

### `$alarms.schedule`

Default editable preview sample:

```json
{
  "key": "focus",
  "status": "scheduled",
  "replayed": false
}
```

### `$alarms.cancel`

Default editable preview sample:

```json
{
  "key": "focus",
  "status": "requested"
}
```

### `$alarms.stop`

Default editable preview sample:

```json
{
  "key": "focus",
  "status": "requested"
}
```

### `$alarms.pause`

Default editable preview sample:

```json
{
  "key": "focus",
  "status": "requested"
}
```

### `$alarms.resume`

Default editable preview sample:

```json
{
  "key": "focus",
  "status": "requested"
}
```

## documents

Runtime 1.6. Installed widgets require manifest permission, explicit native System Access, system authorization where applicable, an active installation and bounded queries. Writes require a user action; future timelines and Live Activities cannot call this API. Web and CLI fixtures never access real device data.

**Runs on:** iPhone and iPad, Mac, Android (for files picked in the app), Linux (Files picked for the widget in the management window). **Not on:** Windows.

### `$documents.list`

Default editable preview sample:

```json
[
  {
    "id": "550e8400-e29b-41d4-a716-446655440000",
    "name": "Sample.json",
    "type": "json",
    "bytes": 17
  },
  {
    "id": "550e8400-e29b-41d4-a716-446655440001",
    "name": "Sample.csv",
    "type": "csv",
    "bytes": 24
  }
]
```

### `$documents.readJSON`

Default editable preview sample:

```json
{
  "goal": 12,
  "done": 7
}
```

### `$documents.readCSV`

Default editable preview sample:

```json
{
  "headers": [
    "day",
    "value"
  ],
  "rows": [
    [
      "Monday",
      "7"
    ],
    [
      "Tuesday",
      "9"
    ]
  ],
  "truncated": false
}
```

## contacts

Runtime 1.6. Installed widgets require manifest permission, explicit native System Access, system authorization where applicable, an active installation and bounded queries. Writes require a user action; future timelines and Live Activities cannot call this API. Web and CLI fixtures never access real device data.

**Runs on:** iPhone and iPad, Mac, Android (for contacts picked in the app). **Not on:** Windows, Linux.

### `$contacts.selected`

Default editable preview sample:

```json
[
  {
    "id": "sample.contact",
    "name": "Alex Example",
    "organization": "Sample",
    "phones": [
      "+1 202 555 0100"
    ],
    "emails": [
      "alex@example.com"
    ]
  }
]
```

## maps

Runtime 1.6. Installed widgets require manifest permission, explicit native System Access, system authorization where applicable, an active installation and bounded queries. Writes require a user action; future timelines and Live Activities cannot call this API. Web and CLI fixtures never access real device data.

**Runs on:** iPhone and iPad, Mac, Android (Geocoding and place search; no `snapshot`). **Not on:** Windows, Linux.

### `$maps.search`

Default editable preview sample:

```json
[
  {
    "name": "Example Park",
    "address": "Sample address",
    "latitude": 37.33,
    "longitude": -122.01
  }
]
```

### `$maps.geocode`

Default editable preview sample:

```json
[
  {
    "name": "Example Park",
    "address": "Sample address",
    "latitude": 37.33,
    "longitude": -122.01
  }
]
```

### `$maps.reverseGeocode`

Default editable preview sample:

```json
[
  {
    "name": "Example Park",
    "address": "Sample address",
    "latitude": 37.33,
    "longitude": -122.01
  }
]
```

### `$maps.snapshot`

Default editable preview sample:

```json
{
  "image": "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVQIHWP4z8DwHwAFgAI/ScLbtAAAAABJRU5ErkJggg==",
  "width": 256,
  "height": 256,
  "provider": "Apple Maps"
}
```

## home

Runtime 1.6. Installed widgets require manifest permission, explicit native System Access, system authorization where applicable, an active installation and bounded queries. Writes require a user action; future timelines and Live Activities cannot call this API. Web and CLI fixtures never access real device data.

**Runs on:** iPhone and iPad. **Not on:** Mac, Android, Windows, Linux.

### `$home.items`

Default editable preview sample:

```json
[
  {
    "id": "sample.light",
    "name": "Living Room Lamp",
    "kind": "power",
    "value": true,
    "isCached": true,
    "metric": "power",
    "unit": "boolean"
  },
  {
    "id": "scene-sample",
    "name": "Evening",
    "kind": "scene",
    "value": null,
    "isCached": true,
    "metric": "scene",
    "unit": "none"
  }
]
```

### `$home.setPower`

Default editable preview sample:

```json
{
  "id": "sample.light",
  "value": true,
  "status": "acknowledged"
}
```

### `$home.runScene`

Default editable preview sample:

```json
{
  "id": "scene-sample",
  "status": "acknowledged",
  "replayed": false
}
```
