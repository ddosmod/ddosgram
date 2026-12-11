import Foundation
import TelegramCore
import TelegramUIPreferences
import GGCore

/// The running iOS against the first releases without known exploited vulnerabilities.
enum GGProtectionIOSVersion {
    /// Minimum safe release per major version. A major below the oldest one listed counts as outdated;
    /// a major newer than every entry (a future release) counts as up to date.
    private static let minimumSafeVersions: [Int: (minor: Int, patch: Int)] = [
        18: (minor: 7, patch: 12),
        26: (minor: 7, patch: 3),
        27: (minor: 2, patch: 1),
    ]
    private static let oldestSupportedMajor: Int = 18

    private static func format(major: Int, minor: Int, patch: Int) -> String {
        if patch > 0 {
            return "\(major).\(minor).\(patch)"
        }
        return "\(major).\(minor)"
    }

    static func currentString() -> String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return GGProtectionIOSVersion.format(major: version.majorVersion, minor: version.minorVersion, patch: version.patchVersion)
    }

    /// The minimum safe release of the running major version; nil when that major gets no fixes any more.
    static func minimumSafeString() -> String? {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        guard let minimum = GGProtectionIOSVersion.minimumSafeVersions[version.majorVersion] else {
            return nil
        }
        return GGProtectionIOSVersion.format(major: version.majorVersion, minor: minimum.minor, patch: minimum.patch)
    }

    static func isOutdated() -> Bool {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        if version.majorVersion < GGProtectionIOSVersion.oldestSupportedMajor {
            return true
        }
        guard let minimum = GGProtectionIOSVersion.minimumSafeVersions[version.majorVersion] else {
            return false
        }
        if version.minorVersion != minimum.minor {
            return version.minorVersion < minimum.minor
        }
        return version.patchVersion < minimum.patch
    }

    /// The footer of «Предупреждать об устаревшей iOS»: what the switch does and the device's state.
    static func statusText() -> String {
        let current = GGProtectionIOSVersion.currentString()
        let status: String
        if GGProtectionIOSVersion.isOutdated() {
            if let minimum = GGProtectionIOSVersion.minimumSafeString() {
                status = GGStrings.Protection.IosWarning.outdated(version: current, minimum: minimum)
            } else {
                status = GGStrings.Protection.IosWarning.unsupported(version: current)
            }
        } else {
            status = GGStrings.Protection.IosWarning.upToDate(version: current)
        }
        return GGStrings.Protection.IosWarning.info + " " + status
    }
}

/// Which documents and which media «Усиленная защита» stops. Pure checks, the settings are read by
/// the handlers (GGProtectionModule).
enum GGProtectionPolicy {
    private static let riskyFileExtensions: Set<String> = [
        // PDF
        "pdf",
        // Fonts
        "ttf", "otf", "ttc", "woff", "woff2",
        // RAW and TIFF
        "dng", "raw", "tif", "tiff", "cr2", "cr3", "crw", "nef", "nrw", "arw", "srf", "sr2", "orf", "rw2", "raf", "pef", "srw", "x3f", "erf", "kdc", "mrw", "3fr", "iiq", "rwl",
        // Office and RTF
        "doc", "docx", "docm", "dot", "dotx", "xls", "xlsx", "xlsm", "xlt", "xltx", "ppt", "pptx", "pptm", "pps", "ppsx", "rtf",
        // HTML
        "html", "htm", "xhtml", "shtml", "mht", "mhtml",
    ]

    private static let riskyMimePrefixes: [String] = [
        "application/pdf",
        "font/",
        "application/font",
        "application/x-font",
        "application/vnd.ms-fontobject",
        "image/tiff",
        "image/x-tiff",
        "image/dng",
        "image/x-adobe-dng",
        "image/x-raw",
        "image/x-canon-",
        "image/x-nikon-",
        "image/x-sony-",
        "image/x-olympus-",
        "image/x-panasonic-",
        "image/x-fuji-",
        "image/x-pentax-",
        "image/x-samsung-",
        "application/msword",
        "application/vnd.ms-word",
        "application/vnd.ms-excel",
        "application/vnd.ms-powerpoint",
        "application/vnd.openxmlformats-officedocument",
        "application/rtf",
        "application/x-rtf",
        "text/rtf",
        "text/html",
        "application/xhtml",
    ]

    /// Whether a document of this kind is a common exploit carrier (PDF, fonts, RAW and TIFF, Office,
    /// RTF, HTML), by its file extension or its MIME type.
    static func isRiskyDocument(mimeType: String, fileName: String?) -> Bool {
        if let fileName = fileName {
            let fileExtension = (fileName as NSString).pathExtension.lowercased()
            if !fileExtension.isEmpty && GGProtectionPolicy.riskyFileExtensions.contains(fileExtension) {
                return true
            }
        }
        let lowercasedMimeType = mimeType.lowercased()
        for prefix in GGProtectionPolicy.riskyMimePrefixes {
            if lowercasedMimeType.hasPrefix(prefix) {
                return true
            }
        }
        return false
    }

    /// How the warning names the file's type: its extension in capitals, or its MIME type.
    static func documentTypeName(mimeType: String, fileName: String?) -> String {
        if let fileName = fileName {
            let fileExtension = (fileName as NSString).pathExtension
            if !fileExtension.isEmpty {
                return fileExtension.uppercased()
            }
        }
        return mimeType
    }

    /// Strangers mode: nothing from a non-contact's private chat downloads or plays by itself; in groups
    /// and channels videos and files (voice and round messages too) do not. `peerType` already counts a
    /// group message from a contact as `.contact`.
    static func strangersModeBlocks(peerType: MediaAutoDownloadPeerType, media: EngineMedia?) -> Bool {
        switch peerType {
        case .contact:
            return false
        case .otherPrivate:
            return true
        case .group, .channel:
            guard let media = media else {
                return false
            }
            if case .file = media {
                return true
            }
            return false
        }
    }
}
