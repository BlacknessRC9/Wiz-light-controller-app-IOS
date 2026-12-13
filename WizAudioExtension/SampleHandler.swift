import ReplayKit
import CoreMedia
import Foundation

class SampleHandler: RPBroadcastSampleHandler {
    private let analyzer = AudioFFTAnalyzer()
    private let gradientEngine = GradientEngine()
    private let udpClient = WizUDPClient()
    private let configListener = LoopbackUDPListener(
        port: SharedBridge.configPort,
        label: "com.wizsync.extension.config"
    )

    private let stateLock = NSLock()
    private var snapshot = SyncStateSnapshot()
    private var lastFrameTime: TimeInterval = 0
    private var lastDiskReloadTime: TimeInterval = 0
    private var lastTelemetryTime: TimeInterval = 0
    private var fpsFrameCounter = 0
    private var fpsWindowStart: TimeInterval = 0
    private var measuredFPS: Double = 0

    override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
        if let loaded = SharedBridge.shared.loadSnapshot() {
            stateLock.lock()
            snapshot = loaded
            stateLock.unlock()
        }

        let now = Date().timeIntervalSince1970
        lastFrameTime = now
        lastDiskReloadTime = now
        lastTelemetryTime = now
        fpsWindowStart = now

        configListener.start { [weak self] data in
            guard let self = self,
                  let updated = try? JSONDecoder().decode(SyncStateSnapshot.self, from: data) else {
                return
            }
            self.stateLock.lock()
            self.snapshot = updated
            self.stateLock.unlock()
        }

        SharedBridge.shared.saveTelemetry(AudioTelemetry(isBroadcasting: true))
    }

    override func broadcastPaused() {
        SharedBridge.shared.saveTelemetry(AudioTelemetry(isBroadcasting: false))
    }

    override func broadcastResumed() {
        SharedBridge.shared.saveTelemetry(AudioTelemetry(isBroadcasting: true))
    }

    override func broadcastFinished() {
        configListener.stop()
        SharedBridge.shared.saveTelemetry(AudioTelemetry(isBroadcasting: false))
    }

    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        guard sampleBufferType == .audioApp else { return }

        analyzer.ingest(sampleBuffer: sampleBuffer)

        let now = Date().timeIntervalSince1970

        if now - lastDiskReloadTime > 0.75 {
            lastDiskReloadTime = now
            if let diskSnap = SharedBridge.shared.loadSnapshot() {
                stateLock.lock()
                if diskSnap.updatedAt > snapshot.updatedAt {
                    snapshot = diskSnap
                }
                stateLock.unlock()
            }
        }

        stateLock.lock()
        let currentSnap = snapshot
        stateLock.unlock()

        let targetFPS = max(10, min(30, currentSnap.audioConfig.fpsTarget))
        let minInterval = 1.0 / Double(targetFPS)
        let delta = now - lastFrameTime
        guard delta >= minInterval else { return }
        lastFrameTime = now

        let audioFrame = analyzer.analyze(
            config: currentSnap.audioConfig,
            deltaTime: min(0.15, delta),
            now: now
        )

        let zones = gradientEngine.renderAudioFrame(
            frame: audioFrame,
            gradient: currentSnap.gradient,
            audio: currentSnap.audioConfig,
            masterBrightness: currentSnap.masterBrightness,
            deltaTime: min(0.15, delta)
        )

        udpClient.sendZones(
            devices: currentSnap.devices,
            zones: zones,
            audioFrame: audioFrame,
            gradient: currentSnap.gradient,
            masterBrightness: currentSnap.masterBrightness,
            perceptualGamma: currentSnap.audioConfig.perceptualGamma,
            respectCustomOverride: true
        )

        fpsFrameCounter += 1
        if now - fpsWindowStart >= 1.0 {
            measuredFPS = Double(fpsFrameCounter) / (now - fpsWindowStart)
            fpsFrameCounter = 0
            fpsWindowStart = now
        }

        if now - lastTelemetryTime >= 0.066 {
            lastTelemetryTime = now
            let telemetry = AudioTelemetry(
                isBroadcasting: true,
                subBass: audioFrame.subBass,
                bass: audioFrame.bass,
                mids: audioFrame.mids,
                highs: audioFrame.highs,
                full: audioFrame.full,
                beatIntensity: audioFrame.beatIntensity,
                fps: measuredFPS,
                previewColors: zones,
                timestamp: now
            )
            SharedBridge.shared.saveTelemetry(telemetry)
        }
    }
}
