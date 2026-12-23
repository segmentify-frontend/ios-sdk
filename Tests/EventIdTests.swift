import XCTest
@testable import Segmentify

final class EventIdTests: XCTestCase {
    private var manager: SegmentifyManager!

    override func setUp() {
        super.setUp()
        URLProtocol.registerClass(MockURLProtocol.self)
        SegmentifyTestSupport.configureSegmentify()
        manager = SegmentifyManager.sharedManager()
    }

    override func tearDown() {
        URLProtocol.unregisterClass(MockURLProtocol.self)
        MockURLProtocol.requestHandler = nil
        SegmentifyTestSupport.resetTestNetworking()
        SegmentifyTestSupport.clearSessionDefaults()
        super.tearDown()
    }

    func testEventCarriesLowerCaseUuidEventId() {
        let sentRequest = captureEvent {
            self.manager.sendWishlistAdd(productId: "p1")
        }

        XCTAssertTrue(isLowerCaseUuid(sentRequest["eventId"]))
    }

    func testTwoEventsGetDifferentEventIds() {
        let first = captureEvent {
            self.manager.sendWishlistAdd(productId: "p1")
        }
        let second = captureEvent {
            self.manager.sendWishlistRemove(productId: "p1")
        }

        XCTAssertTrue(isLowerCaseUuid(first["eventId"]))
        XCTAssertTrue(isLowerCaseUuid(second["eventId"]))
        XCTAssertNotEqual(first["eventId"] as? String, second["eventId"] as? String)
    }

    func testSerialisingTheSameEventAgainKeepsItsEventId() {
        let sentRequest = captureEvent {
            self.manager.sendWishlistAdd(productId: "p1")
        }

        let serialisedAgain = manager.testingCurrentRequestDictionary()

        XCTAssertTrue(isLowerCaseUuid(sentRequest["eventId"]))
        XCTAssertEqual(sentRequest["eventId"] as? String, serialisedAgain["eventId"] as? String)
    }

    func testEventSentAfterSessionFetchCarriesEventId() {
        manager.testingClearNetworkSession()
        SegmentifyTestSupport.seedSessionDefaults()

        let sentRequest = captureEvent {
            self.manager.sendWishlistAdd(productId: "p1")
        }

        XCTAssertTrue(isLowerCaseUuid(sentRequest["eventId"]))
    }

    func testEachCdpRequestGetsItsOwnEventId() {
        let first = manager.makeCdpRequest().toDictionary()
        let second = manager.makeCdpRequest().toDictionary()

        XCTAssertTrue(isLowerCaseUuid(first["eventId"]))
        XCTAssertTrue(isLowerCaseUuid(second["eventId"]))
        XCTAssertNotEqual(first["eventId"] as? String, second["eventId"] as? String)
    }

    private func isLowerCaseUuid(_ value: Any?) -> Bool {
        guard let eventId = value as? String else {
            return false
        }
        return UUID(uuidString: eventId) != nil && eventId == eventId.lowercased()
    }

    private func captureEvent(_ send: @escaping () -> Void) -> [AnyHashable: Any] {
        let eventSent = expectation(description: "event dispatched")
        var sentRequest: [AnyHashable: Any] = [:]

        MockURLProtocol.requestHandler = SegmentifyTestSupport.routeRequests { request in
            sentRequest = self.manager.testingCurrentRequestDictionary()
            eventSent.fulfill()
            let response = SegmentifyTestSupport.httpResponse(for: request)
            let data = try SegmentifyTestSupport.emptyEventResponse()
            return (response, data)
        }

        send()

        wait(for: [eventSent], timeout: 3)
        return sentRequest
    }
}
