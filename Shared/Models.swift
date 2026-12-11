import Foundation

// MARK: - Core RGB Color

public struct RGBColor: Codable, Equatable, Hashable {
    public var r: Int
    public var g: Int
    public var b: Int

    public init(r: Int, g: Int, b: Int) {
        self.r = min(255, max(0, r))
        self.g = min(255, max(0, g))
        self.b = min(255, max(0, b))
    }

    public static let black = RGBColor(r: 0, g: 0, b: 0)
    public static let white = RGBColor(r: 255, g: 255, b: 255)
    public static let red = RGBColor(r: 255, g: 30, b: 40)
    public static let orange = RGBColor(r: 255, g: 120, b: 0)
    public static let yellow = RGBColor(r: 255, g: 230, b: 0)
    public static let green = RGBColor(r: 0, g: 255, b: 80)
    public static let cyan = RGBColor(r: 0, g: 220, b: 255)
    public static let blue = RGBColor(r: 20, g: 80, b: 255)
    public static let magenta = RGBColor(r: 255, g: 0, b: 180)
    public static let amber = RGBColor(r: 255, g: 140, b: 0)
    public static let purple = RGBColor(r: 130, g: 20, b: 255)
    public static let mint = RGBColor(r: 0, g: 255, b: 150)

    public var isOff: Bool {
        r == 0 && g == 0 && b == 0
    }

    public var hexString: String {
        String(format: "#%02X%02X%02X", r, g, b)
    }

    public static func fromHex(_ hex: String) -> RGBColor? {
        let cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else { return nil }
        return RGBColor(
            r: Int((value >> 16) & 0xFF),
            g: Int((value >> 8) & 0xFF),
            b: Int(value & 0xFF)
        )
    }

    public static func fromHSB(hue: Double, saturation: Double, brightness: Double) -> RGBColor {
        let h = ((hue.truncatingRemainder(dividingBy: 1.0)) + 1.0).truncatingRemainder(dividingBy: 1.0)
        let s = min(1.0, max(0.0, saturation))
        let v = min(1.0, max(0.0, brightness))

        if v <= 0.0001 {
            return .black
        }

        if s <= 0.0001 {
            let val = Int(round(v * 255.0))
            return RGBColor(r: val, g: val, b: val)
        }

        let sector = h * 6.0
        let i = Int(floor(sector)) % 6
        let f = sector - floor(sector)
        let p = v * (1.0 - s)
        let q = v * (1.0 - f * s)
        let t = v * (1.0 - (1.0 - f) * s)

        let rf, gf, bf: Double
        switch i {
        case 0: (rf, gf, bf) = (v, t, p)
        case 1: (rf, gf, bf) = (q, v, p)
        case 2: (rf, gf, bf) = (p, v, t)
        case 3: (rf, gf, bf) = (p, q, v)
        case 4: (rf, gf, bf) = (t, p, v)
        default: (rf, gf, bf) = (v, p, q)
        }

        return RGBColor(
            r: Int(round(rf * 255.0)),
            g: Int(round(gf * 255.0)),
            b: Int(round(bf * 255.0))
        )
    }

    public static func fromKelvin(_ kelvin: Double) -> RGBColor {
        let temp = min(6500.0, max(2200.0, kelvin)) / 100.0
        let r: Double
        let g: Double
        let b: Double

        if temp <= 66.0 {
            r = 255.0
            g = 99.4708025861 * log(temp) - 161.1195681661
            if temp <= 19.0 {
                b = 0.0
            } else {
                b = 138.5177312231 * log(temp - 10.0) - 305.0447927307
            }
        } else {
            r = 329.698727446 * pow(temp - 60.0, -0.1332047592)
            g = 288.1221695283 * pow(temp - 60.0, -0.0755148492)
            b = 255.0
        }

        return RGBColor(r: Int(round(r)), g: Int(round(g)), b: Int(round(b)))
    }

