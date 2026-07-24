import SwiftUI
import WatchConnectivity

@main
struct KineticRecorderWatchApp: App {
    @StateObject private var collector = MotionDataCollector()
    @State private var isRecording = false
    @State private var recordedFileURL: URL?
    @State private var status = "Ready"

    init() {
        if WCSession.isSupported() {
            WCSession.default.activate()
        }
    }

    var body: some Scene {
        WindowGroup {
            VStack(spacing: 12) {
                Text("Kinetic Recorder")
                    .font(.headline)

                Text(status)
                    .font(.caption)
                    .foregroundColor(.secondary)

                Button(isRecording ? "Stop" : "Record") {
                    if isRecording {
                        recordedFileURL = collector.stopRecording()
                        status = recordedFileURL != nil ? "Saved" : "No data"
                        if let url = recordedFileURL {
                            transferToPhone(url)
                        }
                    } else {
                        recordedFileURL = nil
                        collector.startRecording()
                        status = "Recording..."
                    }
                    isRecording.toggle()
                }
                .buttonStyle(.borderedProminent)
                .tint(isRecording ? .red : .blue)

                if recordedFileURL != nil {
                    ShareLink(item: recordedFileURL!) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding()
        }
    }

    private func transferToPhone(_ url: URL) {
        guard WCSession.default.activationState == .activated else {
            status = "Saved (iPhone not connected)"
            return
        }
        WCSession.default.transferFile(url, metadata: ["type": "watch"])
        status = "Saved + sent to iPhone"
    }
}
