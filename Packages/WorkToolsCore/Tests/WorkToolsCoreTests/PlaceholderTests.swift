import XCTest
@testable import WorkToolsCore

final class PlaceholderTests: XCTestCase {
    func testCorePackageIsWiredUp() {
        XCTAssertEqual(WorkToolsCore.info.name, "WorkToolsCore")
    }
}
