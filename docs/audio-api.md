# Audio output

<!-- platforms:start -->
> **Runs on:** iPhone and iPad (The current route and its volume; mute state unknown), Mac, Android (The device media plays on and the media volume), Windows (Core Audio's default output device), Linux (PipeWire's default sink, through wpctl). Details and limits: [Platform support](platform-support.md).
<!-- platforms:end -->

Runtime API 1.10 adds `$system.audioOutput()`: the device sound plays on now and its volume, read-only. It needs no package permission and no network permission. Use `$system.supports("audioOutput")` to tell whether this system can answer; on runtime 1.8 and 1.9, which do not have the method, it is `false`.

```jsx
// Show where sound goes and how loud it is, or a short message when this system cannot tell.
if (!$system.supports("audioOutput")) {
  $render(<text>Audio output is not available here</text>);
} else {
  const output = $system.audioOutput();
  if (output === null) {
    $render(<text>No audio output</text>);
  } else {
    const level = output.volume === null ? "fixed volume" : `${Math.round(output.volume * 100)}%`;
    $render(
      <vstack alignment="leading">
        <text font="headline">{output.name}</text>
        <text>{output.muted ? "Muted" : level}</text>
      </vstack>,
    );
  }
}
```

## The reply

`$system.audioOutput()` is synchronous like the rest of `$system`. It returns `null` when there is no output device, otherwise exactly these four fields:

| Field | Value |
| --- | --- |
| `name` | The device's name as the system shows it, at most 64 characters, no control characters. A device without a name gets its kind's name (`Speaker`, `Headphones`, `Bluetooth Audio`, `USB Audio`, `Display Audio`, `AirPlay`, `Audio Output`) |
| `kind` | `speaker`, `headphones`, `bluetooth`, `usb`, `hdmi` (HDMI and DisplayPort), `airplay` or `other` |
| `volume` | A number from 0 to 1, rounded to hundredths, or `null` when the device has no volume the system reports (often HDMI and digital outputs) |
| `muted` | `true`, `false`, or `null` when the system does not say |

Device UIDs, model identifiers, Bluetooth addresses and USB serial numbers are never returned, and nothing is persisted or logged. Errors: `[unsupported_platform]` where the output cannot be read (runtime 1.8 and 1.9, or Linux without `wpctl`), `[unavailable]` when the system did not answer in time.

The value is read when the entry is built. A future timeline entry shows the output as it was when the timeline was made, like `$system.cpuUsage()`; ask for a short refresh interval when it should follow changes.

## Why no permission

The reply holds a device name, a kind, a volume and a mute state. The name of a personal device can include its owner's name ("Anna's AirPods"), which is no more than `$system.hostName()` and `$device.name()` already show without a permission, and a widget that wants to send it anywhere still needs the `network` permission and a declared domain. No identifier that could follow a device across machines is returned. So, like `$system.cpuUsage()`, the audio output is plain system metadata rather than a new capability.

## Switching the device or muting

A widget cannot change the output device, the volume or the mute state: the API is read-only, and a sandboxed widget extension must not change system settings. On a Mac, link to the **Audio Output** page of Desktop Tools in the ScriptWidget app instead:

```jsx
<vstack linkurl="scriptwidget://desktop-tools/audio-output">…</vstack>
```

The page lists the outputs that can play sound (their names and kinds; no device UIDs), switches the Mac's default output, and changes its volume and mute state, like the Sound settings. A device without a volume the system can change (often HDMI and digital outputs) shows its fixed volume or none, with the slider turned off; one without a mute control has no mute button. The page follows changes made elsewhere (System Settings, the menu bar, plugging in headphones) while it is open. It runs in the Mac app, which is sandboxed; switching the default output needs no extra entitlement. The **Audio Capsule** template shows the volume as a liquid level and opens this page on a Mac. On iPhone and iPad, link to the system's own controls.

## What each system reads

| System | Source | What is missing |
| --- | --- | --- |
| Mac | CoreAudio: the default output device (`kAudioHardwarePropertyDefaultOutputDevice`), its name, transport type (built-in speakers or the headphone jack, by data source), virtual main volume (else the main or first two channels' volume scalar) and mute | Reading these properties needs no entitlement. Checked unsigned on a Mac mini; not yet checked in a signed, sandboxed widget extension |
| iPhone and iPad | `AVAudioSession.currentRoute` (the first output) and `outputVolume`. The session is never activated, so a widget does not interrupt what is playing | iOS has no public mute or ring-switch state, so `muted` is always `null`. `outputVolume` of a session that was never activated is what the system last reported; not yet checked on a device inside the widget extension |
| Android | `AudioManager.getAudioDevicesForAttributes` for media (the device music is routed to now) and the media stream's volume and mute | The built-in speaker and the headphone jack are named `Speaker` and `Headphones`, since Android names them after the phone model. The volume is the media stream's, not the ringer's |
| Linux | PipeWire's default sink through WirePlumber's `wpctl` (`inspect` and `get-volume`), a fixed argument list with a one-second deadline | Without `wpctl` on the `PATH` the API is not listed. The volume is on `wpctl`'s scale (the one volume controls show), capped at 1. Analog outputs are `speaker` even when the headphone jack is in use, since the active port is not read. No default sink, or no PipeWire to ask, is `null` |
| Windows | Core Audio: the default render endpoint for multimedia (`IMMDeviceEnumerator.GetDefaultAudioEndpoint(eRender, eMultimedia)`), its friendly name, form factor (`PKEY_AudioEndpoint_FormFactor`: speakers and line level are `speaker`, headphones, headsets and handsets `headphones`, SPDIF, digital passthrough and display audio `hdmi`) and enumerator name (Bluetooth and USB, which win over the form factor), and `IAudioEndpointVolume` master volume scalar and mute. Called through the COM vtables, so the ahead-of-time compiled core needs no built-in COM interop; each read runs on its own thread in the multithreaded apartment with a one-second deadline | SPDIF and digital passthrough outputs count as `hdmi`. Telling Bluetooth and USB apart relies on the enumerator name the endpoint reports. Compiled on a Mac and checked there with a fake reader only; not yet run on a Windows computer (see the [Windows to-do](windows/TODO.md)) |

## Web Studio

Web Studio answers with an editable sample under Mock Data → System → `audioOutput`: "MacBook Pro Speakers" at half volume. It is never the output of the computer running the browser. A mock of `null` previews a system without an output device, a mock error such as `[unsupported_platform]` previews a system that cannot read it (and makes `$system.supports("audioOutput")` false), and a mock without the documented shape (an extra field such as a device UID, a volume above 1) is refused with `[mock_invalid]`.
