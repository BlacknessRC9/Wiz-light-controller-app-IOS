import Foundation

public struct AudioBandFrame {
    public var subBass: Double
    public var bass: Double
    public var mids: Double
    public var highs: Double
    public var full: Double
    public var beatIntensity: Double
    public var beatTriggered: Bool
    public var beatIndex: Int

    public init(
        subBass: Double = 0,
        bass: Double = 0,
        mids: Double = 0,
        highs: Double = 0,
        full: Double = 0,
        beatIntensity: Double = 0,
        beatTriggered: Bool = false,
        beatIndex: Int = 0
    ) {
        self.subBass = subBass
        self.bass = bass
        self.mids = mids
        self.highs = highs
        self.full = full
        self.beatIntensity = beatIntensity
        self.beatTriggered = beatTriggered
        self.beatIndex = beatIndex
    }

    public func value(for target: AudioFrequencyTarget) -> Double {
        switch target {
        case .subBass: return subBass
        case .bass: return bass
        case .mids: return mids
        case .highs: return highs
        case .fullSpectrum: return full
        }
    }
}

public final class GradientEngine {
    private var phase: Double = 0.0
    private var ripplePositions: [(distance: Double, color: RGBColor, intensity: Double)] = []
    private var stepColorIndex: Int = 0
    private var smoothedStepColor: RGBColor = .cyan
    private var previousZones: [RGBColor] = Array(repeating: .black, count: 12)

    public init() {}

    public static func sampleGradient(stops: [GradientStop], at position: Double, wrap: Bool = true) -> RGBColor {
        guard !stops.isEmpty else { return .white }
        let sorted = stops.sorted { $0.position < $1.position }
        if sorted.count == 1 { return sorted[0].color }

        let p: Double
        if wrap {
            p = ((position.truncatingRemainder(dividingBy: 1.0)) + 1.0).truncatingRemainder(dividingBy: 1.0)
        } else {
            p = min(1.0, max(0.0, position))
        }

        if p <= sorted[0].position {
            if wrap {
                let last = sorted[sorted.count - 1]
                let first = sorted[0]
                let span = (1.0 - last.position) + first.position
                if span > 0.0001 {
                    let dist = (1.0 - last.position) + p
                    return RGBColor.lerp(last.color, first.color, t: dist / span)
                }
            }
            return sorted[0].color
        }

        if p >= sorted[sorted.count - 1].position {
            if wrap {
                let last = sorted[sorted.count - 1]
                let first = sorted[0]
                let span = (1.0 - last.position) + first.position
                if span > 0.0001 {
                    let dist = p - last.position
                    return RGBColor.lerp(last.color, first.color, t: dist / span)
                }
            }
            return sorted[sorted.count - 1].color
        }

        for i in 0..<(sorted.count - 1) {
            let a = sorted[i]
            let b = sorted[i + 1]
            if p >= a.position && p <= b.position {
                let span = b.position - a.position
                let t = span > 0.0001 ? (p - a.position) / span : 0.0
                return RGBColor.lerp(a.color, b.color, t: t)
            }
        }

        return sorted[0].color
    }

    public static func sample12Zones(stops: [GradientStop]) -> [RGBColor] {
        (0..<12).map { i in
            sampleGradient(stops: stops, at: Double(i) / 11.0, wrap: false)
        }
    }

    public static func applyDisabledMask(_ zones: [RGBColor], disabledIndices: [Int]) -> [RGBColor] {
        guard !disabledIndices.isEmpty else { return zones }
        var out = zones
        for idx in disabledIndices where idx >= 0 && idx < out.count {
            out[idx] = .black
        }
        return out
    }

