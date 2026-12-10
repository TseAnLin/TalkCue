import AppKit
import AVFoundation
import CoreAudio

struct AppAudioSource: Identifiable {
    let id: String
    let name: String
    let bundleURL: URL

    static func runningApps() -> [Self] {
        var seen = Set<String>()
        return NSWorkspace.shared.runningApplications.compactMap { app -> Self? in
            guard app.activationPolicy == .regular, !app.isTerminated,
                  let id = app.bundleIdentifier, id != Bundle.main.bundleIdentifier,
                  let name = app.localizedName, let bundleURL = app.bundleURL,
                  seen.insert(id).inserted else { return nil }
            return Self(id: id, name: name, bundleURL: bundleURL)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func audioBundleIDs() -> Set<String> {
        var ids: Set<String> = [id]
        for directory in ["Frameworks", "Helpers", "XPCServices"] {
            let root = bundleURL.appendingPathComponent("Contents/\(directory)", isDirectory: true)
            guard let entries = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isSymbolicLinkKey],
                                                               options: .skipsHiddenFiles) else { continue }
            for case let item as URL in entries {
                guard ["app", "xpc"].contains(item.pathExtension.lowercased()),
                      (try? item.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == false
                else { continue }
                if let bundleID = Bundle(url: item)?.bundleIdentifier, bundleID.hasPrefix(id + ".") {
                    ids.insert(bundleID)
                }
                entries.skipDescendants()
            }
        }
        return ids
    }
}

final class AppAudioCapture {
    private let tapDescription: CATapDescription
    private var processListener: AudioObjectPropertyListenerBlock?
    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var deviceID = AudioObjectID(kAudioObjectUnknown)
    private var ioProc: AudioDeviceIOProcID?
    let format: AVAudioFormat

    init(source: AppAudioSource) throws {
        let bundleIDs = source.audioBundleIDs()
        let tap = CATapDescription(monoMixdownOfProcesses: try Self.processes(for: bundleIDs))
        tap.name = "TalkCue · \(source.name)"
        tap.isPrivate = true
        tap.isExclusive = false
        tap.muteBehavior = .unmuted
        tap.bundleIDs = bundleIDs.sorted()
        tap.isProcessRestoreEnabled = true

        var newTap = AudioObjectID(kAudioObjectUnknown)
        try Self.check(AudioHardwareCreateProcessTap(tap, &newTap), "建立音源")
        var keepTap = false
        defer {
            if !keepTap { AudioHardwareDestroyProcessTap(newTap) }
        }

        var description = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout.size(ofValue: description))
        var address = Self.property(kAudioTapPropertyFormat)
        try Self.check(AudioObjectGetPropertyData(newTap, &address, 0, nil, &size, &description), "讀取音訊格式")
        guard let format = AVAudioFormat(streamDescription: &description), format.channelCount == 1 else {
            throw CueError("無法讀取這個 App 的單聲道音訊格式。")
        }

