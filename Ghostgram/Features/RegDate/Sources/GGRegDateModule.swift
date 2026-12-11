import Foundation

/// Entry point of GGRegDate, «Дата регистрации» (owner's decision 2026-11-01): when an account was
/// created, in the profile of every user and bot. Everything is computed on the device; no request
/// leaves for it.
///
/// | layer | files |
/// |---|---|
/// | contract, storage | `Model/GGRegDateModel.swift`, `Store/GGRegDateStore.swift` |
/// | cache, evidence | `Provider/GGRegDate.swift`, `Evidence/GGRegDateEvidenceCollector.swift` |
/// | the estimate | `Estimate/GGRegDateResolver.swift` (by ID, on the device) |
/// | profile row | `Profile/GGRegDateProfileRow.swift` |
public enum GGRegDateModule {
    /// Declares the settings, the menu row, the profile row and the migration. Called once on the main
    /// thread from `GGFeatures.registerAll()`, before `GGHookRegistry.freeze()`.
    public static func register() {
        GGRegDateSettings.declare()
        GGRegDateMenu.register()
        GGRegDateProfileRow.register()
        GGRegDateMigration.register()
    }
}
