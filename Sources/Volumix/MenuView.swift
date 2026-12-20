import VolumixCore
import ServiceManagement
import SwiftUI

private let menuWidth: CGFloat = 320
private let listMaxHeight: CGFloat = 380
private let iconSize: CGFloat = 20
private let scrollerGutter: CGFloat = 14

struct MenuView: View {
    @Environment(Mixer.self) private var mixer
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Volumix").font(.headline)
                Spacer()
                if let device = mixer.outputDevice {
                    Label(device.name, systemImage: "hifispeaker")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            if mixer.permissionDenied { permissionBanner }
            if let problem = mixer.problem {
                Text(problem).font(.caption).foregroundStyle(.red)
            }

            if mixer.apps.isEmpty {
                Text("No apps are using audio right now.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 12)
            } else {
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(mixer.apps) { app in AppRow(app: app) }
                    }
                    // Keep the overlay scroller clear of the slider knobs.
                    .padding(.trailing, scrollerGutter)
                }
                .frame(maxHeight: listMaxHeight)
                .fixedSize(horizontal: false, vertical: true)
            }

            Divider()
            HStack {
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .toggleStyle(.checkbox)
                    .font(.callout)
                    .onChange(of: launchAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
                Spacer()
                Button("Reset") { mixer.resetAll() }
                    .disabled(mixer.settings.apps.isEmpty)
                Button("Quit") { NSApp.terminate(nil) }
            }
            .controlSize(.small)
        }
        .padding(14)
        .frame(width: menuWidth)
    }

    private var permissionBanner: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Volumix needs System Audio Recording permission to change app volumes.")
                .font(.caption)
            Button("Open Privacy Settings") { AudioCapturePermission.openSettings() }
                .controlSize(.small)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.orange.opacity(0.15), in: RoundedRectangle(cornerRadius: 6))
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

private struct AppRow: View {
    @Environment(Mixer.self) private var mixer
    let app: AudioApp

    var body: some View {
        let volume = mixer.volume(for: app)
        HStack(spacing: 8) {
            Group {
                if let icon = mixer.icon(for: app) {
                    Image(nsImage: icon).resizable()
                } else {
                    Image(systemName: "app.dashed").resizable()
                }
            }
            .frame(width: iconSize, height: iconSize)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(app.owner.name).font(.callout).lineLimit(1)
                    if app.isPlaying {
                        Image(systemName: "waveform")
                            .font(.caption2)
                            .foregroundStyle(.tint)
                            .help("Playing")
                    }
                    Spacer()
                    Text(volume.isMuted ? "Muted" : "\(Int((volume.level * 100).rounded()))%")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 6) {
                    Button {
                        mixer.toggleMute(for: app)
                    } label: {
                        Image(systemName: volume.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .frame(width: 16)
                    }
                    .buttonStyle(.borderless)
                    .help(volume.isMuted ? "Unmute" : "Mute")

                    Slider(
                        value: Binding(get: { volume.isMuted ? 0 : volume.level }, set: { mixer.setLevel($0, for: app) }),
                        in: AppVolume.range
                    )
                    .controlSize(.small)
                    // The notch at 100%: the track and knob draw over it, so it shows as a tick
                    // above and below the track.
                    .background {
                        Capsule()
                            .fill(.tertiary)
                            .frame(width: 2, height: 14)
                    }
                }
            }
        }
    }
}
