import CoreGraphics
import Foundation

struct FeaturedWallpaperUndo {
    let appliedID: String
    let previousID: String?
    let displayID: String
    let mainDisplay: CGDirectDisplayID
    let userRevision: UInt64
}

@MainActor
extension BridgeStore {
    func applyFeaturedWallpaper(_ look: AfterHoursLook, on displayID: String) async throws -> FeaturedWallpaperUndo? {
        let slot = Self.activationSlot(displayId: displayID)
        let mainDisplay = CGMainDisplayID()
        var undo: FeaturedWallpaperUndo?
        let ran = try await commands.run(slot: slot, subject: look.id) {
            try validateFeaturedDisplay(displayID, mainDisplay: mainDisplay)
            let previous = shownWallpaperID(on: displayID)
            guard previous != look.id || displayTransferSnapshot().held.contains(look.id) else { return }
            try await activateWallpaperAsync(id: look.id, displayId: displayID, origin: .user)
            try validateFeaturedDisplay(displayID, mainDisplay: mainDisplay)
            guard shownWallpaperID(on: displayID) == look.id else {
                throw WallpaperActionError(message: String(localized: "This look couldn’t be applied. Check the display and try again."))
            }
            if previous != look.id {
                undo = .init(appliedID: look.id, previousID: previous, displayID: displayID,
                             mainDisplay: mainDisplay, userRevision: commands.userRevision(for: slot))
            }
        }
        guard ran else { throw CancellationError() }
        return undo
    }

    func undoFeaturedWallpaper(_ undo: FeaturedWallpaperUndo) async throws {
        let slot = Self.activationSlot(displayId: undo.displayID)
        guard commands.userRevision(for: slot) == undo.userRevision else {
            throw WallpaperActionError(message: String(localized: "The wallpaper has changed since this look was applied."))
        }
        let ran = try await commands.run(slot: slot, subject: undo.appliedID) {
            try validateFeaturedDisplay(undo.displayID, mainDisplay: undo.mainDisplay)
            guard self.shownWallpaperID(on: undo.displayID) == undo.appliedID else {
                throw WallpaperActionError(message: String(localized: "The wallpaper has changed since this look was applied."))
            }
            if let previous = undo.previousID {
                try await activateWallpaperAsync(id: previous, displayId: undo.displayID, origin: .user)
            } else {
                try await removeWallpaperFromDisplayAsync(displayId: undo.displayID, wallpaperId: undo.appliedID)
            }
            guard self.shownWallpaperID(on: undo.displayID) == undo.previousID else {
                throw WallpaperActionError(message: String(localized: "The previous wallpaper couldn’t be restored."))
            }
        }
        guard ran else { throw CancellationError() }
    }

    private func validateFeaturedDisplay(_ displayID: String, mainDisplay: CGDirectDisplayID) throws {
        let snapshot = displayTransferSnapshot()
        guard snapshot.reliable, displayID != "primary" || mainDisplay == CGMainDisplayID(),
              snapshot.displays.contains(where: { $0.id == displayID && $0.eligible }) else {
            throw WallpaperActionError(message: String(localized: "The display changed. Pick a display and try again."))
        }
    }
}
