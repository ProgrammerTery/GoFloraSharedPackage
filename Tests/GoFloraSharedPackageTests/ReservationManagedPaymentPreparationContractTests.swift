import Foundation
import XCTest
import ReservationDTO

final class ReservationManagedPaymentPreparationContractTests: XCTestCase {
    func testActualPostgresSyntheticPreparationReceipt() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "postgres-trusted-payment-receipt", withExtension: "json"))
        let data = try Data(contentsOf: url)
        let value = try JSONDecoder().decode(ReservationManagedPaymentPreparationReceiptDTO.self, from: data)
        XCTAssertEqual(value.preparationKind, .syntheticNoDispatch)
        let roundTrip = try JSONDecoder().decode(ReservationManagedPaymentPreparationReceiptDTO.self, from: JSONEncoder().encode(value))
        XCTAssertEqual(roundTrip.operationID, value.operationID)
        XCTAssertEqual(roundTrip.requestID, value.requestID)
        XCTAssertEqual(roundTrip.revisionID, value.revisionID)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(object.keys), ["operationID", "requestID", "revisionID", "preparationKind"])
    }
    func testStrictBoundCommandWithoutPaymentAuthorityInputs() throws {
        let value = try ReservationManagedPaymentPreparationRequestDTO(operationID: UUID(), expectedVersion: "9007199254740993", presentationID: UUID(), presentationDigest: String(repeating: "a", count: 64))
        let data = try JSONEncoder().encode(value)
        XCTAssertEqual(try JSONDecoder().decode(ReservationManagedPaymentPreparationRequestDTO.self, from: data).expectedVersion, value.expectedVersion)
        let base = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        func decode(_ value: [String: Any]) throws -> ReservationManagedPaymentPreparationRequestDTO {
            try JSONDecoder().decode(ReservationManagedPaymentPreparationRequestDTO.self, from: JSONSerialization.data(withJSONObject: value))
        }
        for key in base.keys {
            var changed = base; changed.removeValue(forKey: key); XCTAssertThrowsError(try decode(changed), key)
        }
        for key in ["amount", "currency", "accountID", "scopeID", "actorID", "approvalOperationID", "consentOperationID", "idempotencyKey", "live", "provider", "paymentMethod"] {
            var changed = base; changed[key] = "forged"; XCTAssertThrowsError(try decode(changed), key)
        }
        for version in ["01", "-1", "9223372036854775807"] {
            var changed = base; changed["expectedVersion"] = version; XCTAssertThrowsError(try decode(changed))
        }
        var changed = base; changed["presentationDigest"] = String(repeating: "A", count: 64); XCTAssertThrowsError(try decode(changed))
    }
    func testReceiptCannotClaimCheckoutPaymentOrDispatch() throws {
        let value = ReservationManagedPaymentPreparationReceiptDTO(operationID: UUID(), requestID: UUID(), revisionID: UUID())
        let data = try JSONEncoder().encode(value)
        XCTAssertEqual(try JSONDecoder().decode(ReservationManagedPaymentPreparationReceiptDTO.self, from: data).preparationKind, .syntheticNoDispatch)
        let base = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(base.keys), ["operationID", "requestID", "revisionID", "preparationKind"])
        for key in base.keys {
            var changed = base; changed.removeValue(forKey: key)
            XCTAssertThrowsError(try JSONDecoder().decode(ReservationManagedPaymentPreparationReceiptDTO.self, from: JSONSerialization.data(withJSONObject: changed)))
        }
        for (key, content) in [("preparationKind", "live"), ("checkoutURL", "https://example.invalid"), ("paid", "true"), ("status", "settled"), ("sessionID", "fake"), ("bookingID", "fake")] {
            var changed = base; changed[key] = content
            XCTAssertThrowsError(try JSONDecoder().decode(ReservationManagedPaymentPreparationReceiptDTO.self, from: JSONSerialization.data(withJSONObject: changed)))
        }
    }
}
