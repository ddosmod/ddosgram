import Foundation
import Security

// DDOSGRAM: no App Group fallback
//
// A signature without the App Group entitlement (wildcard reseller profiles, some free Apple ID
// installs) gets nil from `containerURL(forSecurityApplicationGroupIdentifier:)`, and the group is
// no keychain access group either. The app then keeps its data in a private directory of its own
// container; the extensions can not reach that data and stand down. While the group is there,
// nothing here changes a path, a group or a query.
public enum GGAppGroup {
    /// Where the app keeps its data without the group: `Library/Application Support/NoAppGroup`.
    public static let fallbackDirectoryName = "NoAppGroup"

    private static let lock = GGUnfairLock()
    private static var missingIdentifier: String?
    private static var grantedKeychainAccessGroups: [String: Bool] = [:]

    /// True once a lookup in this process found no container for the group: the signature has no
    /// App Group. The app then runs from the fallback directory and the extensions share nothing
    /// with it (the place to ask before showing "extensions unavailable").
    public static var isMissing: Bool {
        return GGAppGroup.lock.withLock {
            return GGAppGroup.missingIdentifier != nil
        }
    }

    /// The group container exactly as `FileManager` gives it. Nil records the missing group.
    public static func containerURL(identifier: String) -> URL? {
        if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier) {
            return url
        }
        GGAppGroup.lock.withLock {
            GGAppGroup.missingIdentifier = identifier
        }
        return nil
    }

    /// Extensions: the container of `group.<app bundle id>`, the app's id being the extension's
    /// bundle id without its last component. Nil records the missing group.
    public static func extensionContainerURL() -> URL? {
        guard let bundleIdentifier = Bundle.main.bundleIdentifier, let lastDotRange = bundleIdentifier.range(of: ".", options: [.backwards]) else {
            return nil
        }
        return GGAppGroup.containerURL(identifier: "group.\(bundleIdentifier[..<lastDotRange.lowerBound])")
    }

    /// The app: the group container, or without the group the fallback directory, created when
    /// needed. Nil only when even that directory can not be created.
    public static func appContainerURL(identifier: String) -> URL? {
        if let url = GGAppGroup.containerURL(identifier: identifier) {
            return url
        }
        guard let supportUrl = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            GGLog.error("AppGroup", "no App Group and no Application Support directory")
            return nil
        }
        let url = supportUrl.appendingPathComponent(GGAppGroup.fallbackDirectoryName, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true, attributes: nil)
        } catch {
            GGLog.error("AppGroup", "no App Group and no fallback directory: \(error)")
            return nil
        }
        GGLog.warning("AppGroup", "no App Group \(identifier) in the signature, data in Library/Application Support/\(GGAppGroup.fallbackDirectoryName), extensions off")
        return url
    }

    /// The access group to put in a keychain query for `group`: `group` itself while the App
    /// Group is there. Without it, nil (no access group in the query, so the app's default group)
    /// when the signature does not grant `group`, which a query naming it would fail with
    /// errSecMissingEntitlement: the App Group itself never is granted then, any other group is
    /// probed once.
    public static func keychainAccessGroup(_ group: String) -> String? {
        let state = GGAppGroup.lock.withLock { () -> (missing: String?, granted: Bool?) in
            return (GGAppGroup.missingIdentifier, GGAppGroup.grantedKeychainAccessGroups[group])
        }
        guard let missingIdentifier = state.missing else {
            return group
        }
        if group == missingIdentifier {
            return nil
        }
        let granted: Bool
        if let known = state.granted {
            granted = known
        } else {
            granted = GGAppGroup.isKeychainAccessGroupGranted(group)
            GGAppGroup.lock.withLock {
                GGAppGroup.grantedKeychainAccessGroups[group] = granted
            }
        }
        return granted ? group : nil
    }

    private static func isKeychainAccessGroupGranted(_ group: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "ddosgram.no-app-group.probe",
            kSecAttrAccount as String: "probe",
            kSecAttrAccessGroup as String: group,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        return SecItemCopyMatching(query as CFDictionary, nil) != errSecMissingEntitlement
    }

    /// The share extension's alert without the group: (message, button), in the first of
    /// Russian, Ukrainian and English the system prefers, English when none.
    public static func shareUnavailableTexts() -> (message: String, button: String) {
        for language in Locale.preferredLanguages {
            let code = language.lowercased()
            if code.hasPrefix("ru") || code.hasPrefix("be") {
                return ("Отправка через «Поделиться» в этой установке недоступна. Нужна полная установка.", "OK")
            } else if code.hasPrefix("uk") {
                return ("Надсилання через «Поділитися» в цій інсталяції недоступне. Потрібна повна інсталяція.", "OK")
            } else if code.hasPrefix("en") {
                break
            }
        }
        return ("Sharing is not available in this install. It needs the full install.", "OK")
    }
}
