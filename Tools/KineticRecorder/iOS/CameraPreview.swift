import SwiftUI
import ARKit
import SceneKit

struct CameraPreview: UIViewRepresentable {
    let sceneView: ARSCNView

    func makeUIView(context: Context) -> ARSCNView {
        sceneView
    }

    func updateUIView(_ view: ARSCNView, context: Context) {}
}
