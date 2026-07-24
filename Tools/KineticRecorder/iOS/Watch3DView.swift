import SwiftUI
import SceneKit

class Watch3DScene: NSObject, ObservableObject {
    let scene = SCNScene()
    private let deviceNode = SCNNode()
    private let accelNode = SCNNode()
    private let gravityNode = SCNNode()
    private var trailNodes: [SCNNode] = []
    private var position = simd_float3(0, 0, 0)
    private var velocity = simd_float3(0, 0, 0)
    private var lastTimestamp: TimeInterval?
    private var lastTrailPos = simd_float3(0, 0, 0)
    private var correctionQuat = simd_quatf(ix: 0, iy: 0, iz: 0, r: 1)

    override init() {
        super.init()
        setupScene()
    }

    private func setupScene() {
        scene.background.contents = UIColor(red: 0.08, green: 0.08, blue: 0.15, alpha: 1)

        addLine(from: simd_float3(-3, 0, 0), to: simd_float3(3, 0, 0), color: UIColor.red.withAlphaComponent(0.3))
        addLine(from: simd_float3(0, -3, 0), to: simd_float3(0, 3, 0), color: UIColor.green.withAlphaComponent(0.3))
        addLine(from: simd_float3(0, 0, -3), to: simd_float3(0, 0, 3), color: UIColor.blue.withAlphaComponent(0.3))
        for i in -3...3 where i != 0 {
            let f = Float(i)
            addLine(from: simd_float3(f, 0, -3), to: simd_float3(f, 0, 3), color: UIColor.red.withAlphaComponent(0.06))
            addLine(from: simd_float3(-3, f, 0), to: simd_float3(3, f, 0), color: UIColor.green.withAlphaComponent(0.06))
            addLine(from: simd_float3(0, f, -3), to: simd_float3(0, f, 3), color: UIColor.blue.withAlphaComponent(0.06))
        }

        // ── Reference scale bar with labels ──
        addLine(from: simd_float3(-1, -2.8, 0), to: simd_float3(1, -2.8, 0), color: UIColor.white.withAlphaComponent(0.5))
        for tick in stride(from: -1.0, through: 1.0, by: 0.5) {
            let f = Float(tick)
            addLine(from: simd_float3(f, -2.9, 0), to: simd_float3(f, -2.7, 0), color: UIColor.white.withAlphaComponent(0.4))
        }
        for (pos, label) in [(-1.0 as Float, "0"), (0.0 as Float, "0.5m"), (1.0 as Float, "1.0m")] {
            let t = SCNText(string: label, extrusionDepth: 0.01)
            t.font = UIFont.systemFont(ofSize: 6)
            t.firstMaterial?.diffuse.contents = UIColor.white
            t.firstMaterial?.emission.contents = UIColor.white
            t.firstMaterial?.lightingModel = .constant
            t.firstMaterial?.isDoubleSided = true
            let tn = SCNNode(geometry: t)
            tn.position = SCNVector3(pos - 0.15, -3.2, 0.05)
            tn.scale = SCNVector3(0.05, 0.05, 0.05)
            scene.rootNode.addChildNode(tn)
        }

        // ── Apple Watch model (real proportions: 45mmH × 38mmW × 10.7mmD) ──
        let w: CGFloat = 0.38
        let h: CGFloat = 0.45
        let d: CGFloat = 0.107

        let body = SCNBox(width: w, height: h, length: d, chamferRadius: 0.05)
        body.firstMaterial?.diffuse.contents = UIColor(white: 0.7, alpha: 1)
        body.firstMaterial?.emission.contents = UIColor(white: 0.3, alpha: 1)
        deviceNode.geometry = body
        scene.rootNode.addChildNode(deviceNode)

        let glass = SCNBox(width: w * 0.7, height: h * 0.75, length: 0.002, chamferRadius: 0.03)
        glass.firstMaterial?.diffuse.contents = UIColor(red: 0.05, green: 0.05, blue: 0.08, alpha: 1)
        glass.firstMaterial?.emission.contents = UIColor(red: 0, green: 0.1, blue: 0.3, alpha: 1)
        let glassNode = SCNNode(geometry: glass)
        glassNode.position = SCNVector3(0, 0, Float(d / 2 + 0.001))
        deviceNode.addChildNode(glassNode)

        let crown = SCNCylinder(radius: 0.02, height: 0.035)
        crown.firstMaterial?.diffuse.contents = UIColor(red: 0.6, green: 0.6, blue: 0.62, alpha: 1)
        crown.firstMaterial?.emission.contents = UIColor(white: 0.1, alpha: 1)
        let cwn = SCNNode(geometry: crown)
        cwn.position = SCNVector3(Float(w / 2 + 0.015), Float(h * 0.15), 0)
        cwn.simdOrientation = simd_quatf(angle: .pi / 2, axis: simd_float3(0, 1, 0))
        deviceNode.addChildNode(cwn)

        let cap = SCNCylinder(radius: 0.022, height: 0.005)
        cap.firstMaterial?.diffuse.contents = UIColor.red
        cap.firstMaterial?.emission.contents = UIColor.red.withAlphaComponent(0.3)
        let capNode = SCNNode(geometry: cap)
        capNode.position = SCNVector3(Float(w / 2 + 0.03), Float(h * 0.15), 0)
        capNode.simdOrientation = simd_quatf(angle: .pi / 2, axis: simd_float3(0, 1, 0))
        deviceNode.addChildNode(capNode)

        let btn = SCNBox(width: 0.025, height: 0.04, length: 0.01, chamferRadius: 0.003)
        btn.firstMaterial?.diffuse.contents = UIColor(red: 0.6, green: 0.6, blue: 0.62, alpha: 1)
        btn.firstMaterial?.emission.contents = UIColor(white: 0.08, alpha: 1)
        let btnNode = SCNNode(geometry: btn)
        btnNode.position = SCNVector3(Float(w / 2 + 0.005), Float(-h * 0.1), 0)
        deviceNode.addChildNode(btnNode)

        // Accel cone (attached to device)
        let accelCone = SCNCone(topRadius: 0, bottomRadius: 0.04, height: 0.6)
        accelCone.firstMaterial?.diffuse.contents = UIColor.red
        accelCone.firstMaterial?.emission.contents = UIColor.red.withAlphaComponent(0.3)
        accelNode.geometry = accelCone
        accelNode.isHidden = true
        scene.rootNode.addChildNode(accelNode)

        // ── Gravity (world-fixed, always down) ──
        let gravCone = SCNCone(topRadius: 0, bottomRadius: 0.03, height: 1.2)
        gravCone.firstMaterial?.diffuse.contents = UIColor.green.withAlphaComponent(0.5)
        gravCone.firstMaterial?.emission.contents = UIColor.green.withAlphaComponent(0.2)
        gravityNode.geometry = gravCone
        gravityNode.position = SCNVector3(0, -0.7, 0)
        gravityNode.simdOrientation = simd_quatf(angle: .pi, axis: simd_float3(1, 0, 0))
        scene.rootNode.addChildNode(gravityNode)

        // ── Fixed camera ──
        let cam = SCNNode()
        cam.camera = SCNCamera()
        cam.camera?.zFar = 100
        cam.camera?.fieldOfView = 60
        cam.position = SCNVector3(4, 2, 8)
        cam.look(at: SCNVector3(0, 0, 0))
        scene.rootNode.addChildNode(cam)

        // ── Lights ──
        let amb = SCNNode()
        amb.light = SCNLight()
        amb.light?.type = .ambient
        amb.light?.color = UIColor(white: 0.4, alpha: 1)
        scene.rootNode.addChildNode(amb)

        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .directional
        key.light?.intensity = 1200
        key.light?.color = UIColor.white
        key.light?.castsShadow = true
        key.position = SCNVector3(3, 6, 8)
        key.look(at: SCNVector3(0, 0, 0))
        scene.rootNode.addChildNode(key)

        let fill = SCNNode()
        fill.light = SCNLight()
        fill.light?.type = .directional
        fill.light?.intensity = 400
        fill.light?.color = UIColor(white: 0.9, alpha: 1)
        fill.position = SCNVector3(-4, 2, -2)
        fill.look(at: SCNVector3(0, 0, 0))
        scene.rootNode.addChildNode(fill)
    }

