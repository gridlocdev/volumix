import CoreAudio
import Testing

@testable import VolumixCore

/// An AudioBufferList over Swift arrays, freed when the closure returns.
private func withBufferList<R>(
    _ buffers: [(channels: Int, samples: [Float])],
    _ body: (UnsafeMutableAudioBufferListPointer) -> R
) -> (R, [[Float]]) {
    let list = AudioBufferList.allocate(maximumBuffers: buffers.count)
    defer { free(list.unsafeMutablePointer) }
    var storage: [UnsafeMutablePointer<Float>] = []
    for (index, buffer) in buffers.enumerated() {
        let data = UnsafeMutablePointer<Float>.allocate(capacity: buffer.samples.count)
        data.initialize(from: buffer.samples, count: buffer.samples.count)
        storage.append(data)
        list[index] = AudioBuffer(
            mNumberChannels: UInt32(buffer.channels),
            mDataByteSize: UInt32(buffer.samples.count * MemoryLayout<Float>.size),
            mData: data
        )
    }
    let result = body(list)
    let out = zip(storage, buffers).map { Array(UnsafeBufferPointer(start: $0, count: $1.samples.count)) }
    storage.forEach { $0.deallocate() }
    return (result, out)
}

private func render(
    input: [(channels: Int, samples: [Float])], firstTapBuffer: Int = 0,
    output: [(channels: Int, samples: [Float])], gain: (Float, Float)
) -> [[Float]] {
    var result: [[Float]] = []
    _ = withBufferList(input) { inList in
        result = withBufferList(output) { outList in
            GainRenderer.render(input: inList, firstTapBuffer: firstTapBuffer, output: outList, startGain: gain.0, endGain: gain.1)
        }.1
    }
    return result
}

@Test func interleavedStereoAtConstantGain() {
    let out = render(
        input: [(2, [1, -1, 0.5, -0.5])],
        output: [(2, [9, 9, 9, 9])],
        gain: (0.5, 0.5)
    )
    #expect(out == [[0.5, -0.5, 0.25, -0.25]])
}

@Test func nonInterleavedOutput() {
    let out = render(
        input: [(2, [1, 2, 3, 4])],
        output: [(1, [9, 9]), (1, [9, 9])],
        gain: (1, 1)
    )
    #expect(out == [[1, 3], [2, 4]])
}

@Test func extraOutputChannelsAreSilenced() {
    let out = render(
        input: [(2, [1, 2])],
        output: [(4, [9, 9, 9, 9])],
        gain: (1, 1)
    )
    #expect(out == [[1, 2, 0, 0]])
}

@Test func skipsDeviceInputBuffers() {
    // A microphone stream first, then the tap. The mic must never reach the output.
    let out = render(
        input: [(1, [7, 7]), (2, [1, 2, 3, 4])],
        firstTapBuffer: 1,
        output: [(2, [9, 9, 9, 9])],
        gain: (1, 1)
    )
    #expect(out == [[1, 2, 3, 4]])
}

@Test func gainRampsAcrossTheBuffer() {
    let out = render(
        input: [(1, [1, 1, 1, 1])],
        output: [(1, [9, 9, 9, 9])],
        gain: (0, 1)
    )
    #expect(out == [[0, 0.25, 0.5, 0.75]])
}

@Test func shortInputZeroFillsTheRest() {
    let out = render(
        input: [(1, [1, 1])],
        output: [(1, [9, 9, 9])],
        gain: (1, 1)
    )
    #expect(out == [[1, 1, 0]])
}

@Test func noTapBuffersMeansSilence() {
    let out = render(
        input: [(1, [5, 5])],
        firstTapBuffer: 1,
        output: [(2, [9, 9])],
        gain: (1, 1)
    )
    #expect(out == [[0, 0]])
}
