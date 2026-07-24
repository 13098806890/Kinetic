import SwiftUI
import WatchConnectivity
import Combine

class WatchSessionManager: NSObject, WCSessionDelegate, ObservableObject {
    @Published var isPhoneReachable = false

    override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        DispatchQueue.main.async {
            self.isPhoneReachable = session.isReachable
        }
        if let error {
            print("WCSession activation error: \(error)")
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.isPhoneReachable = session.isReachable
        }
    }

    func transferFile(_ url: URL) {
        guard WCSession.default.activationState == .activated else {
            print("Cannot transfer: session not activated")
            return
        }
        WCSession.default.transferFile(url, metadata: ["type": "watch"])
    }
}

@main
struct KineticRecorderWatchApp: App {
    @StateObject private var collector = MotionDataCollector()
    @StateObject private var sessionManager = WatchSessionManager()
    @State private var isRecording = false
    @State private var recordedFileURL: URL?
    @State private var status = "Ready"

    var body: some Scene {
        WindowGroup {
            VStack(spacing: 12) {
                Text("Kinetic Recorder")
                    .font(.headline)

                Text(status)
                    .font(.caption)
                    .foregroundColor(.secondary)

                if !sessionManager.isPhoneReachable {
                    Text("iPhone not connected")
                        .font(.caption2)
                        .foregroundColor(.orange)
                }

                Button(isRecording ? "Stop" : "Record") {
                    if isRecording {
                        recordedFileURL = collector.stopRecording()
                        if recordedFileURL != nil {
                            sessionManager.transferFile(recordedFileURL!)
                            status = sessionManager.isPhoneReachable
                                ? "Saved + sent to iPhone"
                                : "Saved (queued for later)"
                        } else {
                            status = "No data"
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

                if let url = recordedFileURL {
                    ShareLink(item: url) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding()
        }
    }
}
