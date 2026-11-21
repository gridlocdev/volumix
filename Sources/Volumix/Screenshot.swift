import AppKit
import VolumixCore
import SwiftUI

/// Renders the menu with sample apps to a PNG for the README (`just screenshot`). The view is drawn
/// into a bitmap from an offscreen window that is never shown, and Core Audio is never touched.
@MainActor
enum Screenshot {
    private static let scale = 2
    private static let cornerRadius: CGFloat = 12

    /// Built-in apps every Mac has, so the icons are real and nothing personal shows.
    private static let samples: [(name: String, bundleID: String, path: String, playing: Bool, volume: AppVolume)] = [
        ("Books", "com.apple.iBooksX", "/System/Applications/Books.app", false, AppVolume()),
        ("FaceTime", "com.apple.FaceTime", "/System/Applications/FaceTime.app", true, AppVolume(level: 0.8)),
        ("Messages", "com.apple.MobileSMS", "/System/Applications/Messages.app", false, AppVolume(level: 0.35)),
        ("Music", "com.apple.Music", "/System/Applications/Music.app", true, AppVolume(level: 0.55)),
        ("Podcasts", "com.apple.podcasts", "/System/Applications/Podcasts.app", false, AppVolume(level: 0.7, isMuted: true)),
        ("Safari", "com.apple.Safari", "/Applications/Safari.app", true, AppVolume()),
        ("TV", "com.apple.TV", "/System/Applications/TV.app", false, AppVolume()),
    ]

    /// Looks the app up by bundle ID, so Safari resolves to its real bundle rather than the
    /// /Applications symlink (which would draw an alias arrow on the icon).
    private static func icon(bundleID: String, fallback: String) -> NSImage {
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)?.resolvingSymlinksInPath()
        return NSWorkspace.shared.icon(forFile: url?.path ?? fallback)
    }

    static func render(to path: String) throws {
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)

        var settings = VolumeSettings()
        var icons: [String: NSImage] = [:]
        let apps = samples.enumerated().map { index, sample in
            settings[sample.bundleID] = sample.volume
            icons[sample.bundleID] = icon(bundleID: sample.bundleID, fallback: sample.path)
            let owner = AppOwner(bundleID: sample.bundleID, name: sample.name, pid: Int32(index + 1))
            return AudioApp(owner: owner, processObjectIDs: [UInt32(index + 1)], isPlaying: sample.playing)
        }
        let mixer = Mixer(
            sampleApps: apps, settings: settings,
            outputDevice: OutputDevice(id: 0, uid: "sample", name: "MacBook Pro Speakers"), icons: icons)

        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        let view = MenuView()
            .environment(mixer)
            .background(Color(nsColor: .windowBackgroundColor))
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(0.12)))
        let host = NSHostingView(rootView: view)
        host.appearance = NSAppearance(named: .aqua)
        let size = host.fittingSize
        host.frame = CGRect(origin: .zero, size: size)

        let window = ActiveWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.contentView = host
        host.layoutSubtreeIfNeeded()

        guard
            let bitmap = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale, pixelsHigh: Int(size.height) * scale,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { throw ScreenshotError.render }
        bitmap.size = size
        host.cacheDisplay(in: host.bounds, to: bitmap)
        guard let png = bitmap.representation(using: .png, properties: [:]) else { throw ScreenshotError.render }
        try png.write(to: URL(fileURLWithPath: path))
        print("Wrote \(path) (\(Int(size.width) * scale)×\(Int(size.height) * scale))")
    }

    enum ScreenshotError: Error { case render }
}

/// Reports itself as key, main and active, so AppKit controls (the slider fills) draw in the accent
/// colour as they do in the real menu, even though this app is never active and the window never
/// shown. The underscored methods are AppKit internals; this is only used for the screenshot.
private final class ActiveWindow: NSWindow {
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
    @objc func _hasActiveAppearance() -> Bool { true }
    @objc func _hasActiveAppearanceIgnoringKeyFocus() -> Bool { true }
    @objc func _hasKeyAppearance() -> Bool { true }
    @objc func _hasMainAppearance() -> Bool { true }
}
