import Foundation

enum RecordingWriter {

    static func write(session: RecordingSession, frames: [CodableFrame]) -> URL? {
        let prefix: String
        switch session.deviceType {
        case .appleWatch: prefix = "kinetic_watch"
        case .iPhone: prefix = "kinetic_vision"
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd_HHmmss"
        let ts = formatter.string(from: session.startDate)
        let filename = "\(prefix)_\(ts).jsonl"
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
