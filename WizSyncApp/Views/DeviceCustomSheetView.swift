import SwiftUI

struct DeviceCustomSheetView: View {
    @EnvironmentObject var vm: AppViewModel
    @Environment(\.dismiss) private var dismiss

    let deviceID: UUID

    @State private var selectedZones: Set<Int> = Set(0..<12)
    @State private var pickerColor: RGBColor = .cyan
    @State private var hexInput: String = "#00DCFF"
    @State private var kelvinTemp: Double = 3200
    @State private var brightness: Double = 1.0
    @State private var lastLiveSend = Date.distantPast

    private var device: WizDevice? {
        vm.devices.first(where: { $0.id == deviceID })
    }

    private let quickSwatches: [(String, RGBColor)] = [
        ("Off", .black),
        ("Red", .red),
        ("Orange", .orange),
        ("Yellow", .yellow),
        ("Green", .green),
        ("Cyan", .cyan),
        ("Blue", .blue),
        ("Purple", .purple),
        ("Pink", .magenta),
        ("White", .white)
    ]

    var body: some View {
        NavigationView {
            ScrollView {
                if let dev = device {
                    VStack(spacing: 16) {
                        powerAndSyncCard(dev)
                        brightnessCard(dev)

                        if dev.type.isStrip {
                            stripSectionsCard(dev)
                            quickGradientsCard(dev)
                        }

                        colorPickerCard(dev)
                        kelvinWhiteCard(dev)
                    }
                    .padding(14)
                } else {
                    Text("Light not found.")
                        .foregroundColor(AppTheme.textSecondary)
                        .padding()
                }
            }
            .background(AppTheme.bg.ignoresSafeArea())
            .navigationTitle(device?.name ?? "Customize Light")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(.subheadline.bold())
                }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            if let dev = device {
                brightness = dev.customBrightness
                kelvinTemp = dev.customKelvin
                if let first = dev.customZones.first(where: { !$0.isOff }) {
                    pickerColor = first
                    hexInput = first.hexString
                }
            }
        }
    }

    private func powerAndSyncCard(_ dev: WizDevice) -> some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(dev.type.rawValue.uppercased())
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(AppTheme.textSecondary)
                    Text("\(dev.ip) • \(dev.mac)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(AppTheme.textPrimary)
                }
                Spacer()
                Button {
                    vm.setDevicePower(deviceID: dev.id, on: !dev.isOn)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "power")
                        Text(dev.isOn ? "ON" : "OFF")
                    }
                    .font(.system(size: 12, weight: .black, design: .monospaced))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(dev.isOn ? Color.green.opacity(0.22) : Color.red.opacity(0.22))
                    .foregroundColor(dev.isOn ? .green : .red)
                    .cornerRadius(10)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(dev.isOn ? Color.green.opacity(0.5) : Color.red.opacity(0.5), lineWidth: 1)
                    )
                }
            }

            Divider().background(AppTheme.border)

            Toggle(isOn: Binding(
                get: { dev.isCustomOverride },
                set: { vm.setDeviceCustomOverride(deviceID: dev.id, enabled: $0) }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Hold Custom Look (Independent)")
                        .font(.caption.bold())
                    Text(dev.isCustomOverride
                         ? "Locked to custom colors — ignores Audio Sync & All-Lights updates."
                         : "Following Group & Audio Sync. Editing colors below will auto-enable Hold Custom.")
                        .font(.caption2)
                        .foregroundColor(AppTheme.textSecondary)
                }
            }
            .tint(.orange)
        }
        .padding(14)
        .background(AppTheme.card)
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border, lineWidth: 1))
    }

    private func brightnessCard(_ dev: WizDevice) -> some View {
        VStack(spacing: 8) {
            HStack {
                Label("Light Brightness", systemImage: "sun.max.fill")
                    .font(.caption.bold())
                Spacer()
                Text("\(Int(brightness * 100))%")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
            }
            Slider(value: $brightness, in: 0.05...1.0)
                .tint(AppTheme.accent)
                .onChange(of: brightness) { newVal in
                    throttledAction {
                        vm.applyCustomZones(to: dev.id, zones: dev.customZones, brightness: newVal)
                    }
                }
        }
        .padding(14)
        .background(AppTheme.card)
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border, lineWidth: 1))
    }

    private func stripSectionsCard(_ dev: WizDevice) -> some View {
        let lockedSet = Set(dev.disabledZones)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("TAP LED SECTIONS (\(selectedZones.count)/12)")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(AppTheme.textSecondary)
                Spacer()
                if !lockedSet.isEmpty {
                    Text("\(lockedSet.count) LOCKED OFF")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundColor(.red)
                }
            }

            StripSegmentBarView(
                colors: dev.customZones,
                selectedZones: selectedZones,
                lockedOffZones: lockedSet,
                interactive: true,
                gammaPreview: false,
                onTapZone: { idx in
                    if selectedZones.contains(idx) {
                        selectedZones.remove(idx)
                    } else {
                        selectedZones.insert(idx)
                    }
                }
            )

            HStack(spacing: 8) {
                Button(selectedZones.count == 12 ? "None" : "All") {
                    selectedZones = selectedZones.count == 12 ? [] : Set(0..<12)
                }
                Button("Invert") {
                    selectedZones = Set(0..<12).subtracting(selectedZones)
                }
                Button("Even") {
                    selectedZones = Set((0..<12).filter { $0 % 2 == 0 })
                }
                Button("Odd") {
                    selectedZones = Set((0..<12).filter { $0 % 2 == 1 })
                }
            }
            .font(.caption.bold())
            .buttonStyle(.bordered)

            // Turn Off Selected / Lock Off Across Audio & Gradients
            HStack(spacing: 8) {
                Button {
                    let targets = selectedZones.isEmpty ? Set(0..<12) : selectedZones
                    vm.applyCustomColor(to: dev.id, color: .black, selectedZones: targets, brightness: brightness)
                } label: {
                    Label("Turn Off Selected", systemImage: "lightbulb.slash")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.red)

                Button {
                    let targets = selectedZones.isEmpty ? Set(0..<12) : selectedZones
                    var updated = lockedSet
                    if targets.isSubset(of: updated) {
                        updated.subtract(targets)
                    } else {
                        updated.formUnion(targets)
                    }
                    vm.setDeviceDisabledZones(deviceID: dev.id, zones: updated)
                } label: {
                    Label(
                        (selectedZones.isEmpty ? Set(0..<12) : selectedZones).isSubset(of: lockedSet)
                            ? "Unlock Selected"
                            : "Lock Off (Audio/Anim)",
                        systemImage: "lock.slash"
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
    }

    private func quickGradientsCard(_ dev: WizDevice) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ONE-TAP RAINBOW & GRADIENT PALETTES")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(AppTheme.textSecondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(GradientConfig.namedPalettes, id: \.name) { item in
                        Button {
                            vm.applyPalette(stops: item.stops, to: dev.id)
                        } label: {
                            VStack(spacing: 4) {
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(
                                        LinearGradient(
                                            gradient: Gradient(stops: item.stops.map {
                                                Gradient.Stop(color: $0.color.swiftUIColor, location: $0.position)
                                            }),
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(width: 86, height: 26)
                                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(AppTheme.border, lineWidth: 1))
                                Text(item.name)
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(AppTheme.textPrimary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(AppTheme.card)
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border, lineWidth: 1))
    }

    private func colorPickerCard(_ dev: WizDevice) -> some View {
        VStack(spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(quickSwatches, id: \.0) { name, swatch in
                        Button {
                            pickerColor = swatch
                            hexInput = swatch.hexString
                            vm.applyCustomColor(to: dev.id, color: swatch, selectedZones: selectedZones, brightness: brightness)
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(swatch.isOff ? Color.black : swatch.swiftUIColor)
                                    .frame(width: 30, height: 30)
                                    .overlay(
                                        Circle().stroke(swatch.isOff ? Color.red : Color.white.opacity(0.6), lineWidth: 1.5)
                                    )
                                if swatch.isOff {
                                    Text("OFF")
                                        .font(.system(size: 7, weight: .black, design: .monospaced))
                                        .foregroundColor(.red)
                                }
                            }
                        }
                    }
                }
            }

            HStack(spacing: 16) {
                ColorWheelView(
                    selectedColor: $pickerColor,
                    onDragChanged: {
                        hexInput = pickerColor.hexString
                        throttledAction {
                            vm.applyCustomColor(to: dev.id, color: pickerColor, selectedZones: selectedZones, brightness: brightness)
                        }
                    },
                    onDragEnded: {
                        hexInput = pickerColor.hexString
                        vm.applyCustomColor(to: dev.id, color: pickerColor, selectedZones: selectedZones, brightness: brightness)
                    }
                )
                .frame(width: 155, height: 155)

                VStack(spacing: 8) {
                    HStack {
                        Text("HEX")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(AppTheme.textSecondary)
                        TextField("#00DCFF", text: $hexInput)
                            .font(.system(size: 12, design: .monospaced))
                            .textFieldStyle(.roundedBorder)
                            .onSubmit {
                                if let c = RGBColor.fromHex(hexInput) {
                                    pickerColor = c
                                    vm.applyCustomColor(to: dev.id, color: c, selectedZones: selectedZones, brightness: brightness)
                                }
                            }
                    }

                    rgbSlider("R", value: Binding(
                        get: { Double(pickerColor.r) },
                        set: { pickerColor.r = Int($0); hexInput = pickerColor.hexString; throttledColor(dev) }
                    ), tint: .red)
                    rgbSlider("G", value: Binding(
                        get: { Double(pickerColor.g) },
                        set: { pickerColor.g = Int($0); hexInput = pickerColor.hexString; throttledColor(dev) }
                    ), tint: .green)
                    rgbSlider("B", value: Binding(
                        get: { Double(pickerColor.b) },
                        set: { pickerColor.b = Int($0); hexInput = pickerColor.hexString; throttledColor(dev) }
                    ), tint: .blue)
                }
            }

            Button {
                vm.applyCustomColor(to: dev.id, color: pickerColor, selectedZones: selectedZones, brightness: brightness)
            } label: {
                Text(dev.type.isStrip ? "Apply to Selected Sections" : "Apply Color to Bulb")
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
    }

    private func kelvinWhiteCard(_ dev: WizDevice) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("WARM / COOL WHITE (KELVIN)")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(AppTheme.textSecondary)
                Spacer()
                Text("\(Int(kelvinTemp))K")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
            }

            Slider(value: $kelvinTemp, in: 2200...6500, step: 100)
                .tint(.orange)

            Button {
                vm.applyCustomKelvin(to: dev.id, kelvin: kelvinTemp, brightness: brightness)
            } label: {
                Text("Apply White to This Light")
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

    private func rgbSlider(_ label: String, value: Binding<Double>, tint: Color) -> some View {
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

    private func throttledColor(_ dev: WizDevice) {
        throttledAction {
            vm.applyCustomColor(to: dev.id, color: pickerColor, selectedZones: selectedZones, brightness: brightness)
        }
    }

    private func throttledAction(_ block: () -> Void) {
        let now = Date()
        guard now.timeIntervalSince(lastLiveSend) > 0.06 else { return }
        lastLiveSend = now
        block()
    }
}