    public func toHSB() -> (h: Double, s: Double, b: Double) {
        let rf = Double(r) / 255.0
        let gf = Double(g) / 255.0
        let bf = Double(b) / 255.0
        let maxC = max(rf, max(gf, bf))
        let minC = min(rf, min(gf, bf))
        let delta = maxC - minC

        var h = 0.0
        if delta > 0.0001 {
            if maxC == rf {
                h = ((gf - bf) / delta).truncatingRemainder(dividingBy: 6.0)
            } else if maxC == gf {
                h = ((bf - rf) / delta) + 2.0
            } else {
                h = ((rf - gf) / delta) + 4.0
            }
            h /= 6.0
            if h < 0 { h += 1.0 }
        }
        let s = maxC > 0.0001 ? delta / maxC : 0.0
        return (h, s, maxC)
    }

    public static func lerp(_ a: RGBColor, _ b: RGBColor, t: Double) -> RGBColor {
        let clamped = min(1.0, max(0.0, t))
        return RGBColor(
            r: Int(round(Double(a.r) + Double(b.r - a.r) * clamped)),
            g: Int(round(Double(a.g) + Double(b.g - a.g) * clamped)),
            b: Int(round(Double(a.b) + Double(b.b - a.b) * clamped))
        )
    }

    public func scaled(by factor: Double) -> RGBColor {
        let f = min(1.0, max(0.0, factor))
        if f <= 0.001 { return .black }
        return RGBColor(
            r: Int(round(Double(r) * f)),
            g: Int(round(Double(g) * f)),
            b: Int(round(Double(b) * f))
        )
    }

    public func applyingPerceptualGamma(_ enabled: Bool) -> RGBColor {
        guard enabled else { return self }
        func gamma(_ v: Int) -> Int {
            Int(round(pow(Double(v) / 255.0, 2.2) * 255.0))
        }
        return RGBColor(r: gamma(r), g: gamma(g), b: gamma(b))
    }

    public func applyingSaturation(_ sat: Double) -> RGBColor {
        guard abs(sat - 1.0) > 0.001 else { return self }
        let luma = 0.299 * Double(r) + 0.587 * Double(g) + 0.114 * Double(b)
        return RGBColor(
            r: Int(round(luma + (Double(r) - luma) * sat)),
            g: Int(round(luma + (Double(g) - luma) * sat)),
            b: Int(round(luma + (Double(b) - luma) * sat))
        )
    }
}

// MARK: - WiZ Device Topology

public enum WizDeviceType: String, Codable, CaseIterable, Identifiable {
    case strip10m = "10m RGBIC Strip"
    case strip2x5m = "2x5m RGBIC Strip"
    case bulb = "Colour Bulb"

    public var id: String { rawValue }
    public var isStrip: Bool { self != .bulb }
}

public enum StripLayoutMode: String, Codable, CaseIterable, Identifiable {
    case continuous = "Continuous (1→12)"
    case mirrored = "Mirrored (2x5m Split)"
    case reversed = "Reversed (12→1)"

    public var id: String { rawValue }
}

public enum BulbAudioRole: String, Codable, CaseIterable, Identifiable {
    case averageGradient = "Average Gradient"
    case bassAccent = "Bass / Kick Accent"
    case vocalGlow = "Mids / Vocal Glow"
    case highSparkle = "Highs Sparkle"
    case followZone1 = "Follow Zone 1"
    case followCenter = "Follow Center Zone"

    public var id: String { rawValue }
}

public struct WizDevice: Codable, Identifiable, Equatable {
    public var id: UUID
    public var name: String
    public var ip: String
    public var mac: String
    public var type: WizDeviceType
    public var isEnabled: Bool
    public var isOn: Bool
    public var isCustomOverride: Bool
    public var customZones: [RGBColor]
    public var disabledZones: [Int] // Zone indices (0..11) locked OFF (black) on this strip
    public var customBrightness: Double
    public var customKelvin: Double
    public var stripLayout: StripLayoutMode
    public var zoneWidths: [Int]
    public var bulbRole: BulbAudioRole
    public var firmwareVersion: String?
    public var moduleName: String?