    public func renderGradientFrame(
        config: GradientConfig,
        masterBrightness: Double,
        deltaTime: Double,
        perceptualGamma: Bool = false,
        disabledZones: [Int] = []
    ) -> [RGBColor] {
        let dir = config.reverseDirection ? -1.0 : 1.0
        phase += deltaTime * config.speed * dir

        let disabledSet = Set(disabledZones)
        var result = [RGBColor]()
        result.reserveCapacity(12)

        for i in 0..<12 {
            if disabledSet.contains(i) {
                result.append(.black)
                continue
            }

            let norm = Double(i) / 11.0
            var c: RGBColor

            switch config.animationMode {
            case .staticGradient:
                c = Self.sampleGradient(stops: config.stops, at: norm, wrap: false)
            case .flow:
                c = Self.sampleGradient(stops: config.stops, at: norm + phase, wrap: true)
            case .wave:
                let waveShift = (sin(phase * Double.pi * 2.0) + 1.0) * 0.5
                let samplePos = norm * 0.65 + waveShift * 0.35
                c = Self.sampleGradient(stops: config.stops, at: samplePos, wrap: false)
            case .pulse:
                let pulse = 0.25 + 0.75 * ((sin(phase * Double.pi * 2.0) + 1.0) * 0.5)
                c = Self.sampleGradient(stops: config.stops, at: norm, wrap: false).scaled(by: pulse)
            }

            c = c.scaled(by: masterBrightness).applyingPerceptualGamma(perceptualGamma)
            result.append(c)
        }
        return result
    }

