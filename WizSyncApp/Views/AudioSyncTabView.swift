import SwiftUI

struct AudioSyncTabView: View {
    @EnvironmentObject var vm: AppViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // ReplayKit Broadcast Launcher Card
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(vm.telemetry.isBroadcasting ? Color.red.opacity(0.25) : AppTheme.accent.opacity(0.2))
                                .frame(width: 60, height: 60)
                                .overlay(
                                    Circle().stroke(
                                        vm.telemetry.isBroadcasting ? Color.red : AppTheme.accent,
                                        lineWidth: 2
                                    )
                                )
                            BroadcastPickerView()
                                .frame(width: 54, height: 54)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(vm.telemetry.isBroadcasting ? "BACKGROUND STREAM ACTIVE" : "START IPHONE AUDIO / BG SYNC")
                                .font(.system(size: 13, weight: .black, design: .monospaced))
                                .foregroundColor(vm.telemetry.isBroadcasting ? .red : AppTheme.textPrimary)
                            Text("Tap broadcast icon → Start Broadcast. Runs when app is closed or locked.")
                                .font(.caption2)
                                .foregroundColor(AppTheme.textSecondary)
                        }
                        Spacer()
                    }

                    Divider().background(AppTheme.border)

                    HStack {
                        Text("Broadcast Mode")
                            .font(.caption.bold())
                            .foregroundColor(AppTheme.textSecondary)
                        Spacer()
                        Picker("Broadcast Mode", selection: $vm.audioConfig.extensionMode) {
                            ForEach(BroadcastExtensionMode.allCases) { m in
                                Text(m.rawValue).tag(m)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                }
                .padding(14)
                .background(AppTheme.card)
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(vm.telemetry.isBroadcasting ? Color.red.opacity(0.6) : AppTheme.border, lineWidth: 1))

                SpectrumMeterView(telemetry: vm.telemetry)

                // Audio-Driven Gradient Effects
                VStack(alignment: .leading, spacing: 12) {
                    Text("GRADIENT AUDIO EFFECT")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(AppTheme.textSecondary)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(AudioGradientEffect.allCases) { effect in
                            let selected = vm.audioConfig.effect == effect
                            Button {
                                vm.audioConfig.effect = effect
                            } label: {
                                Text(effect.rawValue)
                                    .font(.caption.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(selected ? AppTheme.accent.opacity(0.22) : Color.white.opacity(0.04))
                                    .foregroundColor(selected ? AppTheme.accent : AppTheme.textPrimary)
                                    .cornerRadius(8)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(selected ? AppTheme.accent : AppTheme.border, lineWidth: 1)
                                    )
                            }
                        }
                    }

                    if vm.audioConfig.effect == .vuMeter {
                        Picker("VU Symmetry", selection: $vm.audioConfig.vuSymmetry) {
                            ForEach(VUSymmetry.allCases) { sym in
                                Text(sym.rawValue).tag(sym)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                }
                .padding(14)
                .background(AppTheme.card)
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border, lineWidth: 1))

                // Reactivity Routing
                VStack(alignment: .leading, spacing: 12) {
                    Text("REACTIVITY ROUTING")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(AppTheme.textSecondary)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Frequency Target")
                            .font(.caption)
                            .foregroundColor(AppTheme.textSecondary)
                        Picker("Frequency Target", selection: $vm.audioConfig.frequencyTarget) {
                            ForEach(AudioFrequencyTarget.allCases) { target in
                                Text(target.shortName).tag(target)
                            }
                        }
                        .pickerStyle(.segmented)
                        Text(vm.audioConfig.frequencyTarget.rawValue)
                            .font(.caption2)
                            .foregroundColor(AppTheme.accent)
                    }

                    HStack {
                        Text("Trigger Mode")
                            .font(.caption)
                            .foregroundColor(AppTheme.textSecondary)
                        Spacer()
                        Picker("Trigger", selection: $vm.audioConfig.triggerMode) {
                            ForEach(AudioTriggerMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .pickerStyle(.menu)
                    }

                    HStack {
                        Text("Output Mapping")
                            .font(.caption)
                            .foregroundColor(AppTheme.textSecondary)
                        Spacer()
                        Picker("Output", selection: $vm.audioConfig.outputMapping) {
                            ForEach(AudioOutputMapping.allCases) { mapping in
                                Text(mapping.rawValue).tag(mapping)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                }
                .padding(14)
                .background(AppTheme.card)
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border, lineWidth: 1))

                // Feel, Blackout & Dynamics
                VStack(alignment: .leading, spacing: 12) {
                    Text("FEEL, SILENCE BLACKOUT & DYNAMICS")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(AppTheme.textSecondary)

                    Toggle(isOn: $vm.audioConfig.blackoutWhenSilent) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Turn Segments Completely Off in Silence")
                                .font(.caption.bold())
                            Text("Snaps quiet segments & unlit VU bars to pure black (0,0,0) instead of a dim glow.")
                                .font(.caption2)
                                .foregroundColor(AppTheme.textSecondary)
                        }
                    }
                    .tint(AppTheme.accent)

                    Toggle("Auto-Gain Control (AGC)", isOn: $vm.audioConfig.autoGainControl)
                        .font(.caption.bold())
                        .tint(AppTheme.accent)

                    controlSlider("Sensitivity (Gain)", value: $vm.audioConfig.sensitivity, range: 0.2...4.0, fmt: "%.2fx")
                    controlSlider("Noise Floor Gate", value: $vm.audioConfig.noiseFloor, range: 0.0...0.35, fmt: "%.2f")
                    controlSlider("Beat Threshold", value: $vm.audioConfig.beatThreshold, range: 1.15...2.4, fmt: "%.2fx")
                    controlSlider("Attack Smoothing", value: $vm.audioConfig.attackSmoothing, range: 0.0...0.85, fmt: "%.2f")
                    controlSlider("Decay Smoothing", value: $vm.audioConfig.decaySmoothing, range: 0.05...0.95, fmt: "%.2f")

                    if !vm.audioConfig.blackoutWhenSilent {
                        controlSlider("Min Brightness Floor", value: $vm.audioConfig.minBrightness, range: 0.0...0.6, fmt: "%.0f%%", scale: 100)
                    }

                    controlSlider("Max Brightness Cap", value: $vm.audioConfig.maxBrightness, range: 0.2...1.0, fmt: "%.0f%%", scale: 100)
                    controlSlider("Color Saturation Boost", value: $vm.audioConfig.saturationBoost, range: 0.5...1.6, fmt: "%.2fx")

                    HStack {
                        Text("UDP Packet Rate")
                            .font(.caption)
                        Spacer()
                        Stepper("\(vm.audioConfig.fpsTarget) FPS", value: $vm.audioConfig.fpsTarget, in: 10...30, step: 2)
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                    }
                }
                .padding(14)
                .background(AppTheme.card)
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border, lineWidth: 1))
            }
            .padding(14)
        }
        .background(AppTheme.bg)
    }

    private func controlSlider(
        _ title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        fmt: String,
        scale: Double = 1.0
    ) -> some View {
        VStack(spacing: 2) {
            HStack {
                Text(title)
                    .font(.caption)
                    .foregroundColor(AppTheme.textSecondary)
                Spacer()
                Text(String(format: fmt, value.wrappedValue * scale))
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
            }
            Slider(value: value, in: range)
                .tint(AppTheme.accent)
        }
    }
}
