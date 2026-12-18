import SwiftUI
import WorkToolsCore

struct TranscriptDetailView: View {
    let transcript: Transcript

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                WTCard {
                    Text(transcript.text)
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(16)
        }
        .background(Theme.background)
        .navigationTitle(transcript.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
