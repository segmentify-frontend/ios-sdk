import XCTest
@testable import Segmentify

final class PushClickInteractionTests: XCTestCase {
    private var manager: SegmentifyManager!

    override func setUp() {
        super.setUp()
        URLProtocol.registerClass(MockURLProtocol.self)
        SegmentifyTestSupport.configureSegmentify()
        SegmentifyManager.setPushConfig(dataCenterUrlPush: SegmentifyTestSupport.dataCenterURL)
        manager = SegmentifyManager.sharedManager()
    }

    override func tearDown() {
        URLProtocol.unregisterClass(MockURLProtocol.self)
        MockURLProtocol.requestHandler = nil
        SegmentifyTestSupport.resetTestNetworking()
        UserDefaults.standard.removeObject(forKey: "SEGMENTIFY_PUSH_CAMPAIGN_ID")
        super.tearDown()
    }

    func testClickSendsPushInteractionWithSuppliedInteractionId() {
        let interactionSent = expectation(description: "push interaction dispatched")
        var sentRequest: [AnyHashable: Any] = [:]

        MockURLProtocol.requestHandler = stubAllRequests(onInteraction: { body in
            sentRequest = body
            interactionSent.fulfill()
        })

        manager.sendNotificationInteraction(segmentifyObject: makeClick(instanceId: "psh_abc", interactionId: "static"))

        wait(for: [interactionSent], timeout: 3)
        XCTAssertEqual(sentRequest["name"] as? String, "INTERACTION")
        XCTAssertEqual(sentRequest["type"] as? String, "push")
        XCTAssertEqual(sentRequest["instanceId"] as? String, "psh_abc")
        XCTAssertEqual(sentRequest["interactionId"] as? String, "static")
    }

    func testClickFallsBackToInstanceIdWhenInteractionIdMissing() {
        let interactionSent = expectation(description: "push interaction dispatched")
        var sentRequest: [AnyHashable: Any] = [:]

        MockURLProtocol.requestHandler = stubAllRequests(onInteraction: { body in
            sentRequest = body
            interactionSent.fulfill()
        })

        manager.sendNotificationInteraction(segmentifyObject: makeClick(instanceId: "psh_abc", interactionId: nil))

        wait(for: [interactionSent], timeout: 3)
        XCTAssertEqual(sentRequest["type"] as? String, "push")
        XCTAssertEqual(sentRequest["interactionId"] as? String, "psh_abc")
    }

    func testClickKeepsPostingLegacyNotificationInteraction() {
        let legacyPosted = expectation(description: "legacy notification interaction posted")

        MockURLProtocol.requestHandler = stubAllRequests(onLegacyNotification: {
            legacyPosted.fulfill()
        })

        manager.sendNotificationInteraction(segmentifyObject: makeClick(instanceId: "psh_abc", interactionId: "static"))

        wait(for: [legacyPosted], timeout: 3)
        XCTAssertEqual(UserDefaults.standard.string(forKey: "SEGMENTIFY_PUSH_CAMPAIGN_ID"), "psh_abc")
    }

    func testClickViewStillSendsClickType() {
        let interactionSent = expectation(description: "click interaction dispatched")
        var sentRequest: [AnyHashable: Any] = [:]

        MockURLProtocol.requestHandler = stubAllRequests(onInteraction: { _ in
            sentRequest = self.manager.testingCurrentRequestDictionary()
            interactionSent.fulfill()
        })

        manager.sendClickView(instanceId: "widget_1", interactionId: "product_1")

        wait(for: [interactionSent], timeout: 3)
        XCTAssertEqual(sentRequest["type"] as? String, "click")
        XCTAssertEqual(sentRequest["instanceId"] as? String, "widget_1")
        XCTAssertEqual(sentRequest["interactionId"] as? String, "product_1")
    }

    func testHandlePushClickedPostsInteractionWithPayloadInstanceId() {
        let legacyPosted = expectation(description: "push click posted to the interaction endpoint")

        MockURLProtocol.requestHandler = stubAllRequests(onLegacyNotification: {
            legacyPosted.fulfill()
        })

        manager.handlePushClicked(SegmentifyPushPayload(userInfo: ["instanceId": "psh_abc"]))

        wait(for: [legacyPosted], timeout: 3)
        XCTAssertEqual(UserDefaults.standard.string(forKey: "SEGMENTIFY_PUSH_CAMPAIGN_ID"), "psh_abc")
    }