    private func addLine(from: simd_float3, to: simd_float3, color: UIColor) {
        let src = SCNGeometrySource(vertices: [SCNVector3(from), SCNVector3(to)])
        let el = SCNGeometryElement(indices: [0, 1] as [Int32], primitiveType: .line)
        let g = SCNGeometry(sources: [src], elements: [el])
        g.firstMaterial?.diffuse.contents = color
        g.firstMaterial?.isDoubleSided = true
        g.firstMaterial?.lightingModel = .constant
        scene.rootNode.addChildNode(SCNNode(geometry: g))
    }

    func setWristSide(isLeft: Bool, crownLeft: Bool) {
        var q = simd_quatf(ix: 0, iy: 0, iz: 0, r: 1)
        if !isLeft { q = simd_mul(simd_quatf(angle: .pi, axis: simd_float3(0, 1, 0)), q) }
        if crownLeft { q = simd_mul(simd_quatf(angle: .pi, axis: simd_float3(0, 0, 1)), q) }
        correctionQuat = q
    }

    func update(with motion: WristMotionData) {
        let dt: Double
        if let last = lastTimestamp {
            dt = max(0.005, min(motion.timestamp - last, 0.1))
        } else {
            dt = 0.01
        }
        lastTimestamp = motion.timestamp
        let dt_f = Float(dt)

        let localAccel = simd_float3(Float(motion.acceleration.x), Float(motion.acceleration.y), Float(motion.acceleration.z))

        // Rotate accel to world frame via attitude
        if let att = motion.attitude {
            var q = simd_quatf(ix: Float(att.x), iy: Float(att.y), iz: Float(att.z), r: Float(att.w))
            q = simd_mul(q, correctionQuat)
            let rotFix = simd_quatf(angle: -.pi / 2, axis: simd_float3(1, 0, 0))
            let flipZ = simd_quatf(angle: .pi, axis: simd_float3(0, 1, 0))
            q = simd_mul(q, rotFix)
            q = simd_mul(q, flipZ)
            let worldAccel = simd_act(q, localAccel)
            velocity += worldAccel * dt_f * 15
            position += velocity * dt_f * 8
            deviceNode.simdOrientation = q
        } else {
            velocity += localAccel * dt_f * 15
            position += velocity * dt_f * 8
        }

        // Damp and clamp to keep in camera view
        velocity *= 0.96
        let r: Float = 2.8
        position = simd_clamp(position, simd_float3(-r, -r, -r), simd_float3(r, r, r))

        deviceNode.simdPosition = position

        // ── Trail (continuous line segments) ──
        let dist = simd_distance(position, lastTrailPos)
        if dist > 0.02 {
            let source = SCNGeometrySource(vertices: [SCNVector3(lastTrailPos), SCNVector3(position)])
            let el = SCNGeometryElement(indices: [0, 1] as [Int32], primitiveType: .line)
            let g = SCNGeometry(sources: [source], elements: [el])
            g.firstMaterial?.diffuse.contents = UIColor.white.withAlphaComponent(0.5)
            g.firstMaterial?.emission.contents = UIColor(white: 0.4, alpha: 1)
            g.firstMaterial?.isDoubleSided = true
            g.firstMaterial?.lightingModel = .constant
            let seg = SCNNode(geometry: g)
            scene.rootNode.addChildNode(seg)
            trailNodes.append(seg)
            if trailNodes.count > 500 { trailNodes.removeFirst().removeFromParentNode() }
            lastTrailPos = position
        }

        // ── Accel arrow ──
        let mag = simd_length(velocity)
        if mag > 0.01 {
            accelNode.isHidden = false
            accelNode.simdPosition = position + simd_normalize(velocity) * 0.4
            let scale = min(mag * 2, 2.0)
            accelNode.scale = SCNVector3(1, scale, 1)
            let dir = simd_normalize(velocity)
            accelNode.simdLook(at: position + dir, up: simd_float3(0, 1, 0), localFront: simd_float3(0, -1, 0))
        } else {
            accelNode.isHidden = true
        }
    }

