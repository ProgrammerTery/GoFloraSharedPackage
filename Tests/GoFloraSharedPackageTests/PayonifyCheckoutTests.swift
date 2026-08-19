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

    func testResponseMissingBothUrlKeysThrows() {
        let body = """
        {"id":"cs_789","status":"open","payment_status":"unpaid"}
        """.data(using: .utf8)!

        XCTAssertThrowsError(try JSONDecoder().decode(PayonifyCheckoutResponse.self, from: body))
    }
}
