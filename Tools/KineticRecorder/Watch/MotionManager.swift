import Foundation
import CoreMotion
import Combine

extension CMDeviceMotion {
    var wristMotionData: WristMotionData {
        WristMotionData(
            timestamp: timestamp,
            acceleration: Vector3(x: userAcceleration.x, y: userAcceleration.y, z: userAcceleration.z),
            rotationRate: Vector3(x: rotationRate.x, y: rotationRate.y, z: rotationRate.z),
            attitude: Quaternion(x: attitude.quaternion.x, y: attitude.quaternion.y,
                                 z: attitude.quaternion.z, w: attitude.quaternion.w),
            gravity: Vector3(x: gravity.x, y: gravity.y, z: gravity.z)
        )
    }
}

class MotionDataCollector: ObservableObject {
    private let motionManager = CMMotionManager()
    private let queue = OperationQueue()
    private var frames: [WristMotionData] = []

    var onFrameCollected: ((WristMotionData) -> Void)?

    var isRecording: Bool { motionManager.isDeviceMotionActive }

    func startRecording() {
        frames.removeAll()
        guard motionManager.isDeviceMotionAvailable else {
            print("Device motion not available")
            return
        }
        motionManager.deviceMotionUpdateInterval = 1.0 / 100.0
        motionManager.startDeviceMotionUpdates(to: queue) { [weak self] motion, error in
            guard let motion, error == nil, let self else {
                if let error { print("Motion error: \(error)") }
                return
            }
            let data = motion.wristMotionData
            self.frames.append(data)
            self.onFrameCollected?(data)
        }
    }

    func stopRecording() -> URL? {
        motionManager.stopDeviceMotionUpdates()
        guard !frames.isEmpty else { return nil }

        let session = RecordingSession(
            id: UUID(),
            startDate: Date(),
            endDate: Date(),
            deviceType: .appleWatch,
            formatVersion: 1
        )
        return writeToFile(session: session, frames: frames.map { .wrist($0) })
    }

    private func writeToFile(session: RecordingSession, frames: [CodableFrame]) -> URL? {
        let filename = "kinetic_watch_\(session.id.uuidString.prefix(8)).jsonl"
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let url = dir.appendingPathComponent(filename)
        let encoder = JSONEncoder()

        do {
            var lines: [String] = []
            let sessionData = try encoder.encode(session)
            lines.append(String(data: sessionData, encoding: .utf8)!)

            for frame in frames {
                let line = try encoder.encode(frame)
                lines.append(String(data: line, encoding: .utf8)!)
            }
            try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
            print("Saved \(frames.count) frames to \(url.lastPathComponent)")
            return url
        } catch {
            print("Write failed: \(error)")
            return nil
        }
    }
}
