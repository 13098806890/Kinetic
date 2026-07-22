import Foundation
import ARKit
import SceneKit
import Combine

class CameraTracker: NSObject, ObservableObject {
    let sceneView = ARSCNView()
    private let arSession = ARSession()
    private var frames: [BodyPoseFrame] = []
    private var isRunning = false
    private var skeletonNodes: [SCNNode] = []

    @Published var currentPosition: AVCaptureDevice.Position = .front

    var isRecording: Bool { isRunning }

    override init() {
        super.init()
        arSession.delegate = self
        sceneView.session = arSession
        sceneView.scene = SCNScene()
    }

    func startRecording() {
        frames.removeAll()
        Task { await requestCameraPermission() }
        runSession()
    }

    func stopRecording() -> URL? {
        arSession.pause()
        isRunning = false
        clearSkeleton()
        guard !frames.isEmpty else { return nil }

        let session = RecordingSession(
            id: UUID(), startDate: Date(), endDate: Date(),
            deviceType: .iPhone, formatVersion: 1
        )
        return writeToFile(session: session, frames: frames.map { .body($0) })
    }

    func switchCamera() {
        arSession.pause()
        isRunning = false
        clearSkeleton()
        frames.removeAll()

        let newPosition: AVCaptureDevice.Position = currentPosition == .front ? .back : .front
        currentPosition = newPosition
        runSession()
    }

    private func requestCameraPermission() async {
        let granted = await AVCaptureDevice.requestAccess(for: .video)
        if !granted { print("Camera access denied") }
    }

    private func runSession() {
        guard ARBodyTrackingConfiguration.isSupported else {
            print("ARBodyTracking not supported on this device")
            return
        }
        let config = ARBodyTrackingConfiguration()
        config.isLightEstimationEnabled = false
        arSession.run(config, options: [.resetTracking, .removeExistingAnchors])
        isRunning = true
    }

