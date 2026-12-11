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
    private var lastAudioPacketTime: TimeInterval = 0
    private var heartbeatTimer: DispatchSourceTimer?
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
        lastAudioPacketTime = now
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

        // Background ticker ensures gradients keep flowing even if iOS pauses audio buffers during silence
        let timer = DispatchSource.makeTimerSource(queue: DispatchQueue.global(qos: .userInteractive))
        timer.schedule(deadline: .now() + 0.05, repeating: 0.05)
        timer.setEventHandler { [weak self] in
            self?.tick(hasNewAudioSample: false)
        }
        timer.resume()
        heartbeatTimer = timer

        SharedBridge.shared.saveTelemetry(AudioTelemetry(isBroadcasting: true))
    }

    override func broadcastPaused() {
        SharedBridge.shared.saveTelemetry(AudioTelemetry(isBroadcasting: false))
    }

    override func broadcastResumed() {
        SharedBridge.shared.saveTelemetry(AudioTelemetry(isBroadcasting: true))
    }

    override func broadcastFinished() {
        heartbeatTimer?.cancel()
        heartbeatTimer = nil
        configListener.stop()
        SharedBridge.shared.saveTelemetry(AudioTelemetry(isBroadcasting: false))
    }

    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        guard sampleBufferType == .audioApp else { return }
        analyzer.ingest(sampleBuffer: sampleBuffer)
        lastAudioPacketTime = Date().timeIntervalSince1970
        tick(hasNewAudioSample: true)
    }

    private func tick(hasNewAudioSample: Bool) {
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

        // If called from background timer while audio buffers are actively arriving, let audio callback drive pacing
        if !hasNewAudioSample && (now - lastAudioPacketTime < 0.25) && currentSnap.audioConfig.extensionMode == .audioReactive {
            return
        }

        lastFrameTime = now
        let dt = min(0.15, delta)

        let audioFrame = analyzer.analyze(
            config: currentSnap.audioConfig,
            deltaTime: dt,
            now: now
        )

        let zones: [RGBColor]
        switch currentSnap.audioConfig.extensionMode {
        case .backgroundGradientOnly:
            zones = gradientEngine.renderGradientFrame(
                config: currentSnap.gradient,
                masterBrightness: currentSnap.masterBrightness,
                deltaTime: dt,
                perceptualGamma: currentSnap.audioConfig.perceptualGamma,
                disabledZones: currentSnap.globalDisabledZones
            )

        case .autoGradientOnSilence:
            if audioFrame.full <= 0.015 && audioFrame.beatIntensity <= 0.015 {
                zones = gradientEngine.renderGradientFrame(
                    config: currentSnap.gradient,
                    masterBrightness: currentSnap.masterBrightness,
                    deltaTime: dt,
                    perceptualGamma: currentSnap.audioConfig.perceptualGamma,
                    disabledZones: currentSnap.globalDisabledZones
                )
            } else {
                zones = gradientEngine.renderAudioFrame(
                    frame: audioFrame,
                    gradient: currentSnap.gradient,
                    audio: currentSnap.audioConfig,
                    masterBrightness: currentSnap.masterBrightness,
                    deltaTime: dt,
                    disabledZones: currentSnap.globalDisabledZones
                )
            }

        case .audioReactive:
            zones = gradientEngine.renderAudioFrame(
                frame: audioFrame,
                gradient: currentSnap.gradient,
                audio: currentSnap.audioConfig,
                masterBrightness: currentSnap.masterBrightness,
                deltaTime: dt,
                disabledZones: currentSnap.globalDisabledZones
            )
        }

        udpClient.sendZones(
            devices: currentSnap.devices,
            zones: zones,
            audioFrame: audioFrame,
            gradient: currentSnap.gradient,
            masterBrightness: currentSnap.masterBrightness,
            perceptualGamma: currentSnap.audioConfig.perceptualGamma,
            blackoutWhenSilent: currentSnap.audioConfig.blackoutWhenSilent,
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
