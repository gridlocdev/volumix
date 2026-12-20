import Testing

@testable import VolumixCore

@Test func fullVolumeIsDefaultAndUnity() {
    let v = AppVolume()
    #expect(v.isDefault)
    #expect(v.gain == 1)
}

@Test func sliderIsSquared() {
    #expect(AppVolume(level: 0.5).gain == 0.25)
    #expect(AppVolume(level: 0).gain == 0)
    #expect(!AppVolume(level: 0.5).isDefault)
}

@Test func nearlyFullSnapsToFull() {
    let v = AppVolume(level: 0.999)
    #expect(v.isDefault)
    #expect(v.gain == 1)
}

@Test func muteWinsOverLevel() {
    let v = AppVolume(level: 1, isMuted: true)
    #expect(!v.isDefault)
    #expect(v.gain == 0)
}

@Test func levelIsClamped() {
    #expect(AppVolume(level: 3).level == 2)
    #expect(AppVolume(level: -1).level == 0)
}

@Test func settingsDropDefaults() {
    var s = VolumeSettings()
    s["com.example.a"] = AppVolume(level: 0.4)
    #expect(s.apps.count == 1)
    s["com.example.a"] = AppVolume()
    #expect(s.apps.isEmpty)
    #expect(s["com.example.missing"] == AppVolume())
}

@Test func levelAboveFullBoosts() {
    let v = AppVolume(level: 2)
    #expect(!v.isDefault)
    #expect(v.gain == 4)
    #expect(AppVolume(level: 1.001).isDefault)
}

@Test func dragNearTheNotchSnapsToFull() {
    #expect(AppVolume.snapped(0.97) == 1)
    #expect(AppVolume.snapped(1.03) == 1)
    #expect(AppVolume.snapped(0.9) == 0.9)
    #expect(AppVolume.snapped(1.5) == 1.5)
    #expect(AppVolume.snapped(5) == 2)
}
