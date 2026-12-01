import CoreAudio
import Foundation
import LyromorphAudioRing

public enum AudioTapError: Error, Sendable {
    case processNotFound
    case permissionDenied
    case coreAudio(OSStatus)
}

/// Owns the private process tap and aggregate device. Creation and teardown run off the IO thread.
public final class MusicProcessTap: @unchecked Sendable {
    public static let musicBundleIdentifier = "com.apple.Music"

    private let ring: SPSCRingBuffer
    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var ioProcID: AudioDeviceIOProcID?
    public private(set) var processID = AudioObjectID(kAudioObjectUnknown)
    public private(set) var sampleRate: Double = 48_000

    public init(ring: SPSCRingBuffer, processID: AudioObjectID) throws {
        self.ring = ring
        self.processID = processID
        try createAndStart()
    }

    deinit { stop() }

    public static func currentMusicProcessID() -> AudioObjectID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyProcessObjectList,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size) == noErr else {
            return nil
        }
        var objects = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.stride)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &objects) == noErr else {
            return nil
        }
        for object in objects {
            var bundleAddress = AudioObjectPropertyAddress(
                mSelector: kAudioProcessPropertyBundleID,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            var bundleID: CFString = "" as CFString
            var bundleSize = UInt32(MemoryLayout<CFString>.stride)
            let status = withUnsafeMutablePointer(to: &bundleID) { pointer in
                AudioObjectGetPropertyData(object, &bundleAddress, 0, nil, &bundleSize, pointer)
            }
            if status == noErr, (bundleID as String) == musicBundleIdentifier { return object }
        }
        return nil
    }

    public func stop() {
        if let ioProcID, aggregateID != AudioObjectID(kAudioObjectUnknown) {
            AudioDeviceStop(aggregateID, ioProcID)
            AudioDeviceDestroyIOProcID(aggregateID, ioProcID)
            self.ioProcID = nil
        }
        if aggregateID != AudioObjectID(kAudioObjectUnknown) {
            AudioHardwareDestroyAggregateDevice(aggregateID)
            aggregateID = AudioObjectID(kAudioObjectUnknown)
        }
        if tapID != AudioObjectID(kAudioObjectUnknown) {
            AudioHardwareDestroyProcessTap(tapID)
            tapID = AudioObjectID(kAudioObjectUnknown)
        }
    }

    private func createAndStart() throws {
        let description = CATapDescription(stereoMixdownOfProcesses: [processID])
        description.muteBehavior = .unmuted
        var newTapID = AudioObjectID(kAudioObjectUnknown)
        var status = AudioHardwareCreateProcessTap(description, &newTapID)
        guard status == noErr else { throw map(status) }
        tapID = newTapID

        let tapUID = try stringProperty(tapID, selector: kAudioDevicePropertyDeviceUID)
        let aggregateDescription: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Lyromorph Private Music Tap",
            kAudioAggregateDeviceUIDKey: "com.lyromorph.music.tap.\(UUID().uuidString)",
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapListKey: [[
                kAudioSubTapUIDKey: tapUID,
                kAudioSubTapDriftCompensationKey: true
            ]]
        ]
        var newAggregateID = AudioObjectID(kAudioObjectUnknown)
        status = AudioHardwareCreateAggregateDevice(aggregateDescription as CFDictionary, &newAggregateID)
        guard status == noErr else {
            AudioHardwareDestroyProcessTap(tapID)
            tapID = AudioObjectID(kAudioObjectUnknown)
            throw map(status)
        }
        aggregateID = newAggregateID
        var formatAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamFormat,
            mScope: kAudioObjectPropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )
        var streamFormat = AudioStreamBasicDescription()
        var formatSize = UInt32(MemoryLayout<AudioStreamBasicDescription>.stride)
        if AudioObjectGetPropertyData(aggregateID, &formatAddress, 0, nil, &formatSize, &streamFormat) == noErr,
           streamFormat.mSampleRate > 0 {
            sampleRate = streamFormat.mSampleRate
        }

        let callback: AudioDeviceIOProc = { _, _, inputData, _, _, _, clientData in
            guard let clientData else { return noErr }
            let ring = OpaquePointer(clientData)
            let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: inputData))
            if buffers.count == 1, let data = buffers[0].mData {
                let frames = MusicProcessTap.interleavedFrameCount(
                    byteSize: buffers[0].mDataByteSize,
                    channelCount: buffers[0].mNumberChannels
                )
                let samples = data.assumingMemoryBound(to: Float.self)
                _ = LARSPSCRingWriteInterleaved(ring, samples, frames, Int(buffers[0].mNumberChannels))
            } else if buffers.count >= 2,
                      let leftData = buffers[0].mData,
                      let rightData = buffers[1].mData {
                let frames = MusicProcessTap.planarFrameCount(
                    leftByteSize: buffers[0].mDataByteSize,
                    rightByteSize: buffers[1].mDataByteSize
                )
                _ = LARSPSCRingWritePlanarStereo(
                    ring,
                    leftData.assumingMemoryBound(to: Float.self),
                    rightData.assumingMemoryBound(to: Float.self),
                    frames
                )
            }
            return noErr
        }
        var newIOProcID: AudioDeviceIOProcID?
        status = AudioDeviceCreateIOProcID(aggregateID, callback, UnsafeMutableRawPointer(ring.pointer), &newIOProcID)
        guard status == noErr, let newIOProcID else { stop(); throw map(status) }
        ioProcID = newIOProcID
        status = AudioDeviceStart(aggregateID, newIOProcID)
        guard status == noErr else { stop(); throw map(status) }
    }

    static func interleavedFrameCount(byteSize: UInt32, channelCount: UInt32) -> Int {
        guard channelCount > 0 else { return 0 }
        return Int(byteSize) / MemoryLayout<Float>.stride / Int(channelCount)
    }

    static func planarFrameCount(leftByteSize: UInt32, rightByteSize: UInt32) -> Int {
        Int(min(leftByteSize, rightByteSize)) / MemoryLayout<Float>.stride
    }

    private func stringProperty(_ object: AudioObjectID, selector: AudioObjectPropertySelector) throws -> String {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var value: CFString = "" as CFString
        var size = UInt32(MemoryLayout<CFString>.stride)
        let status = withUnsafeMutablePointer(to: &value) { pointer in
            AudioObjectGetPropertyData(object, &address, 0, nil, &size, pointer)
        }
        guard status == noErr else { throw map(status) }
        return value as String
    }

    private func map(_ status: OSStatus) -> AudioTapError {
        if status == OSStatus(-47_011) || status == OSStatus(-17_443) { return .permissionDenied }
        return .coreAudio(status)
    }
}
