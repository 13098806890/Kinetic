import SwiftUI

@main
struct KineticRecorderApp: App {
    @StateObject private var tracker = CameraTracker()
    @State private var isRecording = false
    @State private var recordedFileURL: URL?
    @State private var status = "Ready"

    var body: some Scene {
        WindowGroup {
            ZStack(alignment: .bottom) {
                CameraPreview(sceneView: tracker.sceneView)
                    .ignoresSafeArea()
                    .overlay(alignment: .top) {
                        Text(status)
                            .font(.headline)
                            .padding(8)
                            .background(.ultraThinMaterial)
                            .clipShape(Capsule())
                            .padding(.top)
                    }

                HStack(spacing: 40) {
                    Button(isRecording ? "Stop" : "Record") {
                        if isRecording {
                            recordedFileURL = tracker.stopRecording()
                            status = recordedFileURL.map { "Saved \($0.lastPathComponent)" }
                                     ?? "No frames recorded"
                        } else {
                            recordedFileURL = nil
                            tracker.startRecording()
                            status = "Recording..."
                        }
                        isRecording.toggle()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(isRecording ? .red : .blue)
                    .controlSize(.large)

                    Button {
                        tracker.switchCamera()
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath.camera")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)

                    if let url = recordedFileURL {
                        ShareLink(item: url) {
                            Image(systemName: "square.and.arrow.up")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                    }
                }
                .padding(.bottom, 40)
            }
        }
    }
}
