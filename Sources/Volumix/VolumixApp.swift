import CoreAudio
import VolumixCore
import SwiftUI

@main
enum Main {
    @MainActor static func main() {
        // `Volumix --list` prints the apps Volumix sees and exits: no menu bar icon, no taps.
        if CommandLine.arguments.contains("--list") {
            printAudioApps()
            return
        }
        // `Volumix --screenshot <file.png>` renders the menu with sample apps and exits.
        if let flag = CommandLine.arguments.firstIndex(of: "--screenshot") {
            let args = CommandLine.arguments
            let path = flag + 1 < args.count ? args[flag + 1] : "screenshot.png"
            do {
                try Screenshot.render(to: path)
            } catch {
                FileHandle.standardError.write(Data("Couldn't render the screenshot: \(error)\n".utf8))
                exit(1)
            }
            return
        }
        VolumixApp.main()
    }
}

struct VolumixApp: App {
    @State private var mixer = Mixer()

    var body: some Scene {
        MenuBarExtra {
            MenuView().environment(mixer)
        } label: {
            Image(systemName: "slider.vertical.3")
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
private func printAudioApps() {
    let processes: [AudioProcess] = AudioObjects.processObjectIDs().compactMap { id in
        guard let pid = AudioObjects.pid(of: id) else { return nil }
        return AudioProcess(
            objectID: id, pid: pid,
            bundleID: AudioObjects.string(id, kAudioProcessPropertyBundleID),
            isPlaying: AudioObjects.isRunningOutput(id))
    }
    if let device = OutputDevice.current() { print("Output: \(device.name) [\(device.uid)]") }
    for app in groupProcesses(processes, owner: ProcessOwners.owner(of:)) {
        print("\(app.isPlaying ? "▶" : " ") \(app.owner.name) (\(app.id)) processes: \(app.processObjectIDs)")
    }
    let owned = Set(groupProcesses(processes, owner: ProcessOwners.owner(of:)).flatMap(\.processObjectIDs))
    let skipped = processes.filter { !owned.contains($0.objectID) }.compactMap(\.bundleID)
    print("Skipped (no user-facing owner): \(skipped.joined(separator: ", "))")
}
