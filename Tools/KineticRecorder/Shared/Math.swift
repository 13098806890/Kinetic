import Foundation

enum KinematicMath {

    // MARK: - Quaternion

    static func quaternionFromEuler(roll: Double, pitch: Double, yaw: Double) -> Quaternion {
        let cr = cos(roll * 0.5)
        let sr = sin(roll * 0.5)
        let cp = cos(pitch * 0.5)
        let sp = sin(pitch * 0.5)
        let cy = cos(yaw * 0.5)
        let sy = sin(yaw * 0.5)
        return Quaternion(
            x: sr * cp * cy - cr * sp * sy,
            y: cr * sp * cy + sr * cp * sy,
            z: cr * cp * sy - sr * sp * cy,
            w: cr * cp * cy + sr * sp * sy
        )
    }

    static func multiplyQuaternions(_ q1: Quaternion, _ q2: Quaternion) -> Quaternion {
        Quaternion(
            x: q1.w * q2.x + q1.x * q2.w + q1.y * q2.z - q1.z * q2.y,
            y: q1.w * q2.y - q1.x * q2.z + q1.y * q2.w + q1.z * q2.x,
            z: q1.w * q2.z + q1.x * q2.y - q1.y * q2.x + q1.z * q2.w,
            w: q1.w * q2.w - q1.x * q2.x - q1.y * q2.y - q1.z * q2.z
        )
    }

    static func rotateVector(_ vector: Vector3, by quaternion: Quaternion) -> Vector3 {
        let qv = Quaternion(x: vector.x, y: vector.y, z: vector.z, w: 0)
        let qConj = Quaternion(x: -quaternion.x, y: -quaternion.y, z: -quaternion.z, w: quaternion.w)
        let result = multiplyQuaternions(multiplyQuaternions(quaternion, qv), qConj)
        return Vector3(x: result.x, y: result.y, z: result.z)
    }

    // MARK: - Vector

    static func dot(_ a: Vector3, _ b: Vector3) -> Double {
        a.x * b.x + a.y * b.y + a.z * b.z
    }

    static func cross(_ a: Vector3, _ b: Vector3) -> Vector3 {
        Vector3(
            x: a.y * b.z - a.z * b.y,
            y: a.z * b.x - a.x * b.z,
            z: a.x * b.y - a.y * b.x
        )
    }

    static func magnitude(_ v: Vector3) -> Double {
        sqrt(dot(v, v))
    }

    static func normalize(_ v: Vector3) -> Vector3 {
        let mag = magnitude(v)
        guard mag > 0 else { return .zero }
        return Vector3(x: v.x / mag, y: v.y / mag, z: v.z / mag)
    }

    static func lerp(_ a: Vector3, _ b: Vector3, t: Double) -> Vector3 {
        Vector3(
            x: a.x + (b.x - a.x) * t,
            y: a.y + (b.y - a.y) * t,
            z: a.z + (b.z - a.z) * t
        )
    }

}
