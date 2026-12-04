import SwiftUI

struct LogQueryEditor: View {
    @Binding var queryText: String
    @Binding var selection: TextSelection?
    var isFocused: FocusState<Bool>.Binding

    var body: some View {
        TextField(String(localized: .logsQueryPlaceholder), text: $queryText, selection: $selection, axis: .vertical)
            .lineLimit(1...6)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .submitLabel(.search)
            .focused(isFocused)
            .accessibilityIdentifier("LogQueryEditor")
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
            .padding(.horizontal)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
