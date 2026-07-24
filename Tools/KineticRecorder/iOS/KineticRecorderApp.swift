import SwiftUI

@main
struct KineticRecorderApp: App {
    @StateObject private var tracker = CameraTracker()
    @StateObject private var watchReceiver = WatchDataReceiver()
    @State private var isRecording = false
    @State private var status = "Ready"
    @State private var showList = false
    @State private var selectedTab: RecordingTab = .iphone
    @State private var selectedWatchFile: URL?

    enum RecordingTab: String, CaseIterable {
        case iphone = "iPhone"
        case watch = "Watch"
        case all = "All"

        func matches(_ filename: String) -> Bool {
            switch self {
            case .iphone: return filename.hasPrefix("kinetic_vision")
            case .watch:  return filename.hasPrefix("kinetic_watch")
            case .all:    return true
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            ZStack(alignment: .bottom) {
                if showList {
                    recordingListView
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

                VStack(spacing: 8) {
                    if showList {
                        Picker("Source", selection: $selectedTab) {
                            ForEach(RecordingTab.allCases, id: \.self) { tab in
                                Text(tab.rawValue).tag(tab)
                            }
                        }
                        .pickerStyle(.segmented)
                        .padding(.horizontal)
                    }

                    HStack(spacing: 30) {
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
                }
                .padding(.bottom, 30)
            }
            .onReceive(watchReceiver.$receivedFile) { url in
                if url != nil {
                    status = "Received Watch recording"
                }
            }
            .onChange(of: selectedTab) {
                watchReceiver.loadFiles()
            }
            .fullScreenCover(isPresented: .init(
                get: { selectedWatchFile != nil },
                set: { if !$0 { selectedWatchFile = nil } }
            )) {
                if let url = selectedWatchFile {
                    WatchMotionView(fileURL: url)
                        .overlay(alignment: .topLeading) {
                            Button(action: { selectedWatchFile = nil }) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.title)
                                    .foregroundColor(.white)
                                    .padding()
                            }
                        }
                }
            }
        }
    }

    private var recordingListView: some View {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let all = ((try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "jsonl" }
            .filter { selectedTab.matches($0.lastPathComponent) }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }

        return List {
            ForEach(all, id: \.self) { url in
                let isWatch = url.lastPathComponent.hasPrefix("kinetic_watch")
                Button {
                    if isWatch {
                        selectedWatchFile = url
                    }
                } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(url.lastPathComponent).font(.caption).lineLimit(1)
                            if let time = timeFromFilename(url.lastPathComponent) {
                                Text(time).font(.caption2).foregroundColor(.secondary)
                            }
                        }
                        Spacer()
                        if isWatch {
                            Image(systemName: "play.rectangle")
                                .foregroundColor(.blue)
                        }
                        ShareLink(item: url) {
                            Image(systemName: "square.and.arrow.up")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                .swipeActions(edge: .trailing) {
                    Button("Delete", role: .destructive) {
                        try? FileManager.default.removeItem(at: url)
                    }
                }
            }
        }
        .listStyle(.plain)
    }

    private func timeFromFilename(_ name: String) -> String? {
        let parts = name.replacingOccurrences(of: ".jsonl", with: "").components(separatedBy: "_")
        guard parts.count == 4 else { return nil }
        let date = parts[2], time = parts[3]
        guard time.count == 6 else { return nil }
        let h = time.prefix(2), m = time.dropFirst(2).prefix(2), s = time.dropFirst(4)
        return "\(date.prefix(4))/\(date.dropFirst(4).prefix(2))/\(date.dropFirst(6)) \(h):\(m):\(s)"
    }
}
