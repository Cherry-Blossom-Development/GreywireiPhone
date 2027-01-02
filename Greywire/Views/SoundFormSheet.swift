import SwiftUI

struct SoundFormSheet: View {
    let pedalDefinitions: [PedalDefinition]
    var existingName: String?
    var existingDescription: String?
    let onSave: (String, String?) -> Void

    @State private var name: String = ""
    @State private var description: String = ""
    @Environment(\.dismiss) private var dismiss

    private var isEditing: Bool {
        existingName != nil
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                Spacer().frame(height: 24)

                Text(isEditing ? "Edit Sound" : "New Sound")
                    .font(.greywireHeadline)
                    .foregroundStyle(Color.greywireText)
                    .padding(.horizontal, 16)

                Spacer().frame(height: 8)

                Text(isEditing ? "Update the name and description of this sound." : "Give your sound a name so you can find it later.")
                    .font(.greywireBody)
                    .foregroundStyle(Color.greywireMuted)
                    .padding(.horizontal, 16)

                Spacer().frame(height: 24)

                GreywireTextField(
                    label: "Name",
                    text: $name,
                    placeholder: "e.g. Clean Verse, Heavy Chorus"
                )
                .padding(.horizontal, 16)
                .accessibilityIdentifier("sound-name-input")

                Spacer().frame(height: 16)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Description (optional)")
                        .font(.greywireCaption)
                        .foregroundStyle(Color.greywireMuted)

                    TextEditor(text: $description)
                        .font(.greywireBody)
                        .foregroundStyle(Color.greywireText)
                        .frame(minHeight: 80)
                        .padding(12)
                        .background(Color.greywireSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(Color.greywireLine, lineWidth: 1)
                        )
                        .scrollContentBackground(.hidden)
                        .accessibilityIdentifier("sound-description-input")
                }
                .padding(.horizontal, 16)

                Spacer().frame(height: 24)

                GreywireButton(
                    title: isEditing ? "Save" : "Create Sound",
                    action: {
                        let trimmedName = name.trimmingCharacters(in: .whitespaces)
                        let trimmedDesc = description.trimmingCharacters(in: .whitespaces)
                        onSave(trimmedName, trimmedDesc.isEmpty ? nil : trimmedDesc)
                    },
                    isEnabled: canSave
                )
                .padding(.horizontal, 16)

                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color.greywireBg)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(Color.greywireText)
                }
            }
        }
        .presentationDetents([.medium])
        .onAppear {
            name = existingName ?? ""
            description = existingDescription ?? ""
        }
    }
}