    public init(
        id: UUID = UUID(),
        name: String,
        ip: String,
        mac: String,
        type: WizDeviceType = .strip10m,
        isEnabled: Bool = true,
        isOn: Bool = true,
        isCustomOverride: Bool = false,
        customZones: [RGBColor] = Array(repeating: RGBColor.cyan, count: 12),
        disabledZones: [Int] = [],
        customBrightness: Double = 1.0,
        customKelvin: Double = 3200,
        stripLayout: StripLayoutMode? = nil,
        zoneWidths: [Int] = Array(repeating: 1, count: 12),
        bulbRole: BulbAudioRole = .bassAccent,
        firmwareVersion: String? = nil,
        moduleName: String? = nil
    ) {
        self.id = id
        self.name = name
        self.ip = ip
        self.mac = mac
        self.type = type
        self.isEnabled = isEnabled
        self.isOn = isOn
        self.isCustomOverride = isCustomOverride
        self.customZones = customZones.count == 12 ? customZones : Array(repeating: RGBColor.cyan, count: 12)
        self.disabledZones = disabledZones.filter { $0 >= 0 && $0 < 12 }
        self.customBrightness = min(1.0, max(0.05, customBrightness))
        self.customKelvin = min(6500, max(2200, customKelvin))
        self.stripLayout = stripLayout ?? (type == .strip2x5m ? .mirrored : .continuous)
        self.zoneWidths = zoneWidths.count == 12 ? zoneWidths : Array(repeating: 1, count: 12)
        self.bulbRole = bulbRole
        self.firmwareVersion = firmwareVersion
        self.moduleName = moduleName
    }

    enum CodingKeys: String, CodingKey {
        case id, name, ip, mac, type, isEnabled, isOn, isCustomOverride
        case customZones, disabledZones, customBrightness, customKelvin
        case stripLayout, zoneWidths, bulbRole, firmwareVersion, moduleName
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decode(String.self, forKey: .name)
        ip = try c.decode(String.self, forKey: .ip)
        mac = try c.decode(String.self, forKey: .mac)
        let decodedType = try c.decodeIfPresent(WizDeviceType.self, forKey: .type) ?? .strip10m
        type = decodedType
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
        isOn = try c.decodeIfPresent(Bool.self, forKey: .isOn) ?? true
        isCustomOverride = try c.decodeIfPresent(Bool.self, forKey: .isCustomOverride) ?? false
        let cz = try c.decodeIfPresent([RGBColor].self, forKey: .customZones) ?? Array(repeating: RGBColor.cyan, count: 12)
        customZones = cz.count == 12 ? cz : Array(repeating: RGBColor.cyan, count: 12)
        let dz = try c.decodeIfPresent([Int].self, forKey: .disabledZones) ?? []
        disabledZones = dz.filter { $0 >= 0 && $0 < 12 }
        customBrightness = try c.decodeIfPresent(Double.self, forKey: .customBrightness) ?? 1.0
        customKelvin = try c.decodeIfPresent(Double.self, forKey: .customKelvin) ?? 3200
        stripLayout = try c.decodeIfPresent(StripLayoutMode.self, forKey: .stripLayout) ?? (decodedType == .strip2x5m ? .mirrored : .continuous)
        let zw = try c.decodeIfPresent([Int].self, forKey: .zoneWidths) ?? Array(repeating: 1, count: 12)
        zoneWidths = zw.count == 12 ? zw : Array(repeating: 1, count: 12)
        bulbRole = try c.decodeIfPresent(BulbAudioRole.self, forKey: .bulbRole) ?? .bassAccent
        firmwareVersion = try c.decodeIfPresent(String.self, forKey: .firmwareVersion)
        moduleName = try c.decodeIfPresent(String.self, forKey: .moduleName)
    }
}

public struct DiscoveredWizDevice: Identifiable, Equatable {
    public var id: String { mac }
    public let ip: String
    public let mac: String
    public let moduleName: String?
    public let firmwareVersion: String?

    public var guessedType: WizDeviceType {
        let mod = (moduleName ?? "").uppercased()
        if mod.contains("STRIP") || mod.contains("RGBIC") || mod.contains("ELM") || mod.contains("21") {
            return .strip10m
        }
        return .bulb
    }
}

// MARK: - Custom Gradient & Palettes

public struct GradientStop: Codable, Identifiable, Equatable {
    public var id: UUID
    public var position: Double
    public var color: RGBColor

