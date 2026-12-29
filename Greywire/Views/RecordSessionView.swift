import SwiftUI

/// Record a new session directly in the app.
struct RecordSessionView: View {
    @State private var recorder = AudioRecorderService.shared
    @State private var hasPermission = false
    @State private var showUploadView = false
    @State private var recordedURL: URL?
    @Environment(\.dismiss) private var dismiss

    let onRecorded: (URL) -> Void
    let onSessionExpired: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            if !hasPermission {
                permissionView
            } else if recorder.isRecording {
                recordingView
            } else if let _ = recordedURL {
                reviewView
            } else {
                startView
            }

            Spacer()

            if let error = recorder.errorMessage {
                Text(error)
                    .font(.greywireCaption)
                    .foregroundStyle(Color.red)
                    .padding(.bottom, 16)
            }
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.greywireBg)
        .navigationTitle("Record Session")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.greywireSurface, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    recorder.cancelRecording()
                    dismiss()
                }
                .foregroundStyle(Color.greywireMuted)
            }
        }
        .task {
            hasPermission = recorder.hasPermission()
            if !hasPermission {
                hasPermission = await recorder.requestPermission()
            }
        }
        .accessibilityIdentifier("record-session-screen")
    }

    // MARK: - Permission View

    private var permissionView: some View {
        VStack(spacing: 16) {
            Image(systemName: "mic.slash")
                .font(.system(size: 64))
                .foregroundStyle(Color.greywireMuted)

            Text("Microphone Access Required")
                .font(.greywireHeadline)
                .foregroundStyle(Color.greywireText)

            Text("To record sessions, please allow microphone access in Settings.")
                .font(.greywireBody)
                .foregroundStyle(Color.greywireMuted)
                .multilineTextAlignment(.center)

            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            } label: {
                Text("Open Settings")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireCopper)
            }
            .padding(.top, 8)
        }
    }

    // MARK: - Start View

    private var startView: some View {
        VStack(spacing: 24) {
            // Microphone icon
            Circle()
                .fill(Color.greywireSurface)
                .frame(width: 120, height: 120)
                .overlay {
                    Image(systemName: "mic.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(Color.greywireCopper)
                }

            Text("Ready to Record")
                .font(.greywireHeadline)
                .foregroundStyle(Color.greywireText)

            Text("Tap the button below to start recording your session.")
                .font(.greywireBody)
                .foregroundStyle(Color.greywireMuted)
                .multilineTextAlignment(.center)

            // Record button
            Button {
                recorder.startRecording()
            } label: {
                Circle()
                    .fill(Color.greywireCopper)
                    .frame(width: 80, height: 80)
                    .overlay {
                        Circle()
                            .fill(Color.greywireOnCopper)
                            .frame(width: 32, height: 32)
                    }
            }
            .accessibilityIdentifier("start-recording-button")
            .padding(.top, 16)
        }
    }

    // MARK: - Recording View

    private var recordingView: some View {
        VStack(spacing: 24) {
            // Level meter
            ZStack {
                Circle()
                    .stroke(Color.greywireLine, lineWidth: 4)
                    .frame(width: 160, height: 160)

                Circle()
                    .trim(from: 0, to: CGFloat(recorder.audioLevel))
                    .stroke(Color.greywireCopper, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .frame(width: 160, height: 160)
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.1), value: recorder.audioLevel)

                VStack(spacing: 4) {
                    Image(systemName: "waveform")
                        .font(.system(size: 32))
                        .foregroundStyle(Color.greywireCopper)

                    Text(formatDuration(recorder.recordingDuration))
                        .font(.plexMono(24, weight: .medium))
                        .foregroundStyle(Color.greywireText)
                        .monospacedDigit()
                }
            }

            Text(recorder.isPaused ? "Paused" : "Recording...")
                .font(.greywireBody)
                .foregroundStyle(recorder.isPaused ? Color.greywireMuted : Color.greywireCopper)

            // Controls
            HStack(spacing: 32) {
                // Cancel
                Button {
                    recorder.cancelRecording()
                } label: {
                    VStack(spacing: 4) {
                        Circle()
                            .fill(Color.greywireSurface)
                            .frame(width: 56, height: 56)
                            .overlay {
                                Image(systemName: "xmark")
                                    .font(.title2)
                                    .foregroundStyle(Color.greywireMuted)
                            }
                        Text("Cancel")
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireMuted)
                    }
                }
                .accessibilityIdentifier("cancel-recording-button")

                // Pause/Resume
                Button {
                    if recorder.isPaused {
                        recorder.resumeRecording()
                    } else {
                        recorder.pauseRecording()
                    }
                } label: {
                    VStack(spacing: 4) {
                        Circle()
                            .fill(Color.greywireSurface)
                            .frame(width: 56, height: 56)
                            .overlay {
                                Image(systemName: recorder.isPaused ? "play.fill" : "pause.fill")
                                    .font(.title2)
                                    .foregroundStyle(Color.greywireText)
                            }
                        Text(recorder.isPaused ? "Resume" : "Pause")
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireMuted)
                    }
                }
                .accessibilityIdentifier("pause-recording-button")

                // Stop
                Button {
                    recordedURL = recorder.stopRecording()
                } label: {
                    VStack(spacing: 4) {
                        Circle()
                            .fill(Color.greywireCopper)
                            .frame(width: 56, height: 56)
                            .overlay {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(Color.greywireOnCopper)
                                    .frame(width: 20, height: 20)
                            }
                        Text("Stop")
                            .font(.greywireCaption)
                            .foregroundStyle(Color.greywireMuted)
                    }
                }
                .accessibilityIdentifier("stop-recording-button")
            }
        }
    }

    // MARK: - Review View

    private var reviewView: some View {
        VStack(spacing: 24) {
            // Success icon
            Circle()
                .fill(Color.greywireSignal.opacity(0.2))
                .frame(width: 120, height: 120)
                .overlay {
                    Image(systemName: "checkmark")
                        .font(.system(size: 48))
                        .foregroundStyle(Color.greywireSignal)
                }

            Text("Recording Complete")
                .font(.greywireHeadline)
                .foregroundStyle(Color.greywireText)

            Text(formatDuration(recorder.recordingDuration))
                .font(.plexMono(32, weight: .medium))
                .foregroundStyle(Color.greywireText)

            HStack(spacing: 16) {
                // Discard
                Button {
                    recorder.cancelRecording()
                    recordedURL = nil
                } label: {
                    Text("Discard")
                        .font(.spaceGrotesk(16, weight: .medium))
                        .foregroundStyle(Color.greywireMuted)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(
                            Capsule()
                                .strokeBorder(Color.greywireLine, lineWidth: 1)
                        )
                }
                .accessibilityIdentifier("discard-recording-button")

                // Continue to upload
                Button {
                    if let url = recordedURL {
                        onRecorded(url)
                        dismiss()
                    }
                } label: {
                    Text("Continue")
                        .font(.spaceGrotesk(16, weight: .medium))
                        .foregroundStyle(Color.greywireOnCopper)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(Capsule().fill(Color.greywireCopper))
                }
                .accessibilityIdentifier("continue-recording-button")
            }
            .padding(.top, 16)
        }
    }

    // MARK: - Helpers

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%d:%02d", mins, secs)
    }
}
