import XCTest
import LyromorphAudioRing

final class SPSCRingBufferTests: XCTestCase {
    func testWrapAroundPreservesFrameOrder() {
        let ring = LARSPSCRingCreate(8)!
        defer { LARSPSCRingDestroy(ring) }
        var first: [Float] = [0, 1, 2, 3, 4, 5]
        XCTAssertEqual(LARSPSCRingWrite(ring, &first, 6), 6)
        var discarded = [Float](repeating: -1, count: 4)
        XCTAssertEqual(LARSPSCRingRead(ring, &discarded, 4), 4)
        XCTAssertEqual(discarded, [0, 1, 2, 3])

        var second: [Float] = [6, 7, 8, 9, 10, 11]
        XCTAssertEqual(LARSPSCRingWrite(ring, &second, 6), 6)
        var output = [Float](repeating: -1, count: 8)
        XCTAssertEqual(LARSPSCRingRead(ring, &output, 8), 8)
        XCTAssertEqual(output, [4, 5, 6, 7, 8, 9, 10, 11])
    }

    func testOverrunDropsNewestIncomingAndPreservesUnreadFrames() {
        let ring = LARSPSCRingCreate(4)!
        defer { LARSPSCRingDestroy(ring) }
        var initial: [Float] = [0, 1, 2, 3]
        XCTAssertEqual(LARSPSCRingWrite(ring, &initial, 4), 4)
        var firstTwo = [Float](repeating: -1, count: 2)
        XCTAssertEqual(LARSPSCRingRead(ring, &firstTwo, 2), 2)
        XCTAssertEqual(firstTwo, [0, 1])

        var incoming: [Float] = [4, 5, 6, 7]
        XCTAssertEqual(LARSPSCRingWrite(ring, &incoming, 4), 2)
        var output = [Float](repeating: -1, count: 4)
        XCTAssertEqual(LARSPSCRingRead(ring, &output, 4), 4)
        XCTAssertEqual(output, [2, 3, 4, 5])
    }

    func testInterleavedStereoDownmixIncludesRightChannel() {
        let ring = LARSPSCRingCreate(4)!
        defer { LARSPSCRingDestroy(ring) }
        var rightOnly: [Float] = [0, 1, 0, 1, 0, 1, 0, 1]
        XCTAssertEqual(LARSPSCRingWriteInterleaved(ring, &rightOnly, 4, 2), 4)
        var output = [Float](repeating: -1, count: 4)
        XCTAssertEqual(LARSPSCRingRead(ring, &output, 4), 4)
        XCTAssertEqual(output, [0.5, 0.5, 0.5, 0.5])

        var outOfPhase: [Float] = [1, -1]
        XCTAssertEqual(LARSPSCRingWriteInterleaved(ring, &outOfPhase, 1, 2), 1)
        var mixed: Float = -1
        XCTAssertEqual(LARSPSCRingRead(ring, &mixed, 1), 1)
        XCTAssertEqual(mixed, 0)
    }

    func testConcurrentSingleProducerSingleConsumer() {
        nonisolated(unsafe) let ring = LARSPSCRingCreate(65_536)!
        defer { LARSPSCRingDestroy(ring) }
        let group = DispatchGroup()
        let count = 50_000
        let producer = DispatchQueue(label: "test.producer")
        let consumer = DispatchQueue(label: "test.consumer")
        nonisolated(unsafe) var nextExpected = 0
        nonisolated(unsafe) var failed = false

        group.enter()
        producer.async {
            var value: Float = 0
            while Int(value) < count {
                var mutableValue = value
                if LARSPSCRingWrite(ring, &mutableValue, 1) == 1 { value += 1 }
            }
            group.leave()
        }
        group.enter()
        consumer.async {
            while nextExpected < count && !failed {
                var value: Float = -1
                guard LARSPSCRingRead(ring, &value, 1) == 1 else { continue }
                if Int(value) != nextExpected { failed = true }
                nextExpected += 1
            }
            group.leave()
        }
        group.wait()
        XCTAssertFalse(failed)
        XCTAssertEqual(nextExpected, count)
    }
}
