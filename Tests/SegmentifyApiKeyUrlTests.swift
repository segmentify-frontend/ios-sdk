import XCTest
@testable import Segmentify

final class SegmentifyApiKeyUrlTests: XCTestCase {

    func testEventUrlHasApiKeyQueryParameter() {
        let url = SegmentifyConnectionManager.url(baseUrl: "https://host.test",
                                                  path: SegmentifyConnectionManager.baseUrl,
                                                  apiKey: "key")
        XCTAssertEqual(url?.absoluteString, "https://host.test/add/events/v1.json?apiKey=key")
    }

    func testPushUrlsHaveApiKeyQueryParameter() {
        XCTAssertEqual(SegmentifyConnectionManager.url(baseUrl: "https://push.test", path: "/native/subscription/push",
                                                       apiKey: "key")?.absoluteString,
                       "https://push.test/native/subscription/push?apiKey=key")
        XCTAssertEqual(SegmentifyConnectionManager.url(baseUrl: "https://push.test", path: "/native/interaction/notification",
                                                       apiKey: "key")?.absoluteString,
                       "https://push.test/native/interaction/notification?apiKey=key")
    }

    func testApiKeyWithSpaceIsPercentEncoded() {
        let url = SegmentifyConnectionManager.url(baseUrl: "https://host.test", path: "/add/events/v1.json",
                                                  apiKey: "my key")
        XCTAssertNotNil(url)
        XCTAssertEqual(url?.absoluteString, "https://host.test/add/events/v1.json?apiKey=my%20key")
    }

    func testPlusInApiKeyIsPercentEncoded() {
        let url = SegmentifyConnectionManager.url(baseUrl: "https://host.test", path: "/add/events/v1.json",
                                                  apiKey: "a+b")
        XCTAssertEqual(url?.absoluteString, "https://host.test/add/events/v1.json?apiKey=a%2Bb")
    }

    func testSurroundingWhitespaceOfApiKeyIsTrimmed() {
        let url = SegmentifyConnectionManager.url(baseUrl: "https://host.test", path: "/add/events/v1.json",
                                                  apiKey: "  key \n")
        XCTAssertEqual(url?.absoluteString, "https://host.test/add/events/v1.json?apiKey=key")
    }

    func testMissingOrBlankApiKeyReturnsNil() {
        XCTAssertNil(SegmentifyConnectionManager.url(baseUrl: "https://host.test", path: "/add/events/v1.json", apiKey: nil))
        XCTAssertNil(SegmentifyConnectionManager.url(baseUrl: "https://host.test", path: "/add/events/v1.json", apiKey: ""))
        XCTAssertNil(SegmentifyConnectionManager.url(baseUrl: "https://host.test", path: "/add/events/v1.json", apiKey: "   "))
    }

    func testMissingOrBlankDataCenterReturnsNil() {
        XCTAssertNil(SegmentifyConnectionManager.url(baseUrl: nil, path: "/native/subscription/push", apiKey: "key"))
        XCTAssertNil(SegmentifyConnectionManager.url(baseUrl: "", path: "/native/subscription/push", apiKey: "key"))
        XCTAssertNil(SegmentifyConnectionManager.url(baseUrl: "  ", path: "/native/subscription/push", apiKey: "key"))
    }

    func testRegisterRequestFromDictionaryWithoutApiKeyDoesNotCrash() {
        let request = SegmentifyRegisterRequest(withDictionary: ["token": "abc"])
        XCTAssertEqual(request.apiKey, "")
        XCTAssertEqual(request.token, "abc")
    }
}
