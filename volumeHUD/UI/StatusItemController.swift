//
//  StatusItemController.swift
//  volumeHUDTray
//  Based on volumeHUD by Danny Stewart (MIT License)
//

import AppKit
import Combine
import CoreAudio

// MARK: - MenuBarStyle

enum MenuBarStyle: String, CaseIterable, Identifiable {
    case iconAndPercent
    case iconOnly
    case percentOnly
    case hidden

    static let preferenceKey = "menuBarStyle"

    static var current: MenuBarStyle {
        MenuBarStyle(rawValue: UserDefaults.standard.string(forKey: preferenceKey) ?? "") ?? .iconAndPercent
    }

    var id: String { rawValue }

    var label: String {
        switch self {
        case .iconAndPercent: "Icon + %"
        case .iconOnly: "Icon Only"
        case .percentOnly: "% Only"
        case .hidden: "Hidden"
        }
    }
}

// MARK: - StatusItemController

/// Menu bar volume indicator. Driven by `VolumeMonitor`'s published state, so it reflects changes
/// from keys, Control Center, AirPods, and other apps without a second CoreAudio listener.
@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    private let volumeMonitor: VolumeMonitor
    private let onPreview: () -> Void
    private let onOpenSettings: () -> Void
    private let onQuit: () -> Void

    private var statusItem: NSStatusItem?
    private var cancellables: Set<AnyCancellable> = []
    private weak var slider: NSSlider?
    private weak var muteItem: NSMenuItem?
    /// The output the open menu's slider and Mute item act on, fixed when the menu is built.
    private var menuDevice: AudioDeviceID?

    init(
        volumeMonitor: VolumeMonitor,
        onPreview: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void,
        onQuit: @escaping () -> Void,
    ) {
        self.volumeMonitor = volumeMonitor
        self.onPreview = onPreview
        self.onOpenSettings = onOpenSettings
        self.onQuit = onQuit
        super.init()

        volumeMonitor.$currentVolume
            .combineLatest(volumeMonitor.$isMuted)
            .receive(on: RunLoop.main)
            .sink { [weak self] volume, muted in self?.render(volume: volume, muted: muted) }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)
    }

    func refresh() {
        render(volume: volumeMonitor.currentVolume, muted: volumeMonitor.isMuted)
    }

    // MARK: Rendering

    private func render(volume: Float, muted: Bool) {
        let style = MenuBarStyle.current
        guard style != .hidden else {
            if let statusItem {
                NSStatusBar.system.removeStatusItem(statusItem)
                self.statusItem = nil
            }
            return
        }

        let item = ensureStatusItem()
        guard let button = item.button else { return }
        let device = AudioOutput.defaultOutputDevice()
        // VolumeMonitor's value is quantized to HUD steps and kept from the previous device when a
        // read fails, so it is only a change trigger here. Read the real level from the current
        // device; an unreadable level shows as "—" rather than a stale number.
        let deviceVolume = AudioOutput.volume(device)
        let volume = deviceVolume ?? 0
        let percent = Int((volume * 100).rounded())
        let fixedVolume = !AudioOutput.hasVolumeControl(device) || deviceVolume == nil
        let canMute = AudioOutput.hasMuteControl(device)
        // VolumeMonitor keeps the previous device's mute flag when the new device has no mute
        // property, so its `muted` is only a change trigger. Ask the current device directly; an
        // unreadable mute state counts as "not muted" rather than inheriting stale state.
        let isMuted = muted && AudioOutput.isMuted(device) == true

        button.toolTip = if isMuted {
            "Muted (\(percent)%)"
        } else if fixedVolume {
            "Fixed-volume output"
        } else {
            "Volume \(percent)%"
        }
        button.setAccessibilityLabel(button.toolTip)
        button.appearsDisabled = false
        muteItem?.isEnabled = canMute
        slider?.isEnabled = !fixedVolume

        if isMuted {
            // Muted: a red pill no one can miss, regardless of chosen style.
            button.image = Self.mutedPill(showText: style != .iconOnly)
            button.attributedTitle = NSAttributedString(string: "")
            button.imagePosition = .imageOnly
            slider?.doubleValue = Double(volume)
            muteItem?.state = .on
            return
        }

        let symbol = fixedVolume ? "speaker.badge.exclamationmark.fill" : Self.symbolName(for: volume)
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 14, weight: .semibold))
        image?.isTemplate = true
        let text = fixedVolume ? "—" : "\(percent)%"
        let font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .semibold)

        switch style {
        case .iconAndPercent:
            button.image = image
            button.imagePosition = .imageLeading
            button.attributedTitle = NSAttributedString(string: " " + text, attributes: [.font: font])
        case .iconOnly:
            button.image = image
            button.imagePosition = .imageOnly
            button.attributedTitle = NSAttributedString(string: "")
        case .percentOnly:
            button.image = nil
            button.imagePosition = .noImage
            button.attributedTitle = NSAttributedString(string: text, attributes: [.font: font])
        case .hidden:
            break
        }
        button.appearsDisabled = fixedVolume

        slider?.doubleValue = Double(volume)
        muteItem?.state = .off
    }

    static func symbolName(for volume: Float) -> String {
        switch volume {
        case ..<0.001: "speaker.fill"
        case ..<0.33: "speaker.wave.1.fill"
        case ..<0.66: "speaker.wave.2.fill"
        default: "speaker.wave.3.fill"
        }
    }

    /// White-on-red "🔇 MUTED" capsule. Not a template image, so it stays red in every menu bar
    /// appearance.
    static func mutedPill(showText: Bool) -> NSImage {
        let symbolConfig = NSImage.SymbolConfiguration(pointSize: 12, weight: .bold)
            .applying(.init(paletteColors: [.white]))
        let symbol = NSImage(systemSymbolName: "speaker.slash.fill", accessibilityDescription: "Muted")?
            .withSymbolConfiguration(symbolConfig)
        let font = NSFont.systemFont(ofSize: 11, weight: .heavy)
        let text = NSAttributedString(string: "MUTED", attributes: [.font: font, .foregroundColor: NSColor.white])

        let height: CGFloat = 18
        let padding: CGFloat = 7
        let gap: CGFloat = 4
        let symbolSize = symbol?.size ?? .zero
        let textSize = showText ? text.size() : .zero
        let width = padding * 2 + symbolSize.width + (showText ? gap + textSize.width : 0)

        let image = NSImage(size: NSSize(width: ceil(width), height: height), flipped: false) { rect in
            NSColor.systemRed.setFill()
            NSBezierPath(roundedRect: rect, xRadius: height / 2, yRadius: height / 2).fill()
            var x = padding
            symbol?.draw(in: NSRect(x: x, y: (height - symbolSize.height) / 2, width: symbolSize.width, height: symbolSize.height))
            x += symbolSize.width + gap
            if showText {
                text.draw(at: NSPoint(x: x, y: (height - textSize.height) / 2))
            }
            return true
        }
        image.isTemplate = false
        image.accessibilityDescription = "Muted"
        return image
    }

    // MARK: Status item and menu

    private func ensureStatusItem() -> NSStatusItem {
        if let statusItem { return statusItem }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = "volumeHUDTray"
        // Menu bar managers (Thaw, Ice, Bartender) key saved positions on the item's AX identity,
        // preferring AXIdentifier over AXDescription/AXTitle. Both of those carry the live volume
        // here, so without a fixed identifier every volume change looks like a brand-new item and
        // gets dropped into the manager's "new items" section (hidden by default in Thaw).
        item.button?.setAccessibilityIdentifier("volumeHUDTray.volume")
        item.button?.target = self
        item.button?.action = #selector(statusItemClicked(_:))
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        statusItem = item
        return item
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        // Option-click toggles mute without opening the menu.
        if NSEvent.modifierFlags.contains(.option) {
            AudioOutput.toggleMute()
            return
        }
        let menu = buildMenu()
        menu.delegate = self
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 4), in: sender)
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        let header = NSMenuItem(title: "Volume", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        let sliderItem = NSMenuItem()
        let container = NSView(frame: NSRect(x: 0, y: 0, width: 240, height: 30))
        let device = AudioOutput.defaultOutputDevice()
        menuDevice = device
        let slider = NSSlider(value: Double(AudioOutput.volume(device) ?? 0), minValue: 0, maxValue: 1, target: self, action: #selector(sliderChanged(_:)))
        slider.isContinuous = true
        slider.isEnabled = AudioOutput.hasVolumeControl(device) && AudioOutput.volume(device) != nil
        slider.frame = NSRect(x: 18, y: 4, width: 204, height: 22)
        container.addSubview(slider)
        sliderItem.view = container
        menu.addItem(sliderItem)
        self.slider = slider

        let mute = NSMenuItem(title: "Mute", action: #selector(toggleMute), keyEquivalent: "")
        mute.target = self
        mute.state = AudioOutput.isMuted(device) == true ? .on : .off
        mute.isEnabled = AudioOutput.hasMuteControl(device)
        menu.addItem(mute)
        muteItem = mute

        let devices = AudioOutput.outputDevices()
        if !devices.isEmpty {
            menu.addItem(.separator())
            let outputHeader = NSMenuItem(title: "Output Device", action: nil, keyEquivalent: "")
            outputHeader.isEnabled = false
            menu.addItem(outputHeader)
            let current = AudioOutput.defaultOutputDevice()
            for device in devices {
                let item = NSMenuItem(title: device.name, action: #selector(selectDevice(_:)), keyEquivalent: "")
                item.target = self
                item.tag = Int(device.id)
                item.state = device.id == current ? .on : .off
                menu.addItem(item)
            }
        }

        menu.addItem(.separator())
        let preview = NSMenuItem(title: "Show HUD Preview", action: #selector(showPreview), keyEquivalent: "")
        preview.target = self
        menu.addItem(preview)

        let settings = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)

        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit volumeHUDTray", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        return menu
    }

    func menuDidClose(_: NSMenu) {
        slider = nil
        muteItem = nil
        menuDevice = nil
    }

    @objc private func sliderChanged(_ sender: NSSlider) {
        // Only adjust the output the menu was opened for. If macOS switches outputs mid-drag, stop
        // rather than applying (and unmuting) the new device at the slider's level.
        guard let device = currentMenuDevice() else {
            sender.isEnabled = false
            return
        }
        AudioOutput.setVolume(Float(sender.doubleValue), on: device)
    }

    /// The output the open menu was built for, or nil once macOS has switched to another one.
    private func currentMenuDevice() -> AudioDeviceID? {
        guard let device = menuDevice, device == AudioOutput.defaultOutputDevice() else { return nil }
        return device
    }

    @objc private func toggleMute() {
        // The checkmark shows the menu's output. If the route changed while the menu was open,
        // toggling the new output could unmute it unexpectedly, so do nothing instead.
        guard let device = currentMenuDevice(), let muted = AudioOutput.isMuted(device) else { return }
        AudioOutput.setMuted(!muted, on: device)
    }

    @objc private func selectDevice(_ sender: NSMenuItem) {
        AudioOutput.setDefaultOutputDevice(AudioDeviceID(sender.tag))
    }

    @objc private func showPreview() {
        onPreview()
    }

    @objc private func openSettings() {
        onOpenSettings()
    }

    @objc private func quit() {
        onQuit()
    }
}