    func testHandlePushReceivedPostsViewToTheInteractionEndpoint() {
        let viewPosted = expectation(description: "push view posted to the interaction endpoint")

        MockURLProtocol.requestHandler = stubAllRequests(onLegacyNotification: {
            viewPosted.fulfill()
        })

        manager.handlePushReceived(SegmentifyPushPayload(userInfo: ["instanceId": "psh_abc"]))

        wait(for: [viewPosted], timeout: 3)
    }

    func testHandlePushWithoutInstanceIdSendsNothing() {
        let nothingSent = expectation(description: "no push interaction request")
        nothingSent.isInverted = true

        MockURLProtocol.requestHandler = stubAllRequests(onLegacyNotification: {
            nothingSent.fulfill()
        })

        manager.handlePushReceived(SegmentifyPushPayload(userInfo: [:]))
        manager.handlePushClicked(SegmentifyPushPayload(userInfo: ["instanceId": ""]))

        wait(for: [nothingSent], timeout: 1)
        XCTAssertNil(UserDefaults.standard.string(forKey: "SEGMENTIFY_PUSH_CAMPAIGN_ID"))
    }

    func testPushPayloadReadsCorrelationId() {
        let payload = SegmentifyPushPayload(userInfo: ["instanceId": "psh_abc", "correlationId": "corr-1"])

        XCTAssertEqual(payload.correlationId, "corr-1")
    }

    func testPushPayloadTreatsEmptyCorrelationIdAsMissing() {
        XCTAssertNil(SegmentifyPushPayload(userInfo: ["instanceId": "psh_abc", "correlationId": ""]).correlationId)
        XCTAssertNil(SegmentifyPushPayload(userInfo: ["instanceId": "psh_abc"]).correlationId)
    }

    func testFromPushCopiesInstanceIdAndCorrelationId() {
        let model = NotificationModel.fromPush(userInfo: ["instanceId": "psh_abc", "correlationId": "corr-1"], type: .VIEW)

        XCTAssertEqual(model.type, .VIEW)
        XCTAssertEqual(model.instanceId, "psh_abc")
        XCTAssertEqual(model.correlationId, "corr-1")
    }

    func testCorrelationIdIsEncodedInInteractionBody() throws {
        let model = makeClick(instanceId: "psh_abc", interactionId: nil)
        model.correlationId = "corr-1"

        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(model)) as? [String: Any]

