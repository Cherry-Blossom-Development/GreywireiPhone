import SwiftUI
import UniformTypeIdentifiers

/// Upload a new session recording.
struct SessionUploadView: View {
    @State private var viewModel = SessionUploadViewModel()
    @State private var showFilePicker = false
    @State private var showDatePicker = false
    @Environment(\.dismiss) private var dismiss

    /// Optional pre-recorded file from RecordSessionView
    var recordedURL: URL?

    let onUploaded: (Session?) -> Void
    let onShowPaywall: (String) -> Void
    let onSessionExpired: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Spacer().frame(height: 24)

                Eyebrow("Sessions")
                Text("Upload a recording")
                    .font(.greywireHeadline)
                    .foregroundStyle(Color.greywireText)
                    .accessibilityAddTraits(.isHeader)

                Spacer().frame(height: 8)

                Text("MP3, WAV, M4A, FLAC, OGG and other audio files, up to 100 MB.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)

                Spacer().frame(height: 24)

                // File picker card
                fileCard

                Spacer().frame(height: 20)

                // Name field with suggestions
                VStack(alignment: .leading, spacing: 8) {
                    GreywireTextField(
                        label: "Name",
                        text: Binding(
                            get: { viewModel.name },
                            set: { viewModel.setName($0) }
                        ),
                        isEnabled: !viewModel.isUploading,
                        placeholder: "Untitled Session"
                    )
                    .accessibilityIdentifier("session-name-input")

                    // Suggestions dropdown
                    if !viewModel.nameSuggestions.isEmpty {
                        Menu {
                            ForEach(viewModel.nameSuggestions, id: \.self) { suggestion in
                                Button(suggestion) {
                                    viewModel.name = suggestion
                                    viewModel.nameTyped = true
                                }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "lightbulb")
                                    .font(.caption)
                                Text("Suggestions")
                                    .font(.greywireCaption)
                                Image(systemName: "chevron.down")
                                    .font(.caption2)
                            }
                            .foregroundStyle(Color.greywireCopper)
                        }
                        .disabled(viewModel.isUploading)
                        .accessibilityIdentifier("name-suggestions-menu")
                    }
                }

                Spacer().frame(height: 20)

                // Type picker
                Text("Type")
                    .font(.greywireCaption)
                    .foregroundStyle(Color.greywireMuted)
                    .padding(.bottom, 8)

                HStack(spacing: 8) {
                    ForEach(UploadType.allCases, id: \.self) { type in
                        ChoiceButton(
                            label: type.label,
                            selected: viewModel.uploadType == type,
                            enabled: !viewModel.isUploading
                        ) {
                            viewModel.setType(type)
                        }
                        .accessibilityIdentifier("upload-type-\(type.rawValue)")
                    }
                }

                Spacer().frame(height: 20)

                // Band or instrument picker
                if viewModel.uploadType == .band && !viewModel.bands.isEmpty {
                    bandPicker
                    Spacer().frame(height: 20)
                } else if viewModel.uploadType == .individual && !viewModel.instruments.isEmpty {
                    instrumentPicker
                    Spacer().frame(height: 20)
                }

                // Recording date
                Text("Recorded")
                    .font(.greywireCaption)
                    .foregroundStyle(Color.greywireMuted)
                    .padding(.bottom, 8)

                HStack {
                    Text(formatDate(viewModel.recordedAt))
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireText)
                        .accessibilityIdentifier("recorded-date")

                    Spacer()

