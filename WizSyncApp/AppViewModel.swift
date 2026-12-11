import Foundation
import SwiftUI
import Combine

final class AppViewModel: ObservableObject {
    @Published var devices: [WizDevice] = [] { didSet { persistAndSync() } }
    @Published var discoveredDevices: [DiscoveredWizDevice] = []
    @Published var isScanning = false
    @Published var probeOutput: String = "Tap Probe to inspect a device's firmware & pilot state."

    @Published var activeTargetDeviceID: UUID? = nil

    @Published var zoneColors: [RGBColor] = GradientEngine.sample12Zones(stops: GradientConfig.rainbowStops)
    @Published var selectedZones: Set<Int> = Set(0..<12)
    @Published var globalDisabledZones: Set<Int> = [] { didSet { persistAndSync() } }
    @Published var pickerColor: RGBColor = RGBColor(r: 0, g: 220, b: 255)
    @Published var kelvinTemp: Double = 3200
    @Published var masterBrightness: Double = 1.0 { didSet { persistAndSync() } }
    @Published var perceptualGamma: Bool = false { didSet { persistAndSync() } }

    @Published var gradient: GradientConfig = GradientConfig() { didSet { persistAndSync() } }
    @Published var isGradientAnimating = false
    @Published var keepAliveInBackground = true {
        didSet {
            updateBackgroundKeepAlive()
            UserDefaults.standard.set(keepAliveInBackground, forKey: "wiz_keep_alive_bg")
        }
    }

    @Published var audioConfig: AudioReactiveConfig = AudioReactiveConfig() { didSet { persistAndSync() } }
    @Published var telemetry: AudioTelemetry = AudioTelemetry()
    @Published var livePreviewColors: [RGBColor] = GradientEngine.sample12Zones(stops: GradientConfig.rainbowStops)

    @Published var presets: [LightPreset] = [] { didSet { savePresets() } }
    @Published var statusMessage: String = "READY // UDP 38899"

    let backgroundKeepAlive = BackgroundKeepAliveManager()

    private let udpClient = WizUDPClient()
    private let gradientEngine = GradientEngine()
    private let telemetryListener = LoopbackUDPListener(
        port: SharedBridge.telemetryPort,
        label: "com.wizsync.app.telemetry"
    )
    private var animationTimer: Timer?
    private var heartbeatTimer: Timer?
    private var lastAnimTick: TimeInterval = Date().timeIntervalSince1970
    private var isBootstrapping = true

    init() {
        if UserDefaults.standard.object(forKey: "wiz_keep_alive_bg") != nil {
            keepAliveInBackground = UserDefaults.standard.bool(forKey: "wiz_keep_alive_bg")
        }
        loadSavedState()
        loadPresets()
        isBootstrapping = false
        persistAndSync()
        startTelemetryReceiver()
        startHeartbeat()
    }

    deinit {
        animationTimer?.invalidate()
        heartbeatTimer?.invalidate()
        telemetryListener.stop()
        backgroundKeepAlive.stop()
    }

    var activeTargetDevice: WizDevice? {
        guard let id = activeTargetDeviceID else { return nil }
        return devices.first(where: { $0.id == id })
    }

    private func updateBackgroundKeepAlive() {
        if isGradientAnimating && keepAliveInBackground {
            backgroundKeepAlive.start()
        } else {
            backgroundKeepAlive.stop()
        }
    }

    private func loadSavedState() {
        if let snap = SharedBridge.shared.loadSnapshot() {
            devices = snap.devices
            gradient = snap.gradient
            audioConfig = snap.audioConfig
            masterBrightness = snap.masterBrightness
            perceptualGamma = snap.audioConfig.perceptualGamma
            globalDisabledZones = Set(snap.globalDisabledZones)
        }
        if let savedZonesData = UserDefaults.standard.data(forKey: "wiz_manual_zones"),
           let savedZones = try? JSONDecoder().decode([RGBColor].self, from: savedZonesData),
           savedZones.count == 12 {
            zoneColors = savedZones
            livePreviewColors = GradientEngine.applyDisabledMask(savedZones, disabledIndices: Array(globalDisabledZones))
        }
    }

