import Foundation
import Accelerate
import CoreMedia
import AudioToolbox

final class AudioFFTAnalyzer {
    private let fftSize = 1024
    private let halfSize = 512
    private let log2n: vDSP_Length = 10

    private let fftSetup: FFTSetup
    private var window: [Float]
    private var ringBuffer: [Float]
    private var ringWriteIndex = 0

    private var windowed: [Float]
    private var realp: [Float]
    private var imagp: [Float]
    private var magnitudes: [Float]

    private var envSub: Double = 0
    private var envBass: Double = 0
    private var envMids: Double = 0
    private var envHighs: Double = 0
    private var envFull: Double = 0

    private var agcPeak: Double = 0.25

    private var energyHistory: [Double] = Array(repeating: 0.05, count: 32)
    private var historyIndex = 0
    private var beatIntensity: Double = 0
    private var beatCount = 0
    private var lastBeatTime: TimeInterval = 0

    private var sampleRate: Double = 44100.0

    init() {
        self.fftSetup = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2))!
        self.window = [Float](repeating: 0, count: fftSize)
        vDSP_hann_window(&self.window, vDSP_Length(fftSize), Int32(vDSP_HANN_NORM))

        self.ringBuffer = [Float](repeating: 0, count: fftSize)
        self.windowed = [Float](repeating: 0, count: fftSize)
        self.realp = [Float](repeating: 0, count: halfSize)
        self.imagp = [Float](repeating: 0, count: halfSize)
        self.magnitudes = [Float](repeating: 0, count: halfSize)
    }

    deinit {
        vDSP_destroy_fftsetup(fftSetup)
    }

    func ingest(sampleBuffer: CMSampleBuffer) {
        guard let formatDesc = CMSampleBufferGetFormatDescription(sampleBuffer),
              let asbdPtr = CMAudioFormatDescriptionGetStreamBasicDescription(formatDesc) else {
            return
        }
        let asbd = asbdPtr.pointee
        if asbd.mSampleRate > 8000 {
            sampleRate = asbd.mSampleRate
        }

        guard let blockBuffer = CMSampleBufferGetDataBuffer(sampleBuffer) else { return }
        var totalLength = 0
        var dataPointer: UnsafeMutablePointer<Int8>?
        let status = CMBlockBufferGetDataPointer(
            blockBuffer,
            atOffset: 0,
            lengthAtOffsetOut: nil,
            totalLengthOut: &totalLength,
            dataPointerOut: &dataPointer
        )
        guard status == kCMBlockBufferNoErr, let rawPtr = dataPointer, totalLength > 0 else { return }

        let isFloat = (asbd.mFormatFlags & kAudioFormatFlagIsFloat) != 0
        let isBigEndian = (asbd.mFormatFlags & kAudioFormatFlagIsBigEndian) != 0
        let isNonInterleaved = (asbd.mFormatFlags & kAudioFormatFlagIsNonInterleaved) != 0
        let channels = max(1, Int(asbd.mChannelsPerFrame))
        let bitsPerChannel = Int(asbd.mBitsPerChannel)

        if isFloat && bitsPerChannel == 32 {
            let totalFloats = totalLength / MemoryLayout<Float>.size
            let stride = isNonInterleaved ? 1 : channels
            let frameCount = totalFloats / channels
            rawPtr.withMemoryRebound(to: UInt32.self, capacity: totalFloats) { u32Ptr in
                for f in 0..<frameCount {
                    let rawBits = isBigEndian ? UInt32(bigEndian: u32Ptr[f * stride]) : u32Ptr[f * stride]
                    let sample = Float(bitPattern: rawBits)
                    pushSample(sample)
                }
            }
        } else if bitsPerChannel == 16 {
            let totalSamples = totalLength / MemoryLayout<Int16>.size
            let stride = isNonInterleaved ? 1 : channels
            let frameCount = totalSamples / channels
            rawPtr.withMemoryRebound(to: Int16.self, capacity: totalSamples) { i16Ptr in
                for f in 0..<frameCount {
                    var sum: Float = 0
                    if isNonInterleaved {
                        let raw = isBigEndian ? Int16(bigEndian: i16Ptr[f]) : i16Ptr[f]
                        sum = Float(raw) / 32768.0
                    } else {
                        for ch in 0..<channels {
                            let idx = f * stride + ch
                            if idx < totalSamples {
                                let raw = isBigEndian ? Int16(bigEndian: i16Ptr[idx]) : i16Ptr[idx]
                                sum += Float(raw) / 32768.0
                            }
                        }
                        sum /= Float(channels)
                    }
                    pushSample(sum)
                }
            }
        }
    }

    @inline(__always)
    private func pushSample(_ s: Float) {
        ringBuffer[ringWriteIndex] = s
        ringWriteIndex = (ringWriteIndex + 1) & (fftSize - 1)
    }

    func analyze(config: AudioReactiveConfig, deltaTime: Double, now: TimeInterval) -> AudioBandFrame {
        let tailCount = fftSize - ringWriteIndex
        for i in 0..<tailCount {
            windowed[i] = ringBuffer[ringWriteIndex + i] * window[i]
        }
        for i in 0..<ringWriteIndex {
            windowed[tailCount + i] = ringBuffer[i] * window[tailCount + i]
        }

        realp.withUnsafeMutableBufferPointer { realBuf in
            imagp.withUnsafeMutableBufferPointer { imagBuf in
                var split = DSPSplitComplex(realp: realBuf.baseAddress!, imagp: imagBuf.baseAddress!)

                windowed.withUnsafeBytes { rawBytes in
                    let complexPtr = rawBytes.bindMemory(to: DSPComplex.self)
                    vDSP_ctoz(complexPtr.baseAddress!, 2, &split, 1, vDSP_Length(halfSize))
                }

                vDSP_fft_zrip(fftSetup, &split, 1, log2n, FFTDirection(FFT_FORWARD))
                vDSP_zvmags(&split, 1, &magnitudes, 1, vDSP_Length(halfSize))
            }
        }

        let binHz = sampleRate / Double(fftSize)
        func bandAmplitude(minHz: Double, maxHz: Double) -> Double {
            let startBin = max(1, Int(floor(minHz / binHz)))
            let endBin = min(halfSize - 1, Int(ceil(maxHz / binHz)))
            guard endBin >= startBin else { return 0 }
            var sum: Double = 0
            for b in startBin...endBin {
                sum += sqrt(Double(max(0, magnitudes[b])))
            }
            let avg = sum / Double(endBin - startBin + 1)
            return avg / 24.0
        }

        var rawSub = bandAmplitude(minHz: 20, maxHz: 60) * 1.15
        var rawBass = bandAmplitude(minHz: 60, maxHz: 250) * 1.05
        var rawMids = bandAmplitude(minHz: 250, maxHz: 2000) * 1.35
        var rawHighs = bandAmplitude(minHz: 2000, maxHz: 16000) * 2.2
        var rawFull = (rawSub * 0.2 + rawBass * 0.35 + rawMids * 0.25 + rawHighs * 0.2)

        let currentMax = max(rawSub, max(rawBass, max(rawMids, max(rawHighs, rawFull))))
        if config.autoGainControl {
            if currentMax > agcPeak {
                agcPeak = agcPeak * 0.7 + currentMax * 0.3
            } else {
                agcPeak = max(0.08, agcPeak * (1.0 - min(0.2, deltaTime * 0.35)))
            }
            let normScale = (1.0 / max(0.08, agcPeak)) * 0.75 * config.sensitivity
            rawSub *= normScale
            rawBass *= normScale
            rawMids *= normScale
            rawHighs *= normScale
            rawFull *= normScale
        } else {
            rawSub *= config.sensitivity
            rawBass *= config.sensitivity
            rawMids *= config.sensitivity
            rawHighs *= config.sensitivity
            rawFull *= config.sensitivity
        }

        func gate(_ v: Double) -> Double {
            if v <= config.noiseFloor { return 0.0 }
            return min(1.0, (v - config.noiseFloor) / max(0.05, 1.0 - config.noiseFloor))
        }

        let gSub = gate(rawSub)
        let gBass = gate(rawBass)
        let gMids = gate(rawMids)
        let gHighs = gate(rawHighs)
        let gFull = gate(rawFull)

        func smooth(current: Double, target: Double) -> Double {
            let factor = target > current ? config.attackSmoothing : config.decaySmoothing
            let val = current * factor + target * (1.0 - factor)
            return val < 0.008 ? 0.0 : val
        }

        envSub = smooth(current: envSub, target: gSub)
        envBass = smooth(current: envBass, target: gBass)
        envMids = smooth(current: envMids, target: gMids)
        envHighs = smooth(current: envHighs, target: gHighs)
        envFull = smooth(current: envFull, target: gFull)

        let targetInstant: Double
        switch config.frequencyTarget {
        case .subBass: targetInstant = gSub
        case .bass: targetInstant = gBass
        case .mids: targetInstant = gMids
        case .highs: targetInstant = gHighs
        case .fullSpectrum: targetInstant = gFull
        }

        let avgEnergy = energyHistory.reduce(0, +) / Double(energyHistory.count)
        energyHistory[historyIndex] = targetInstant
        historyIndex = (historyIndex + 1) % energyHistory.count

        var beatTriggered = false
        let cooldown: TimeInterval = 0.14
        if targetInstant > 0.18 &&
            targetInstant > avgEnergy * config.beatThreshold &&
            (now - lastBeatTime) > cooldown {
            beatTriggered = true
            beatIntensity = 1.0
            beatCount += 1
            lastBeatTime = now
        } else {
            let decayRate = max(0.15, 1.0 - config.decaySmoothing) * 6.5
            beatIntensity = max(0.0, beatIntensity - deltaTime * decayRate)
            if beatIntensity < 0.01 { beatIntensity = 0.0 }
        }

        return AudioBandFrame(
            subBass: envSub,
            bass: envBass,
            mids: envMids,
            highs: envHighs,
            full: envFull,
            beatIntensity: beatIntensity,
            beatTriggered: beatTriggered,
            beatIndex: beatCount
        )
    }
}
