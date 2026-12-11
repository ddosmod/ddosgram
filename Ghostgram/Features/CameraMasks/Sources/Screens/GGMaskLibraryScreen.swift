import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import AccountContext
import ItemListUI
import PresentationDataUtils
import GGCore
import GGFeaturesShared

enum GGMaskLibraryTarget {
    /// The user's own choice for round videos and calls.
    case current
    /// The anonymous mode's mask.
    case anonymous
}

/// What the library screen shows: refreshed by the stores' signals, read by the content closure.
private final class GGMaskLibraryState {
    var userEntries: [GGMaskStoreEntry] = []
}

/// «Маски»: pick a mask (built-in or own). Nothing here touches the network.
func ggMakeMaskLibraryScreen(context: AccountContext, target: GGMaskLibraryTarget) -> ViewController {
    let state = GGMaskLibraryState()
    let accountId = context.account.id.gg
    let extra: Signal<Void, NoError> = combineLatest(
        GGMaskStore.shared.entries,
        GGMaskEngine.shared.changes.get()
    )
    |> deliverOnMainQueue
    |> map { userEntries, _ -> Void in
        state.userEntries = userEntries
        return Void()
    }

    weak var controllerRef: ViewController?
    let languageCode = { GGLocalization.shared.languageCode }

    let currentSelection: () -> GGMaskSelection = {
        switch target {
        case .current:
            return GGMaskSelection(storage: GGMaskSettings.selection.value)
        case .anonymous:
            return GGMaskEngine.anonymousSelection()
        }
    }
    let select: (GGMaskSelection) -> Void = { selection in
        switch target {
        case .current:
            GGMaskEngine.shared.select(selection, account: accountId)
        case .anonymous:
            GGAnonymousMode.mask.set(selection.storage)
            GGMaskEngine.shared.retry(selection)
        }
    }

    let controller = ggMakeListScreen(context: context, extra: extra, content: {
        let selected = currentSelection()
        var rows: [GGListRow] = []

        rows.append(GGListRow(id: "builtin.header", section: 0, kind: .header(GGStrings.CameraMasks.Masks.builtInSection)))
        if case .current = target {
            rows.append(GGListRow(id: "none", section: 0, kind: .checkbox(title: GGStrings.CameraMasks.Masks.none, subtitle: nil, checked: selected == .none, enabled: true), action: {
                select(.none)
            }))
        }
        for id in GGBuiltInMasks.ids {
            let selection = GGMaskSelection.builtIn(id)
            rows.append(GGListRow(id: "builtin." + id, section: 0, kind: .checkbox(title: GGBuiltInMasks.glyph(id: id) + "  " + GGBuiltInMasks.title(id: id), subtitle: nil, checked: selected == selection, enabled: true), action: {
                select(selection)
            }))
        }

        rows.append(GGListRow(id: "user.header", section: 1, kind: .header(GGStrings.CameraMasks.Masks.ownSection)))
        for entry in state.userEntries {
            let selection = GGMaskSelection.user(entry.id)
            rows.append(GGListRow(id: "user." + entry.id, section: 1, kind: .checkbox(title: entry.manifest.displayName(languageCode: languageCode()), subtitle: GGStrings.CameraMasks.Studio.layers(count: entry.manifest.effects.count), checked: selected == selection, enabled: true), action: {
                select(selection)
            }))
        }
        rows.append(GGListRow(id: "user.create", section: 1, kind: .action(title: GGStrings.CameraMasks.Studio.create, destructive: false, enabled: true), action: {
            controllerRef?.push(ggMakeMaskStudioHome(context: context))
        }))

        rows.append(GGListRow(id: "footer", section: 2, kind: .footer(GGStrings.CameraMasks.Masks.footer)))

        let title: String
        switch target {
        case .current:
            title = GGStrings.CameraMasks.Masks.title
        case .anonymous:
            title = GGStrings.CameraMasks.Anonymous.mask
        }
        return GGListScreenContent(title: title, rows: rows)
    })
    controllerRef = controller

    return controller
}

extension GGMaskLibraryTarget: Equatable {}