    public init(id: UUID = UUID(), position: Double, color: RGBColor) {
        self.id = id
        self.position = min(1.0, max(0.0, position))
        self.color = color
    }
}

public enum GradientAnimationMode: String, Codable, CaseIterable, Identifiable {
    case staticGradient = "Static"
    case flow = "Flow"
    case wave = "Ping-Pong Wave"
    case pulse = "Breathing Pulse"

    public var id: String { rawValue }
}

public struct GradientConfig: Codable, Equatable {
    public var stops: [GradientStop]
    public var animationMode: GradientAnimationMode
    public var speed: Double
    public var reverseDirection: Bool

    public init(
        stops: [GradientStop] = GradientConfig.rainbowStops,
        animationMode: GradientAnimationMode = .flow,
        speed: Double = 0.45,
        reverseDirection: Bool = false
    ) {
        self.stops = stops
        self.animationMode = animationMode
        self.speed = speed
        self.reverseDirection = reverseDirection
    }

    public static var rainbowStops: [GradientStop] {
        [
            GradientStop(position: 0.00, color: RGBColor(r: 255, g: 0, b: 0)),
            GradientStop(position: 0.17, color: RGBColor(r: 255, g: 135, b: 0)),
            GradientStop(position: 0.33, color: RGBColor(r: 255, g: 240, b: 0)),
            GradientStop(position: 0.50, color: RGBColor(r: 0, g: 255, b: 60)),
            GradientStop(position: 0.67, color: RGBColor(r: 0, g: 210, b: 255)),
            GradientStop(position: 0.84, color: RGBColor(r: 120, g: 0, b: 255)),
            GradientStop(position: 1.00, color: RGBColor(r: 255, g: 0, b: 170))
        ]
    }

    public static var pastelRainbowStops: [GradientStop] {
        [
            GradientStop(position: 0.00, color: RGBColor(r: 255, g: 120, b: 175)),
            GradientStop(position: 0.20, color: RGBColor(r: 255, g: 185, b: 115)),
            GradientStop(position: 0.40, color: RGBColor(r: 255, g: 245, b: 130)),
            GradientStop(position: 0.60, color: RGBColor(r: 125, g: 255, b: 185)),
            GradientStop(position: 0.80, color: RGBColor(r: 120, g: 210, b: 255)),
            GradientStop(position: 1.00, color: RGBColor(r: 195, g: 140, b: 255))
        ]
    }

    public static var neonRainbowStops: [GradientStop] {
        [
            GradientStop(position: 0.00, color: RGBColor(r: 255, g: 0, b: 95)),
            GradientStop(position: 0.25, color: RGBColor(r: 255, g: 220, b: 0)),
            GradientStop(position: 0.50, color: RGBColor(r: 0, g: 255, b: 135)),
            GradientStop(position: 0.75, color: RGBColor(r: 0, g: 150, b: 255)),
            GradientStop(position: 1.00, color: RGBColor(r: 210, g: 0, b: 255))
        ]
    }

    public static var cyberpunkStops: [GradientStop] {
        [
            GradientStop(position: 0.0, color: RGBColor(r: 255, g: 0, b: 140)),
            GradientStop(position: 0.5, color: RGBColor(r: 90, g: 0, b: 255)),
            GradientStop(position: 1.0, color: RGBColor(r: 0, g: 240, b: 255))
        ]
    }

    public static var synthwaveStops: [GradientStop] {
        [
            GradientStop(position: 0.00, color: RGBColor(r: 255, g: 20, b: 147)),
            GradientStop(position: 0.35, color: RGBColor(r: 255, g: 115, b: 0)),
            GradientStop(position: 0.70, color: RGBColor(r: 110, g: 0, b: 220)),
            GradientStop(position: 1.00, color: RGBColor(r: 0, g: 230, b: 255))
        ]
    }

    public static var sunsetStops: [GradientStop] {
        [
            GradientStop(position: 0.0, color: RGBColor(r: 255, g: 30, b: 20)),
            GradientStop(position: 0.45, color: RGBColor(r: 255, g: 130, b: 0)),
            GradientStop(position: 1.0, color: RGBColor(r: 170, g: 0, b: 255))
        ]
    }

