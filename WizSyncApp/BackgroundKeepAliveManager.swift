import Foundation
import AVFoundation

/// Keeps the main app alive in the background when running animated gradients by playing an
/// inaudible PCM loop with `.mixWithOthers` (so it never interrupts Spotify, YouTube, or games).
final class BackgroundKeepAliveManager: ObservableObject {
    @Published private(set) var isActive = false

    private var engine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private var silentBuffer: AVAudioPCMBuffer?

    func setActive(_ active: Bool) {
        if active {
            start()
        } else {
            stop()
        }
    }

    func start() {
        guard !isActive else { return }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)

            let sampleRate = 44100.0
            guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
                  let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(sampleRate)) else {
                return
            }
            buffer.frameLength = buffer.frameCapacity
            if let channelData = buffer.floatChannelData {
                memset(channelData[0], 0, Int(buffer.frameLength) * MemoryLayout<Float>.size)
            }

            let audioEngine = AVAudioEngine()
            let node = AVAudioPlayerNode()
            audioEngine.attach(node)
            audioEngine.connect(node, to: audioEngine.mainMixerNode, format: format)
            audioEngine.mainMixerNode.outputVolume = 0.0

            try audioEngine.start()
            node.scheduleBuffer(buffer, at: nil, options: .loops, completionHandler: nil)
            node.play()

            self.engine = audioEngine
            self.playerNode = node
            self.silentBuffer = buffer
            self.isActive = true
        } catch {
            self.isActive = false
        }
    }

    func stop() {
        playerNode?.stop()
        engine?.stop()
        playerNode = nil
        engine = nil
        silentBuffer = nil
        isActive = false
    }
}