    func reset() {
        trailNodes.forEach { $0.removeFromParentNode() }
        trailNodes.removeAll()
        position = .zero
        velocity = .zero
        lastTrailPos = .zero
        lastTimestamp = nil
        deviceNode.simdPosition = .zero
        deviceNode.simdOrientation = simd_quatf(ix: 0, iy: 0, iz: 0, r: 1)
        accelNode.isHidden = true
    }
}

struct Watch3DSceneView: UIViewRepresentable {
    let scene3D: Watch3DScene
    func makeUIView(context: Context) -> SCNView {
        let v = SCNView()
        v.scene = scene3D.scene
        v.allowsCameraControl = true
        v.autoenablesDefaultLighting = false
        return v
    }
    func updateUIView(_ v: SCNView, context: Context) {}
}

struct WatchMotionView: View {
    @StateObject private var player = WatchDataPlayer()
    @StateObject private var scene3D = Watch3DScene()
    @State private var sliderProgress: Double = 0
    @State private var wrist: WristSide = .left
    @State private var crown: CrownSide = .right
    let fileURL: URL

    enum WristSide: String, CaseIterable { case left = "左腕", right = "右腕" }
    enum CrownSide: String, CaseIterable { case left = "表冠左", right = "表冠右" }

    private var timeRange: String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        let s = player.sessionStart.map { f.string(from: $0) } ?? "?"
        let e = player.sessionEnd.map { f.string(from: $0) } ?? "?"
        return "\(s) → \(e)"
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(fileURL.lastPathComponent).font(.caption).lineLimit(1).padding(.vertical, 6)
            if player.sessionStart != nil {
                Text(timeRange).font(.caption2).foregroundColor(.secondary)
            }
            Watch3DSceneView(scene3D: scene3D)

