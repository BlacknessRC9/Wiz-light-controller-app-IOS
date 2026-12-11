import SwiftUI

struct ColorSegmentsTabView: View {
    @EnvironmentObject var vm: AppViewModel

    @State private var mode = 0
    @State private var activeGradientStopID: UUID?
    @State private var hexInput = "#00DCFF"
    @State private var lastLiveSend = Date.distantPast

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if !vm.devices.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("EDITING TARGET")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(AppTheme.textSecondary)
                            Spacer()
                            if let dev = vm.activeTargetDevice {
                                Button(dev.isCustomOverride ? "Rejoin Group Sync" : "Hold Custom") {
                                    vm.setDeviceCustomOverride(deviceID: dev.id, enabled: !dev.isCustomOverride)
                                }
                                .font(.caption2.bold())
                                .foregroundColor(.orange)
                            }
                        }
                        LightTargetPickerBar(selectedDeviceID: $vm.activeTargetDeviceID)
                    }
                }

                Picker("Editor Mode", selection: $mode) {
                    Text("LED Segments").tag(0)
                    Text("Custom Gradient").tag(1)
                }
                .pickerStyle(.segmented)

                VStack(spacing: 10) {
                    HStack {
                        Label(
                            vm.activeTargetDevice != nil ? "\(vm.activeTargetDevice!.name) Brightness" : "Master Brightness",
                            systemImage: "sun.max.fill"
                        )
                        .font(.caption.bold())
                        Spacer()
                        Text("\(Int(activeBrightnessBinding.wrappedValue * 100))%")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                    }
                    Slider(value: activeBrightnessBinding, in: 0.05...1.0)
                        .tint(AppTheme.accent)

                    Toggle("Perceptual Gamma (2.2 Accurate LED Color)", isOn: $vm.perceptualGamma)
                        .font(.caption)
                        .tint(AppTheme.accent)
                }
                .padding(14)
                .background(AppTheme.card)
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border, lineWidth: 1))

                if mode == 0 {
                    individualSegmentsEditor
                } else {
                    customGradientBuilder
                }
            }
            .padding(14)
        }
        .background(AppTheme.bg)
        .onAppear {
            hexInput = vm.pickerColor.hexString
            if activeGradientStopID == nil {
                activeGradientStopID = vm.gradient.stops.first?.id
            }
        }
    }

    private var activeBrightnessBinding: Binding<Double> {
        Binding(
            get: {
                if let dev = vm.activeTargetDevice {
                    return dev.customBrightness
                }
                return vm.masterBrightness
            },
            set: { newVal in
                if let dev = vm.activeTargetDevice {
                    throttledAction {
                        vm.applyCustomZones(to: dev.id, zones: dev.customZones, brightness: newVal)
                    }
                } else {
                    vm.masterBrightness = newVal
                    if !vm.telemetry.isBroadcasting && !vm.isGradientAnimating {
                        throttledAction { vm.sendManualZoneColors() }
                    }
                }
            }
        )
    }

    private var individualSegmentsEditor: some View {
        let lockedSet = vm.activeDisabledZonesSet()
        let targets = vm.selectedZones.isEmpty ? Set(0..<12) : vm.selectedZones

        return VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("TAP SECTIONS TO SELECT (\(vm.selectedZones.count)/12)")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(AppTheme.textSecondary)
                    Spacer()
                    if !lockedSet.isEmpty {
                        Button("Enable All (\(lockedSet.count) Off)") {
                            vm.clearAllLockedOffZones()
                        }
                        .font(.caption2.bold())
                        .foregroundColor(.orange)
                    }
                }

                StripSegmentBarView(
                    colors: vm.displayedEditorZones(),
                    selectedZones: vm.selectedZones,
                    lockedOffZones: lockedSet,
                    interactive: true,
                    gammaPreview: false,
                    onTapZone: { idx in
                        vm.toggleZone(idx)
                    }
                )

                HStack(spacing: 8) {
                    Button(vm.selectedZones.count == 12 ? "None" : "All") { vm.selectAllZones() }
                    Button("Invert") { vm.invertZoneSelection() }
                    Button("Even") { vm.selectAlternatingZones(even: true) }
                    Button("Odd") { vm.selectAlternatingZones(even: false) }
                }
                .font(.caption.bold())
                .buttonStyle(.bordered)

                // Individual Section Turn-Off & Lock-Off Controls
                HStack(spacing: 8) {
                    Button {
                        vm.turnOffSelectedZones()
                    } label: {
                        Label("Turn Off Selected", systemImage: "lightbulb.slash")
                            .font(.caption.bold())
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)

                    Button {
                        vm.toggleLockOffSelectedZones()
                    } label: {
                        Label(
                            targets.isSubset(of: lockedSet) ? "Unlock Selected" : "Keep Off (Audio/Anim)",
                            systemImage: targets.isSubset(of: lockedSet) ? "lock.open" : "lock.slash"
                        )
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(.orange)
                }
            }
            .padding(14)
            .background(AppTheme.card)
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border, lineWidth: 1))

            VStack(spacing: 14) {
                HStack(spacing: 16) {
                    ColorWheelView(
                        selectedColor: $vm.pickerColor,
                        onDragChanged: {
                            hexInput = vm.pickerColor.hexString
                            throttledAction { vm.applyPickerColorToSelectedZones(live: true) }
                        },
                        onDragEnded: {
                            hexInput = vm.pickerColor.hexString
                            vm.applyPickerColorToSelectedZones(live: false)
                        }
                    )
                    .frame(width: 165, height: 165)

                    VStack(spacing: 10) {
                        HStack {
                            Text("HEX")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(AppTheme.textSecondary)
                            TextField("#00DCFF", text: $hexInput)
                                .font(.system(size: 12, design: .monospaced))
                                .textFieldStyle(.roundedBorder)
                                .onSubmit {
                                    if let c = RGBColor.fromHex(hexInput) {
                                        vm.pickerColor = c
                                        vm.applyPickerColorToSelectedZones()
                                    }
                                }
                        }

                        rgbSlider(label: "R", value: Binding(
                            get: { Double(vm.pickerColor.r) },
                            set: { vm.pickerColor.r = Int($0); hexInput = vm.pickerColor.hexString; throttledAction { vm.applyPickerColorToSelectedZones(live: true) } }
                        ), tint: .red)

                        rgbSlider(label: "G", value: Binding(
                            get: { Double(vm.pickerColor.g) },
                            set: { vm.pickerColor.g = Int($0); hexInput = vm.pickerColor.hexString; throttledAction { vm.applyPickerColorToSelectedZones(live: true) } }
                        ), tint: .green)

                        rgbSlider(label: "B", value: Binding(
                            get: { Double(vm.pickerColor.b) },
                            set: { vm.pickerColor.b = Int($0); hexInput = vm.pickerColor.hexString; throttledAction { vm.applyPickerColorToSelectedZones(live: true) } }
                        ), tint: .blue)
                    }
                }

                Button {
                    vm.applyPickerColorToSelectedZones()
                } label: {
                    Text(vm.activeTargetDevice != nil ? "Apply to \(vm.activeTargetDevice!.name)" : "Apply Color to Selected Sections")
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)
            }
            .padding(14)
            .background(AppTheme.card)
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border, lineWidth: 1))

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("WARM / COOL WHITE (KELVIN)")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(AppTheme.textSecondary)
                    Spacer()
                    Text("\(Int(vm.kelvinTemp))K")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                }

                Slider(value: $vm.kelvinTemp, in: 2200...6500, step: 100)
                    .tint(.orange)

                Button {
                    vm.applyKelvinWhite()
                } label: {
                    Text("Apply White Temperature")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            .padding(14)
            .background(AppTheme.card)
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border, lineWidth: 1))
        }
    }

    private var customGradientBuilder: some View {
        VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                Text("DRAG STOPS TO DESIGN CUSTOM GRADIENT")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(AppTheme.textSecondary)

                GradientEditorView(gradient: $vm.gradient, activeStopID: $activeGradientStopID)

                if let activeID = activeGradientStopID,
                   vm.gradient.stops.contains(where: { $0.id == activeID }) {
                    Divider().background(AppTheme.border)
                    Text("SELECTED STOP COLOR")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(AppTheme.textSecondary)

                    let stopColorBinding = Binding<RGBColor>(
                        get: {
                            vm.gradient.stops.first(where: { $0.id == activeID })?.color ?? .cyan
                        },
                        set: { newCol in
                            if let idx = vm.gradient.stops.firstIndex(where: { $0.id == activeID }) {
                                vm.gradient.stops[idx].color = newCol
                            }
                        }
                    )

                    HStack(spacing: 16) {
                        ColorWheelView(
                            selectedColor: stopColorBinding,
                            onDragChanged: {
                                if !vm.isGradientAnimating && !vm.telemetry.isBroadcasting {
                                    throttledAction { vm.applyGradientStaticToZones() }
                                }
                            },
                            onDragEnded: {
                                if !vm.isGradientAnimating && !vm.telemetry.isBroadcasting {
                                    vm.applyGradientStaticToZones()
                                }
                            }
                        )
                        .frame(width: 145, height: 145)

                        VStack(spacing: 8) {
                            rgbSlider(label: "R", value: Binding(
                                get: { Double(stopColorBinding.wrappedValue.r) },
                                set: {
                                    var c = stopColorBinding.wrappedValue
                                    c.r = Int($0)
                                    stopColorBinding.wrappedValue = c
                                }
                            ), tint: .red)
                            rgbSlider(label: "G", value: Binding(
                                get: { Double(stopColorBinding.wrappedValue.g) },
                                set: {
                                    var c = stopColorBinding.wrappedValue
                                    c.g = Int($0)
                                    stopColorBinding.wrappedValue = c
                                }
                            ), tint: .green)
                            rgbSlider(label: "B", value: Binding(
                                get: { Double(stopColorBinding.wrappedValue.b) },
                                set: {
                                    var c = stopColorBinding.wrappedValue
                                    c.b = Int($0)
                                    stopColorBinding.wrappedValue = c
                                }
                            ), tint: .blue)
                        }
                    }
                }
            }
            .padding(14)
            .background(AppTheme.card)
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border, lineWidth: 1))

            // Gradient Motion + Background Keep-Alive Card
            VStack(alignment: .leading, spacing: 12) {
                Text("GRADIENT MOTION & BACKGROUND RUN")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(AppTheme.textSecondary)

                Picker("Animation", selection: $vm.gradient.animationMode) {
                    ForEach(GradientAnimationMode.allCases) { m in
                        Text(m.rawValue).tag(m)
                    }
                }
                .pickerStyle(.segmented)

                HStack {
                    Text("Speed")
                        .font(.caption)
                    Slider(value: $vm.gradient.speed, in: 0.05...2.2)
                        .tint(AppTheme.accent)
                    Text(String(format: "%.2fx", vm.gradient.speed))
                        .font(.system(size: 11, design: .monospaced))
                        .frame(width: 44, alignment: .trailing)
                }

                Toggle("Reverse Direction", isOn: $vm.gradient.reverseDirection)
                    .font(.caption)
                    .tint(AppTheme.accent)

                Toggle(isOn: $vm.keepAliveInBackground) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Keep Gradient Running When App Closed")
                            .font(.caption.bold())
                        Text("Uses a silent audio session (mixes with Spotify/YouTube) so gradients keep animating in the background & when locked.")
                            .font(.caption2)
                            .foregroundColor(AppTheme.textSecondary)
                    }
                }
                .tint(AppTheme.accent)

                HStack(spacing: 10) {
                    Button {
                        vm.applyGradientStaticToZones()
                    } label: {
                        Text(vm.activeTargetDevice != nil ? "Apply to Light" : "Apply Static")
                            .font(.caption.bold())
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        vm.toggleGradientAnimation()
                    } label: {
                        Label(
                            vm.isGradientAnimating ? "Stop Motion" : "Run Gradient",
                            systemImage: vm.isGradientAnimating ? "stop.fill" : "play.fill"
                        )
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(vm.isGradientAnimating ? .red : AppTheme.accent)
                }
            }
            .padding(14)
            .background(AppTheme.card)
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border, lineWidth: 1))
        }
    }

    private func rgbSlider(label: String, value: Binding<Double>, tint: Color) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .frame(width: 14)
            Slider(value: value, in: 0...255, step: 1)
                .tint(tint)
            Text("\(Int(value.wrappedValue))")
                .font(.system(size: 10, design: .monospaced))
                .frame(width: 26, alignment: .trailing)
        }
    }

    private func throttledAction(_ block: () -> Void) {
        let now = Date()
        guard now.timeIntervalSince(lastLiveSend) > 0.06 else { return }
        lastLiveSend = now
        block()
    }
}