                    GreywireGhostButton(
                        title: "Change",
                        action: { showDatePicker = true },
                        isEnabled: !viewModel.isUploading
                    )
                    .accessibilityIdentifier("recorded-date-button")
                }

                // Error message
                if let error = viewModel.errorMessage {
                    Spacer().frame(height: 16)
                    Text(error)
                        .font(.greywireBody)
                        .foregroundStyle(Color.red)
                        .accessibilityIdentifier("upload-error")
                }

                Spacer().frame(height: 24)

                // Upload button
                GreywireButton(
                    title: viewModel.isUploading ? "Uploading..." : "Upload",
                    action: {
                        Task { await viewModel.upload() }
                    },
                    isLoading: viewModel.isUploading,
                    isEnabled: viewModel.canUpload
                )
                .accessibilityIdentifier("upload-submit-button")

                if viewModel.isUploading {
                    Spacer().frame(height: 8)
                    Text("The server prepares the recording for playback before it's saved, which can take a minute for long files.")
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)
                }

                Spacer().frame(height: 40)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: 632, alignment: .center)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.greywireBg)
        .navigationTitle("Upload")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.greywireBg, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .navigationBarBackButtonHidden(viewModel.isUploading)
        .accessibilityIdentifier("upload-screen")
        .fileImporter(
            isPresented: $showFilePicker,
            allowedContentTypes: [.audio],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    Task { await viewModel.pick(url: url) }
                }
            case .failure:
                viewModel.errorMessage = "Couldn't open that file"
            }
        }
        .sheet(isPresented: $showDatePicker) {
            RecordedDatePicker(
                selectedDate: $viewModel.recordedAt,
                onDone: { showDatePicker = false }
            )
        }
        .task {
            await viewModel.load()
            // If a recording was passed in, set it as the picked file
            if let recordedURL {
                viewModel.setRecording(url: recordedURL)
            }
        }
        .onChange(of: viewModel.sessionExpired) { _, expired in
            if expired {
                onSessionExpired()
            }
        }
        .onChange(of: viewModel.uploadedSession) { _, session in
            if session != nil {
                onUploaded(session)
            }
        }
        .onChange(of: viewModel.paywallMessage) { _, message in
            if let message {
                viewModel.paywallShown()
                onShowPaywall(message)
            }
        }
        .onDisappear {
            viewModel.discard()
        }
    }

    private var fileCard: some View {
        GreywireCard {
            HStack(spacing: 12) {
                Image(systemName: "waveform")
                    .font(.system(size: 24))
                    .foregroundStyle(viewModel.picked != nil ? Color.greywireCopper : Color.greywireMuted)

                VStack(alignment: .leading, spacing: 2) {
                    if viewModel.isPreparing {
                        Text("Opening the file...")
                            .font(.greywireBody)
                            .foregroundStyle(Color.greywireMuted)
                    } else if let picked = viewModel.picked {
                        Text(picked.fileName)
                            .font(.greywireTitle)
                            .foregroundStyle(Color.greywireText)
                            .lineLimit(2)
                        Text(formatFileSize(picked.size))
                            .font(.greywireMonoSmall)
                            .foregroundStyle(Color.greywireMuted)
                    } else {
                        Text("No file chosen")
                            .font(.greywireBody)
                            .foregroundStyle(Color.greywireMuted)
                    }
                }

                Spacer()
            }
            .accessibilityIdentifier("upload-file-card")

            Spacer().frame(height: 16)

            GreywireGhostButton(
                title: viewModel.picked == nil ? "Choose audio file" : "Choose a different file",
                action: { showFilePicker = true },
                isEnabled: !viewModel.isUploading && !viewModel.isPreparing
            )
            .accessibilityIdentifier("choose-file-button")
        }
    }

    private var bandPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Band")
                .font(.greywireCaption)
                .foregroundStyle(Color.greywireMuted)

            Menu {
                Button("No band") {
                    viewModel.setBand(nil)
                }
                ForEach(viewModel.bands) { band in
                    Button(band.name) {
                        viewModel.setBand(band.id)
                    }
                }
            } label: {
                HStack {
                    Text(viewModel.bands.first { $0.id == viewModel.bandId }?.name ?? "No band")
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireText)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.caption)
                        .foregroundStyle(Color.greywireMuted)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(Color.greywireSurface)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color.greywireLine, lineWidth: 1)
                )
            }
            .disabled(viewModel.isUploading)
            .accessibilityIdentifier("band-picker")
        }
    }

    private var instrumentPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Instrument (optional)")
                .font(.greywireCaption)
                .foregroundStyle(Color.greywireMuted)

            Menu {
                Button("No instrument") {
                    viewModel.instrumentId = nil
                }
                ForEach(viewModel.instruments) { instrument in
                    Button(instrument.name) {
                        viewModel.instrumentId = instrument.id
                    }
                }
            } label: {
                HStack {
                    Text(viewModel.instruments.first { $0.id == viewModel.instrumentId }?.name ?? "No instrument")
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireText)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.caption)
                        .foregroundStyle(Color.greywireMuted)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(Color.greywireSurface)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color.greywireLine, lineWidth: 1)
                )
            }
            .disabled(viewModel.isUploading)
            .accessibilityIdentifier("instrument-picker")
        }
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, yyyy"
        return formatter.string(from: date)
    }

    private func formatFileSize(_ bytes: Int64) -> String {
        String(format: "%.1f MB", Double(bytes) / (1024 * 1024))
    }
}

// MARK: - Choice Button

private struct ChoiceButton: View {
    let label: String
    let selected: Bool
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.spaceGrotesk(14, weight: .medium))
                .foregroundStyle(selected ? Color.greywireBg : Color.greywireText)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(selected ? Color.greywireCopper : Color.greywireSurface)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(selected ? Color.greywireCopper : Color.greywireLine, lineWidth: 1)
                )
        }
        .disabled(!enabled)
    }
}

// MARK: - Date Picker

private struct RecordedDatePicker: View {
    @Binding var selectedDate: Date
    let onDone: () -> Void

    var body: some View {
        NavigationStack {
            VStack {
                DatePicker(
                    "Recording date",
                    selection: $selectedDate,
                    in: ...Date(),
                    displayedComponents: .date
                )
                .datePickerStyle(.graphical)
                .tint(Color.greywireCopper)
                .padding()

                Spacer()
            }
            .background(Color.greywireBg)
            .navigationTitle("Recording Date")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onDone()
                    }
                    .foregroundStyle(Color.greywireCopper)
                    .accessibilityIdentifier("date-confirm-button")
                }
            }
        }
        .presentationDetents([.medium])
    }
}
