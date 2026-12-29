import AVFoundation
import Foundation

enum AudioRecorderError: Error, LocalizedError {
    case permissionDenied
    case failedToStart(String)
    case notRecording

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Microphone permission denied"
        case .failedToStart(let msg):
            return "Failed to start recording: \(msg)"
        case .notRecording:
            return "No active recording"
        }
    }
}

@MainActor
final class AudioRecorderService: NSObject, ObservableObject {
    @Published private(set) var isRecording = false

    private var recorder: AVAudioRecorder?
    private var currentFileName: String?

    static func pendingAudioDirectory() throws -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("PendingAudio", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static func fileURL(for fileName: String) throws -> URL {
        try pendingAudioDirectory().appendingPathComponent(fileName)
    }

    static func deleteAudioFile(named fileName: String) {
        guard let url = try? fileURL(for: fileName) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    func requestPermission() async -> Bool {
        await AVAudioApplication.requestRecordPermission()
    }

    func startRecording(entryId: UUID) async throws -> String {
        guard await requestPermission() else {
            throw AudioRecorderError.permissionDenied
        }

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default)
            try session.setActive(true)
        } catch {
            throw AudioRecorderError.failedToStart(error.localizedDescription)
        }

        let fileName = "\(entryId.uuidString).m4a"
        let url = try Self.fileURL(for: fileName)

        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 16_000.0,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue,
        ]

        do {
            let rec = try AVAudioRecorder(url: url, settings: settings)
            guard rec.record() else {
                throw AudioRecorderError.failedToStart("AVAudioRecorder.record() returned false")
            }
            self.recorder = rec
            self.currentFileName = fileName
            self.isRecording = true
            return fileName
        } catch {
            throw AudioRecorderError.failedToStart(error.localizedDescription)
        }
    }

    func stopRecording() throws -> String {
        guard let rec = recorder, let fileName = currentFileName else {
            throw AudioRecorderError.notRecording
        }
        rec.stop()
        try? AVAudioSession.sharedInstance().setActive(false)
        self.recorder = nil
        self.currentFileName = nil
        self.isRecording = false
        return fileName
    }
}