    private func persistAndSync() {
        guard !isBootstrapping else { return }
        var syncedAudio = audioConfig
        syncedAudio.perceptualGamma = perceptualGamma

        let snapshot = SyncStateSnapshot(
            devices: devices,
            gradient: gradient,
            audioConfig: syncedAudio,
            masterBrightness: masterBrightness,
            globalDisabledZones: Array(globalDisabledZones).sorted(),
            updatedAt: Date().timeIntervalSince1970
        )
        SharedBridge.shared.saveSnapshot(snapshot, pushOverLoopback: true)
    }

    private func saveManualZones() {
        if let data = try? JSONEncoder().encode(zoneColors) {
            UserDefaults.standard.set(data, forKey: "wiz_manual_zones")
        }
    }

    private func startTelemetryReceiver() {
        telemetryListener.start { [weak self] data in
            guard let self = self,
                  let t = try? JSONDecoder().decode(AudioTelemetry.self, from: data) else {
                return
            }
            DispatchQueue.main.async {
                self.telemetry = t
                if t.isBroadcasting && t.previewColors.count == 12 {
                    self.livePreviewColors = t.previewColors
                    if self.isGradientAnimating {
                        self.stopGradientAnimation()
                    }
                }
            }
        }
    }

    private func startHeartbeat() {
        heartbeatTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            let now = Date().timeIntervalSince1970
            if let diskTel = SharedBridge.shared.loadTelemetry(),
               diskTel.timestamp > self.telemetry.timestamp {
                self.telemetry = diskTel
            }
            if self.telemetry.isBroadcasting && (now - self.telemetry.timestamp > 2.5) {
                self.telemetry.isBroadcasting = false
            }
            if self.telemetry.isBroadcasting {
                self.persistAndSync()
            }
        }
    }

    // MARK: - Device Management & Discovery

    func scanNetwork() {
        guard !isScanning else { return }
        isScanning = true
        discoveredDevices = []
        statusMessage = "SCANNING LOCAL WI-FI..."

        WizUDPClient.discoverDevices(timeout: 3.2) { [weak self] found in
            guard let self = self else { return }
            if !self.discoveredDevices.contains(where: { $0.mac == found.mac }) {
                self.discoveredDevices.append(found)
                self.statusMessage = "FOUND \(found.ip) (\(found.mac))"
            }
        } completion: { [weak self] in
            guard let self = self else { return }
            self.isScanning = false
            self.statusMessage = self.discoveredDevices.isEmpty
                ? "NO WIZ LIGHTS FOUND — CHECK LOCAL COMM SETTING"
                : "SCAN COMPLETE // \(self.discoveredDevices.count) FOUND"
        }
    }

    func addDevice(
        name: String,
        ip: String,
        mac: String,
        type: WizDeviceType,
        firmware: String? = nil,
        module: String? = nil
    ) {
        let cleanIP = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanMAC = mac.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: ":", with: "")
        guard !cleanIP.isEmpty, !cleanMAC.isEmpty else { return }

        if let idx = devices.firstIndex(where: { $0.mac == cleanMAC }) {
            devices[idx].ip = cleanIP
            devices[idx].name = name.isEmpty ? devices[idx].name : name
            devices[idx].type = type
            statusMessage = "UPDATED // \(devices[idx].name)"
            return
        }

        let finalName = name.isEmpty ? type.rawValue : name
        let dev = WizDevice(
            name: finalName,
            ip: cleanIP,
            mac: cleanMAC,
            type: type,
            firmwareVersion: firmware,
            moduleName: module
        )
        devices.append(dev)
        statusMessage = "ADDED // \(finalName) (\(cleanIP))"
    }

    func removeDevice(_ device: WizDevice) {
        if activeTargetDeviceID == device.id {
            activeTargetDeviceID = nil
        }
        devices.removeAll { $0.id == device.id }
        statusMessage = "REMOVED // \(device.name)"
    }

    func probeDevice(_ device: WizDevice, method: String = "getSystemConfig") {
        let payload = "{\"method\":\"\(method)\",\"params\":{}}"
        probeOutput = "Sending \(method) to \(device.ip)..."
        WizUDPClient.sendProbe(ip: device.ip, payload: payload) { [weak self] reply in
            self?.probeOutput = reply
        }
    }

    // MARK: - Power & Per-Light Controls

    func setAllPower(on: Bool) {
        if !on { stopGradientAnimation() }
        for i in devices.indices where devices[i].isEnabled {
            devices[i].isOn = on
        }
        udpClient.sendPower(devices: devices, on: on)
        statusMessage = on ? "POWER ON // ALL LIGHTS" : "POWER OFF // ALL LIGHTS"
    }

    func setDevicePower(deviceID: UUID, on: Bool) {
        guard let idx = devices.firstIndex(where: { $0.id == deviceID }) else { return }
        devices[idx].isOn = on
        udpClient.sendPower(device: devices[idx], on: on)
        statusMessage = "\(devices[idx].name.uppercased()) // \(on ? "ON" : "OFF")"
    }

    func setDeviceCustomOverride(deviceID: UUID, enabled: Bool) {
        guard let idx = devices.firstIndex(where: { $0.id == deviceID }) else { return }
        devices[idx].isCustomOverride = enabled
        if enabled {
            devices[idx].isOn = true
            udpClient.sendCustomToDevice(devices[idx], zones: devices[idx].customZones, perceptualGamma: perceptualGamma)
            statusMessage = "\(devices[idx].name.uppercased()) // CUSTOM HOLD"
        } else {
            if !telemetry.isBroadcasting && !isGradientAnimating {
                sendManualZoneColors()
            }
            statusMessage = "\(devices[idx].name.uppercased()) // GROUP SYNC"
        }
    }

    func setDeviceDisabledZones(deviceID: UUID, zones: Set<Int>) {
        guard let idx = devices.firstIndex(where: { $0.id == deviceID }) else { return }
        devices[idx].disabledZones = Array(zones).filter { $0 >= 0 && $0 < 12 }.sorted()
        if devices[idx].isCustomOverride {
            udpClient.sendCustomToDevice(devices[idx], zones: devices[idx].customZones, perceptualGamma: perceptualGamma)
        } else if !telemetry.isBroadcasting && !isGradientAnimating {
            sendManualZoneColors()
        }
        statusMessage = "\(devices[idx].name.uppercased()) // \(zones.count) ZONE(S) LOCKED OFF"
    }

    func applyCustomZones(to deviceID: UUID, zones: [RGBColor], brightness: Double? = nil) {
        guard let idx = devices.firstIndex(where: { $0.id == deviceID }) else { return }
        devices[idx].isOn = true
        devices[idx].isCustomOverride = true
        devices[idx].customZones = zones.count == 12 ? zones : Array(repeating: zones.first ?? .cyan, count: 12)
        if let b = brightness {
            devices[idx].customBrightness = min(1.0, max(0.05, b))
        }
        udpClient.sendCustomToDevice(devices[idx], zones: devices[idx].customZones, perceptualGamma: perceptualGamma)
        statusMessage = "CUSTOM APPLIED // \(devices[idx].name.uppercased())"
    }

    func applyCustomColor(to deviceID: UUID, color: RGBColor, selectedZones targetSet: Set<Int>? = nil, brightness: Double? = nil) {
        guard let idx = devices.firstIndex(where: { $0.id == deviceID }) else { return }
        var updated = devices[idx].customZones
        let targets = (devices[idx].type.isStrip ? (targetSet ?? Set(0..<12)) : Set(0..<12))
        let safeTargets = targets.isEmpty ? Set(0..<12) : targets
        for z in safeTargets where z >= 0 && z < 12 {
            updated[z] = color
        }
        applyCustomZones(to: deviceID, zones: updated, brightness: brightness)
    }

    func applyCustomKelvin(to deviceID: UUID, kelvin: Double, brightness: Double? = nil) {
        guard let idx = devices.firstIndex(where: { $0.id == deviceID }) else { return }
        let k = min(6500, max(2200, kelvin))
        devices[idx].isOn = true
        devices[idx].isCustomOverride = true
        devices[idx].customKelvin = k
        if let b = brightness {
            devices[idx].customBrightness = min(1.0, max(0.05, b))
        }
        let previewCol = RGBColor.fromKelvin(k)
        devices[idx].customZones = Array(repeating: previewCol, count: 12)
        udpClient.sendKelvin(
            device: devices[idx],
            kelvin: Int(k),
            dimming: max(10, Int(devices[idx].customBrightness * 100))
        )
        statusMessage = "\(devices[idx].name.uppercased()) // \(Int(k))K WHITE"
    }

    func applyPalette(stops: [GradientStop], to deviceID: UUID) {
        let sampled = GradientEngine.sample12Zones(stops: stops)
        applyCustomZones(to: deviceID, zones: sampled)
    }

    // MARK: - Individual Segment Selection & Turn-Off Controls

    func toggleZone(_ index: Int) {
        if selectedZones.contains(index) {
            selectedZones.remove(index)
        } else {
            selectedZones.insert(index)
        }
    }

    func selectAllZones() {
        selectedZones = selectedZones.count == 12 ? [] : Set(0..<12)
    }

    func invertZoneSelection() {
        selectedZones = Set(0..<12).subtracting(selectedZones)
    }

    func selectAlternatingZones(even: Bool) {
        selectedZones = Set((0..<12).filter { even ? ($0 % 2 == 0) : ($0 % 2 == 1) })
    }

    func activeDisabledZonesSet() -> Set<Int> {
        if let dev = activeTargetDevice {
            return Set(dev.disabledZones)
        }
        return globalDisabledZones
    }

    /// Turns off (sets to pure black [0,0,0]) the currently selected LED segments.
    func turnOffSelectedZones() {
        let targets = selectedZones.isEmpty ? Set(0..<12) : selectedZones
        if let targetID = activeTargetDeviceID {
            applyCustomColor(to: targetID, color: .black, selectedZones: targets)
            return
        }

        if isGradientAnimating { stopGradientAnimation() }
        for idx in targets where idx >= 0 && idx < 12 {
            zoneColors[idx] = .black
        }
        saveManualZones()
        sendManualZoneColors()
        statusMessage = "TURNED OFF \(targets.count) SELECTED SECTION(S)"
    }

    /// Locks or unlocks the selected LED segments OFF across all gradients & audio sync!
    func toggleLockOffSelectedZones() {
        let targets = selectedZones.isEmpty ? Set(0..<12) : selectedZones
        if let dev = activeTargetDevice {
            var current = Set(dev.disabledZones)
            if targets.isSubset(of: current) {
                current.subtract(targets)
            } else {
                current.formUnion(targets)
            }
            setDeviceDisabledZones(deviceID: dev.id, zones: current)
            return
        }

        if targets.isSubset(of: globalDisabledZones) {
            globalDisabledZones.subtract(targets)
            statusMessage = "UNLOCKED \(targets.count) SECTION(S)"
        } else {
            globalDisabledZones.formUnion(targets)
            statusMessage = "LOCKED OFF \(targets.count) SECTION(S) (GRADIENT & AUDIO)"
        }

        if !telemetry.isBroadcasting && !isGradientAnimating {
            sendManualZoneColors()
        }
    }

    func clearAllLockedOffZones() {
        if let dev = activeTargetDevice {
            setDeviceDisabledZones(deviceID: dev.id, zones: [])
            return
        }
        globalDisabledZones = []
        if !telemetry.isBroadcasting && !isGradientAnimating {
            sendManualZoneColors()
        }
        statusMessage = "ALL SECTIONS ENABLED"
    }

    func displayedEditorZones() -> [RGBColor] {
        let base: [RGBColor]
        let disabled: [Int]
        if let dev = activeTargetDevice {
            base = dev.isCustomOverride ? dev.customZones : zoneColors
            disabled = dev.disabledZones
        } else {
            base = zoneColors
            disabled = Array(globalDisabledZones)
        }
        return GradientEngine.applyDisabledMask(base, disabledIndices: disabled)
    }

    func applyPickerColorToSelectedZones(live: Bool = false) {
        let targets = selectedZones.isEmpty ? Set(0..<12) : selectedZones
        // Re-enable any locked-off zones the user is explicitly painting with color
        if let dev = activeTargetDevice {
            let remaining = Set(dev.disabledZones).subtracting(targets)
            if remaining.count != dev.disabledZones.count {
                setDeviceDisabledZones(deviceID: dev.id, zones: remaining)
            }
            applyCustomColor(to: dev.id, color: pickerColor, selectedZones: targets)
            return
        }

        if !globalDisabledZones.isDisjoint(with: targets) {
            globalDisabledZones.subtract(targets)
        }

        if isGradientAnimating { stopGradientAnimation() }
        for idx in targets where idx >= 0 && idx < 12 {
            zoneColors[idx] = pickerColor
        }
        saveManualZones()
        sendManualZoneColors()
        if !live {
            statusMessage = "APPLIED \(pickerColor.hexString) TO \(targets.count) ZONE(S)"
        }
    }

    func applyKelvinWhite() {
        if let targetID = activeTargetDeviceID {
            applyCustomKelvin(to: targetID, kelvin: kelvinTemp)
            return
        }

        if isGradientAnimating { stopGradientAnimation() }
        let previewCol = RGBColor.fromKelvin(kelvinTemp)
        let targets = selectedZones.isEmpty ? Set(0..<12) : selectedZones
        for idx in targets where idx >= 0 && idx < 12 {
            zoneColors[idx] = previewCol
        }
        livePreviewColors = GradientEngine.applyDisabledMask(
            zoneColors.map { $0.scaled(by: masterBrightness) },
            disabledIndices: Array(globalDisabledZones)
        )
        saveManualZones()

        if targets.count == 12 && globalDisabledZones.isEmpty {
            udpClient.sendKelvin(
                devices: devices,
                kelvin: Int(kelvinTemp),
                dimming: max(10, Int(masterBrightness * 100))
            )
        } else {
            sendManualZoneColors()
        }
        statusMessage = "WHITE // \(Int(kelvinTemp))K @ \(Int(masterBrightness * 100))%"
    }

    func sendManualZoneColors() {
        let scaled = zoneColors.enumerated().map { idx, col -> RGBColor in
            if globalDisabledZones.contains(idx) || col.isOff {
                return .black
            }
            return col.scaled(by: masterBrightness).applyingPerceptualGamma(perceptualGamma)
        }
        livePreviewColors = scaled
        udpClient.sendZones(
            devices: devices,
            zones: scaled,
            gradient: gradient,
            masterBrightness: masterBrightness,
            perceptualGamma: perceptualGamma,
            blackoutWhenSilent: audioConfig.blackoutWhenSilent,
            respectCustomOverride: true
        )
    }

    // MARK: - Gradient Preview & Background-Capable Local Animator

    func applyGradientStaticToZones() {
        let sampled = GradientEngine.sample12Zones(stops: gradient.stops)
        if let targetID = activeTargetDeviceID {
            applyCustomZones(to: targetID, zones: sampled)
            return
        }

        stopGradientAnimation()
        zoneColors = sampled
        saveManualZones()
        sendManualZoneColors()
        statusMessage = "GRADIENT APPLIED STATICALLY"
    }

    func toggleGradientAnimation() {
        if isGradientAnimating {
            stopGradientAnimation()
        } else {
            startGradientAnimation()
        }
    }

    func startGradientAnimation() {
        stopGradientAnimation()
        isGradientAnimating = true
        updateBackgroundKeepAlive()
        lastAnimTick = Date().timeIntervalSince1970
        statusMessage = keepAliveInBackground
            ? "ANIMATING (BG KEEP-ALIVE ON)"
            : "ANIMATING // \(gradient.animationMode.rawValue.uppercased())"

        let interval = 1.0 / Double(max(10, min(25, audioConfig.fpsTarget)))
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            let now = Date().timeIntervalSince1970
            let dt = min(0.1, now - self.lastAnimTick)
            self.lastAnimTick = now

            let frame = self.gradientEngine.renderGradientFrame(
                config: self.gradient,
                masterBrightness: self.masterBrightness,
                deltaTime: dt,
                perceptualGamma: self.perceptualGamma,
                disabledZones: Array(self.globalDisabledZones)
            )
            self.livePreviewColors = frame
            self.udpClient.sendZones(
                devices: self.devices,
                zones: frame,
                gradient: self.gradient,
                masterBrightness: self.masterBrightness,
                perceptualGamma: self.perceptualGamma,
                blackoutWhenSilent: self.audioConfig.blackoutWhenSilent,
                respectCustomOverride: true
            )
        }
        RunLoop.main.add(timer, forMode: .common)
        animationTimer = timer
    }

    func stopGradientAnimation() {
        animationTimer?.invalidate()
        animationTimer = nil
        if isGradientAnimating {
            isGradientAnimating = false
            updateBackgroundKeepAlive()
            statusMessage = "ANIMATION STOPPED"
        }
    }

    // MARK: - Presets

    private func loadPresets() {
        let defaults = BuiltInPresets.all()

        if let data = UserDefaults.standard.data(forKey: "wiz_saved_presets"),
           var decoded = try? JSONDecoder().decode([LightPreset].self, from: data),
           !decoded.isEmpty {
            let existingNames = Set(decoded.map { $0.name })
            let missing = defaults.filter { !existingNames.contains($0.name) }
            if !missing.isEmpty {
                decoded.append(contentsOf: missing)
            }
            let categoryMap = Dictionary(uniqueKeysWithValues: defaults.map { ($0.name, $0.category) })
            for i in decoded.indices {
                if let builtInCat = categoryMap[decoded[i].name] {
                    decoded[i].category = builtInCat
                }
            }
            presets = decoded
            return
        }

        presets = defaults
    }

    func restoreBuiltInPresets() {
        let defaults = BuiltInPresets.all()
        let customOnes = presets.filter { $0.category == .custom }
        presets = customOnes + defaults
        statusMessage = "RESTORED \(defaults.count) BUILT-IN PRESETS"
    }

    private func savePresets() {
        if let data = try? JSONEncoder().encode(presets) {
            UserDefaults.standard.set(data, forKey: "wiz_saved_presets")
        }
    }

    func saveCurrentAsPreset(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let preset = LightPreset(
            name: trimmed,
            category: .custom,
            zoneColors: zoneColors,
            gradient: gradient,
            audioConfig: audioConfig,
            masterBrightness: masterBrightness
        )
        presets.insert(preset, at: 0)
        statusMessage = "PRESET SAVED // \(trimmed.uppercased())"
    }

    func applyPreset(_ preset: LightPreset, targetDeviceID: UUID? = nil) {
        if let devID = targetDeviceID {
            applyCustomZones(to: devID, zones: preset.zoneColors, brightness: preset.masterBrightness)
            return
        }

        zoneColors = preset.zoneColors
        gradient = preset.gradient
        audioConfig = preset.audioConfig
        masterBrightness = preset.masterBrightness
        saveManualZones()

        if !telemetry.isBroadcasting {
            if preset.gradient.animationMode != .staticGradient {
                startGradientAnimation()
            } else {
                stopGradientAnimation()
                sendManualZoneColors()
            }
        }
        statusMessage = "LOADED PRESET // \(preset.name.uppercased())"
    }

    func deletePreset(_ preset: LightPreset) {
        presets.removeAll { $0.id == preset.id }
    }
}