        let configuration: [String: Any] = [
            kAudioAggregateDeviceNameKey: tap.name,
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: tap.uuid.uuidString,
                                              kAudioSubTapDriftCompensationKey: true]],
        ]
        var newDevice = AudioObjectID(kAudioObjectUnknown)
        try Self.check(AudioHardwareCreateAggregateDevice(configuration as CFDictionary, &newDevice), "設定音訊擷取")
        self.format = format
        tapDescription = tap
        tapID = newTap
        deviceID = newDevice
        keepTap = true
    }

    func start(queue: DispatchQueue, onAudio: @escaping (AVAudioPCMBuffer) -> Void) throws {
        let format = format
        let bytesPerFrame = Int(format.streamDescription.pointee.mBytesPerFrame)
        try Self.check(AudioDeviceCreateIOProcIDWithBlock(&ioProc, deviceID, queue) { _, input, _, _, _ in
            let source = input.pointee.mBuffers
            let byteCount = Int(source.mDataByteSize)
            guard bytesPerFrame > 0, byteCount >= bytesPerFrame, let data = source.mData,
                  let pcm = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(byteCount / bytesPerFrame)),
                  let target = pcm.mutableAudioBufferList.pointee.mBuffers.mData else { return }
            pcm.frameLength = pcm.frameCapacity
            memcpy(target, data, Int(pcm.frameLength) * bytesPerFrame)
            onAudio(pcm)
        }, "準備音訊串流")
        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            self?.updateAudioProcesses()
        }
        var processList = Self.property(kAudioHardwarePropertyProcessObjectList)
        try Self.check(AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject), &processList, .main, listener
        ), "監聽音源變更")
        processListener = listener
        updateAudioProcesses()
        try Self.check(AudioDeviceStart(deviceID, ioProc), "開始擷取 App 音訊")
    }

    func stop() {
        if let processListener {
            var processList = Self.property(kAudioHardwarePropertyProcessObjectList)
            AudioObjectRemovePropertyListenerBlock(
                AudioObjectID(kAudioObjectSystemObject), &processList, .main, processListener
            )
            self.processListener = nil
        }
        if let ioProc {
            AudioDeviceStop(deviceID, ioProc)
            AudioDeviceDestroyIOProcID(deviceID, ioProc)
            self.ioProc = nil
        }
        if deviceID != kAudioObjectUnknown {
            AudioHardwareDestroyAggregateDevice(deviceID)
            deviceID = kAudioObjectUnknown
        }
        if tapID != kAudioObjectUnknown {
            AudioHardwareDestroyProcessTap(tapID)
            tapID = kAudioObjectUnknown
        }
    }

    deinit { stop() }

    private func updateAudioProcesses() {
        guard tapID != kAudioObjectUnknown,
              let processes = try? Self.processes(for: Set(tapDescription.bundleIDs)),
              Set(processes) != Set(tapDescription.processes) else { return }
        let previous = tapDescription.processes
        tapDescription.processes = processes
        var address = Self.property(kAudioTapPropertyDescription)
        var description = Unmanaged.passUnretained(tapDescription).toOpaque()
        let result = AudioObjectSetPropertyData(
            tapID, &address, 0, nil, UInt32(MemoryLayout.size(ofValue: description)), &description
        )
        if result != noErr { tapDescription.processes = previous }
    }

    private static func processes(for bundleIDs: Set<String>) throws -> [AudioObjectID] {
        var address = property(kAudioHardwarePropertyProcessObjectList)
        let system = AudioObjectID(kAudioObjectSystemObject)
        var size: UInt32 = 0
        try check(AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size), "查詢 App 音訊")
        guard size > 0 else { return [] }
        var objects = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.stride)
        guard !objects.isEmpty else { return [] }
        let result = objects.withUnsafeMutableBytes { bytes in
            AudioObjectGetPropertyData(system, &address, 0, nil, &size, bytes.baseAddress!)
        }
        try check(result, "查詢 App 音訊")
        return objects.prefix(Int(size) / MemoryLayout<AudioObjectID>.stride).filter { object in
            var appAddress = property(kAudioProcessPropertyBundleID)
            var value: Unmanaged<CFString>?
            var valueSize = UInt32(MemoryLayout.size(ofValue: value))
            let result = AudioObjectGetPropertyData(object, &appAddress, 0, nil, &valueSize, &value)
            guard result == noErr, let bundleID = value?.takeRetainedValue() as String? else { return false }
            return bundleIDs.contains(bundleID)
        }
    }

    private static func property(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal,
                                   mElement: kAudioObjectPropertyElementMain)
    }

    private static func check(_ status: OSStatus, _ operation: String) throws {
        guard status == noErr else { throw CueError(InterfaceCopy.current.format("%@失敗（%d）。", InterfaceCopy.current(operation), status)) }
    }
}
