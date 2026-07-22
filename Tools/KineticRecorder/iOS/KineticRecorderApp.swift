import SwiftUI

@main
struct KineticRecorderApp: App {
    @StateObject private var tracker = CameraTracker()
    @State private var isRecording = false
    @State private var status = "Ready"
    @State private var recordings: [URL] = []
    @State private var showList = false

    var body: some Scene {
        WindowGroup {
            ZStack(alignment: .bottom) {
                if showList {
                    RecordingListView(recordings: $recordings)
                } else {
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
                }

                HStack(spacing: 40) {
                    Button(showList ? "Camera" : "List") {
                        showList.toggle()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)

                    if !showList {
                        Button(isRecording ? "Stop" : "Record") {
                            if isRecording {
                                let url = tracker.stopRecording()
                                status = url.map { "Saved \($0.lastPathComponent)" } ?? "No data"
                                loadRecordings()
                            } else {
                                tracker.startRecording()
                                status = "Recording..."
                            }
                            isRecording.toggle()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(isRecording ? .red : .blue)
                        .controlSize(.large)
                    }
                }
                .padding(.bottom, 40)
            }
            .task { loadRecordings() }
        }
    }

    private func loadRecordings() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.fileSizeKey]))
            ?? []
        recordings = files.filter { $0.pathExtension == "jsonl" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }
}

struct RecordingListView: View {
    @Binding var recordings: [URL]

    var body: some View {
        List {
            ForEach(recordings, id: \.self) { url in
                HStack {
                    VStack(alignment: .leading) {
                        Text(url.lastPathComponent).font(.caption).lineLimit(1)
                        if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                            Text("\(size / 1000) KB").font(.caption2).foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                    ShareLink(item: url) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                .swipeActions(edge: .trailing) {
                    Button("Delete", role: .destructive) {
                        try? FileManager.default.removeItem(at: url)
                        recordings.removeAll { $0 == url }
                    }
                }
            }
        }
        .listStyle(.plain)
    }
}