        XCTAssertEqual(json?["correlationId"] as? String, "corr-1")
        XCTAssertEqual(json?["instanceId"] as? String, "psh_abc")
    }

    func testPushPayloadReadsUnifonicReferenceIds() {
        let payload = SegmentifyPushPayload(userInfo: [
            "instanceId": "psh_abc", "mccCampaignId": "mcc-1", "notificationId": "notif-1", "subscriptionId": "sub-1"
        ])

        XCTAssertEqual(payload.mccCampaignId, "mcc-1")
        XCTAssertEqual(payload.notificationId, "notif-1")
        XCTAssertEqual(payload.subscriptionId, "sub-1")
    }

    func testPushPayloadTreatsEmptyReferenceIdsAsMissing() {
        let blank = SegmentifyPushPayload(userInfo: ["instanceId": "psh_abc", "mccCampaignId": "", "notificationId": " ", "subscriptionId": ""])
        let missing = SegmentifyPushPayload(userInfo: ["instanceId": "psh_abc"])

        for payload in [blank, missing] {
            XCTAssertNil(payload.mccCampaignId)
            XCTAssertNil(payload.notificationId)
            XCTAssertNil(payload.subscriptionId)
        }
    }

    func testFromPushCopiesAllReferenceIdsAndThePushUserReplacesTheStoredUser() {
        withStoredUserId("stored-user") {
            let model = NotificationModel.fromPush(userInfo: [
                "instanceId": "psh_abc", "correlationId": "corr-1", "mccCampaignId": "mcc-1",
                "notificationId": "notif-1", "subscriptionId": "sub-1", "userId": "push-user"
            ], type: .CLICK)

            XCTAssertEqual(model.correlationId, "corr-1")
            XCTAssertEqual(model.mccCampaignId, "mcc-1")
            XCTAssertEqual(model.notificationId, "notif-1")
            XCTAssertEqual(model.subscriptionId, "sub-1")
            XCTAssertEqual(model.userId, "push-user")
        }
    }

    func testFromPushKeepsStoredUserWhenPushHasNoUserId() {
        withStoredUserId("stored-user") {
            let model = NotificationModel.fromPush(userInfo: ["instanceId": "psh_abc"], type: .VIEW)

            XCTAssertEqual(model.userId, "stored-user")
        }
    }

    /// Runs `body` with SEGMENTIFY_USER_ID set to `userId`, then puts back the value that was
    /// there before (or removes the key), so the test does not change the real stored user.
    /// NotificationModel reads UserDefaults.standard, so a separate suite would not be seen.
    private func withStoredUserId(_ userId: String, _ body: () throws -> Void) rethrows {
        let key = "SEGMENTIFY_USER_ID"
        let previous = UserDefaults.standard.object(forKey: key)
        UserDefaults.standard.set(userId, forKey: key)
        defer {
            if let previous = previous {
                UserDefaults.standard.set(previous, forKey: key)
            } else {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
        try body()
    }

    func testReferenceIdsAreEncodedInInteractionBody() throws {
        let model = makeClick(instanceId: "psh_abc", interactionId: nil)
        model.mccCampaignId = "mcc-1"
        model.notificationId = "notif-1"
        model.subscriptionId = "sub-1"
        model.userId = "push-user"

        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(model)) as? [String: Any]

        XCTAssertEqual(json?["mccCampaignId"] as? String, "mcc-1")
        XCTAssertEqual(json?["notificationId"] as? String, "notif-1")
        XCTAssertEqual(json?["subscriptionId"] as? String, "sub-1")
        XCTAssertEqual(json?["userId"] as? String, "push-user")
    }

    func testBlankReferenceIdsAreNotSentAndTheAppsObjectStaysAsItWas() {
        let legacyPosted = expectation(description: "legacy notification interaction posted")
        var body: [AnyHashable: Any] = [:]
        MockURLProtocol.requestHandler = { request in
            if request.url?.path == "/native/interaction/notification" {
                body = Self.jsonBody(of: request)
                legacyPosted.fulfill()
            }
            return (SegmentifyTestSupport.httpResponse(for: request), try SegmentifyTestSupport.emptyEventResponse())
        }
        let model = makeClick(instanceId: "psh_abc", interactionId: nil)
        model.correlationId = " "
        model.mccCampaignId = ""
        model.notificationId = " "
        model.subscriptionId = "sub-1"

        manager.sendNotificationInteraction(segmentifyObject: model)

        wait(for: [legacyPosted], timeout: 3)
        XCTAssertEqual(body["instanceId"] as? String, "psh_abc")
        XCTAssertNil(body["correlationId"])
        XCTAssertNil(body["mccCampaignId"])
        XCTAssertNil(body["notificationId"])
        XCTAssertEqual(body["subscriptionId"] as? String, "sub-1")
        XCTAssertEqual(model.correlationId, " ")
        XCTAssertEqual(model.mccCampaignId, "")
    }

    /// SFY-30720: a push click is an event like any other, so each has an id of its own.
    func testEveryPushClickEventHasItsOwnEventId() throws {
        let sent = expectation(description: "two push interactions dispatched")
        sent.expectedFulfillmentCount = 2
        let lock = NSLock()
        var ids: [String] = []
        MockURLProtocol.requestHandler = stubAllRequests(onInteraction: { body in
            lock.lock(); ids.append(body["eventId"] as? String ?? ""); lock.unlock()
            sent.fulfill()
        })

        manager.sendNotificationInteraction(segmentifyObject: makeClick(instanceId: "psh_1", interactionId: nil))
        manager.sendNotificationInteraction(segmentifyObject: makeClick(instanceId: "psh_1", interactionId: nil))

        wait(for: [sent], timeout: 3)
        lock.lock(); defer { lock.unlock() }
        XCTAssertEqual(Set(ids).count, 2)
        for id in ids {
            XCTAssertNotNil(UUID(uuidString: id), "not a UUID: \(id)")
        }
    }

    /// A button tap carries both the button (SFY-24754) and what the push sent along (CON-6494).
    func testAButtonTapCarriesItsActionIdAndTheReferenceIds() throws {
        let payload = SegmentifyPushPayload(userInfo: [
            "instanceId": "psh_abc", "correlationId": "corr-1", "mccCampaignId": "mcc-1", "notificationId": "notif-1",
            "subscriptionId": "sub-1", "userId": "push-user", "aps": ["category": "segmentify_2"]
        ])

        let model = try XCTUnwrap(SegmentifyManager.pushInteractionModel(payload: payload, type: .CLICK, actionIdentifier: "action1"))
        let body = try XCTUnwrap(SegmentifyManager.interactionPayload(for: model))

        XCTAssertEqual((body["params"] as? [String: Any])?["actionId"] as? String, "action1")
        XCTAssertEqual(body["correlationId"] as? String, "corr-1")
        XCTAssertEqual(body["mccCampaignId"] as? String, "mcc-1")
        XCTAssertEqual(body["notificationId"] as? String, "notif-1")
        XCTAssertEqual(body["subscriptionId"] as? String, "sub-1")
        XCTAssertEqual(body["userId"] as? String, "push-user")
    }

    /// What `handlePushNotificationResponse` reports and opens. The response itself cannot be built in a test.
    func testATapOpensTheTappedButtonsLinkElseThePushsAndADismissalOpensNothing() {
        let payload = SegmentifyPushPayload(userInfo: [
            "instanceId": "psh_abc", "deeplink": "app://push", "aps": ["category": "segmentify_2"],
            "actions": [["title": "Buy", "deeplink": "app://buy"], ["title": "Later"]]
        ])
        let body = "com.apple.UNNotificationDefaultActionIdentifier"
        let dismiss = SegmentifyManager.dismissActionIdentifier

        XCTAssertEqual(SegmentifyManager.tapLink(of: payload, actionIdentifier: body)?.absoluteString, "app://push")
        XCTAssertEqual(SegmentifyManager.tapLink(of: payload, actionIdentifier: "action0")?.absoluteString, "app://buy")
        XCTAssertEqual(SegmentifyManager.tapLink(of: payload, actionIdentifier: "action1")?.absoluteString, "app://push")
        XCTAssertNil(SegmentifyManager.tapLink(of: payload, actionIdentifier: dismiss))
        XCTAssertTrue(SegmentifyManager.reportsTap(on: payload, actionIdentifier: "action0"))
        XCTAssertFalse(SegmentifyManager.reportsTap(on: payload, actionIdentifier: dismiss))

        let foreign = SegmentifyPushPayload(userInfo: ["deeplink": "app://other"])
        XCTAssertNil(SegmentifyManager.tapLink(of: foreign, actionIdentifier: body))
        XCTAssertFalse(SegmentifyManager.reportsTap(on: foreign, actionIdentifier: body))
    }

    func testClickDoesNotLeakPushFieldsIntoSharedRequest() {
        let interactionSent = expectation(description: "push interaction dispatched")

        MockURLProtocol.requestHandler = stubAllRequests(onInteraction: { _ in
            interactionSent.fulfill()
        })

        manager.sendNotificationInteraction(segmentifyObject: makeClick(instanceId: "psh_abc", interactionId: "static"))

        wait(for: [interactionSent], timeout: 3)
        let shared = manager.testingCurrentRequestDictionary()
        XCTAssertNotEqual(shared["type"] as? String, "push")
        XCTAssertNotEqual(shared["instanceId"] as? String, "psh_abc")
        XCTAssertNotEqual(shared["interactionId"] as? String, "static")
    }

    func testClickFromBackgroundThreadIsSent() {
        let interactionSent = expectation(description: "push interaction dispatched")
        var sentRequest: [AnyHashable: Any] = [:]

        MockURLProtocol.requestHandler = stubAllRequests(onInteraction: { body in
            sentRequest = body
            interactionSent.fulfill()
        })

        DispatchQueue.global().async {
            self.manager.sendNotificationInteraction(segmentifyObject: self.makeClick(instanceId: "psh_bg", interactionId: nil))
        }

        wait(for: [interactionSent], timeout: 3)
        XCTAssertEqual(sentRequest["instanceId"] as? String, "psh_bg")
    }

    func testPushPayloadReadsFirebaseInstanceId() {
        let payload = SegmentifyPushPayload(userInfo: [
            "gcm.message_id": "1",
            "gcm.notification.instanceId": "psh_fcm"
        ])

        XCTAssertEqual(payload.instanceId, "psh_fcm")
        XCTAssertTrue(payload.isSegmentifyNotification)
    }

    func testTopLevelInstanceIdWinsOverFirebaseKey() {
        let payload = SegmentifyPushPayload(userInfo: [
            "instanceId": "psh_top",
            "gcm.notification.instanceId": "psh_fcm"
        ])

        XCTAssertEqual(payload.instanceId, "psh_top")
    }

    func testFromPushCopiesFirebaseInstanceIdAndProvider() {
        let model = NotificationModel.fromPush(userInfo: [
            "gcm.message_id": "1",
            "gcm.notification.instanceId": "psh_fcm"
        ], type: .CLICK)

        XCTAssertEqual(model.instanceId, "psh_fcm")
        XCTAssertEqual(model.providerType, .FIREBASE)
    }

    func testFromPushDetectsApnsProvider() {
        let userInfo: [AnyHashable: Any] = ["instanceId": "psh_apns", "aps": ["alert": ["body": "hi"]]]

        XCTAssertEqual(NotificationModel.fromPush(userInfo: userInfo, type: .VIEW).providerType, .APNS)
        XCTAssertEqual(NotificationModel.fromPush(userInfo: userInfo, type: .CLICK).providerType, .APNS)
    }

    // SFY-24754: a button tap's request carries params.actionId, a body tap's does not.
    func testButtonTapPostsActionIdAndBodyTapDoesNot() throws {
        let lock = NSLock()
        var bodies: [[String: Any]] = []
        let posted = expectation(description: "two push clicks posted")
        posted.expectedFulfillmentCount = 2
        MockURLProtocol.requestHandler = { request in
            if request.url?.absoluteString.contains("/native/interaction/notification") == true {
                lock.lock(); bodies.append(SegmentifyTestSupport.requestBody(of: request) ?? [:]); lock.unlock()
                posted.fulfill()
            }
            return (SegmentifyTestSupport.httpResponse(for: request), try SegmentifyTestSupport.emptyEventResponse())
        }
        func push(_ instanceId: String) -> SegmentifyPushPayload {
            SegmentifyPushPayload(userInfo: ["instanceId": instanceId, "aps": ["category": "segmentify_2"]])
        }

        manager.handlePushClicked(push("psh_button"), actionIdentifier: "action1")
        manager.handlePushClicked(push("psh_body"), actionIdentifier: "com.apple.UNNotificationDefaultActionIdentifier")

        wait(for: [posted], timeout: 3)
        lock.lock(); defer { lock.unlock() }
        let button = try XCTUnwrap(bodies.first { $0["instanceId"] as? String == "psh_button" })
        XCTAssertEqual(button["type"] as? String, "CLICK")
        XCTAssertEqual((button["params"] as? [String: Any])?["actionId"] as? String, "action1")
        let bodyTap = try XCTUnwrap(bodies.first { $0["instanceId"] as? String == "psh_body" })
        XCTAssertNil((bodyTap["params"] as? [String: Any])?["actionId"])
    }

    private func makeClick(instanceId: String, interactionId: String?) -> NotificationModel {
        let model = NotificationModel()
        model.type = .CLICK
        model.instanceId = instanceId
        model.interactionId = interactionId
        return model
    }

    private func stubAllRequests(
        onInteraction: @escaping (_ body: [AnyHashable: Any]) -> Void = { _ in },
        onLegacyNotification: @escaping () -> Void = {}
    ) -> (URLRequest) throws -> (HTTPURLResponse, Data) {
        { request in
            let path = request.url?.absoluteString ?? ""
            if path.contains("/add/events/") {
                onInteraction(Self.jsonBody(of: request))
            }
            if path.contains("/native/interaction/notification") {
                onLegacyNotification()
            }
            let response = SegmentifyTestSupport.httpResponse(for: request)
            let data = try SegmentifyTestSupport.emptyEventResponse()
            return (response, data)
        }
    }

    /// URLProtocol may expose the POST body as a stream instead of `httpBody`.
    private static func jsonBody(of request: URLRequest) -> [AnyHashable: Any] {
        var data = request.httpBody
        if data == nil, let stream = request.httpBodyStream {
            var buffer = Data()
            stream.open()
            defer { stream.close() }
            let chunk = UnsafeMutablePointer<UInt8>.allocate(capacity: 4096)
            defer { chunk.deallocate() }
            while stream.hasBytesAvailable {
                let read = stream.read(chunk, maxLength: 4096)
                if read <= 0 { break }
                buffer.append(chunk, count: read)
            }
            data = buffer
        }
        guard let data,
              let json = try? JSONSerialization.jsonObject(with: data) as? [AnyHashable: Any] else {
            return [:]
        }
        return json
    }
}
