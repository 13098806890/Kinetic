import Foundation
import WatchConnectivity

class WatchDataReceiver: NSObject, ObservableObject, WCSessionDelegate {
    @Published var watchFiles: [URL] = []
    @Published var receivedFile: URL?

    override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
        loadFiles()
    }

    func loadFiles() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        watchFiles = ((try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.lastPathComponent.hasPrefix("kinetic_watch") }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    // MARK: - WCSessionDelegate

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        if let error { print("WCSession activation failed: \(error)") }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) {}

    func session(_ session: WCSession, didReceive file: WCSessionFile) {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dest = dir.appendingPathComponent(file.fileURL.lastPathComponent)
        try? FileManager.default.removeItem(at: dest)
        try? FileManager.default.moveItem(at: file.fileURL, to: dest)

        DispatchQueue.main.async { [weak self] in
            self?.receivedFile = dest
            self?.loadFiles()
        }
    }
}
