import Testing

@testable import VolumixCore

private let chrome = AppOwner(bundleID: "com.google.Chrome", name: "Google Chrome", pid: 100)
private let music = AppOwner(bundleID: "com.apple.Music", name: "Music", pid: 200)

@Test func helpersGroupUnderTheirApp() {
    let processes = [
        AudioProcess(objectID: 12, pid: 101, bundleID: "com.google.Chrome.helper", isPlaying: false),
        AudioProcess(objectID: 11, pid: 102, bundleID: "com.google.Chrome.helper.renderer", isPlaying: true),
        AudioProcess(objectID: 20, pid: 200, bundleID: "com.apple.Music", isPlaying: false),
        AudioProcess(objectID: 30, pid: 300, bundleID: "com.apple.coreaudiod", isPlaying: true),
    ]
    let apps = groupProcesses(processes) { process in
        switch process.pid {
        case 101, 102: chrome
        case 200: music
        default: nil
        }
    }
    #expect(apps.map(\.id) == ["com.google.Chrome", "com.apple.Music"])
    #expect(apps[0].processObjectIDs == [11, 12])
    #expect(apps[0].isPlaying)
    #expect(!apps[1].isPlaying)
}

@Test func groupsSortByNameIgnoringCase() {
    let owners = [
        AppOwner(bundleID: "b", name: "zoom", pid: 1),
        AppOwner(bundleID: "a", name: "Arc", pid: 2),
    ]
    let processes = owners.map { AudioProcess(objectID: UInt32($0.pid), pid: $0.pid, bundleID: $0.bundleID, isPlaying: false) }
    let apps = groupProcesses(processes) { p in owners.first { $0.pid == p.pid } }
    #expect(apps.map(\.owner.name) == ["Arc", "zoom"])
}

@Test func bundlePrefixFallback() {
    let running = ["com.google.Chrome", "com.google", "com.apple.Safari"]
    #expect(ownerBundleID(for: "com.google.Chrome.helper.renderer", among: running) == "com.google.Chrome")
    #expect(ownerBundleID(for: "com.apple.Safari", among: running) == "com.apple.Safari")
    #expect(ownerBundleID(for: "com.google.ChromeX", among: ["com.google.Chrome"]) == nil)
    #expect(ownerBundleID(for: "org.example.thing", among: running) == nil)
}
