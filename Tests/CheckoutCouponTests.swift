import XCTest
@testable import Segmentify

final class CheckoutCouponTests: XCTestCase {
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
        super.tearDown()
    }

    func testPurchaseCarriesCouponAndOrderNo() {
        let checkout = makeCheckout(orderNo: "ORDER-1", coupon: "SAVE10")

        let sentRequest = captureEvent {
            self.manager.sendPurchase(segmentifyObject: checkout) { _ in }
        }

        XCTAssertEqual(sentRequest["name"] as? String, "CHECKOUT")
        XCTAssertEqual(sentRequest["step"] as? String, "purchase")
        XCTAssertEqual(sentRequest["coupon"] as? String, "SAVE10")
        XCTAssertEqual(sentRequest["orderNo"] as? String, "ORDER-1")
    }

    func testPurchaseWithoutCouponSendsNoCouponKey() {
        let checkout = makeCheckout(orderNo: "ORDER-2", coupon: nil)

        let sentRequest = captureEvent {
            self.manager.sendPurchase(segmentifyObject: checkout) { _ in }
        }

        XCTAssertNil(sentRequest["coupon"])
        XCTAssertEqual(sentRequest["orderNo"] as? String, "ORDER-2")
    }

    func testPurchaseWithEmptyCouponSendsNoCouponKey() {
        let checkout = makeCheckout(orderNo: "ORDER-3", coupon: "")

        let sentRequest = captureEvent {
            self.manager.sendPurchase(segmentifyObject: checkout) { _ in }
        }

        XCTAssertNil(sentRequest["coupon"])
    }

    func testPurchaseAfterCouponPurchaseDoesNotRepeatCoupon() {
        let couponCheckout = makeCheckout(orderNo: "ORDER-4", coupon: "SAVE10")
        _ = captureEvent {
            self.manager.sendPurchase(segmentifyObject: couponCheckout) { _ in }
        }
        let plainCheckout = makeCheckout(orderNo: "ORDER-5", coupon: nil)

        let sentRequest = captureEvent {
            self.manager.sendPurchase(segmentifyObject: plainCheckout) { _ in }
        }

        XCTAssertNil(sentRequest["coupon"])
        XCTAssertEqual(sentRequest["orderNo"] as? String, "ORDER-5")
    }

    func testPaymentInformationAfterCouponPurchaseCarriesNoCoupon() {
        let couponCheckout = makeCheckout(orderNo: "ORDER-6", coupon: "SAVE10")
        _ = captureEvent {
            self.manager.sendPurchase(segmentifyObject: couponCheckout) { _ in }
        }
        let paymentCheckout = makeCheckout(orderNo: nil, coupon: "SAVE10")

        let sentRequest = captureEvent {
            self.manager.sendPaymentInformation(segmentifyObject: paymentCheckout) { _ in }
        }

        XCTAssertEqual(sentRequest["step"] as? String, "payment-info")
        XCTAssertNil(sentRequest["coupon"])
    }

    private func makeCheckout(orderNo: String?, coupon: String?) -> CheckoutModel {
        let checkout = CheckoutModel()
        checkout.totalPrice = 100
        checkout.productList = [["productId": "p1", "quantity": 1, "price": 100]]
        checkout.orderNo = orderNo
        checkout.coupon = coupon
        return checkout
    }

    private func captureEvent(_ send: @escaping () -> Void) -> [AnyHashable: Any] {
        let eventSent = expectation(description: "checkout event dispatched")
        var sentRequest: [AnyHashable: Any] = [:]

        MockURLProtocol.requestHandler = stubAllRequests(onEvent: {
            sentRequest = self.manager.testingCurrentRequestDictionary()
            eventSent.fulfill()
        })

        send()

        wait(for: [eventSent], timeout: 3)
        return sentRequest
    }

    private func stubAllRequests(onEvent: @escaping () -> Void) -> (URLRequest) throws -> (HTTPURLResponse, Data) {
        { request in
            let path = request.url?.absoluteString ?? ""
            if path.contains("/add/events/") {
                onEvent()
            }
            let response = SegmentifyTestSupport.httpResponse(for: request)
            let data = try SegmentifyTestSupport.emptyEventResponse()
            return (response, data)
        }
    }
}
