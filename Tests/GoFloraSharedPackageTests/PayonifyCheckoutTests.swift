import XCTest
import Foundation
@testable import PaymentDTO

/// POST /v1/checkout/sessions rejects a body without `mode` (422
/// parameter_invalid) and requires at least one `line_items` entry. These
/// tests pin the encoded shape so that contract can't silently regress again.
final class PayonifyCheckoutTests: XCTestCase {

    private func encodedJSON(_ request: PayonifyCreateCheckoutRequest) throws -> [String: Any] {
        let data = try JSONEncoder().encode(request)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    func testCheckoutRequestSendsModeAndLineItems() throws {
        let request = PayonifyCreateCheckoutRequest(
            amount: 16500,
            currency: "usd",
            name: "GoFlora Trip",
            description: "Harare → Bulawayo",
            success_url: "https://example.com/success?session_id={CHECKOUT_SESSION_ID}",
            cancel_url: "https://example.com/cancel",
            customer_email: "rider@example.com",
            client_reference_id: "trip-123"
        )

        let json = try encodedJSON(request)

        XCTAssertEqual(json["mode"] as? String, "payment")
        XCTAssertEqual(json["currency"] as? String, "usd")
        XCTAssertEqual(json["client_reference_id"] as? String, "trip-123")

        let lineItems = try XCTUnwrap(json["line_items"] as? [[String: Any]])
        XCTAssertEqual(lineItems.count, 1)
        XCTAssertEqual(lineItems[0]["unit_amount"] as? Int, 16500)
        XCTAssertEqual(lineItems[0]["name"] as? String, "GoFlora Trip")
        XCTAssertEqual(lineItems[0]["quantity"] as? Int, 1)

        // The API has no top-level amount/description; those belong to the line item.
        XCTAssertNil(json["amount"])
        XCTAssertNil(json["description"])
    }

    func testOmittedOptionalsAreNotEncodedAsNull() throws {
        let request = PayonifyCreateCheckoutRequest(
            amount: 100,
            currency: "zwg",
            name: "Fee",
            success_url: "https://example.com/s",
            cancel_url: "https://example.com/c"
        )

        let json = try encodedJSON(request)
        XCTAssertFalse(json.keys.contains("submit_type"))
        XCTAssertFalse(json.keys.contains("customer_email"))
    }

    func testResponseAcceptsUrlField() throws {
        let body = """
        {"id":"cs_123","object":"checkout_session","url":"https://pay.payonify.com/cs_123",
         "status":"open","payment_status":"unpaid","amount_total":16500,"currency":"usd"}
        """.data(using: .utf8)!

        let session = try JSONDecoder().decode(PayonifyCheckoutResponse.self, from: body)
        XCTAssertEqual(session.id, "cs_123")
        XCTAssertEqual(session.checkout_url, "https://pay.payonify.com/cs_123")
        XCTAssertEqual(session.amount?.value, 16500)
    }

    func testResponseStillAcceptsLegacyCheckoutUrlField() throws {
        let body = """
        {"id":"cs_456","checkout_url":"https://pay.payonify.com/cs_456",
         "status":"open","payment_status":"unpaid"}
        """.data(using: .utf8)!

        let session = try JSONDecoder().decode(PayonifyCheckoutResponse.self, from: body)
        XCTAssertEqual(session.checkout_url, "https://pay.payonify.com/cs_456")
        XCTAssertNil(session.amount)
    }

    /// Verbatim response from POST /v1/checkout/sessions, kept as-is so the
    /// fields we depend on are pinned against the real payload rather than a
    /// reading of the docs.
    private static let liveCreateResponse = """
    {
      "id": "cs_hhf62x4oc5lom3sfzs4glwol",
      "object": "checkout_session",
      "status": "open",
      "mode": "payment",
      "metadata": { "order_id": "15", "product": "Testing" },
      "currency": "usd",
      "url": "https://checkout.payonify.com/pay/Y3NfaGhmNjJ4NG9jNWxvbTNzZnpzNGdsd29s",
      "livemode": false,
      "payment_method_types": ["ecocash", "onemoney", "card", "zimswitch"],
      "client_secret": "ch_dwjw6av5lkaiyox4pkpl5245_secret_lqkn6ksshvis767ocdwxwxd52rvtj3bo",
      "amount_total": 34973,
      "client_reference_id": "6h07wifv76wy611jmpv7",
      "expires_at": 1746609752,
      "charge_reference": "ch_dwjw6av5lkaiyox4pkpl5245",
      "created": 1746523352,
      "amount_subtotal": 34973,
      "cancel_url": "https://maria.info",
      "customer_email": "Malvina_Botsford14@gmail.com",
      "payment_status": "requires_payment_method",
      "failure_code": null,
      "failure_reason": null,
      "success_url": "http://verda.biz",
      "submit_type": "book",
      "line_items": [
        { "id": null, "name": "Pants", "description": "Practical Granite Car",
          "quantity": 41, "unit_amount": 853, "images": ["http://placeimg.com/640/480"] }
      ]
    }
    """

    func testDecodesLiveCreateResponse() throws {
        let data = try XCTUnwrap(Self.liveCreateResponse.data(using: .utf8))
        let session = try JSONDecoder().decode(PayonifyCheckoutResponse.self, from: data)

        XCTAssertEqual(session.id, "cs_hhf62x4oc5lom3sfzs4glwol")
        // The redirect link arrives as `url`, not `checkout_url`.
        XCTAssertTrue(session.checkout_url.hasPrefix("https://checkout.payonify.com/pay/"))
        XCTAssertEqual(session.status, "open")
        // A fresh session is not "unpaid" — settlement must not treat this as terminal.
        XCTAssertEqual(session.payment_status, "requires_payment_method")
        XCTAssertEqual(session.amount?.value, 34973)
        XCTAssertEqual(session.amount?.currency, "usd")
        XCTAssertEqual(session.charge_reference, "ch_dwjw6av5lkaiyox4pkpl5245")
        XCTAssertEqual(session.expires_at, 1746609752)
        XCTAssertEqual(session.metadata?["order_id"], "15")
    }

    func testStatusResponseReadsChargeReference() throws {
        let data = try XCTUnwrap(Self.liveCreateResponse.data(using: .utf8))
        let status = try JSONDecoder().decode(PayonifyCheckoutStatusResponse.self, from: data)

        XCTAssertEqual(status.amount_total, 34973)
        XCTAssertEqual(status.currency, "usd")
        XCTAssertNil(status.payment_intent_id, "the API does not send payment_intent_id")
        XCTAssertEqual(status.paymentReference, "ch_dwjw6av5lkaiyox4pkpl5245")
    }

    func testPaidStatusIsSucceededNotPaid() {
        // "paid" is not a member of the enum. Any gate written against it never
        // fires, which is how settlement silently broke.
        XCTAssertNil(PayonifyCheckoutPaymentStatus(rawValue: "paid"))
        XCTAssertTrue(PayonifyCheckoutPaymentStatus.succeeded.isPaid)

        for status: PayonifyCheckoutPaymentStatus in [.requiresPaymentMethod, .pending, .failed, .cancelled] {
            XCTAssertFalse(status.isPaid, "\(status.rawValue) must not settle a booking")
        }
    }

    func testOnlyFailedAndCancelledAreTerminal() {
        XCTAssertTrue(PayonifyCheckoutPaymentStatus.failed.isTerminalFailure)
        XCTAssertTrue(PayonifyCheckoutPaymentStatus.cancelled.isTerminalFailure)
        // Releasing a booking on these would bounce a customer mid-payment.
        XCTAssertFalse(PayonifyCheckoutPaymentStatus.pending.isTerminalFailure)
        XCTAssertFalse(PayonifyCheckoutPaymentStatus.requiresPaymentMethod.isTerminalFailure)
        XCTAssertFalse(PayonifyCheckoutPaymentStatus.succeeded.isTerminalFailure)
    }

    func testSessionIsPaidOnlyWhenSucceeded() throws {
        func session(_ paymentStatus: String) throws -> PayonifyCheckoutStatusResponse {
            let json = """
            {"id":"cs_1","status":"complete","payment_status":"\(paymentStatus)",
             "amount_total":1000,"currency":"usd"}
            """.data(using: .utf8)!
            return try JSONDecoder().decode(PayonifyCheckoutStatusResponse.self, from: json)
        }

        XCTAssertTrue(try session("succeeded").isPaid)
        XCTAssertFalse(try session("pending").isPaid)
        XCTAssertFalse(try session("failed").isPaid)
        XCTAssertFalse(try session("paid").isPaid, "the API never sends 'paid'")
    }

    func testResponseMissingBothUrlKeysThrows() {
        let body = """
        {"id":"cs_789","status":"open","payment_status":"unpaid"}
        """.data(using: .utf8)!

        XCTAssertThrowsError(try JSONDecoder().decode(PayonifyCheckoutResponse.self, from: body))
    }
}
