import SwiftUI

/// Plus in settings, with its own light, for whoever hasn't got it.
struct PlusRow: View {
    @Environment(AppModel.self) private var model
    @State private var open = false
    /// It stays under its own page until that has gone: gone the moment Plus came on, it took the page along, and
    /// with it «تمّ التفعيل» before it could be read; gone as the page began to close, the settings jumped behind it.
    @State private var stays = false

    var body: some View {
        if !model.isPremium || stays { row.transition(.inTurn) }
    }

    private var row: some View {
        Button { stays = true; open = true } label: {
            HStack(spacing: 14) {
                // The app's own face: a calendar here was the record's, two rows below.
                AppIconTile(size: 44)
                VStack(alignment: .leading, spacing: 1) {
                    plusNamed(Copy.Paywall.title).font(Typo.display(18)).foregroundStyle(Palette.ink)
                    Text(Copy.Paywall.headline).font(Typo.caption).foregroundStyle(Palette.ink2)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Chevron()
            }
            .panel(padding: 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatPressStyle())
        .sheet(isPresented: $open, onDismiss: { withAnimation(.easeOut(duration: 0.25).onceGone) { stays = false } }) {
            PaywallView().plusSheet()
        }
    }
}
