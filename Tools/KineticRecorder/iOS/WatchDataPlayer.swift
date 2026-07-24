import Foundation
import Combine

class WatchDataPlayer: ObservableObject {
    @Published var frames: [WristMotionData] = []
    @Published var currentFrame: WristMotionData?
    @Published var currentIndex: Int = 0
    @Published var isPlaying = false
    @Published var fileName: String = ""
    @Published var sessionStart: Date?
    @Published var sessionEnd: Date?

    private var timer: Timer?
    private var playbackSpeed: Double = 1.0

    var progress: Double {
        guard !frames.isEmpty else { return 0 }
        return Double(currentIndex) / Double(frames.count - 1)
    }

    var totalFrames: Int { frames.count }

    func load(url: URL) {
        fileName = url.lastPathComponent
        stop()

        guard let content = try? String(contentsOf: url) else { return }
        let lines = content.components(separatedBy: "\n").filter { !$0.isEmpty }
        guard !lines.isEmpty else { return }

        // Parse session header (first line)
        if let header = lines.first?.data(using: .utf8),
           let session = try? JSONDecoder().decode(RecordingSession.self, from: header) {
            sessionStart = session.startDate
            sessionEnd = session.endDate
        }

        var result: [WristMotionData] = []
        for line in lines.dropFirst() {
            guard let data = line.data(using: .utf8) else { continue }
            guard let frame = try? JSONDecoder().decode(CodableFrame.self, from: data) else { continue }
            if case .wrist(let motion) = frame {
                result.append(motion)
            }
        }

        frames = result
        currentIndex = 0
        currentFrame = result.first
    }

    func play() {
        guard !frames.isEmpty, currentIndex < frames.count - 1 else { return }
        isPlaying = true
        let interval = (1.0 / 100.0) / playbackSpeed
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            guard let self else { return }
            if self.currentIndex >= self.frames.count - 1 {
                self.stop()
                return
            }
            self.currentIndex += 1
            self.currentFrame = self.frames[self.currentIndex]
        }
    }

    func stop() {
        isPlaying = false
        timer?.invalidate()
        timer = nil
    }

    func seek(to index: Int) {
        guard index >= 0, index < frames.count else { return }
        let wasPlaying = isPlaying
        stop()
        currentIndex = index
        currentFrame = frames[index]
        if wasPlaying { play() }
    }

    func seek(progress: Double) {
        let idx = Int(progress * Double(frames.count - 1))
        seek(to: max(0, min(idx, frames.count - 1)))
    }
}
