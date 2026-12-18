import XCTest
@testable import WorkToolsCore

final class SmokeTests: XCTestCase {
    func testVersionIsNotEmpty() {
        XCTAssertFalse(WorkToolsCoreVersion.current.isEmpty)
    }
}