    public static var auroraStops: [GradientStop] {
        [
            GradientStop(position: 0.0, color: RGBColor(r: 0, g: 255, b: 130)),
            GradientStop(position: 0.5, color: RGBColor(r: 0, g: 160, b: 255)),
            GradientStop(position: 1.0, color: RGBColor(r: 130, g: 0, b: 255))
        ]
    }

    public static var lavaStops: [GradientStop] {
        [
            GradientStop(position: 0.0, color: RGBColor(r: 255, g: 0, b: 0)),
            GradientStop(position: 0.5, color: RGBColor(r: 255, g: 90, b: 0)),
            GradientStop(position: 1.0, color: RGBColor(r: 255, g: 210, b: 0))
        ]
    }

    public static var oceanStops: [GradientStop] {
        [
            GradientStop(position: 0.0, color: RGBColor(r: 0, g: 25, b: 160)),
            GradientStop(position: 0.5, color: RGBColor(r: 0, g: 165, b: 255)),
            GradientStop(position: 1.0, color: RGBColor(r: 0, g: 255, b: 200))
        ]
    }

    public static var cottonCandyStops: [GradientStop] {
        [
            GradientStop(position: 0.0, color: RGBColor(r: 255, g: 75, b: 185)),
            GradientStop(position: 0.5, color: RGBColor(r: 150, g: 130, b: 255)),
            GradientStop(position: 1.0, color: RGBColor(r: 70, g: 215, b: 255))
        ]
    }

    public static var toxicMatrixStops: [GradientStop] {
        [
            GradientStop(position: 0.0, color: RGBColor(r: 160, g: 255, b: 0)),
            GradientStop(position: 0.5, color: RGBColor(r: 0, g: 255, b: 70)),
            GradientStop(position: 1.0, color: RGBColor(r: 0, g: 170, b: 120))
        ]
    }

    public static var fireAndIceStops: [GradientStop] {
        [
            GradientStop(position: 0.00, color: RGBColor(r: 255, g: 20, b: 0)),
            GradientStop(position: 0.35, color: RGBColor(r: 255, g: 120, b: 0)),
            GradientStop(position: 0.65, color: RGBColor(r: 0, g: 220, b: 255)),
            GradientStop(position: 1.00, color: RGBColor(r: 10, g: 60, b: 255))
        ]
    }

    public static var goldenHourStops: [GradientStop] {
        [
            GradientStop(position: 0.0, color: RGBColor(r: 255, g: 110, b: 20)),
            GradientStop(position: 0.5, color: RGBColor(r: 255, g: 185, b: 55)),
            GradientStop(position: 1.0, color: RGBColor(r: 255, g: 145, b: 95))
        ]
    }

    public static var ultravioletStops: [GradientStop] {
        [
            GradientStop(position: 0.0, color: RGBColor(r: 75, g: 0, b: 255)),
            GradientStop(position: 0.5, color: RGBColor(r: 215, g: 0, b: 255)),
            GradientStop(position: 1.0, color: RGBColor(r: 0, g: 130, b: 255))
        ]
    }

    public static var strobePartyStops: [GradientStop] {
        [
            GradientStop(position: 0.00, color: RGBColor(r: 255, g: 0, b: 60)),
            GradientStop(position: 0.33, color: RGBColor(r: 255, g: 255, b: 255)),
            GradientStop(position: 0.66, color: RGBColor(r: 0, g: 225, b: 255)),
            GradientStop(position: 1.00, color: RGBColor(r: 255, g: 0, b: 220))
        ]
    }

    public static var cozyWarmStops: [GradientStop] {
        [
            GradientStop(position: 0.0, color: RGBColor(r: 255, g: 155, b: 60)),
            GradientStop(position: 0.5, color: RGBColor(r: 255, g: 180, b: 95)),
            GradientStop(position: 1.0, color: RGBColor(r: 255, g: 145, b: 50))
        ]
    }

