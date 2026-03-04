import ApplicationServices
import Foundation
import OSLog

final class AccessibilityHotkeyMonitor: HotkeyMonitor {
    var onHotkeyDown: (() -> Void)?
    var onHotkeyUp: (() -> Void)?
    var onCancel: (() -> Void)?

    private let logger = Logger(subsystem: "Vox", category: "HotkeyMonitor")
    private let hotkeyKeyCode: Int64
    private let cancelKeyCode: Int64

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var isHotkeyPressed = false

    init(hotkeyKeyCode: Int64 = 61, cancelKeyCode: Int64 = 53) {
        self.hotkeyKeyCode = hotkeyKeyCode
        self.cancelKeyCode = cancelKeyCode
    }

    func start() throws {
        if eventTap != nil { return }

        let mask =
            (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.keyUp.rawValue) |
            (1 << CGEventType.flagsChanged.rawValue)

        let callback: CGEventTapCallBack = { _, type, event, refCon in
            guard let refCon else {
                return Unmanaged.passUnretained(event)
            }

            let monitor = Unmanaged<AccessibilityHotkeyMonitor>
                .fromOpaque(refCon)
                .takeUnretainedValue()

            return monitor.process(type: type, event: event)
        }

        let refCon = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())

        guard let createdTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: callback,
            userInfo: refCon
        ) else {
            logger.error("Failed to create event tap. Check Accessibility permissions.")
            throw HotkeyError.eventTapCreationFailed
        }

        eventTap = createdTap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, createdTap, 0)

        if let runLoopSource {
            CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }

        CGEvent.tapEnable(tap: createdTap, enable: true)
        logger.info("Hotkey monitor started")
    }

    func stop() {
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
            self.runLoopSource = nil
        }

        if let eventTap {
            CFMachPortInvalidate(eventTap)
            self.eventTap = nil
        }

        isHotkeyPressed = false
        logger.info("Hotkey monitor stopped")
    }

    private func process(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let eventTap {
                CGEvent.tapEnable(tap: eventTap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)

        switch type {
        case .keyDown:
            if keyCode == cancelKeyCode {
                onCancel?()
            }

        case .flagsChanged:
            if keyCode == hotkeyKeyCode {
                let pressed = event.flags.contains(.maskAlternate)

                if pressed, !isHotkeyPressed {
                    isHotkeyPressed = true
                    onHotkeyDown?()
                } else if !pressed, isHotkeyPressed {
                    isHotkeyPressed = false
                    onHotkeyUp?()
                }
            }

        default:
            break
        }

        return Unmanaged.passUnretained(event)
    }
}

enum HotkeyError: Error {
    case eventTapCreationFailed
}
