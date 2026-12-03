import SwiftUI

// MARK: - Profile Avatar

/// A round profile photo from /api/uploads/<path>, or the first letter of the name.
struct ProfileAvatar: View {
    let photoPath: String?
    let name: String
    var size: CGFloat = 44

    var body: some View {
        Group {
            if let photoPath, !photoPath.isEmpty {
                AsyncImage(url: URL(string: "\(Config.baseURL)/api/uploads/\(photoPath)")) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    case .failure:
                        initialView
                    default:
                        initialView
                    }
                }
            } else {
                initialView
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .background(Circle().fill(Color.greywireSurface2))
    }

    private var initialView: some View {
        Text(name.prefix(1).uppercased())
            .font(size >= 64 ? .greywireHeadline : .greywireTitle)
            .foregroundStyle(Color.greywireMuted)
            .frame(width: size, height: size)
            .background(Circle().fill(Color.greywireSurface2))
    }
}

// MARK: - HTML Text

/// Renders HTML from the website's rich-text editor as attributed text.
struct HtmlText: View {
    let html: String

    var body: some View {
        if let attributedString = htmlToAttributedString(html) {
            Text(attributedString)
                .font(.greywireBody)
                .foregroundStyle(Color.greywireText)
        } else {
            Text(html)
                .font(.greywireBody)
                .foregroundStyle(Color.greywireText)
        }
    }

    private func htmlToAttributedString(_ html: String) -> AttributedString? {
        guard let data = html.data(using: .utf8) else { return nil }

        do {
            let nsAttributed = try NSAttributedString(
                data: data,
                options: [
                    .documentType: NSAttributedString.DocumentType.html,
                    .characterEncoding: String.Encoding.utf8.rawValue
                ],
                documentAttributes: nil
            )

            var attributedString = AttributedString(nsAttributed)

            // Apply our styling
            attributedString.foregroundColor = Color.greywireText
            attributedString.font = .greywireBody

            // Style links
            for run in attributedString.runs {
                if run.link != nil {
                    attributedString[run.range].foregroundColor = Color.greywireCopper
                    attributedString[run.range].underlineStyle = .single
                }
            }

            return attributedString
        } catch {
            return nil
        }
    }
}

/// True when HTML has no visible text.
func isBlankHtml(_ html: String?) -> Bool {
    guard let html, !html.isEmpty else { return true }
    // Strip HTML tags
    let stripped = html.replacingOccurrences(
        of: "<[^>]+>",
        with: "",
        options: .regularExpression
    )
    return stripped.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
}

// MARK: - Member Since

/// Format "November 2026" from a backend timestamp.
func memberSince(_ dateStr: String) -> String? {
    let isoFormatter = ISO8601DateFormatter()
    isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

    var date = isoFormatter.date(from: dateStr)
    if date == nil {
        isoFormatter.formatOptions = [.withInternetDateTime]
        date = isoFormatter.date(from: dateStr)
    }

    guard let date else { return nil }

    let formatter = DateFormatter()
    formatter.dateFormat = "MMMM yyyy"
    return formatter.string(from: date)
}