    public func renderAudioFrame(
        frame: AudioBandFrame,
        gradient: GradientConfig,
        audio: AudioReactiveConfig,
        masterBrightness: Double,
        deltaTime: Double,
        disabledZones: [Int] = []
    ) -> [RGBColor] {
        let rawEnergy = frame.value(for: audio.frequencyTarget)
        let triggerValue: Double
        switch audio.triggerMode {
        case .energy:
            triggerValue = rawEnergy
        case .beat:
            triggerValue = frame.beatIntensity
        case .hybrid:
            triggerValue = min(1.0, rawEnergy * 0.65 + frame.beatIntensity * 0.55)
        }

        // Silence cutoff: when blackoutWhenSilent is enabled and audio drops below 0.015, snap to pure black (0,0,0)
        let silenceCutoff = 0.015
        let effectiveFloor = audio.blackoutWhenSilent ? 0.0 : audio.minBrightness

        let dir = gradient.reverseDirection ? -1.0 : 1.0
        let speedMultiplier: Double
        switch audio.outputMapping {
        case .gradientSpeed, .allCombined:
            speedMultiplier = 0.25 + triggerValue * 3.5
        default:
            speedMultiplier = 1.0
        }

        phase += deltaTime * gradient.speed * speedMultiplier * dir

        let colorShift: Double
        switch audio.outputMapping {
        case .colorShift, .allCombined:
            colorShift = triggerValue * 0.35 + frame.beatIntensity * 0.15
        default:
            colorShift = 0.0
        }

        let dynamicBrightness: Double
        if audio.blackoutWhenSilent && triggerValue <= silenceCutoff {
            dynamicBrightness = 0.0
        } else {
            switch audio.outputMapping {
            case .brightness, .allCombined:
                dynamicBrightness = effectiveFloor + (audio.maxBrightness - effectiveFloor) * triggerValue
            default:
                dynamicBrightness = audio.maxBrightness
            }
        }

        var rawZones = Array(repeating: RGBColor.black, count: 12)

        switch audio.effect {
        case .audioFlow:
            if dynamicBrightness > 0.001 {
                for i in 0..<12 {
                    let norm = Double(i) / 11.0
                    let base = Self.sampleGradient(stops: gradient.stops, at: norm + phase + colorShift, wrap: true)
                    rawZones[i] = base.scaled(by: dynamicBrightness)
                }
            }

        case .vuMeter:
            let fill = (audio.outputMapping == .segmentLength || audio.outputMapping == .allCombined)
                ? triggerValue
                : rawEnergy
            if fill > silenceCutoff || !audio.blackoutWhenSilent {
                for i in 0..<12 {
                    let norm = Double(i) / 11.0
                    let dist: Double
                    switch audio.vuSymmetry {
                    case .leftToRight:
                        dist = norm
                    case .centerOut:
                        dist = abs(Double(i) - 5.5) / 5.5
                    case .edgesIn:
                        dist = 1.0 - (abs(Double(i) - 5.5) / 5.5)
                    }

                    let base = Self.sampleGradient(stops: gradient.stops, at: norm + colorShift, wrap: true)
                    let edgeSoftness = 0.10
                    if dist <= fill && fill > silenceCutoff {
                        let level = max(effectiveFloor, audio.maxBrightness)
                        rawZones[i] = base.scaled(by: level)
                    } else if dist < fill + edgeSoftness && fill > silenceCutoff {
                        let partial = 1.0 - ((dist - fill) / edgeSoftness)
                        let level = effectiveFloor + (audio.maxBrightness - effectiveFloor) * partial
                        rawZones[i] = base.scaled(by: level)
                    } else {
                        // Unlit VU segments turn completely OFF (black) when blackoutWhenSilent is enabled
                        rawZones[i] = audio.blackoutWhenSilent ? .black : base.scaled(by: audio.minBrightness * 0.35)
                    }
                }
            }

        case .frequencySplit:
            // Zones 0-2: Sub-Bass, 3-5: Bass, 6-8: Mids, 9-11: Highs
            let bands = [frame.subBass, frame.bass, frame.mids, frame.highs]
            for i in 0..<12 {
                let bandIdx = min(3, i / 3)
                let energy = bands[bandIdx]
                if audio.blackoutWhenSilent && energy <= silenceCutoff {
                    rawZones[i] = .black
                } else {
                    let norm = Double(i) / 11.0
                    let base = Self.sampleGradient(stops: gradient.stops, at: norm + phase * 0.25 + colorShift, wrap: true)
                    let level = effectiveFloor + (audio.maxBrightness - effectiveFloor) * energy
                    rawZones[i] = base.scaled(by: level)
                }
            }

        case .beatStep:
            if frame.beatTriggered {
                stepColorIndex += 1
            }
            if dynamicBrightness > 0.001 {
                let stops = gradient.stops.sorted { $0.position < $1.position }
                let targetColor: RGBColor = stops.isEmpty
                    ? RGBColor.cyan
                    : stops[stepColorIndex % stops.count].color
                smoothedStepColor = RGBColor.lerp(smoothedStepColor, targetColor, t: min(1.0, deltaTime * 12.0))

                for i in 0..<12 {
                    let norm = Double(i) / 11.0
                    let secondary = Self.sampleGradient(stops: gradient.stops, at: norm + Double(stepColorIndex) * 0.22, wrap: true)
                    let blended = RGBColor.lerp(smoothedStepColor, secondary, t: 0.35)
                    rawZones[i] = blended.scaled(by: dynamicBrightness)
                }
            }

        case .centerRipple:
            if frame.beatTriggered {
                let stops = gradient.stops.sorted { $0.position < $1.position }
                let nextCol: RGBColor = stops.isEmpty
                    ? RGBColor.cyan
                    : stops[frame.beatIndex % stops.count].color
                ripplePositions.append((distance: 0.0, color: nextCol, intensity: 1.0))
                if ripplePositions.count > 6 {
                    ripplePositions.removeFirst()
                }
            }

            let rippleSpeed = 1.6 + triggerValue * 1.4
            ripplePositions = ripplePositions.compactMap { item in
                let nextDist = item.distance + deltaTime * rippleSpeed
                let nextInt = item.intensity * max(0.0, 1.0 - deltaTime * 0.85)
                return nextDist <= 1.25 ? (nextDist, item.color, nextInt) : nil
            }

            for i in 0..<12 {
                let centerDist = abs(Double(i) - 5.5) / 5.5
                var rAcc = 0.0
                var gAcc = 0.0
                var bAcc = 0.0

                if !audio.blackoutWhenSilent {
                    let ambient = Self.sampleGradient(stops: gradient.stops, at: centerDist + phase * 0.2, wrap: true)
                        .scaled(by: audio.minBrightness * 0.6)
                    rAcc += Double(ambient.r)
                    gAcc += Double(ambient.g)
                    bAcc += Double(ambient.b)
                }

                for ripple in ripplePositions {
                    let diff = abs(centerDist - ripple.distance)
                    let width = 0.26
                    if diff < width {
                        let glow = cos((diff / width) * Double.pi * 0.5) * ripple.intensity * audio.maxBrightness
                        rAcc += Double(ripple.color.r) * glow
                        gAcc += Double(ripple.color.g) * glow
                        bAcc += Double(ripple.color.b) * glow
                    }
                }

                rawZones[i] = RGBColor(r: Int(rAcc), g: Int(gAcc), b: Int(bAcc))
            }

        case .dualBand:
            let dualEnergy = max(frame.bass, max(frame.beatIntensity, frame.highs * 0.85))
            if audio.blackoutWhenSilent && dualEnergy <= silenceCutoff {
                rawZones = Array(repeating: .black, count: 12)
            } else {
                let bassLevel = effectiveFloor + (audio.maxBrightness - effectiveFloor) * max(frame.bass, frame.beatIntensity)
                let highShift = frame.highs * 0.5
                for i in 0..<12 {
                    let norm = Double(i) / 11.0
                    let base = Self.sampleGradient(stops: gradient.stops, at: norm + phase + highShift, wrap: true)
                    let sparkle = (i % 2 == 0) ? (1.0 + frame.highs * 0.45) : 1.0
                    let c = base.scaled(by: min(1.0, bassLevel * sparkle))
                    rawZones[i] = c
                }
            }
        }

        let disabledSet = Set(disabledZones)
        var output = [RGBColor]()
        output.reserveCapacity(12)
        for i in 0..<12 {
            if disabledSet.contains(i) || rawZones[i].isOff {
                output.append(.black)
                continue
            }
            let processed = rawZones[i]
                .applyingSaturation(audio.saturationBoost)
                .scaled(by: masterBrightness)
                .applyingPerceptualGamma(audio.perceptualGamma)
            output.append(processed)
        }
        previousZones = output
        return output
    }

