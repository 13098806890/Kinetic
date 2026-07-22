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
        let transforms = skeleton.jointModelTransforms

        var joints: [JointPosition] = []
        for i in 0..<jointNames.count {
            let isTracked = skeleton.isJointTracked(i)
            let local = transforms[i]
            let world = anchor.transform * local
            let pos = SIMD3<Float>(world.columns.3.x, world.columns.3.y, world.columns.3.z)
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
        case "head_joint": return .head
        case "neck_1_joint": return .neck1
        case "neck_2_joint": return .neck2
        case "neck_3_joint": return .neck3
        case "neck_4_joint": return .neck4
        case "spine_1_joint": return .spine1
        case "spine_2_joint": return .spine2
        case "spine_3_joint": return .spine3
        case "spine_4_joint": return .spine4
        case "spine_5_joint": return .spine5
        case "spine_6_joint": return .spine6
        case "spine_7_joint": return .spine7
        case "root": return .root
        case "hips_joint": return .hips
        case "left_shoulder_1_joint": return .leftShoulder
        case "left_arm_joint": return .leftElbow
        case "left_forearm_joint": return .leftWrist
        case "left_hand_joint": return .leftHand
        case "right_shoulder_1_joint": return .rightShoulder
        case "right_arm_joint": return .rightElbow
        case "right_forearm_joint": return .rightWrist
        case "right_hand_joint": return .rightHand
        case "left_upLeg_joint": return .leftHip
        case "left_leg_joint": return .leftKnee
        case "left_foot_joint": return .leftFoot
        case "left_toes_joint": return .leftToes
        case "left_toesEnd_joint": return .leftToes
        case "right_upLeg_joint": return .rightHip
        case "right_leg_joint": return .rightKnee
        case "right_foot_joint": return .rightFoot
        case "right_toes_joint": return .rightToes
        case "right_toesEnd_joint": return .rightToes
        case "nose_joint": return .nose
        case "jaw_joint": return .jaw
        case "chin_joint": return .chin
        case "left_eye_joint", "left_eyeball_joint": return .leftEye
        case "right_eye_joint", "right_eyeball_joint": return .rightEye
        case name where name.hasPrefix("left_handThumb"): return .leftThumb
        case name where name.hasPrefix("left_handIndex"): return .leftIndex
        case name where name.hasPrefix("left_handMid"): return .leftMid
        case name where name.hasPrefix("left_handRing"): return .leftRing
        case name where name.hasPrefix("left_handPinky"): return .leftPinky
        case name where name.hasPrefix("right_handThumb"): return .rightThumb
        case name where name.hasPrefix("right_handIndex"): return .rightIndex
        case name where name.hasPrefix("right_handMid"): return .rightMid
        case name where name.hasPrefix("right_handRing"): return .rightRing
        case name where name.hasPrefix("right_handPinky"): return .rightPinky
        default: return .unknown
        }
    }
}

// MARK: - 3D Skeleton Rendering

extension CameraTracker {
    private func updateSkeletonNodes(anchor: ARBodyAnchor) {
        clearSkeleton()
        let skeleton = anchor.skeleton
        let jointNames = skeleton.definition.jointNames
        let rootTransforms = skeleton.jointModelTransforms

        func idx(_ name: String) -> Int? { jointNames.firstIndex(of: name) }
        func worldPos(_ name: String) -> SIMD3<Float>? {
            guard let i = idx(name) else { return nil }
            let local = rootTransforms[i]
            let world = anchor.transform * local
            return SIMD3(world.columns.3.x, world.columns.3.y, world.columns.3.z)
        }

        struct Bone { let from, to: String; let color: UIColor }
        let bones: [Bone] = [
            Bone(from: "neck_1_joint", to: "head_joint", color: .systemYellow),
            Bone(from: "left_shoulder_1_joint", to: "neck_1_joint", color: .systemOrange),
            Bone(from: "right_shoulder_1_joint", to: "neck_1_joint", color: .systemOrange),
            Bone(from: "left_shoulder_1_joint", to: "left_arm_joint", color: .systemGreen),
            Bone(from: "left_arm_joint", to: "left_forearm_joint", color: .systemGreen),
            Bone(from: "left_forearm_joint", to: "left_hand_joint", color: .systemGreen),
            Bone(from: "right_shoulder_1_joint", to: "right_arm_joint", color: .systemBlue),
            Bone(from: "right_arm_joint", to: "right_forearm_joint", color: .systemBlue),
            Bone(from: "right_forearm_joint", to: "right_hand_joint", color: .systemBlue),
            Bone(from: "left_shoulder_1_joint", to: "left_upLeg_joint", color: .systemPurple),
            Bone(from: "right_shoulder_1_joint", to: "right_upLeg_joint", color: .systemPurple),
            Bone(from: "spine_3_joint", to: "root", color: .systemPurple),
            Bone(from: "left_upLeg_joint", to: "left_leg_joint", color: .systemRed),
            Bone(from: "left_leg_joint", to: "left_foot_joint", color: .systemRed),
            Bone(from: "right_upLeg_joint", to: "right_leg_joint", color: .systemTeal),
            Bone(from: "right_leg_joint", to: "right_foot_joint", color: .systemTeal),
        ]

        let jointColors: [String: UIColor] = [
            "head_joint": .systemYellow, "neck_1_joint": .systemYellow,
            "left_shoulder_1_joint": .systemOrange, "left_arm_joint": .systemGreen, "left_forearm_joint": .systemGreen, "left_hand_joint": .systemGreen,
            "right_shoulder_1_joint": .systemOrange, "right_arm_joint": .systemBlue, "right_forearm_joint": .systemBlue, "right_hand_joint": .systemBlue,
            "root": .systemPurple, "spine_3_joint": .systemPurple,
            "left_upLeg_joint": .systemPurple, "left_leg_joint": .systemRed, "left_foot_joint": .systemRed,
            "right_upLeg_joint": .systemPurple, "right_leg_joint": .systemTeal, "right_foot_joint": .systemTeal,
        ]

        for bone in bones {
            guard let a = worldPos(bone.from), let b = worldPos(bone.to) else { continue }
            let mid = SCNVector3((a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2)
            let length = simd_distance(a, b)

            let cylinder = SCNCylinder(radius: 0.008, height: CGFloat(length))
            cylinder.firstMaterial?.diffuse.contents = bone.color
            cylinder.firstMaterial?.isDoubleSided = true

            let node = SCNNode(geometry: cylinder)
            node.position = mid
            node.simdOrientation = simd_quatf(from: .init(0, 1, 0), to: simd_normalize(b - a))

            sceneView.scene.rootNode.addChildNode(node)
            skeletonNodes.append(node)
        }

        for (name, color) in jointColors {
            guard let p = worldPos(name) else { continue }
            let sphere = SCNSphere(radius: 0.015)
            sphere.firstMaterial?.diffuse.contents = color
            let node = SCNNode(geometry: sphere)
            node.position = SCNVector3(p.x, p.y, p.z)
            sceneView.scene.rootNode.addChildNode(node)
            skeletonNodes.append(node)
        }
    }
}