    public static var namedPalettes: [(name: String, stops: [GradientStop])] {
        [
            ("Classic Rainbow", rainbowStops),
            ("Pastel Rainbow", pastelRainbowStops),
            ("Neon Rainbow", neonRainbowStops),
            ("Cyberpunk", cyberpunkStops),
            ("Synthwave", synthwaveStops),
            ("Sunset", sunsetStops),
            ("Aurora", auroraStops),
            ("Lava", lavaStops),
            ("Ocean Abyss", oceanStops),
            ("Cotton Candy", cottonCandyStops),
            ("Toxic Matrix", toxicMatrixStops),
            ("Fire & Ice", fireAndIceStops),
            ("Golden Hour", goldenHourStops),
            ("Ultraviolet", ultravioletStops),
            ("Strobe Party", strobePartyStops),
            ("Cozy Warm", cozyWarmStops)
        ]
    }
}

// MARK: - Audio Reactive Configuration

public enum AudioFrequencyTarget: String, Codable, CaseIterable, Identifiable {
    case subBass = "Sub-Bass (20–60Hz)"
    case bass = "Bass / Kick (60–250Hz)"
    case mids = "Mids / Vocals (250–2kHz)"
    case highs = "Highs / Hats (2–16kHz)"
    case fullSpectrum = "Full Spectrum"

    public var id: String { rawValue }
    public var shortName: String {
        switch self {
        case .subBass: return "SUB"
        case .bass: return "BASS"
        case .mids: return "MIDS"
        case .highs: return "HIGH"
        case .fullSpectrum: return "FULL"
        }
    }
}

public enum AudioTriggerMode: String, Codable, CaseIterable, Identifiable {
    case energy = "Continuous Energy"
    case beat = "Beat / Transient"
    case hybrid = "Energy + Beat Punch"

    public var id: String { rawValue }
}

public enum AudioOutputMapping: String, Codable, CaseIterable, Identifiable {
    case brightness = "Brightness"
    case gradientSpeed = "Gradient Speed"
    case colorShift = "Color Shift"
    case segmentLength = "Segment Fill"
    case allCombined = "All Dynamic"

    public var id: String { rawValue }
}

public enum AudioGradientEffect: String, Codable, CaseIterable, Identifiable {
    case audioFlow = "Audio Flow"
    case vuMeter = "VU Spectrum Bar"
    case frequencySplit = "Frequency Split"
    case beatStep = "Beat-Step Palette"
    case centerRipple = "Center-Out Ripple"
    case dualBand = "Dual-Band (Bass + Highs)"

    public var id: String { rawValue }
}

public enum VUSymmetry: String, Codable, CaseIterable, Identifiable {
    case leftToRight = "Left → Right"
    case centerOut = "Center Out"
    case edgesIn = "Edges In"

    public var id: String { rawValue }
}

public enum BroadcastExtensionMode: String, Codable, CaseIterable, Identifiable {
    case audioReactive = "Audio Reactive"
    case autoGradientOnSilence = "Audio + Gradient on Silence"
    case backgroundGradientOnly = "Background Gradient Only"

    public var id: String { rawValue }
}

public struct AudioReactiveConfig: Codable, Equatable {
    public var effect: AudioGradientEffect
    public var frequencyTarget: AudioFrequencyTarget
    public var triggerMode: AudioTriggerMode
    public var outputMapping: AudioOutputMapping
    public var vuSymmetry: VUSymmetry

    public var sensitivity: Double
    public var noiseFloor: Double
    public var attackSmoothing: Double
    public var decaySmoothing: Double
    public var minBrightness: Double
    public var maxBrightness: Double
    public var beatThreshold: Double
    public var autoGainControl: Bool
    public var fpsTarget: Int
    public var perceptualGamma: Bool
    public var saturationBoost: Double
    public var blackoutWhenSilent: Bool
    public var extensionMode: BroadcastExtensionMode

