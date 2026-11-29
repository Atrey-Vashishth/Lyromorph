import Foundation
import LyromorphAudioRing

public final class SPSCRingBuffer: @unchecked Sendable {
    public static let defaultFrameCapacity = 32_768
    internal let pointer: OpaquePointer

    public init(frameCapacity: Int = SPSCRingBuffer.defaultFrameCapacity) {
        guard let pointer = LARSPSCRingCreate(frameCapacity) else {
            preconditionFailure("Ring capacity must be a nonzero power of two")
        }
        self.pointer = pointer
    }

    deinit { LARSPSCRingDestroy(pointer) }

    public func read(into destination: UnsafeMutablePointer<Float>, frameCount: Int) -> Int {
        LARSPSCRingRead(pointer, destination, frameCount)
    }
}
