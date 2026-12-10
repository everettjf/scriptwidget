# Bluetooth battery levels

<!-- platforms:start -->
> **Runs on:** Mac (Apple keyboards, mice and trackpads; no AirPods), Android (External input devices that report a battery; no headphones), Linux (Accessories in /sys/class/power_supply; headphones only when their driver publishes a battery there). **Not on:** iPhone and iPad, Windows. Details and limits: [Platform support](platform-support.md).
<!-- platforms:end -->

Runtime API 1.9 adds the read-only `$bluetooth` namespace: the battery levels of connected accessories such as mice, keyboards, trackpads and, where the system tells, headphones. A Package 2.0 widget must declare `"permissions": ["bluetooth"]` and `"minimumRuntimeVersion": "1.9"`; a manifest that declares `bluetooth` with an older minimum fails validation (`bluetooth_runtime`). No network permission is needed.

```jsx
// Show each accessory with its battery, or a short message when there is nothing to show.
const percent = (level) => `${Math.round(level * 100)}%`;
if (!$bluetooth.isAvailable()) {
  $render(<text>Accessory batteries are not available here</text>);
} else {
  const { status, items } = await $bluetooth.devices();
  $render(
    <vstack alignment="leading">
      {status === "off" ? <text>Bluetooth is off</text> : null}
      {items.map((item) => (
        <text>
          {item.name}: {item.battery.level !== undefined
            ? percent(item.battery.level)
            : ["left", "right", "case"].filter((part) => item.battery[part] !== undefined).map((part) => `${part} ${percent(item.battery[part])}`).join(", ")}
        </text>
      ))}
    </vstack>,
  );
}
```

## Methods

- `isAvailable()` is synchronous: true when the package declares `bluetooth` and this system can read accessory batteries. It does not mean an accessory is connected.
- `authorizationStatus()` is synchronous: `authorized`, `unavailable` (this system cannot read accessory batteries), or `undeclared` when the package does not declare `bluetooth`. No system reads accessory batteries behind a user prompt today, so `denied` and `notDetermined` only appear in Web Studio mocks.
- `devices()` returns a Promise of `{ status, items }`.

| Field | Value |
| --- | --- |
| `status` | `ok`, or `off` when the system reports that the Bluetooth radio is switched off (Linux only; elsewhere always `ok`) |
| `items` | At most 16 accessories, sorted by name |
| `items[].name` | The accessory's name, at most 64 characters, no control characters. An accessory without a name gets its kind (`Mouse`, `Keyboard`, `Trackpad`, `Headphones`, `Accessory`) |
| `items[].kind` | `headphones`, `mouse`, `keyboard`, `trackpad` or `other` |
| `items[].battery` | `{ level }` for a single battery, or any of `{ left, right, case }` for headphones that report them separately; each a number from 0 to 1 |
| `items[].charging` | `true`, `false`, or `null` when the system does not say |

Addresses, serial numbers and other identifiers are never returned, and nothing is persisted or logged. A call counts against the eight system-data queries of an execution. Future timeline entries and Live Activity presentations cannot read accessories (`[timeline_read_only]`); read them in the current entry.

Errors: `[permission_denied]` without the `bluetooth` permission (checked first, on every system), `[timeline_read_only]`, `[query_limit]`, and `[unsupported_platform]` where accessory batteries cannot be read.

## What each system reads

| System | Source | What is listed | What is missing |
| --- | --- | --- | --- |
| Mac | The I/O Registry (`AppleDeviceManagementHIDEventService`, `BatteryPercent`, `Product`, `Accessory Category`) | Apple Bluetooth keyboards, mice and trackpads | AirPods and other headphones do not publish a battery in the I/O Registry; the only other sources are private frameworks, so they are not listed. `charging` is always `null`. Reading registry properties needs no entitlement; it has been checked unsigned, not yet in a signed, sandboxed widget extension |
| iPhone and iPad | None | Nothing: `[unsupported_platform]` | iOS has no public API for the battery of a connected accessory |
| Android | `InputDevice.getBatteryState()` (public, API 31) | External input devices whose driver reports a battery: Bluetooth or USB mice, keyboards, trackpads and game controllers | Headphones are not input devices, and Android's Bluetooth battery level is not a public API, so headphones are not listed. No Android permission is needed (in particular not `BLUETOOTH_CONNECT`) |
| Linux | `/sys/class/power_supply` entries with `scope` `Device`, and `/sys/class/rfkill` for `status` | Accessories whose kernel driver publishes a battery: Bluetooth mice and keyboards, wireless receivers, game controllers | BlueZ keeps the battery of headphones on the system bus, which is not read. The kind comes from the name, since sysfs has none |
| Windows | None | Nothing: `[unsupported_platform]` | Windows has no public API that reports a paired accessory's battery to a desktop app |

The computer's own battery is never listed; use `$device.battery()` for it.

## Web Studio

Web Studio answers with editable samples under Mock Data → Bluetooth batteries: AirPods Pro with left, right and case levels, and a Magic Mouse. They are never the accessories of the computer running the browser. The package permission, the reply's shape (a mock with an address or a level above 1 is refused with `[mock_invalid]`), timeline restrictions and the query budget still apply, and a mock cannot grant the permission. Setting `$bluetooth.isAvailable` to false previews a system without accessory batteries.
