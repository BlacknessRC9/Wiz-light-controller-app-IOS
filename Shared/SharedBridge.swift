import Foundation
import Darwin

public final class SharedBridge {
    public static let shared = SharedBridge()

    public static let configPort: UInt16 = 41899
    public static let telemetryPort: UInt16 = 41898

    private let stateFilename = "wiz_sync_state.json"
    private let telemetryFilename = "wiz_audio_telemetry.json"
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public let resolvedAppGroupID: String?
    private let containerURL: URL?

    private init() {
        let bundleID = Bundle.main.bundleIdentifier ?? "com.wizsync.controller"
        let mainBundleID = bundleID.hasSuffix(".broadcast")
            ? String(bundleID.dropLast(".broadcast".count))
            : bundleID

        let candidates = [
            "group.\(mainBundleID)",
            "group.com.wizsync.controller"
        ]

        var matchedID: String?
        var matchedURL: URL?
        for candidate in candidates {
            if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: candidate) {
                matchedID = candidate
                matchedURL = url
                break
            }
        }
        self.resolvedAppGroupID = matchedID
        self.containerURL = matchedURL
    }

    public func saveSnapshot(_ snapshot: SyncStateSnapshot, pushOverLoopback: Bool = true) {
        guard let data = try? encoder.encode(snapshot) else { return }

        if let dir = containerURL {
            let fileURL = dir.appendingPathComponent(stateFilename)
            try? data.write(to: fileURL, options: .atomic)
        }

        UserDefaults.standard.set(data, forKey: "wiz_local_snapshot")

        if pushOverLoopback {
            sendLoopback(data: data, port: Self.configPort)
        }
    }

    public func loadSnapshot() -> SyncStateSnapshot? {
        if let dir = containerURL {
            let fileURL = dir.appendingPathComponent(stateFilename)
            if let data = try? Data(contentsOf: fileURL),
               let snap = try? decoder.decode(SyncStateSnapshot.self, from: data) {
                return snap
            }
        }
        if let data = UserDefaults.standard.data(forKey: "wiz_local_snapshot"),
           let snap = try? decoder.decode(SyncStateSnapshot.self, from: data) {
            return snap
        }
        return nil
    }

    public func saveTelemetry(_ telemetry: AudioTelemetry) {
        guard let data = try? encoder.encode(telemetry) else { return }
        if let dir = containerURL {
            let fileURL = dir.appendingPathComponent(telemetryFilename)
            try? data.write(to: fileURL, options: .atomic)
        }
        sendLoopback(data: data, port: Self.telemetryPort)
    }

    public func loadTelemetry() -> AudioTelemetry? {
        guard let dir = containerURL else { return nil }
        let fileURL = dir.appendingPathComponent(telemetryFilename)
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? decoder.decode(AudioTelemetry.self, from: data)
    }

    private func sendLoopback(data: Data, port: UInt16) {
        guard data.count < 60_000 else { return }
        let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
        guard fd >= 0 else { return }
        defer { close(fd) }

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        inet_pton(AF_INET, "127.0.0.1", &addr.sin_addr)

        data.withUnsafeBytes { rawBuf in
            guard let base = rawBuf.baseAddress else { return }
            withUnsafePointer(to: &addr) { ptr in
                ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                    _ = sendto(fd, base, data.count, 0, sockPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
        }
    }
}

public final class LoopbackUDPListener {
    private var fd: Int32 = -1
    private var isRunning = false
    private let port: UInt16
    private let queue: DispatchQueue

    public init(port: UInt16, label: String) {
        self.port = port
        self.queue = DispatchQueue(label: label, qos: .userInteractive)
    }

    deinit {
        stop()
    }

    public func start(onData: @escaping (Data) -> Void) {
        guard !isRunning else { return }
        let sock = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
        guard sock >= 0 else { return }

        var yes: Int32 = 1
        setsockopt(sock, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))
        setsockopt(sock, SOL_SOCKET, SO_REUSEPORT, &yes, socklen_t(MemoryLayout<Int32>.size))

        var tv = timeval(tv_sec: 0, tv_usec: 300_000)
        setsockopt(sock, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        inet_pton(AF_INET, "127.0.0.1", &addr.sin_addr)

        let bindRes = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                bind(sock, sockPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }

        guard bindRes == 0 else {
            close(sock)
            return
        }

        self.fd = sock
        self.isRunning = true

        queue.async { [weak self] in
            var buffer = [UInt8](repeating: 0, count: 65536)
            while let self = self, self.isRunning, self.fd >= 0 {
                let n = recv(self.fd, &buffer, buffer.count, 0)
                if n > 0 {
                    let payload = Data(buffer[0..<n])
                    onData(payload)
                }
            }
        }
    }

    public func stop() {
        isRunning = false
        if fd >= 0 {
            close(fd)
            fd = -1
        }
    }
}