    public init(
        effect: AudioGradientEffect = .audioFlow,
        frequencyTarget: AudioFrequencyTarget = .bass,
        triggerMode: AudioTriggerMode = .hybrid,
        outputMapping: AudioOutputMapping = .allCombined,
        vuSymmetry: VUSymmetry = .centerOut,
        sensitivity: Double = 1.6,
        noiseFloor: Double = 0.04,
        attackSmoothing: Double = 0.25,
        decaySmoothing: Double = 0.65,
        minBrightness: Double = 0.0,
        maxBrightness: Double = 1.0,
        beatThreshold: Double = 1.45,
        autoGainControl: Bool = true,
        fpsTarget: Int = 20,
        perceptualGamma: Bool = true,
        saturationBoost: Double = 1.15,
        blackoutWhenSilent: Bool = true,
        extensionMode: BroadcastExtensionMode = .audioReactive
    ) {
        self.effect = effect
        self.frequencyTarget = frequencyTarget
        self.triggerMode = triggerMode
        self.outputMapping = outputMapping
        self.vuSymmetry = vuSymmetry
        self.sensitivity = sensitivity
        self.noiseFloor = noiseFloor
        self.attackSmoothing = attackSmoothing
        self.decaySmoothing = decaySmoothing
        self.minBrightness = minBrightness
        self.maxBrightness = maxBrightness
        self.beatThreshold = beatThreshold
        self.autoGainControl = autoGainControl
        self.fpsTarget = fpsTarget
        self.perceptualGamma = perceptualGamma
        self.saturationBoost = saturationBoost
        self.blackoutWhenSilent = blackoutWhenSilent
        self.extensionMode = extensionMode
    }

    enum CodingKeys: String, CodingKey {
        case effect, frequencyTarget, triggerMode, outputMapping, vuSymmetry
        case sensitivity, noiseFloor, attackSmoothing, decaySmoothing
        case minBrightness, maxBrightness, beatThreshold, autoGainControl
        case fpsTarget, perceptualGamma, saturationBoost
        case blackoutWhenSilent, extensionMode
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        effect = try c.decodeIfPresent(AudioGradientEffect.self, forKey: .effect) ?? .audioFlow
        frequencyTarget = try c.decodeIfPresent(AudioFrequencyTarget.self, forKey: .frequencyTarget) ?? .bass
        triggerMode = try c.decodeIfPresent(AudioTriggerMode.self, forKey: .triggerMode) ?? .hybrid
        outputMapping = try c.decodeIfPresent(AudioOutputMapping.self, forKey: .outputMapping) ?? .allCombined
        vuSymmetry = try c.decodeIfPresent(VUSymmetry.self, forKey: .vuSymmetry) ?? .centerOut
        sensitivity = try c.decodeIfPresent(Double.self, forKey: .sensitivity) ?? 1.6
        noiseFloor = try c.decodeIfPresent(Double.self, forKey: .noiseFloor) ?? 0.04
        attackSmoothing = try c.decodeIfPresent(Double.self, forKey: .attackSmoothing) ?? 0.25
        decaySmoothing = try c.decodeIfPresent(Double.self, forKey: .decaySmoothing) ?? 0.65
        minBrightness = try c.decodeIfPresent(Double.self, forKey: .minBrightness) ?? 0.0
        maxBrightness = try c.decodeIfPresent(Double.self, forKey: .maxBrightness) ?? 1.0
        beatThreshold = try c.decodeIfPresent(Double.self, forKey: .beatThreshold) ?? 1.45
        autoGainControl = try c.decodeIfPresent(Bool.self, forKey: .autoGainControl) ?? true
        fpsTarget = try c.decodeIfPresent(Int.self, forKey: .fpsTarget) ?? 20
        perceptualGamma = try c.decodeIfPresent(Bool.self, forKey: .perceptualGamma) ?? true
        saturationBoost = try c.decodeIfPresent(Double.self, forKey: .saturationBoost) ?? 1.15
        blackoutWhenSilent = try c.decodeIfPresent(Bool.self, forKey: .blackoutWhenSilent) ?? true
        extensionMode = try c.decodeIfPresent(BroadcastExtensionMode.self, forKey: .extensionMode) ?? .audioReactive
    }
}

// MARK: - Live Audio Telemetry & Shared Snapshot

public struct AudioTelemetry: Codable, Equatable {
    public var isBroadcasting: Bool
    public var subBass: Double
    public var bass: Double
    public var mids: Double
    public var highs: Double
    public var full: Double
    public var beatIntensity: Double
    public var fps: Double
    public var previewColors: [RGBColor]
    public var timestamp: TimeInterval

