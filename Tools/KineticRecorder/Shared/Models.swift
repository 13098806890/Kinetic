import Foundation

// MARK: - Geometry Types

struct Vector3: Codable, Equatable {
    var x: Double
    var y: Double
    var z: Double

    static let zero = Vector3(x: 0, y: 0, z: 0)
}

struct Quaternion: Codable, Equatable {
    var x: Double
    var y: Double
    var z: Double
    var w: Double

    static let identity = Quaternion(x: 0, y: 0, z: 0, w: 1)
}

struct EulerAngles: Codable, Equatable {
    var roll: Double
    var pitch: Double
    var yaw: Double
}

// MARK: - Watch IMU Data

struct WristMotionData: Codable {
    let timestamp: TimeInterval
    let acceleration: Vector3
    let rotationRate: Vector3
    let attitude: Quaternion?
    let gravity: Vector3?
}

// MARK: - Vision Body Tracking Data

enum JointName: String, Codable, CaseIterable {
    case head, neck, spine, root, hips
    case leftShoulder, leftElbow, leftWrist, leftHand
    case rightShoulder, rightElbow, rightWrist, rightHand
    case leftHip, leftKnee, leftAnkle, leftFoot
    case rightHip, rightKnee, rightAnkle, rightFoot
    case leftEye, rightEye, nose, jaw, chin
    case leftToes, rightToes
    case leftThumb, leftIndex, leftMid, leftRing, leftPinky
    case rightThumb, rightIndex, rightMid, rightRing, rightPinky
    case spine1, spine2, spine3, spine4, spine5, spine6, spine7
    case neck1, neck2, neck3, neck4
    case unknown
}

struct JointPosition: Codable {
    let name: JointName
    let position: Vector3
    let isTracked: Bool
    let confidence: Float
}

struct BodyPoseFrame: Codable {
    let timestamp: TimeInterval
    let joints: [JointPosition]
}

// MARK: - Detection Data

struct BallDetection: Codable {
    let timestamp: TimeInterval
    let boundingBox: CGRect
    let estimatedPosition3D: Vector3?
    let confidence: Float
}

enum CourtType: String, Codable {
    case basketball
    case tennis
    case badminton
    case unknown
}

struct CourtDetection: Codable {
    let type: CourtType
    let confidence: Float
}

struct DetectionFrame: Codable {
    let timestamp: TimeInterval
    let balls: [BallDetection]
    let court: CourtDetection?
}

// MARK: - Fused Output

struct FusedSkeleton: Codable {
    let timestamp: TimeInterval
    let joints: [JointPosition]
    let wristTrajectory: [Vector3]?
}

// MARK: - Recording

enum DeviceType: String, Codable {
    case appleWatch
    case iPhone
}

struct RecordingSession: Codable {
    let id: UUID
    let startDate: Date
    let endDate: Date?
    let deviceType: DeviceType
    let formatVersion: Int
}

struct RecordedDataFile: Codable {
    let session: RecordingSession
    let frames: [CodableFrame]
}

enum CodableFrame: Codable {
    case wrist(WristMotionData)
    case body(BodyPoseFrame)
    case detection(DetectionFrame)
}