            HStack(spacing: 20) {
                Picker("", selection: $wrist) {
                    ForEach(WristSide.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented)

                Picker("", selection: $crown) {
                    ForEach(CrownSide.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented)
            }
            .padding(.horizontal, 30)
            .padding(.top, 4)

            VStack(spacing: 8) {
                Slider(value: $sliderProgress, in: 0...1) { editing in
                    if !editing { player.seek(progress: sliderProgress) }
                }.padding(.horizontal)
                Text("Frame \(player.currentIndex + 1)/\(player.totalFrames)").font(.caption2).foregroundColor(.secondary)
                HStack(spacing: 30) {
                    Button(action: { scene3D.reset(); player.seek(to: 0); sliderProgress = 0 }) {
                        Image(systemName: "backward.end.fill")
                    }
                    Button(action: {
                        if player.isPlaying { player.stop() }
                        else {
                            if player.currentIndex >= player.totalFrames - 1 { scene3D.reset(); player.seek(to: 0); sliderProgress = 0 }
                            player.play()
                        }
                    }) {
                        Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill").font(.title)
                    }
                    Button(action: { player.seek(to: max(0, player.totalFrames - 1)); sliderProgress = 1 }) {
                        Image(systemName: "forward.end.fill")
                    }
                }.buttonStyle(.bordered)
            }.padding(.bottom, 30)
        }
        .onAppear { player.load(url: fileURL) }
        .onChange(of: wrist) { scene3D.setWristSide(isLeft: wrist == .left, crownLeft: crown == .left) }
        .onChange(of: crown) { scene3D.setWristSide(isLeft: wrist == .left, crownLeft: crown == .left) }
        .onReceive(player.$currentFrame) { if let f = $0 { scene3D.update(with: f) } }
        .onChange(of: player.currentIndex) { if !player.isPlaying { sliderProgress = player.progress } }
        .onDisappear { player.stop() }
    }
}
