import Foundation

enum BuiltInPresets {
    static func all() -> [LightPreset] {
        [
            LightPreset(
                name: "Classic Rainbow Flow",
                category: .rainbow,
                zoneColors: GradientEngine.sample12Zones(stops: GradientConfig.rainbowStops),
                gradient: GradientConfig(stops: GradientConfig.rainbowStops, animationMode: .flow, speed: 0.45),
                audioConfig: AudioReactiveConfig(effect: .audioFlow, frequencyTarget: .bass, triggerMode: .hybrid, outputMapping: .allCombined),
                masterBrightness: 1.0
            ),
            LightPreset(
                name: "Rainbow Audio VU",
                category: .rainbow,
                zoneColors: GradientEngine.sample12Zones(stops: GradientConfig.rainbowStops),
                gradient: GradientConfig(stops: GradientConfig.rainbowStops, animationMode: .staticGradient, speed: 0.35),
                audioConfig: AudioReactiveConfig(effect: .vuMeter, frequencyTarget: .fullSpectrum, triggerMode: .energy, outputMapping: .segmentLength, vuSymmetry: .centerOut),
                masterBrightness: 1.0
            ),
            LightPreset(
                name: "Pastel Rainbow Dream",
                category: .rainbow,
                zoneColors: GradientEngine.sample12Zones(stops: GradientConfig.pastelRainbowStops),
                gradient: GradientConfig(stops: GradientConfig.pastelRainbowStops, animationMode: .wave, speed: 0.25),
                audioConfig: AudioReactiveConfig(effect: .audioFlow, frequencyTarget: .mids, triggerMode: .energy, outputMapping: .brightness, decaySmoothing: 0.8),
                masterBrightness: 0.9
            ),
            LightPreset(
                name: "Neon Rainbow Ripple",
                category: .rainbow,
                zoneColors: GradientEngine.sample12Zones(stops: GradientConfig.neonRainbowStops),
                gradient: GradientConfig(stops: GradientConfig.neonRainbowStops, animationMode: .flow, speed: 0.6),
                audioConfig: AudioReactiveConfig(effect: .centerRipple, frequencyTarget: .bass, triggerMode: .beat, outputMapping: .allCombined),
                masterBrightness: 1.0
            ),
            LightPreset(
                name: "Acid Rainbow Dual-Band",
                category: .rainbow,
                zoneColors: GradientEngine.sample12Zones(stops: GradientConfig.neonRainbowStops),
                gradient: GradientConfig(stops: GradientConfig.neonRainbowStops, animationMode: .flow, speed: 0.7),
                audioConfig: AudioReactiveConfig(effect: .dualBand, frequencyTarget: .fullSpectrum, triggerMode: .hybrid, outputMapping: .allCombined, saturationBoost: 1.3),
                masterBrightness: 1.0
            ),
            LightPreset(
                name: "Cyberpunk Bass Flow",
                category: .neon,
                zoneColors: GradientEngine.sample12Zones(stops: GradientConfig.cyberpunkStops),
                gradient: GradientConfig(stops: GradientConfig.cyberpunkStops, animationMode: .flow, speed: 0.5),
                audioConfig: AudioReactiveConfig(effect: .audioFlow, frequencyTarget: .bass, triggerMode: .hybrid, outputMapping: .allCombined),
                masterBrightness: 1.0
            ),
            LightPreset(
                name: "Synthwave Outrun",
                category: .neon,
                zoneColors: GradientEngine.sample12Zones(stops: GradientConfig.synthwaveStops),
                gradient: GradientConfig(stops: GradientConfig.synthwaveStops, animationMode: .flow, speed: 0.4),
                audioConfig: AudioReactiveConfig(effect: .audioFlow, frequencyTarget: .subBass, triggerMode: .hybrid, outputMapping: .allCombined),
                masterBrightness: 1.0
            ),
            LightPreset(
                name: "Toxic Matrix",
                category: .neon,
                zoneColors: GradientEngine.sample12Zones(stops: GradientConfig.toxicMatrixStops),
                gradient: GradientConfig(stops: GradientConfig.toxicMatrixStops, animationMode: .flow, speed: 0.65),
                audioConfig: AudioReactiveConfig(effect: .dualBand, frequencyTarget: .highs, triggerMode: .hybrid, outputMapping: .gradientSpeed),
                masterBrightness: 0.95
            ),
            LightPreset(
                name: "Ultraviolet Club",
                category: .neon,
                zoneColors: GradientEngine.sample12Zones(stops: GradientConfig.ultravioletStops),
                gradient: GradientConfig(stops: GradientConfig.ultravioletStops, animationMode: .pulse, speed: 0.45),
                audioConfig: AudioReactiveConfig(effect: .beatStep, frequencyTarget: .bass, triggerMode: .beat, outputMapping: .brightness),
                masterBrightness: 1.0
            ),
            LightPreset(
                name: "Sunset Center VU",
                category: .party,
                zoneColors: GradientEngine.sample12Zones(stops: GradientConfig.sunsetStops),
                gradient: GradientConfig(stops: GradientConfig.sunsetStops, animationMode: .wave, speed: 0.35),
                audioConfig: AudioReactiveConfig(effect: .vuMeter, frequencyTarget: .fullSpectrum, triggerMode: .energy, outputMapping: .segmentLength, vuSymmetry: .centerOut),
                masterBrightness: 1.0
            ),
            LightPreset(
                name: "Lava Frequency Split",
                category: .party,
                zoneColors: GradientEngine.sample12Zones(stops: GradientConfig.lavaStops),
                gradient: GradientConfig(stops: GradientConfig.lavaStops, animationMode: .staticGradient, speed: 0.3),
                audioConfig: AudioReactiveConfig(effect: .frequencySplit, frequencyTarget: .fullSpectrum, triggerMode: .energy, outputMapping: .brightness),
                masterBrightness: 0.95
            ),
            LightPreset(
                name: "Fire & Ice Clash",
                category: .party,
                zoneColors: GradientEngine.sample12Zones(stops: GradientConfig.fireAndIceStops),
                gradient: GradientConfig(stops: GradientConfig.fireAndIceStops, animationMode: .wave, speed: 0.55),
                audioConfig: AudioReactiveConfig(effect: .vuMeter, frequencyTarget: .bass, triggerMode: .hybrid, outputMapping: .segmentLength, vuSymmetry: .edgesIn),
                masterBrightness: 1.0
            ),
            LightPreset(
                name: "Strobe Party Drops",
                category: .party,
                zoneColors: GradientEngine.sample12Zones(stops: GradientConfig.strobePartyStops),
                gradient: GradientConfig(stops: GradientConfig.strobePartyStops, animationMode: .flow, speed: 1.1),
                audioConfig: AudioReactiveConfig(effect: .beatStep, frequencyTarget: .bass, triggerMode: .beat, outputMapping: .allCombined, attackSmoothing: 0.05, decaySmoothing: 0.35),
                masterBrightness: 1.0
            ),
            LightPreset(
                name: "Aurora Ripple Beats",
                category: .chill,
                zoneColors: GradientEngine.sample12Zones(stops: GradientConfig.auroraStops),
                gradient: GradientConfig(stops: GradientConfig.auroraStops, animationMode: .flow, speed: 0.3),
                audioConfig: AudioReactiveConfig(effect: .centerRipple, frequencyTarget: .bass, triggerMode: .beat, outputMapping: .allCombined, decaySmoothing: 0.78),
                masterBrightness: 0.9
            ),
            LightPreset(
                name: "Ocean Abyss",
                category: .chill,
                zoneColors: GradientEngine.sample12Zones(stops: GradientConfig.oceanStops),
                gradient: GradientConfig(stops: GradientConfig.oceanStops, animationMode: .wave, speed: 0.2),
                audioConfig: AudioReactiveConfig(effect: .audioFlow, frequencyTarget: .mids, triggerMode: .energy, outputMapping: .brightness, decaySmoothing: 0.85),
                masterBrightness: 0.85
            ),
            LightPreset(
                name: "Cotton Candy Cloud",
                category: .chill,
                zoneColors: GradientEngine.sample12Zones(stops: GradientConfig.cottonCandyStops),
                gradient: GradientConfig(stops: GradientConfig.cottonCandyStops, animationMode: .pulse, speed: 0.22),
                audioConfig: AudioReactiveConfig(effect: .audioFlow, frequencyTarget: .mids, triggerMode: .energy, outputMapping: .colorShift, decaySmoothing: 0.82),
                masterBrightness: 0.85
            ),
            LightPreset(
                name: "Golden Hour Lounge",
                category: .chill,
                zoneColors: GradientEngine.sample12Zones(stops: GradientConfig.goldenHourStops),
                gradient: GradientConfig(stops: GradientConfig.goldenHourStops, animationMode: .wave, speed: 0.18),
                audioConfig: AudioReactiveConfig(effect: .audioFlow, frequencyTarget: .fullSpectrum, triggerMode: .energy, outputMapping: .brightness, decaySmoothing: 0.88, minBrightness: 0.35, blackoutWhenSilent: false),
                masterBrightness: 0.8
            ),
            LightPreset(
                name: "Cozy Warm Ambient",
                category: .chill,
                zoneColors: GradientEngine.sample12Zones(stops: GradientConfig.cozyWarmStops),
                gradient: GradientConfig(stops: GradientConfig.cozyWarmStops, animationMode: .staticGradient, speed: 0.12),
                audioConfig: AudioReactiveConfig(effect: .audioFlow, frequencyTarget: .fullSpectrum, triggerMode: .energy, outputMapping: .brightness, decaySmoothing: 0.9, minBrightness: 0.45, blackoutWhenSilent: false),
                masterBrightness: 0.75
            )
        ]
    }
}
