import Foundation
import Security
import WirdCore

/// AfterFirstUnlockThisDeviceOnly keeps anonymous membership across reinstall on this device.
enum CircleSessionKeychain {
    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "app.khatmatalbait.circles",
         kSecAttrAccount as String: "anonymous-session"]
    }
    struct Credential: Codable {
        let project: String
        let session: SupabaseCircles.Session?
        let draftID: String?
    }

    // An offline first create may trigger signup only on the device that drafted it.
    // Add, never replace: a concurrent sign-in might already have saved a session.
    static func beginDraft(project: String) throws -> String {
        let id = "draft-" + UUID().uuidString
        try store(Credential(project: project, session: nil, draftID: id), addOnly: true)
        return id
    }

    static func restore(files: CircleFiles, project: String) throws -> Credential? {
        let current = try load()
        if let current, !current.project.isEmpty && current.project != project {
            try files.quarantineState()
            throw SupabaseCircles.Failure.decoding
        }
        let legacy = try files.read(SupabaseCircles.Session.self, "supabase-session")
        if let legacy, let current, legacy.userID != current.session?.userID {
            // A stale file must never supersede the device's Keychain.
            try files.remove("supabase-session")
        }
        let saved = current ?? legacy.map { Credential(project: project, session: $0, draftID: nil) }
        if let deleted = try files.read(String.self, "circle-deleted-account") {
            try files.removeSetAside()
            if saved?.session?.userID == deleted {
                try files.remove("supabase-session")
                try files.remove("state")
                try delete()
                try files.remove("circle-deleted-account")
                return nil
            }
            try files.remove("circle-deleted-account")
        }
        if let session = saved?.session {
            guard !session.userID.isEmpty else { throw SupabaseCircles.Failure.decoding }
            if current?.project != project {
                try save(session, project: project)
                guard let verified = try load(), verified.project == project,
                      verified.session?.userID == session.userID else { throw SupabaseCircles.Failure.decoding }
            }
        }
        return saved
    }

    private static func load() throws -> Credential? {
        var request = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
        if let stored = try? JSONDecoder().decode(Credential.self, from: data) {
            guard (stored.session != nil) != (stored.draftID != nil) else { throw SupabaseCircles.Failure.decoding }
            return stored
        }
        let legacy = try JSONDecoder().decode(SupabaseCircles.Session.self, from: data)
        return Credential(project: "", session: legacy, draftID: nil)
    }
    static func save(_ session: SupabaseCircles.Session, project: String) throws {
        try store(Credential(project: project, session: session, draftID: nil))
    }
    private static func store(_ stored: Credential, addOnly: Bool = false) throws {
        let attributes: [String: Any] = [kSecValueData as String: try JSONEncoder().encode(stored),
                                        kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        var status = addOnly ? errSecItemNotFound : SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(query.merging(attributes) { _, new in new } as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
    }
    /// Throws unless the item is gone, so a failure is never mistaken for a forgotten account.
    static func delete() throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
    }
}
