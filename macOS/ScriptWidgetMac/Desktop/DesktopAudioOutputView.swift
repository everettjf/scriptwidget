import SwiftUI

/// Lists the Mac's audio outputs, switches the default output and changes its
/// volume and mute state. Widgets can only read the output with
/// `$system.audioOutput()`; changing it happens here, in the app.
struct DesktopAudioOutputView: View {
    @State private var model = DesktopAudioOutputModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let device = model.defaultDevice {
                current(device)
            } else {
                ContentUnavailableView("No audio output", systemImage: "speaker.slash",
                                       description: Text("Connect speakers or headphones to choose an output."))
            }
            if !model.devices.isEmpty {
                Text("Play sound through").font(.caption).foregroundStyle(.secondary)
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(model.devices) { device in
                            row(device)
                        }
                    }
                }
            }
            if let error = model.error { Text(error).foregroundStyle(.red) }
            Text("Changes apply to the whole Mac, like the Sound settings. Widgets can show the output but not change it.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .onAppear { model.start() }
        .onDisappear { model.stop() }
    }

    private func current(_ device: DesktopAudioDevice) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: device.symbol).font(.title2).frame(width: 30)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(device.name).font(.headline).lineLimit(1)
                    Text(kindName(device.kind)).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if let volume = model.level.volume {
                    Text(model.level.muted == true ? "Muted" : "\(Int((volume * 100).rounded()))%")
                        .font(.title3.monospacedDigit())
                }
            }
            HStack(spacing: 10) {
                if let muted = model.level.muted {
                    Button {
                        model.setMuted(!muted)
                    } label: {
                        Image(systemName: muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .frame(width: 22)
                    }
                    .buttonStyle(.borderless)
                    .disabled(!model.level.muteSettable)
                    .accessibilityLabel(muted ? "Unmute" : "Mute")
                    .help(model.level.muteSettable ? (muted ? "Unmute" : "Mute") : "This output can’t be muted here.")
                }
                if let volume = model.level.volume {
                    Slider(value: Binding(get: { volume }, set: { model.setVolume($0) }), in: 0...1)
                        .disabled(!model.level.volumeSettable)
                        .accessibilityLabel("Volume")
                        .accessibilityValue("\(Int((volume * 100).rounded())) percent")
                } else {
                    Text("This output has a fixed volume. Use the volume control of the connected device.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
            if model.level.volume != nil, !model.level.volumeSettable {
                Text("macOS doesn’t allow changing this output’s volume.").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(.quaternary.opacity(0.45), in: .rect(cornerRadius: 12))
    }

    private func row(_ device: DesktopAudioDevice) -> some View {
        let selected = device.id == model.defaultID
        return Button {
            if !selected { model.makeDefault(device) }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: device.symbol).frame(width: 24).accessibilityHidden(true)
                Text(device.name).lineLimit(1)
                Spacer()
                Text(kindName(device.kind)).font(.caption).foregroundStyle(.secondary)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected ? Color.accentColor : .secondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .contentShape(.rect)
            .background(selected ? AnyShapeStyle(.quaternary.opacity(0.6)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(device.name), \(kindName(device.kind))")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHint(selected ? "Current output" : "Play sound through this output")
    }

    private func kindName(_ kind: String) -> String {
        switch kind {
        case "speaker": "Speakers"
        case "headphones": "Headphones"
        case "bluetooth": "Bluetooth"
        case "usb": "USB"
        case "hdmi": "HDMI or DisplayPort"
        case "airplay": "AirPlay"
        default: "Other"
        }
    }
}