    private func clearSkeleton() {
        for node in skeletonNodes { node.removeFromParentNode() }
        skeletonNodes.removeAll()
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

// MARK: - ARSessionDelegate

extension CameraTracker: ARSessionDelegate {
    func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
        guard isRunning else { return }
        for anchor in anchors {
            guard let bodyAnchor = anchor as? ARBodyAnchor else { continue }
            updateBody(anchor: bodyAnchor)
        }
    }

    private func updateBody(anchor: ARBodyAnchor) {
        let skeleton = anchor.skeleton
        let timestamp = CACurrentMediaTime()
        let jointNames = skeleton.definition.jointNames

        if frames.isEmpty {
            print("ARKit joint names: \(jointNames)")
        }

        var joints: [JointPosition] = []
        for i in 0..<jointNames.count {
            let isTracked = skeleton.isJointTracked(i)
            let t = skeleton.jointModelTransforms[i]
            let pos = SIMD3<Float>(t.columns.3.x, t.columns.3.y, t.columns.3.z)
            joints.append(JointPosition(
                name: convertJoint(jointNames[i]),
                position: Vector3(x: Double(pos.x), y: Double(pos.y), z: Double(pos.z)),
                isTracked: isTracked,
                confidence: isTracked ? 1 : 0
            ))
        }

        frames.append(BodyPoseFrame(timestamp: timestamp, joints: joints))
        updateSkeletonNodes(anchor: anchor)
    }

    private func convertJoint(_ name: String) -> JointName {
        switch name {
        case "head": return .head
        case "neck": return .neck
        case "spine": return .spine
        case "root": return .root
        case "left_shoulder": return .leftShoulder
        case "left_arm": return .leftElbow
        case "left_forearm": return .leftWrist
        case "left_hand": return .leftHand
        case "right_shoulder": return .rightShoulder
        case "right_arm": return .rightElbow
        case "right_forearm": return .rightWrist
        case "right_hand": return .rightHand
        case "left_hip": return .leftHip
        case "left_leg": return .leftKnee
        case "left_foot": return .leftFoot
        case "right_hip": return .rightHip
        case "right_leg": return .rightKnee
        case "right_foot": return .rightFoot
        default: return .head
        }
    }
}

// MARK: - 3D Skeleton Rendering

extension CameraTracker {
    private func updateSkeletonNodes(anchor: ARBodyAnchor) {
        clearSkeleton()
        let skeleton = anchor.skeleton
        let jointNames = skeleton.definition.jointNames

        func idx(_ name: String) -> Int? { jointNames.firstIndex(of: name) }
        func pos(_ name: String) -> SIMD3<Float>? {
            guard let i = idx(name) else { return nil }
            let t = skeleton.jointModelTransforms[i]
            return SIMD3(t.columns.3.x, t.columns.3.y, t.columns.3.z)
        }

        struct Bone { let from, to: String; let color: UIColor }
        let bones: [Bone] = [
            Bone(from: "neck", to: "head", color: .systemYellow),
            Bone(from: "left_shoulder", to: "neck", color: .systemOrange),
            Bone(from: "right_shoulder", to: "neck", color: .systemOrange),
            Bone(from: "left_shoulder", to: "left_arm", color: .systemGreen),
            Bone(from: "left_arm", to: "left_forearm", color: .systemGreen),
            Bone(from: "left_forearm", to: "left_hand", color: .systemGreen),
            Bone(from: "right_shoulder", to: "right_arm", color: .systemBlue),
            Bone(from: "right_arm", to: "right_forearm", color: .systemBlue),
            Bone(from: "right_forearm", to: "right_hand", color: .systemBlue),
            Bone(from: "left_shoulder", to: "left_hip", color: .systemPurple),
            Bone(from: "right_shoulder", to: "right_hip", color: .systemPurple),
            Bone(from: "spine", to: "root", color: .systemPurple),
            Bone(from: "left_hip", to: "left_leg", color: .systemRed),
            Bone(from: "left_leg", to: "left_foot", color: .systemRed),
            Bone(from: "right_hip", to: "right_leg", color: .systemTeal),
            Bone(from: "right_leg", to: "right_foot", color: .systemTeal),
        ]

        let jointColors: [String: UIColor] = [
            "head": .systemYellow, "neck": .systemYellow,
            "left_shoulder": .systemOrange, "left_arm": .systemGreen, "left_forearm": .systemGreen, "left_hand": .systemGreen,
            "right_shoulder": .systemOrange, "right_arm": .systemBlue, "right_forearm": .systemBlue, "right_hand": .systemBlue,
            "root": .systemPurple, "spine": .systemPurple,
            "left_hip": .systemPurple, "left_leg": .systemRed, "left_foot": .systemRed,
            "right_hip": .systemPurple, "right_leg": .systemTeal, "right_foot": .systemTeal,
        ]

        for bone in bones {
            guard let a = pos(bone.from), let b = pos(bone.to) else { continue }
            let mid = SCNVector3((a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2)
            let length = simd_distance(a, b)

            let cylinder = SCNCylinder(radius: 0.008, height: CGFloat(length))
            cylinder.firstMaterial?.diffuse.contents = bone.color
            cylinder.firstMaterial?.isDoubleSided = true

            let node = SCNNode(geometry: cylinder)
            node.position = mid
            node.look(at: SCNVector3(b.x, b.y, b.z))

            sceneView.scene.rootNode.addChildNode(node)
            skeletonNodes.append(node)
        }

        for (name, color) in jointColors {
            guard let p = pos(name) else { continue }
            let sphere = SCNSphere(radius: 0.015)
            sphere.firstMaterial?.diffuse.contents = color
            let node = SCNNode(geometry: sphere)
            node.position = SCNVector3(p.x, p.y, p.z)
            sceneView.scene.rootNode.addChildNode(node)
            skeletonNodes.append(node)
        }
    }
}
