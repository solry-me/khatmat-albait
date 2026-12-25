import MessageUI
import SwiftUI
import WirdCore

/// An email to us, begun in the app the phone writes its email with: its subject, room to write, and under a line what a
/// report is about and the two versions. Nothing else about the person.
struct EmailToUs {
    let subject: String
    var about: [String] = []

    @MainActor fileprivate var url: URL {
        MailLink.url(to: Copy.Settings.contactAddress, subject: subject,
                     body: ["", "", "———"] + about + Copy.Settings.versions(app: Config.version, iOS: UIDevice.current.systemVersion))
    }

    /// Without an account Apple's mail app only offers to add one, and whether the phone writes its email with another app
    /// can't be asked. So then, and when nothing opens, the address is shown instead (`showsAddress`).
    @MainActor func open(orShow unsent: Binding<EmailToUs?>) {
        guard MFMailComposeViewController.canSendMail() else { unsent.wrappedValue = self; return }
        UIApplication.shared.open(url) { opened in
            if !opened { unsent.wrappedValue = self }
        }
    }
}

extension View {
    /// The address of an email that wasn't opened, to copy; beside it the phone's mail app, where there is one.
    func showsAddress(of unsent: Binding<EmailToUs?>) -> some View {
        alert(Copy.Settings.contactAddress,
              isPresented: Binding(get: { unsent.wrappedValue != nil }, set: { if !$0 { unsent.wrappedValue = nil } }),
              presenting: unsent.wrappedValue) { email in
            Button(Copy.Settings.copyAddress) { UIPasteboard.general.string = Copy.Settings.contactAddress }
            if UIApplication.shared.canOpenURL(email.url) {
                Button(Copy.Settings.openMail) { UIApplication.shared.open(email.url) }
            }
            Button(Copy.Common.cancel, role: .cancel) {}
        } message: { _ in
            Text(Copy.Settings.contactByAddress)
        }
    }
}
