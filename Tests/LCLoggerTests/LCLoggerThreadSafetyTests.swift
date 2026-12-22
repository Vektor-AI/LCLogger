import XCTest
import Combine
@testable import LCLogger

/// Loggers are called from any thread. The counters belong to one logger, the
/// line buffer to all of them.
final class LCLoggerThreadSafetyTests: XCTestCase {

    override func setUp() {
        super.setUp()
        LCLogger.logs.send([])
    }

    override func tearDown() {
        LCLogger.logs.send([])
        super.tearDown()
    }

    func testCallsFromManyThreadsAreAllCountedAndKept() {
        let loggers = [LCLogger.shared(), LCLogger.shared()]
        // As many lines as the buffer keeps, so a missing line is a lost one.
        let calls = LCLogger.maxStoredLogs

        DispatchQueue.concurrentPerform(iterations: calls) { index in
            let logger = loggers[index % loggers.count]
            logger.construct()
            logger.log("msg-\(index)")
            logger.destruct()
        }

        XCTAssertEqual(loggers.map(\.countOfInit), [calls / 2, calls / 2])
        XCTAssertEqual(loggers.map(\.countOfDeinit), [calls / 2, calls / 2])
        let lines = LCLogger.logs.value.map(\.message)
        XCTAssertEqual(lines.count, calls)
        let lost = Set((0..<calls).map { "msg-\($0)" }).subtracting(lines)
        XCTAssertTrue(lost.isEmpty, "\(lost.count) lines were lost")
    }

    func testASubscriberOfTheBufferMayCallALogger() {
        let logger = LCLogger.shared()
        // Called once with the buffer as it is and once per line.
        let subscription = LCLogger.logs.sink { _ in logger.construct() }

        logger.log("msg")
        subscription.cancel()

        XCTAssertEqual(logger.countOfInit, 2)
        XCTAssertEqual(LCLogger.logs.value.map(\.message), ["msg"])
    }
}
