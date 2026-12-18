import SwiftUI
import WorkToolsCore

struct TermsEditorView: View {
    @EnvironmentObject var app: AppState
    @State private var input = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                TextField("例如：张伟", text: $input)
                    .textFieldStyle(.plain)
                    .padding(10)
                    .background(Color(red: 0xF3 / 255, green: 0xF4 / 255, blue: 0xF6 / 255))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                Button("添加") {
                    app.addTerm(input)
                    input = ""
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.primary)
            }

            ForEach(app.settings.terms, id: \.correct) { term in
                HStack {
                    Text(term.correct)
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    Button("移除") { app.removeTerm(correct: term.correct) }
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textMuted)
                }
                .padding(.vertical, 8)
                Divider()
            }

            Spacer()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.background)
        .navigationTitle("术语表")
        .navigationBarTitleDisplayMode(.inline)
    }
}
