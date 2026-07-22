import Foundation
import AVFoundation
import Vision
import Combine

class CameraTracker: NSObject, ObservableObject {
    let captureSession = AVCaptureSession()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let sessionQueue = DispatchQueue(label: "camera.session.queue")
    private let visionQueue = DispatchQueue(label: "camera.vision.queue")
    private var frames: [BodyPoseFrame] = []
    private var isRunning = false

    var onFrameDetected: ((BodyPoseFrame) -> Void)?

    var isRecording: Bool { isRunning }

    func startRecording() {
        frames.removeAll()
        sessionQueue.async { [weak self] in
            self?.setupAndStartSession()
        }
    }

    private func setupAndStartSession() {
        guard !isRunning else { return }
        isRunning = true

        if captureSession.isRunning { return }

        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
              let input = try? AVCaptureDeviceInput(device: camera) else {
            print("Camera unavailable")
            isRunning = false
            return
        }

        captureSession.beginConfiguration()
        captureSession.sessionPreset = .high
        if captureSession.canAddInput(input) {
            captureSession.addInput(input)
        }
        videoOutput.setSampleBufferDelegate(self, queue: visionQueue)
        videoOutput.alwaysDiscardsLateVideoFrames = true
        if captureSession.canAddOutput(videoOutput) {
            captureSession.addOutput(videoOutput)
        }
        captureSession.commitConfiguration()
        captureSession.startRunning()
    }

    func stopRecording() -> URL? {
        sessionQueue.sync { [weak self] in
            guard let self else { return }
            self.captureSession.stopRunning()
            self.isRunning = false
        }
        guard !frames.isEmpty else { return nil }

        let session = RecordingSession(
            id: UUID(),
            startDate: Date(),
            endDate: Date(),
            deviceType: .iPhone,
            formatVersion: 1
        )
        return writeToFile(session: session, frames: frames.map { .body($0) })
    }

    private func writeToFile(session: RecordingSession, frames: [CodableFrame]) -> URL? {
        let filename = "kinetic_vision_\(session.id.uuidString.prefix(8)).jsonl"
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

// MARK: - AVCaptureVideoDataOutputSampleBufferDelegate

extension CameraTracker: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput,
                       didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let request = VNDetectHumanBodyPoseRequest { [weak self] request, error in
            guard let observations = request.results as? [VNHumanBodyPoseObservation],
                  error == nil else { return }

            for observation in observations {
                let frame = self?.convertObservation(observation, timestamp: CACurrentMediaTime())
                if let frame {
                    self?.frames.append(frame)
                    self?.onFrameDetected?(frame)
                }
            }
        }

        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, options: [:])
        try? handler.perform([request])
    }

    private func convertObservation(_ observation: VNHumanBodyPoseObservation,
                                    timestamp: TimeInterval) -> BodyPoseFrame {
        let jointMap: [VNHumanBodyPoseObservation.JointName: JointName] = [
            .nose: .head,
            .neck: .neck,
            .leftShoulder: .leftShoulder,
            .leftElbow: .leftElbow,
            .leftWrist: .leftWrist,
            .rightShoulder: .rightShoulder,
            .rightElbow: .rightElbow,
            .rightWrist: .rightWrist,
            .leftHip: .leftHip,
            .leftKnee: .leftKnee,
            .leftAnkle: .leftAnkle,
            .rightHip: .rightHip,
            .rightKnee: .rightKnee,
            .rightAnkle: .rightAnkle,
        ]

        var joints: [JointPosition] = []
        for (visionJoint, ourJoint) in jointMap {
            if let point = try? observation.recognizedPoint(visionJoint),
               point.confidence > 0.3 {
                joints.append(JointPosition(
                    name: ourJoint,
                    position: Vector3(x: point.x, y: point.y, z: 0),
                    isTracked: true,
                    confidence: point.confidence
                ))
            }
        }
        return BodyPoseFrame(timestamp: timestamp, joints: joints)
    }
}
