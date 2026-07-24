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
    private let lock = NSLock()
    private var frames: [WristMotionData] = []
    private var recordingStartDate = Date()

    var onFrameCollected: ((WristMotionData) -> Void)?

    var isRecording: Bool { motionManager.isDeviceMotionActive }

    func startRecording() {
        lock.lock()
        frames.removeAll()
        lock.unlock()

        recordingStartDate = Date()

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
            self.lock.lock()
            self.frames.append(data)
            self.lock.unlock()
            self.onFrameCollected?(data)
        }
    }

    func stopRecording() -> URL? {
        motionManager.stopDeviceMotionUpdates()

        lock.lock()
        let captured = frames
        lock.unlock()

        guard !captured.isEmpty else { return nil }

        let session = RecordingSession(
            id: UUID(),
            startDate: recordingStartDate,
            endDate: Date(),
            deviceType: .appleWatch,
            formatVersion: 1
        )
        return RecordingWriter.write(session: session, frames: captured.map { .wrist($0) })
    }
}
