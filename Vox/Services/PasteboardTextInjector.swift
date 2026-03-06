import AppKit
import Foundation

@MainActor
final class PasteboardTextInjector: TextInjector {
    private let shouldRestoreClipboard: Bool
    private let restoreDelayNanoseconds: UInt64

    init(
        shouldRestoreClipboard: Bool = true,
        restoreDelayNanoseconds: UInt64 = 700_000_000
    ) {
        self.shouldRestoreClipboard = shouldRestoreClipboard
        self.restoreDelayNanoseconds = restoreDelayNanoseconds
    }

    func paste(text: String) async throws {
        let pasteboard = NSPasteboard.general
        let snapshot = PasteboardSnapshot.capture(from: pasteboard)

        pasteboard.clearContents()

        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        item.setString("1", forType: NSPasteboard.PasteboardType("org.nspasteboard.TransientType"))
        pasteboard.writeObjects([item])

        try simulateCommandV()

        // Some target apps read from the pasteboard asynchronously after Cmd+V.
        // Restoring too early can truncate the pasted text.
        try await Task.sleep(nanoseconds: restoreDelayNanoseconds)

        if shouldRestoreClipboard {
            snapshot.restore(to: pasteboard)
        }
    }

    private func simulateCommandV() throws {
        guard
            let source = CGEventSource(stateID: .hidSystemState),
            let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true),
            let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false)
        else {
            throw PasteError.eventCreationFailed
        }

        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand

        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }
}

private struct PasteboardSnapshot {
    private let items: [[NSPasteboard.PasteboardType: Data]]

    static func capture(from pasteboard: NSPasteboard) -> PasteboardSnapshot {
        let items: [[NSPasteboard.PasteboardType: Data]] = pasteboard.pasteboardItems?.map { item in
            var content: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types {
                if let data = item.data(forType: type) {
                    content[type] = data
                }
            }
            return content
        } ?? []

        return PasteboardSnapshot(items: items)
    }

    func restore(to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        guard !items.isEmpty else { return }

        let restored: [NSPasteboardItem] = items.map { payload in
            let item = NSPasteboardItem()
            for (type, data) in payload {
                item.setData(data, forType: type)
            }
            return item
        }

        pasteboard.writeObjects(restored)
    }
}

enum PasteError: Error {
    case eventCreationFailed
}
