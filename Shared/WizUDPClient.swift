import Foundation
import Darwin

public final class WizUDPClient {
    public static let udpPort: UInt16 = 38899

    private var sendSocket: Int32 = -1
    private let socketQueue = DispatchQueue(label: "com.wizsync.udp.send", qos: .userInteractive)

    public init() {
        openSendSocket()
    }

    deinit {
        if sendSocket >= 0 {
            close(sendSocket)
        }
    }

    private func openSendSocket() {
        let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
        guard fd >= 0 else { return }
        var yes: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_BROADCAST, &yes, socklen_t(MemoryLayout<Int32>.size))
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))
        sendSocket = fd
    }

    public func sendRawJSON(_ jsonString: String, to ip: String) {
        guard let data = jsonString.data(using: .utf8) else { return }
        sendRawData(data, to: ip)
    }

    public func sendRawData(_ data: Data, to ip: String) {
        socketQueue.async { [weak self] in
            guard let self = self else { return }
            if self.sendSocket < 0 {
                self.openSendSocket()
            }
            guard self.sendSocket >= 0 else { return }

            var addr = sockaddr_in()
            addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            addr.sin_family = sa_family_t(AF_INET)
            addr.sin_port = WizUDPClient.udpPort.bigEndian
            guard inet_pton(AF_INET, ip, &addr.sin_addr) == 1 else { return }

            data.withUnsafeBytes { rawBuf in
                guard let base = rawBuf.baseAddress else { return }
                withUnsafePointer(to: &addr) { ptr in
                    ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                        _ = sendto(
                            self.sendSocket,
                            base,
                            data.count,
                            0,
                            sockPtr,
                            socklen_t(MemoryLayout<sockaddr_in>.size)
                        )
                    }
                }
            }
        }
    }

    public static func buildStripZonesJSON(mac: String, colors: [RGBColor], widths: [Int]) -> String {
        var stepsParts: [String] = []
        stepsParts.reserveCapacity(12)

        for i in 0..<12 {
            let c = i < colors.count ? colors[i] : RGBColor.black
            let w = i < widths.count ? max(1, min(20, widths[i])) : 1
            stepsParts.append("[0,\(c.r),\(c.g),\(c.b),0,0,0,100,0,0,0,0,\(w)]")
        }

        let stepsJoined = stepsParts.joined(separator: ",")
        return "{\"method\":\"setPilot\",\"params\":{\"mac\":\"\(mac)\",\"state\":true,\"sceneId\":257,\"elm\":{\"modifier\":100,\"support\":17,\"steps\":[\(stepsJoined)]}}}"
    }

    public static func buildBulbRGBJSON(mac: String, color: RGBColor, dimming: Int = 100) -> String {
        if color.isOff {
            return "{\"method\":\"setPilot\",\"params\":{\"mac\":\"\(mac)\",\"state\":true,\"r\":0,\"g\":0,\"b\":0,\"dimming\":10}}"
        }
        let d = min(100, max(10, dimming))
        return "{\"method\":\"setPilot\",\"params\":{\"mac\":\"\(mac)\",\"state\":true,\"r\":\(color.r),\"g\":\(color.g),\"b\":\(color.b),\"dimming\":\(d)}}"
    }

    public static func buildKelvinJSON(mac: String, kelvin: Int, dimming: Int = 100) -> String {
        let k = min(6500, max(2200, kelvin))
        let d = min(100, max(10, dimming))
        return "{\"method\":\"setPilot\",\"params\":{\"mac\":\"\(mac)\",\"state\":true,\"temp\":\(k),\"dimming\":\(d)}}"
    }

    public static func buildPowerJSON(mac: String, on: Bool) -> String {
        return "{\"method\":\"setPilot\",\"params\":{\"mac\":\"\(mac)\",\"state\":\(on ? "true" : "false")}}"
    }

    public func sendPower(device: WizDevice, on: Bool) {
        let payload = Self.buildPowerJSON(mac: device.mac, on: on)
        sendRawJSON(payload, to: device.ip)
    }

    public func sendKelvin(device: WizDevice, kelvin: Int, dimming: Int) {
        let payload = Self.buildKelvinJSON(mac: device.mac, kelvin: kelvin, dimming: dimming)
        sendRawJSON(payload, to: device.ip)
    }

    public func sendCustomToDevice(_ device: WizDevice, zones: [RGBColor], perceptualGamma: Bool = false) {
        let processed = zones.enumerated().map { idx, col -> RGBColor in
            if device.disabledZones.contains(idx) || col.isOff {
                return .black
            }
            return col.scaled(by: device.customBrightness).applyingPerceptualGamma(perceptualGamma)
        }
        if device.type.isStrip {
            let mapped = GradientEngine.mapZonesForStrip(processed, layout: device.stripLayout, deviceDisabledZones: device.disabledZones)
            let payload = Self.buildStripZonesJSON(mac: device.mac, colors: mapped, widths: device.zoneWidths)
            sendRawJSON(payload, to: device.ip)
        } else {
            let col = processed.first ?? .white
            let payload = Self.buildBulbRGBJSON(mac: device.mac, color: col, dimming: 100)
            sendRawJSON(payload, to: device.ip)
        }
    }

    public func sendPower(devices: [WizDevice], on: Bool) {
        for dev in devices where dev.isEnabled {
            sendPower(device: dev, on: on)
        }
    }

    public func sendKelvin(devices: [WizDevice], kelvin: Int, dimming: Int) {
        for dev in devices where dev.isEnabled && dev.isOn && !dev.isCustomOverride {
            sendKelvin(device: dev, kelvin: kelvin, dimming: dimming)
        }
    }

    public func sendZones(
        devices: [WizDevice],
        zones: [RGBColor],
        audioFrame: AudioBandFrame? = nil,
        gradient: GradientConfig = GradientConfig(),
        masterBrightness: Double = 1.0,
        perceptualGamma: Bool = false,
        blackoutWhenSilent: Bool = true,
        respectCustomOverride: Bool = true
    ) {
        for dev in devices where dev.isEnabled && dev.isOn {
            if respectCustomOverride && dev.isCustomOverride {
                continue
            }
            if dev.type.isStrip {
                let mapped = GradientEngine.mapZonesForStrip(
                    zones,
                    layout: dev.stripLayout,
                    deviceDisabledZones: dev.disabledZones
                )
                let payload = Self.buildStripZonesJSON(mac: dev.mac, colors: mapped, widths: dev.zoneWidths)
                sendRawJSON(payload, to: dev.ip)
            } else {
                let bulbColor = GradientEngine.resolveBulbColor(
                    zones: zones,
                    role: dev.bulbRole,
                    audioFrame: audioFrame,
                    gradient: gradient,
                    masterBrightness: masterBrightness,
                    perceptualGamma: perceptualGamma,
                    blackoutWhenSilent: blackoutWhenSilent
                )
                let payload = Self.buildBulbRGBJSON(mac: dev.mac, color: bulbColor, dimming: 100)
                sendRawJSON(payload, to: dev.ip)
            }
        }
    }

    public static func discoverDevices(
        timeout: TimeInterval = 3.0,
        onFound: @escaping (DiscoveredWizDevice) -> Void,
        completion: @escaping () -> Void
    ) {
        DispatchQueue.global(qos: .userInitiated).async {
            let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
            guard fd >= 0 else {
                DispatchQueue.main.async { completion() }
                return
            }
            defer { close(fd) }

            var yes: Int32 = 1
            setsockopt(fd, SOL_SOCKET, SO_BROADCAST, &yes, socklen_t(MemoryLayout<Int32>.size))
            setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))

            var tv = timeval(tv_sec: 0, tv_usec: 250_000)
            setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

            let targets = Self.broadcastTargets()
            let probeData = "{\"method\":\"getSystemConfig\",\"params\":{}}".data(using: .utf8)!
            var seenMACs = Set<String>()
            let deadline = Date().addingTimeInterval(timeout)

            while Date() < deadline {
                for targetIP in targets {
                    var addr = sockaddr_in()
                    addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
                    addr.sin_family = sa_family_t(AF_INET)
                    addr.sin_port = Self.udpPort.bigEndian
                    if inet_pton(AF_INET, targetIP, &addr.sin_addr) == 1 {
                        probeData.withUnsafeBytes { rawBuf in
                            guard let base = rawBuf.baseAddress else { return }
                            withUnsafePointer(to: &addr) { ptr in
                                ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                                    _ = sendto(fd, base, probeData.count, 0, sockPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
                                }
                            }
                        }
                    }
                }

                var recvBuf = [UInt8](repeating: 0, count: 4096)
                while Date() < deadline {
                    var senderAddr = sockaddr_in()
                    var senderLen = socklen_t(MemoryLayout<sockaddr_in>.size)
                    let bytesRead = withUnsafeMutablePointer(to: &senderAddr) { ptr in
                        ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                            recvfrom(fd, &recvBuf, recvBuf.count, 0, sockPtr, &senderLen)
                        }
                    }
                    if bytesRead <= 0 { break }

                    var ipStrBuf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                    var inAddr = senderAddr.sin_addr
                    inet_ntop(AF_INET, &inAddr, &ipStrBuf, socklen_t(INET_ADDRSTRLEN))
                    let senderIP = String(cString: ipStrBuf)

                    let data = Data(recvBuf[0..<bytesRead])
                    if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let result = json["result"] as? [String: Any],
                       let mac = result["mac"] as? String {
                        if !seenMACs.contains(mac) {
                            seenMACs.insert(mac)
                            let found = DiscoveredWizDevice(
                                ip: senderIP,
                                mac: mac,
                                moduleName: result["moduleName"] as? String,
                                firmwareVersion: result["fwVersion"] as? String
                            )
                            DispatchQueue.main.async { onFound(found) }
                        }
                    }
                }
            }

            DispatchQueue.main.async { completion() }
        }
    }

    public static func sendProbe(
        ip: String,
        payload: String,
        timeout: TimeInterval = 1.5,
        completion: @escaping (String) -> Void
    ) {
        DispatchQueue.global(qos: .userInitiated).async {
            let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
            guard fd >= 0 else {
                DispatchQueue.main.async { completion("Socket creation failed") }
                return
            }
            defer { close(fd) }

            var tv = timeval(
                tv_sec: Int(timeout),
                tv_usec: Int32((timeout.truncatingRemainder(dividingBy: 1.0)) * 1_000_000)
            )
            setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

            var addr = sockaddr_in()
            addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            addr.sin_family = sa_family_t(AF_INET)
            addr.sin_port = Self.udpPort.bigEndian
            guard inet_pton(AF_INET, ip, &addr.sin_addr) == 1 else {
                DispatchQueue.main.async { completion("Invalid IP address") }
                return
            }

            let data = payload.data(using: .utf8) ?? Data()
            data.withUnsafeBytes { rawBuf in
                guard let base = rawBuf.baseAddress else { return }
                withUnsafePointer(to: &addr) { ptr in
                    ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                        _ = sendto(fd, base, data.count, 0, sockPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
                    }
                }
            }

            var recvBuf = [UInt8](repeating: 0, count: 4096)
            var senderAddr = sockaddr_in()
            var senderLen = socklen_t(MemoryLayout<sockaddr_in>.size)
            let bytesRead = withUnsafeMutablePointer(to: &senderAddr) { ptr in
                ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                    recvfrom(fd, &recvBuf, recvBuf.count, 0, sockPtr, &senderLen)
                }
            }

            let responseText: String
            if bytesRead > 0 {
                responseText = String(decoding: recvBuf[0..<bytesRead], as: UTF8.self)
            } else {
                responseText = "No response (timed out). Check Wi-Fi & WiZ Local Communication setting."
            }

            DispatchQueue.main.async { completion(responseText) }
        }
    }

    private static func broadcastTargets() -> [String] {
        var targets = Set<String>(["255.255.255.255"])
        var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPtr) == 0, let first = ifaddrPtr else {
            return Array(targets)
        }
        defer { freeifaddrs(ifaddrPtr) }

        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let current = ptr {
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0
            if isUp && !isLoopback,
               let addr = current.pointee.ifa_addr,
               addr.pointee.sa_family == UInt8(AF_INET) {
                var ipBuf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                let sin = addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee }
                var inAddr = sin.sin_addr
                if inet_ntop(AF_INET, &inAddr, &ipBuf, socklen_t(INET_ADDRSTRLEN)) != nil {
                    let ip = String(cString: ipBuf)
                    var parts = ip.split(separator: ".")
                    if parts.count == 4 {
                        parts[3] = "255"
                        targets.insert(parts.joined(separator: "."))
                    }
                }
            }
            ptr = current.pointee.ifa_next
        }
        return Array(targets)
    }
}
