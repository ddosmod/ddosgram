import Foundation
import ImageIO
import GGCore

/// «Безопасные форматы изображений»: ImageIO decodes only JPEG, PNG, HEIC/HEIF, GIF and WebP in this
/// process (`CGImageSourceSetAllowableTypes`, iOS 17.2+). DNG, RAW, TIFF and the other rare formats
/// that carried real exploits are refused.
///
/// ImageIO takes the list once per process and keeps it for the process's lifetime, so a changed
/// switch applies after a restart. Applied from `GGProtectionShared.register()`: in the app (inside
/// `ggApplicationDidLaunch`, before the accounts open) and in every extension that starts Ghostgram
/// (share, notification service, Siri), right after the settings files are loaded.
public enum GGProtectionSafeImageFormats {
    public static let allowedTypeIdentifiers: [String] = [
        "public.jpeg",
        "public.png",
        "public.heic",
        "public.heif",
        "com.compuserve.gif",
        "org.webmproject.webp",
    ]

    /// Evaluated once per process.
    private static let applied: Bool = {
        if !GGProtectionSettings.isSafeImageFormatsActive {
            return false
        }
        if #available(iOS 17.2, *) {
            let status = CGImageSourceSetAllowableTypes(GGProtectionSafeImageFormats.allowedTypeIdentifiers as CFArray)
            if status != 0 {
                GGLog.warning("protection", "CGImageSourceSetAllowableTypes failed: \(status)")
                return false
            }
            GGLog.info("protection", "safe image formats on")
            return true
        }
        return false
    }()

    static func applyIfNeeded() {
        let _ = GGProtectionSafeImageFormats.applied
    }
}
