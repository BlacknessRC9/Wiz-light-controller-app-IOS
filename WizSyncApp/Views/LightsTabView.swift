import SwiftUI

struct LightsTabView: View {
    @EnvironmentObject var vm: AppViewModel

    @State private var manualName = ""
    @State private var manualIP = ""
    @State private var manualMAC = ""
    @State private var manualType: WizDeviceType = .strip10m
    @State private var expandedWidthDeviceID: UUID?
    @State private var editingDevice: WizDevice?
    @State private var showSetupTools = false

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    quickControlSwitchboard
                    setupAndDiscoverySection

                    if !vm.devices.isEmpty {
                        stageConfigSection
                    }
                }
                .padding(14)
            }
            .background(AppTheme.bg)
            .navigationBarHidden(true)
        }
        .navigationViewStyle(.stack)
        .sheet(item: $editingDevice) { dev in
            DeviceCustomSheetView(deviceID: dev.id)
                .environmentObject(vm)
        }
    }

    private var quickControlSwitchboard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("LIGHTS CONTROL (TAP TO CUSTOMIZE)")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(AppTheme.textSecondary)
                Spacer()
                if !vm.devices.isEmpty {
                    Text("\(vm.devices.filter { $0.isOn }.count)/\(vm.devices.count) ON")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(.green)
                }
            }

            if vm.devices.isEmpty {
                VStack(spacing: 10) {
                    Text("No lights added yet. Scan your local Wi-Fi below to add your 10m Strip, 2x5m Strip, and Colour Bulb.")
                        .font(.caption)
                        .foregroundColor(AppTheme.textSecondary)
                        .multilineTextAlignment(.center)
                    Button {
                        showSetupTools = true
                        vm.scanNetwork()
                    } label: {
                        Label("Scan Wi-Fi Now", systemImage: "wifi")
                            .font(.caption.bold())
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.accent)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            } else {
                ForEach(vm.devices) { dev in
                    lightSwitchCard(dev)
                }
            }
        }
        .padding(14)
        .background(AppTheme.card)
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border, lineWidth: 1))
    }

    private func lightSwitchCard(_ dev: WizDevice) -> some View {
        let rawZones = dev.isCustomOverride ? dev.customZones : vm.livePreviewColors
        let effectiveLocked = dev.isCustomOverride ? Set(dev.disabledZones) : Set(dev.disabledZones).union(vm.globalDisabledZones)
        let previewZones = GradientEngine.applyDisabledMask(rawZones, disabledIndices: Array(effectiveLocked))
        let bulbPreviewCol = previewZones.first ?? .cyan

        return VStack(spacing: 10) {
            HStack(spacing: 12) {
                Button {
                    editingDevice = dev
                } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10)
                                .fill(dev.isOn ? bulbPreviewCol.swiftUIColor.opacity(0.22) : Color.white.opacity(0.05))
                                .frame(width: 44, height: 44)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(dev.isOn ? bulbPreviewCol.swiftUIColor.opacity(0.7) : AppTheme.border, lineWidth: 1.5)
                                )
                            Image(systemName: dev.type.isStrip ? "light.strip.2" : "lightbulb.fill")
                                .font(.title3)
                                .foregroundColor(dev.isOn ? bulbPreviewCol.swiftUIColor : AppTheme.textSecondary)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(dev.name)
                                    .font(.subheadline.bold())
                                    .foregroundColor(AppTheme.textPrimary)
                                if dev.isCustomOverride {
                                    Text("CUSTOM")
                                        .font(.system(size: 8, weight: .black, design: .monospaced))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(Color.orange.opacity(0.22))
                                        .foregroundColor(.orange)
                                        .cornerRadius(4)
                                } else {
                                    Text("GROUP SYNC")
                                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(AppTheme.accent.opacity(0.18))
                                        .foregroundColor(AppTheme.accent)
                                        .cornerRadius(4)
                                }
                            }
                            Text("\(dev.type.rawValue) • Tap to customize")
                                .font(.caption2)
                                .foregroundColor(AppTheme.textSecondary)
                        }
                        Spacer()
                    }
                }
                .buttonStyle(.plain)

                Button {
                    vm.setDevicePower(deviceID: dev.id, on: !dev.isOn)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "power")
                            .font(.caption.bold())
                        Text(dev.isOn ? "ON" : "OFF")
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(dev.isOn ? Color.green.opacity(0.22) : Color.red.opacity(0.2))
                    .foregroundColor(dev.isOn ? .green : .red)
                    .cornerRadius(8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(dev.isOn ? Color.green.opacity(0.5) : Color.red.opacity(0.4), lineWidth: 1)
                    )
                }
            }

            if dev.type.isStrip {
                Button {
                    editingDevice = dev
                } label: {
                    StripSegmentBarView(
                        colors: dev.isOn ? previewZones : Array(repeating: .black, count: 12),
                        selectedZones: [],
                        lockedOffZones: effectiveLocked,
                        interactive: false,
                        gammaPreview: false
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(Color.white.opacity(0.04))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(dev.isCustomOverride ? Color.orange.opacity(0.45) : AppTheme.border, lineWidth: 1)
        )
    }

    private var setupAndDiscoverySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                withAnimation { showSetupTools.toggle() }
            } label: {
                HStack {
                    Label("ADD / DISCOVER WIZ LIGHTS", systemImage: "plus.circle.fill")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(AppTheme.accent)
                    Spacer()
                    Image(systemName: (showSetupTools || vm.devices.isEmpty) ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundColor(AppTheme.textSecondary)
                }
            }

            if showSetupTools || vm.devices.isEmpty {
                Divider().background(AppTheme.border)

                HStack {
                    Text("Local Wi-Fi Scanner")
                        .font(.caption.bold())
                    Spacer()
                    Button {
                        vm.scanNetwork()
                    } label: {
                        HStack(spacing: 6) {
                            if vm.isScanning {
                                ProgressView().scaleEffect(0.75)
                            } else {
                                Image(systemName: "wifi")
                            }
                            Text(vm.isScanning ? "Scanning..." : "Scan Wi-Fi")
                        }
                        .font(.caption.bold())
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.accent)
                    .disabled(vm.isScanning)
                }

                Text("In WiZ V2 app: Settings → Security → Allow Local Communication → Allow all controls.")
                    .font(.caption2)
                    .foregroundColor(AppTheme.textSecondary)

                if !vm.discoveredDevices.isEmpty {
                    ForEach(vm.discoveredDevices) { found in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(found.ip)
                                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                                Text("MAC: \(found.mac) • \(found.moduleName ?? "WiZ") • FW \(found.firmwareVersion ?? "?")")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(AppTheme.textSecondary)
                            }
                            Spacer()
                            Menu("Add As") {
                                ForEach(WizDeviceType.allCases) { dtype in
                                    Button(dtype.rawValue) {
                                        vm.addDevice(
                                            name: dtype.rawValue,
                                            ip: found.ip,
                                            mac: found.mac,
                                            type: dtype,
                                            firmware: found.firmwareVersion,
                                            module: found.moduleName
                                        )
                                    }
                                }
                            }
                            .font(.caption.bold())
                        }
                        .padding(8)
                        .background(Color.white.opacity(0.04))
                        .cornerRadius(8)
                    }
                }

                Divider().background(AppTheme.border)

                Text("MANUAL ADD")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(AppTheme.textSecondary)

                HStack(spacing: 8) {
                    TextField("Name (e.g. Desk 10m)", text: $manualName)
                        .textFieldStyle(.roundedBorder)
                    Picker("Type", selection: $manualType) {
                        ForEach(WizDeviceType.allCases) { t in
                            Text(t.rawValue).tag(t)
                        }
                    }
                    .pickerStyle(.menu)
                }

                HStack(spacing: 8) {
                    TextField("IP (e.g. 192.168.1.42)", text: $manualIP)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                    TextField("MAC (12 hex chars)", text: $manualMAC)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .textFieldStyle(.roundedBorder)
                }

                Button {
                    vm.addDevice(name: manualName, ip: manualIP, mac: manualMAC, type: manualType)
                    manualName = ""
                    manualIP = ""
                    manualMAC = ""
                } label: {
                    Text("Add Light")
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)
                .disabled(manualIP.isEmpty || manualMAC.isEmpty)
            }
        }
        .padding(14)
        .background(AppTheme.card)
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border, lineWidth: 1))
    }

    private var stageConfigSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("STAGE TOPOLOGY & DIAGNOSTICS")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(AppTheme.textSecondary)

            ForEach($vm.devices) { $dev in
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(dev.name)
                            .font(.subheadline.bold())
                        Spacer()
                        Toggle("Enabled", isOn: $dev.isEnabled)
                            .labelsHidden()
                            .tint(AppTheme.accent)
                    }

                    if dev.type.isStrip {
                        HStack {
                            Text("Layout")
                                .font(.caption)
                                .foregroundColor(AppTheme.textSecondary)
                            Spacer()
                            Picker("Layout", selection: $dev.stripLayout) {
                                ForEach(StripLayoutMode.allCases) { mode in
                                    Text(mode.rawValue).tag(mode)
                                }
                            }
                            .pickerStyle(.menu)
                        }

                        Button {
                            expandedWidthDeviceID = expandedWidthDeviceID == dev.id ? nil : dev.id
                        } label: {
                            HStack {
                                Text("Zone Width Weights (12 Zones)")
                                    .font(.caption.bold())
                                Spacer()
                                Image(systemName: expandedWidthDeviceID == dev.id ? "chevron.up" : "chevron.down")
                            }
                            .foregroundColor(AppTheme.accent)
                        }

                        if expandedWidthDeviceID == dev.id {
                            VStack(spacing: 6) {
                                ForEach(0..<12, id: \.self) { z in
                                    HStack {
                                        Text(String(format: "Z%02d", z + 1))
                                            .font(.system(size: 10, design: .monospaced))
                                            .frame(width: 28, alignment: .leading)
                                        Slider(
                                            value: Binding(
                                                get: { Double(z < dev.zoneWidths.count ? dev.zoneWidths[z] : 1) },
                                                set: {
                                                    if z < dev.zoneWidths.count {
                                                        dev.zoneWidths[z] = Int($0)
                                                    }
                                                }
                                            ),
                                            in: 1...20,
                                            step: 1
                                        )
                                        Text("\(z < dev.zoneWidths.count ? dev.zoneWidths[z] : 1)")
                                            .font(.system(size: 10, design: .monospaced))
                                            .frame(width: 22, alignment: .trailing)
                                    }
                                }
                                Button("Reset Equal Widths") {
                                    dev.zoneWidths = Array(repeating: 1, count: 12)
                                }
                                .font(.caption2.bold())
                            }
                            .padding(8)
                            .background(Color.white.opacity(0.03))
                            .cornerRadius(8)
                        }
                    } else {
                        HStack {
                            Text("Bulb Audio Role")
                                .font(.caption)
                                .foregroundColor(AppTheme.textSecondary)
                            Spacer()
                            Picker("Role", selection: $dev.bulbRole) {
                                ForEach(BulbAudioRole.allCases) { role in
                                    Text(role.rawValue).tag(role)
                                }
                            }
                            .pickerStyle(.menu)
                        }
                    }

                    HStack(spacing: 10) {
                        Button("Probe Config") {
                            vm.probeDevice(dev, method: "getSystemConfig")
                        }
                        .font(.caption2.bold())
                        .buttonStyle(.bordered)

                        Button("Probe Pilot") {
                            vm.probeDevice(dev, method: "getPilot")
                        }
                        .font(.caption2.bold())
                        .buttonStyle(.bordered)

                        Spacer()

                        Button(role: .destructive) {
                            vm.removeDevice(dev)
                        } label: {
                            Image(systemName: "trash")
                                .font(.caption)
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding(12)
                .background(Color.white.opacity(0.04))
                .cornerRadius(10)
            }

            Text(vm.probeOutput)
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(.green)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(Color.black.opacity(0.5))
                .cornerRadius(8)
        }
        .padding(14)
        .background(AppTheme.card)
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppTheme.border, lineWidth: 1))
    }
}
