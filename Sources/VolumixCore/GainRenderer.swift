import CoreAudio

/// Copies tapped audio to the output device with a gain applied. Runs on Core Audio's real-time
/// I/O thread, so it must not allocate, lock or call into Objective-C.
public enum GainRenderer {
    /// - Parameters:
    ///   - input: the aggregate device's input buffers. The tap's stream comes after any input
    ///     streams of the output device itself; `firstTapBuffer` skips those.
    ///   - output: the output device's buffers, interleaved or not. Output channel N gets tap
    ///     channel N; extra output channels are silenced.
    ///   - startGain/endGain: the gain ramps linearly across the buffer to avoid clicks.
    public static func render(
        input: UnsafeMutableAudioBufferListPointer,
        firstTapBuffer: Int,
        output: UnsafeMutableAudioBufferListPointer,
        startGain: Float,
        endGain: Float
    ) {
        let inputChannels = channelCount(input, from: firstTapBuffer)
        let inputFrames = frameCount(input, from: firstTapBuffer)
        var outputChannelBase = 0

        for outBuffer in output {
            guard let outData = outBuffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
            let outStride = Int(max(outBuffer.mNumberChannels, 1))
            let outFrames = Int(outBuffer.mDataByteSize) / (outStride * MemoryLayout<Float>.size)
            let frames = min(outFrames, inputFrames)
            let step = frames > 1 ? (endGain - startGain) / Float(frames) : 0

            for channel in 0..<outStride {
                let source = outputChannelBase + channel < inputChannels
                    ? locate(channel: outputChannelBase + channel, in: input, from: firstTapBuffer)
                    : nil
                var gain = startGain
                for frame in 0..<outFrames {
                    let target = frame * outStride + channel
                    if frame < frames, let (data, stride, offset) = source {
                        outData[target] = data[frame * stride + offset] * gain
                        gain += step
                    } else {
                        outData[target] = 0
                    }
                }
            }
            outputChannelBase += outStride
        }
    }

    private static func channelCount(_ list: UnsafeMutableAudioBufferListPointer, from first: Int) -> Int {
        var total = 0
        for index in first..<list.count { total += Int(list[index].mNumberChannels) }
        return total
    }

    /// Frames available in the tap's buffers (the shortest buffer wins).
    private static func frameCount(_ list: UnsafeMutableAudioBufferListPointer, from first: Int) -> Int {
        var frames = Int.max
        for index in first..<list.count {
            let buffer = list[index]
            guard buffer.mNumberChannels > 0, buffer.mData != nil else { continue }
            frames = min(frames, Int(buffer.mDataByteSize) / (Int(buffer.mNumberChannels) * MemoryLayout<Float>.size))
        }
        return frames == .max ? 0 : frames
    }

    /// Finds the buffer holding a given input channel: its samples, interleave stride and offset.
    private static func locate(
        channel: Int, in list: UnsafeMutableAudioBufferListPointer, from first: Int
    ) -> (UnsafeMutablePointer<Float>, Int, Int)? {
        var base = 0
        for index in first..<list.count {
            let buffer = list[index]
            let channels = Int(buffer.mNumberChannels)
            if channel < base + channels {
                guard let data = buffer.mData?.assumingMemoryBound(to: Float.self) else { return nil }
                return (data, channels, channel - base)
            }
            base += channels
        }
        return nil
    }
}
