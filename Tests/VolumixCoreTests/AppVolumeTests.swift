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
    #expect(AppVolume(level: 3).level == 1)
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
