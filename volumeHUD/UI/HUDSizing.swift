//
//  HUDSizing.swift
//  volumeHUDTray
//  Based on volumeHUD by Danny Stewart (MIT License)
//

import AppKit
import CoreGraphics
import SwiftUI

// MARK: - HUDSize

/// How big the HUD is drawn. Every style is laid out at a 200pt base and multiplied by
/// `HUDSizing.scale(for:)`, so geometry stays crisp at any size.
enum HUDSize: String, CaseIterable, Identifiable {
    case classic
    case large
    case cdCase
    case massive

    static let preferenceKey = "hudSize"
    static let `default`: HUDSize = .cdCase

    static var current: HUDSize {
        HUDSize(rawValue: UserDefaults.standard.string(forKey: preferenceKey) ?? "") ?? .default
    }

    var id: String { rawValue }

    var label: String {
        switch self {
        case .classic: "Classic (200pt)"
        case .large: "Large"
        case .cdCase: "CD Case"
        case .massive: "Massive"
        }
    }
}

// MARK: - HUDPosition

enum HUDPosition: String, CaseIterable, Identifiable {
    case center
    case bottom

    static let preferenceKey = "hudPosition"

    static var current: HUDPosition {
        HUDPosition(rawValue: UserDefaults.standard.string(forKey: preferenceKey) ?? "") ?? .center
    }

    var id: String { rawValue }

    var label: String {
        switch self {
        case .center: "Center"
        case .bottom: "Bottom"
        }
    }
}

// MARK: - HUDSizing

enum HUDSizing {
    /// The design size every HUD layout was authored at.
    static let baseSide: CGFloat = 200

    /// A CD jewel case is 142 × 125 mm; the disc window is ~120 mm. Aim for a ~125 mm square.
    static let cdCaseMillimetres: CGFloat = 125

    static let opacityKey = "hudOpacity"
    static let defaultOpacity: Double = 0.9
    static let timeoutKey = "hudTimeout"
    static let defaultTimeout: Double = 1.1

    static var opacity: Double {
        UserDefaults.standard.object(forKey: opacityKey) as? Double ?? defaultOpacity
    }

    static var timeout: TimeInterval {
        UserDefaults.standard.object(forKey: timeoutKey) as? Double ?? defaultTimeout
    }

    /// Multiplier applied to the 200pt base layout for the given screen.
    static func scale(for screen: NSScreen?, size: HUDSize = .current) -> CGFloat {
        guard let screen else { return 1 }
        return side(for: screen, size: size) / baseSide
    }

    /// Side length of the HUD's visible square, in points.
    static func side(for screen: NSScreen, size: HUDSize = .current) -> CGFloat {
        let shortSide = min(screen.frame.width, screen.frame.height)
        let raw: CGFloat = switch size {
        case .classic:
            baseSide
        case .large:
            shortSide * 0.35
        case .cdCase:
            physicalSide(millimetres: cdCaseMillimetres, on: screen) ?? shortSide * 0.55
        case .massive:
            shortSide * 0.80
        }
        // Never shrink below the classic HUD, and never cover the menu bar.
        let cap = screen.visibleFrame.height * 0.85
        return min(max(raw, baseSide), cap).rounded()
    }

    /// Converts a physical length to points using the display's reported physical size. Returns nil
    /// when the display doesn't report a size: some external monitors and projectors report 0mm,
    /// and displays without EDID get a size estimated from their bounds at 72 DPI instead.
    static func physicalSide(millimetres: CGFloat, on screen: NSScreen) -> CGFloat? {
        guard
            let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        else { return nil }
        let displayID = CGDirectDisplayID(number.uint32Value)
        let physical = CGDisplayScreenSize(displayID)
        guard physical.height > 1, physical.width > 1 else { return nil }
        // Without EDID, Core Graphics estimates the size from CGDisplayBounds at 2.835 px/mm
        // (72 DPI). No real display is that coarse, so a match means "unknown".
        let bounds = CGDisplayBounds(displayID)
        let estimatedPixelsPerMillimetre: CGFloat = 2.835
        if
            abs(physical.width - bounds.width / estimatedPixelsPerMillimetre) < 1,
            abs(physical.height - bounds.height / estimatedPixelsPerMillimetre) < 1
        {
            return nil
        }
        let pointsPerMillimetre = screen.frame.height / physical.height
        return millimetres * pointsPerMillimetre
    }
}

// MARK: - Environment

extension EnvironmentValues {
    /// Multiplier for every HUD measurement; 1 = the original 200pt HUD.
    @Entry var hudScale: CGFloat = 1
}
