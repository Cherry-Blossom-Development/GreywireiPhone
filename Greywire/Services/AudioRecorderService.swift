import AVFoundation
import Combine

/// Service for recording audio using AVAudioRecorder.
@MainActor
@Observable
final class AudioRecorderService: NSObject {
    static let shared = AudioRecorderService()

    var isRecording = false
    var isPaused = false
    var recordingDuration: TimeInterval = 0
    var audioLevel: Float = 0
    var errorMessage: String?

    /// URL of the last recorded file
    var recordedFileURL: URL?

    private var audioRecorder: AVAudioRecorder?
    private var timer: Timer?
    private var startTime: Date?
    private var pausedDuration: TimeInterval = 0

    private override init() {
        super.init()
    }

    /// Request microphone permission
    func requestPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    /// Check if we have microphone permission
    func hasPermission() -> Bool {
        AVAudioApplication.shared.recordPermission == .granted
    }

    /// Start recording to a temporary file
    func startRecording() {
        guard !isRecording else { return }

        errorMessage = nil

        // Set up audio session
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothA2DP])
            try session.setActive(true)
        } catch {
            errorMessage = "Could not set up audio session"
            return
        }

        // Create temp file URL
        let tempDir = FileManager.default.temporaryDirectory
        let filename = "recording_\(UUID().uuidString).m4a"
        let url = tempDir.appendingPathComponent(filename)
        recordedFileURL = url

        // Recording settings (AAC in M4A container)
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 2,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]

        do {
            audioRecorder = try AVAudioRecorder(url: url, settings: settings)
            audioRecorder?.delegate = self
            audioRecorder?.isMeteringEnabled = true
            audioRecorder?.prepareToRecord()
            audioRecorder?.record()

            isRecording = true
            isPaused = false
            recordingDuration = 0
            pausedDuration = 0
            startTime = Date()

            startTimer()
        } catch {
            errorMessage = "Could not start recording"
            recordedFileURL = nil
        }
    }

    /// Pause the recording
    func pauseRecording() {
        guard isRecording, !isPaused else { return }

        audioRecorder?.pause()
        isPaused = true
        stopTimer()

        // Store duration so far
        if let start = startTime {
            pausedDuration += Date().timeIntervalSince(start)
        }
    }

    /// Resume a paused recording
    func resumeRecording() {
        guard isRecording, isPaused else { return }

        audioRecorder?.record()
        isPaused = false
        startTime = Date()
        startTimer()
    }

    /// Stop recording and return the file URL
    func stopRecording() -> URL? {
        guard isRecording else { return nil }

        stopTimer()
        audioRecorder?.stop()
        audioRecorder = nil

        isRecording = false
        isPaused = false

        // Calculate final duration
        if let start = startTime, !isPaused {
            recordingDuration = pausedDuration + Date().timeIntervalSince(start)
        } else {
            recordingDuration = pausedDuration
        }

        // Deactivate audio session
        try? AVAudioSession.sharedInstance().setActive(false)

        return recordedFileURL
    }

    /// Cancel recording and delete the file
    func cancelRecording() {
        stopTimer()
        audioRecorder?.stop()
        audioRecorder = nil

        isRecording = false
        isPaused = false
        recordingDuration = 0
        audioLevel = 0

        // Delete temp file
        if let url = recordedFileURL {
            try? FileManager.default.removeItem(at: url)
        }
        recordedFileURL = nil

        try? AVAudioSession.sharedInstance().setActive(false)
    }

    /// Clean up a recorded file after upload
    func cleanupRecording() {
        if let url = recordedFileURL {
            try? FileManager.default.removeItem(at: url)
        }
        recordedFileURL = nil
        recordingDuration = 0
    }

    // MARK: - Timer

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.updateMeters()
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func updateMeters() {
        guard let recorder = audioRecorder, isRecording, !isPaused else {
            audioLevel = 0
            return
        }

        recorder.updateMeters()
        let db = recorder.averagePower(forChannel: 0)
        // Convert dB to linear scale (0-1)
        // dB range is typically -160 to 0
        let linear = pow(10, db / 20)
        audioLevel = min(1.0, max(0.0, linear * 2))

        // Update duration
        if let start = startTime {
            recordingDuration = pausedDuration + Date().timeIntervalSince(start)
        }
    }
}

// MARK: - AVAudioRecorderDelegate

extension AudioRecorderService: AVAudioRecorderDelegate {
    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        Task { @MainActor in
            if !flag {
                errorMessage = "Recording failed"
                recordedFileURL = nil
            }
        }
    }

    nonisolated func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        Task { @MainActor in
            errorMessage = error?.localizedDescription ?? "Encoding error"
            recordedFileURL = nil
        }
    }
}