    public static func mapZonesForStrip(_ zones: [RGBColor], layout: StripLayoutMode, deviceDisabledZones: [Int] = []) -> [RGBColor] {
        guard zones.count == 12 else { return zones }
        var mapped: [RGBColor]
        switch layout {
        case .continuous:
            mapped = zones
        case .reversed:
            mapped = Array(zones.reversed())
        case .mirrored:
            var out = Array(repeating: RGBColor.black, count: 12)
            for i in 0..<6 {
                let sampleIdx = min(11, i * 2)
                out[5 - i] = zones[sampleIdx]
                out[6 + i] = zones[sampleIdx]
            }
            mapped = out
        }
        return applyDisabledMask(mapped, disabledIndices: deviceDisabledZones)
    }

    public static func resolveBulbColor(
        zones: [RGBColor],
        role: BulbAudioRole,
        audioFrame: AudioBandFrame?,
        gradient: GradientConfig,
        masterBrightness: Double,
        perceptualGamma: Bool,
        blackoutWhenSilent: Bool = true
    ) -> RGBColor {
        guard !zones.isEmpty else { return .black }

        switch role {
        case .averageGradient:
            let r = zones.reduce(0) { $0 + $1.r } / zones.count
            let g = zones.reduce(0) { $0 + $1.g } / zones.count
            let b = zones.reduce(0) { $0 + $1.b } / zones.count
            return RGBColor(r: r, g: g, b: b)

        case .followZone1:
            return zones[0]

        case .followCenter:
            return zones[min(zones.count - 1, 5)]

        case .bassAccent:
            if let f = audioFrame {
                let energy = max(f.bass, f.beatIntensity)
                if blackoutWhenSilent && energy <= 0.015 { return .black }
                let base = Self.sampleGradient(stops: gradient.stops, at: 0.0, wrap: false)
                let minLvl = blackoutWhenSilent ? 0.0 : 0.08
                let level = min(1.0, max(minLvl, energy))
                return base.scaled(by: level * masterBrightness).applyingPerceptualGamma(perceptualGamma)
            }
            return zones[0]

        case .vocalGlow:
            if let f = audioFrame {
                if blackoutWhenSilent && f.mids <= 0.015 { return .black }
                let base = Self.sampleGradient(stops: gradient.stops, at: 0.5, wrap: false)
                let minLvl = blackoutWhenSilent ? 0.0 : 0.1
                let level = min(1.0, max(minLvl, f.mids))
                return base.scaled(by: level * masterBrightness).applyingPerceptualGamma(perceptualGamma)
            }
            return zones[min(zones.count - 1, 5)]

        case .highSparkle:
            if let f = audioFrame {
                if blackoutWhenSilent && f.highs <= 0.015 { return .black }
                let base = Self.sampleGradient(stops: gradient.stops, at: 1.0, wrap: false)
                let minLvl = blackoutWhenSilent ? 0.0 : 0.05
                let level = min(1.0, max(minLvl, f.highs))
                return base.scaled(by: level * masterBrightness).applyingPerceptualGamma(perceptualGamma)
            }
            return zones[zones.count - 1]
        }
    }
}
