// Compiled into TelegramUIPreferences (filegroup //Ghostgram/Features/Protection:TelegramUIPreferencesSources).
// Points of «Усиленная защита» (Enhanced Protection). TelegramUIPreferences is the lowest module that
// every call site already depends on (MediaAutoDownloadSettings itself, the chat media bubble, BrowserUI,
// WebUI, InstantPageUI, TelegramUI), and the media point needs its `MediaAutoDownloadPeerType`. No UI
// and no WebKit here: this module is linked into the extensions too. Handlers are registered by
// GGProtection (app only). An empty point = upstream.

import Foundation
import TelegramCore
import GGCore

/// A confirmation shown before a document opens.
public struct GGProtectionDocumentWarning {
    public let title: String
    public let text: String

    public init(title: String, text: String) {
        self.title = title
        self.text = text
    }
}

public enum GGProtectionHooks {
    /// Policy (any `true`): the media of a message is neither downloaded nor predownloaded by itself,
    /// and a streamed video does not start by itself. A group message whose author is a contact comes
    /// as `.contact`. Asked on every layout of a media bubble, on any thread: answer from a snapshot.
    public static let blocksAutomaticMedia = GGHookPoint<(MediaAutoDownloadPeerType, EngineMedia?) -> Bool>("protection.blocksAutomaticMedia")

    /// Policy (any `true`): web content opens in WebKit's Lockdown Mode (no JIT, WebGL or WebAssembly).
    /// Asked when a web view is created: the in-app browser, Mini Apps, Instant View embeds.
    public static let hardensWebContent = GGHookPoint<() -> Bool>("protection.hardensWebContent")

    /// Policy (any `true`): bot message widgets are off, as under the server's kill switch. Asked each
    /// time an account's app configuration arrives.
    public static let disablesMessageWidgets = GGHookPoint<() -> Bool>("protection.disablesMessageWidgets")

    /// Policy (first non-nil wins): a confirmation before a downloaded document opens from a chat.
    /// `(mimeType, fileName)`. Main thread.
    public static let documentWarning = GGHookPoint<(String, String?) -> GGProtectionDocumentWarning?>("protection.documentWarning")
}

/// GHOST hook target: `shouldDownloadMediaAutomatically`, `shouldPredownloadMedia` and the inline
/// autoplay of streamed videos (ChatMessageMediaBubbleContentNode). `false` while the point is empty.
public func ggProtectionBlocksAutomaticMedia(peerType: MediaAutoDownloadPeerType, authorPeerId: EnginePeer.Id? = nil, contactsPeerIds: Set<EnginePeer.Id> = Set(), media: EngineMedia?) -> Bool {
    if GGProtectionHooks.blocksAutomaticMedia.isEmpty {
        return false
    }
    var effectivePeerType = peerType
    if case .group = peerType, let authorPeerId = authorPeerId, contactsPeerIds.contains(authorPeerId) {
        effectivePeerType = .contact
    }
    for handler in GGProtectionHooks.blocksAutomaticMedia.handlers {
        if handler(effectivePeerType, media) {
            return true
        }
    }
    return false
}

/// GHOST hook target: where BrowserWebContent, WebAppWebView and InstantPageWebEmbedNode build their
/// `WKWebViewConfiguration`. `false` while the point is empty.
public func ggProtectionHardensWebContent() -> Bool {
    if GGProtectionHooks.hardensWebContent.isEmpty {
        return false
    }
    for handler in GGProtectionHooks.hardensWebContent.handlers {
        if handler() {
            return true
        }
    }
    return false
}

/// GHOST hook target: `messageWidgetSwitches` (TelegramUI's AccountContext). `false` while the point is empty.
public func ggProtectionDisablesMessageWidgets() -> Bool {
    if GGProtectionHooks.disablesMessageWidgets.isEmpty {
        return false
    }
    for handler in GGProtectionHooks.disablesMessageWidgets.handlers {
        if handler() {
            return true
        }
    }
    return false
}

/// GHOST hook target: OpenChatMessage, before a downloaded document opens. nil while the point is empty.
public func ggProtectionDocumentWarning(mimeType: String, fileName: String?) -> GGProtectionDocumentWarning? {
    if GGProtectionHooks.documentWarning.isEmpty {
        return nil
    }
    for handler in GGProtectionHooks.documentWarning.handlers {
        if let warning = handler(mimeType, fileName) {
            return warning
        }
    }
    return nil
}
