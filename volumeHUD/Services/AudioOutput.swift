//
//  AudioOutput.swift
//  volumeHUDTray
//  Based on volumeHUD by Danny Stewart (MIT License)
//

import AudioToolbox
import CoreAudio
import Foundation

/// Small, stateless CoreAudio helpers for the menu bar controls. Observation stays in
/// `VolumeMonitor`; this only reads and writes.
enum AudioOutput {
    struct Device: Identifiable, Equatable {
        let id: AudioDeviceID
        let name: String
    }

    // MARK: Default device

    static func defaultOutputDevice() -> AudioDeviceID? {
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain,
        )
        let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &deviceID)
        return status == noErr && deviceID != kAudioObjectUnknown ? deviceID : nil
    }

    /// Changes the playback output only. The alert-sound output is a separate user setting, so
    /// it's left alone.
    static func setDefaultOutputDevice(_ deviceID: AudioDeviceID) {
        var newID = deviceID
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain,
        )
        let status = AudioObjectSetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, UInt32(MemoryLayout<AudioDeviceID>.size), &newID,
        )
        if status != noErr {
            Logger().error("Setting default output to device \(deviceID) failed with OSStatus \(status)")
        }
    }

    // MARK: Volume and mute

    private static let volumeAddressTemplate = AudioObjectPropertyAddress(
        mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
        mScope: kAudioDevicePropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain,
    )

    private static let muteAddressTemplate = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyMute,
        mScope: kAudioDevicePropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain,
    )

    /// False for outputs with fixed volume (many HDMI/DisplayPort sinks).
    static func hasVolumeControl(_ deviceID: AudioDeviceID? = defaultOutputDevice()) -> Bool {
        var volumeAddress = volumeAddressTemplate
        guard let deviceID, AudioObjectHasProperty(deviceID, &volumeAddress) else { return false }
        var settable: DarwinBoolean = false
        return AudioObjectIsPropertySettable(deviceID, &volumeAddress, &settable) == noErr && settable.boolValue
    }

    static func volume(_ deviceID: AudioDeviceID? = defaultOutputDevice()) -> Float? {
        var volumeAddress = volumeAddressTemplate
        guard let deviceID else { return nil }
        var value: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectGetPropertyData(deviceID, &volumeAddress, 0, nil, &size, &value)
        return status == noErr ? value : nil
    }

    /// Sets the volume on one device, resolved once so a route change mid-drag can't split the
    /// write and the unmute across two devices. Returns false if the device rejected the write.
    @discardableResult
    static func setVolume(_ volume: Float, on device: AudioDeviceID? = defaultOutputDevice()) -> Bool {
        var volumeAddress = volumeAddressTemplate
        guard let deviceID = device, hasVolumeControl(deviceID) else { return false }
        var value = Float32(min(max(volume, 0), 1))
        let status = AudioObjectSetPropertyData(deviceID, &volumeAddress, 0, nil, UInt32(MemoryLayout<Float32>.size), &value)
        guard status == noErr else {
            Logger().error("Setting volume on device \(deviceID) failed with OSStatus \(status)")
            return false
        }
        // Raising the volume while muted should be audible, as with the volume keys. Only touch
        // the device whose volume we just changed.
        if value > 0, isMuted(deviceID) == true {
            setMuted(false, on: deviceID)
        }
        return true
    }

    static func isMuted(_ deviceID: AudioDeviceID? = defaultOutputDevice()) -> Bool? {
        var muteAddress = muteAddressTemplate
        guard let deviceID, AudioObjectHasProperty(deviceID, &muteAddress) else { return nil }
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        let status = AudioObjectGetPropertyData(deviceID, &muteAddress, 0, nil, &size, &value)
        return status == noErr ? value != 0 : nil
    }

    /// True when the device exposes a mute control that can be written.
    static func hasMuteControl(_ deviceID: AudioDeviceID? = defaultOutputDevice()) -> Bool {
        var muteAddress = muteAddressTemplate
        guard let deviceID, AudioObjectHasProperty(deviceID, &muteAddress) else { return false }
        var settable: DarwinBoolean = false
        return AudioObjectIsPropertySettable(deviceID, &muteAddress, &settable) == noErr && settable.boolValue
    }

    @discardableResult
    static func setMuted(_ muted: Bool, on device: AudioDeviceID? = defaultOutputDevice()) -> Bool {
        var muteAddress = muteAddressTemplate
        guard let deviceID = device, hasMuteControl(deviceID) else { return false }
        var value: UInt32 = muted ? 1 : 0
        let status = AudioObjectSetPropertyData(deviceID, &muteAddress, 0, nil, UInt32(MemoryLayout<UInt32>.size), &value)
        if status != noErr {
            Logger().error("Setting mute on device \(deviceID) failed with OSStatus \(status)")
        }
        return status == noErr
    }

    /// Toggles mute on a single resolved device. Does nothing if the mute state can't be read,
    /// rather than guessing and possibly unmuting.
    static func toggleMute() {
        guard let deviceID = defaultOutputDevice(), let muted = isMuted(deviceID) else { return }
        setMuted(!muted, on: deviceID)
    }

    // MARK: Device list

    static func outputDevices() -> [Device] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain,
        )
        let system = AudioObjectID(kAudioObjectSystemObject)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &ids) == noErr else { return [] }

        return ids.compactMap { id in
            guard hasOutputStreams(id), let name = name(of: id) else { return nil }
            return Device(id: id, name: name)
        }
    }

    private static func hasOutputStreams(_ deviceID: AudioDeviceID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreams,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain,
        )
        var size: UInt32 = 0
        return AudioObjectGetPropertyDataSize(deviceID, &address, 0, nil, &size) == noErr && size > 0
    }

    private static func name(of deviceID: AudioDeviceID) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain,
        )
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &name) == noErr, let name else { return nil }
        return name.takeRetainedValue() as String
    }
}