    public init(
        isBroadcasting: Bool = false,
        subBass: Double = 0,
        bass: Double = 0,
        mids: Double = 0,
        highs: Double = 0,
        full: Double = 0,
        beatIntensity: Double = 0,
        fps: Double = 0,
        previewColors: [RGBColor] = Array(repeating: .black, count: 12),
        timestamp: TimeInterval = Date().timeIntervalSince1970
    ) {
        self.isBroadcasting = isBroadcasting
        self.subBass = subBass
        self.bass = bass
        self.mids = mids
        self.highs = highs
        self.full = full
        self.beatIntensity = beatIntensity
        self.fps = fps
        self.previewColors = previewColors
        self.timestamp = timestamp
    }
}

public struct SyncStateSnapshot: Codable, Equatable {
    public var devices: [WizDevice]
    public var gradient: GradientConfig
    public var audioConfig: AudioReactiveConfig
    public var masterBrightness: Double
    public var globalDisabledZones: [Int]
    public var updatedAt: TimeInterval

    public init(
        devices: [WizDevice] = [],
        gradient: GradientConfig = GradientConfig(),
        audioConfig: AudioReactiveConfig = AudioReactiveConfig(),
        masterBrightness: Double = 1.0,
        globalDisabledZones: [Int] = [],
        updatedAt: TimeInterval = Date().timeIntervalSince1970
    ) {
        self.devices = devices
        self.gradient = gradient
        self.audioConfig = audioConfig
        self.masterBrightness = masterBrightness
        self.globalDisabledZones = globalDisabledZones.filter { $0 >= 0 && $0 < 12 }
        self.updatedAt = updatedAt
    }

    enum CodingKeys: String, CodingKey {
        case devices, gradient, audioConfig, masterBrightness, globalDisabledZones, updatedAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        devices = try c.decodeIfPresent([WizDevice].self, forKey: .devices) ?? []
        gradient = try c.decodeIfPresent(GradientConfig.self, forKey: .gradient) ?? GradientConfig()
        audioConfig = try c.decodeIfPresent(AudioReactiveConfig.self, forKey: .audioConfig) ?? AudioReactiveConfig()
        masterBrightness = try c.decodeIfPresent(Double.self, forKey: .masterBrightness) ?? 1.0
        let gdz = try c.decodeIfPresent([Int].self, forKey: .globalDisabledZones) ?? []
        globalDisabledZones = gdz.filter { $0 >= 0 && $0 < 12 }
        updatedAt = try c.decodeIfPresent(TimeInterval.self, forKey: .updatedAt) ?? Date().timeIntervalSince1970
    }
}

// MARK: - Saved Presets & Categories

public enum PresetCategory: String, Codable, CaseIterable, Identifiable {
    case rainbow = "Rainbow"
    case neon = "Neon & Cyber"
    case party = "Party & Audio"
    case chill = "Chill & Ambient"
    case custom = "Custom"

    public var id: String { rawValue }
}

public struct LightPreset: Codable, Identifiable, Equatable {
    public var id: UUID
    public var name: String
    public var category: PresetCategory
    public var zoneColors: [RGBColor]
    public var gradient: GradientConfig
    public var audioConfig: AudioReactiveConfig
    public var masterBrightness: Double

    public init(
        id: UUID = UUID(),
        name: String,
        category: PresetCategory = .custom,
        zoneColors: [RGBColor],
        gradient: GradientConfig,
        audioConfig: AudioReactiveConfig,
        masterBrightness: Double = 1.0
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.zoneColors = zoneColors
        self.gradient = gradient
        self.audioConfig = audioConfig
        self.masterBrightness = masterBrightness
    }

    enum CodingKeys: String, CodingKey {
        case id, name, category, zoneColors, gradient, audioConfig, masterBrightness
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decode(String.self, forKey: .name)
        category = try c.decodeIfPresent(PresetCategory.self, forKey: .category) ?? .custom
        zoneColors = try c.decode([RGBColor].self, forKey: .zoneColors)
        gradient = try c.decode(GradientConfig.self, forKey: .gradient)
        audioConfig = try c.decode(AudioReactiveConfig.self, forKey: .audioConfig)
        masterBrightness = try c.decodeIfPresent(Double.self, forKey: .masterBrightness) ?? 1.0
    }
}
