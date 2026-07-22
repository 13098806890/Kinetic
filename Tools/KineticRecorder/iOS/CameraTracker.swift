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
        let def = skeleton.definition
        let jointNames = skeleton.definition.jointNames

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
        case ARSkeleton.JointName.head.rawValue: return .head
        case ARSkeleton.JointName.neck.rawValue: return .neck
        case ARSkeleton.JointName.spine.rawValue: return .spine
        case ARSkeleton.JointName.root.rawValue: return .root
        case ARSkeleton.JointName.leftShoulder.rawValue: return .leftShoulder
        case ARSkeleton.JointName.leftArm.rawValue: return .leftElbow
        case ARSkeleton.JointName.leftForearm.rawValue: return .leftWrist
        case ARSkeleton.JointName.leftHand.rawValue: return .leftHand
        case ARSkeleton.JointName.rightShoulder.rawValue: return .rightShoulder
        case ARSkeleton.JointName.rightArm.rawValue: return .rightElbow
        case ARSkeleton.JointName.rightForearm.rawValue: return .rightWrist
        case ARSkeleton.JointName.rightHand.rawValue: return .rightHand
        case ARSkeleton.JointName.leftHip.rawValue: return .leftHip
        case ARSkeleton.JointName.leftLeg.rawValue: return .leftKnee
        case ARSkeleton.JointName.leftFoot.rawValue: return .leftFoot
        case ARSkeleton.JointName.rightHip.rawValue: return .rightHip
        case ARSkeleton.JointName.rightLeg.rawValue: return .rightKnee
        case ARSkeleton.JointName.rightFoot.rawValue: return .rightFoot
        default: return .head
        }
    }
}

// MARK: - 3D Skeleton Rendering

extension CameraTracker {
    private func updateSkeletonNodes(anchor: ARBodyAnchor) {
        clearSkeleton()
        let skeleton = anchor.skeleton
        let def = skeleton.definition

        func idx(_ name: ARSkeleton.JointName) -> Int { def.index(for: name) }

        typealias J = ARSkeleton.JointName

        let bones: [(J, J, UIColor)] = [
            (.neck, .head, .systemYellow),
            (.leftShoulder, .neck, .systemOrange), (.rightShoulder, .neck, .systemOrange),
            (.leftShoulder, .leftArm, .systemGreen), (.leftArm, .leftForearm, .systemGreen), (.leftForearm, .leftHand, .systemGreen),
            (.rightShoulder, .rightArm, .systemBlue), (.rightArm, .rightForearm, .systemBlue), (.rightForearm, .rightHand, .systemBlue),
            (.leftShoulder, .leftHip, .systemPurple), (.rightShoulder, .rightHip, .systemPurple),
            (.spine, .root, .systemPurple),
            (.leftHip, .leftLeg, .systemRed), (.leftLeg, .leftFoot, .systemRed),
            (.rightHip, .rightLeg, .systemTeal), (.rightLeg, .rightFoot, .systemTeal),
        ]

        let jointColors: [J: UIColor] = [
            .head: .systemYellow, .neck: .systemYellow,
            .leftShoulder: .systemOrange, .leftArm: .systemGreen, .leftForearm: .systemGreen, .leftHand: .systemGreen,
            .rightShoulder: .systemOrange, .rightArm: .systemBlue, .rightForearm: .systemBlue, .rightHand: .systemBlue,
            .root: .systemPurple, .spine: .systemPurple,
            .leftHip: .systemPurple, .leftLeg: .systemRed, .leftFoot: .systemRed,
            .rightHip: .systemPurple, .rightLeg: .systemTeal, .rightFoot: .systemTeal,
        ]

        func pos(_ joint: J) -> SIMD3<Float> {
            let t = skeleton.jointModelTransforms[idx(joint)]
            return SIMD3(t.columns.3.x, t.columns.3.y, t.columns.3.z)
        }

        for (from, to, color) in bones {
            guard skeleton.isJointTracked(idx(from)), skeleton.isJointTracked(idx(to)) else { continue }
            let a = pos(from), b = pos(to)
            let mid = SCNVector3((a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2)
            let length = simd_distance(a, b)

            let cylinder = SCNCylinder(radius: 0.008, height: CGFloat(length))
            cylinder.firstMaterial?.diffuse.contents = color
            cylinder.firstMaterial?.isDoubleSided = true

            let node = SCNNode(geometry: cylinder)
            node.position = mid
            node.look(at: SCNVector3(b.x, b.y, b.z))

            sceneView.scene.rootNode.addChildNode(node)
            skeletonNodes.append(node)
        }

        for name in jointColors.keys {
            guard skeleton.isJointTracked(idx(name)) else { continue }
            let p = pos(name)
            let sphere = SCNSphere(radius: 0.015)
            sphere.firstMaterial?.diffuse.contents = jointColors[name] ?? .white
            let node = SCNNode(geometry: sphere)
            node.position = SCNVector3(p.x, p.y, p.z)
            sceneView.scene.rootNode.addChildNode(node)
            skeletonNodes.append(node)
        }
    }
}
