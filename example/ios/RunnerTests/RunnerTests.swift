import Flutter
import XCTest
@testable import sdk_ads

class RunnerTests: XCTestCase {
    @MainActor func testNativeVersion() {
        let plugin = SdkAdsPlugin()
        let call = FlutterMethodCall(methodName: "version", arguments: nil)
        let reply = expectation(description: "Native library version")
        plugin.handle(call) { result in
            XCTAssertEqual(result as? String, "0.10.1")
            reply.fulfill()
        }
        waitForExpectations(timeout: 1)
    }
}
