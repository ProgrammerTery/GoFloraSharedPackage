import Foundation
import XCTest
import ReservationDTO

final class ReservationInitialQuoteContractTests: XCTestCase {
    private func object() throws -> [String: Any] {
        let value = try ReservationInitialManagedQuoteRequestDTO(operationID: UUID(), expectedVersion: "0", partnerName: "Synthetic partner",
            productKind: .accommodation, title: "Synthetic initial quote", serviceLocation: "Synthetic location", description: "Explicit description",
            timeZone: "UTC", units: 1, schedule: .stay(resourceLabel: "Room", checkIn: "2030-01-01", checkOut: "2030-01-02"),
            total: .init(minorUnits: "1200", currency: "USD", exponent: 2), inclusions: "Explicit inclusions", paymentTerms: "Explicit payment terms",
            cancellationReference: "synthetic-v1", cancellationTerms: "Explicit cancellation terms", expiresAt: "2029-01-01T12:00:00.123456Z")
        return try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? [String: Any])
    }
    private func decode(_ object: [String: Any]) throws -> ReservationInitialManagedQuoteRequestDTO {
        try JSONDecoder().decode(ReservationInitialManagedQuoteRequestDTO.self, from: JSONSerialization.data(withJSONObject: object))
    }
    func testExactRequestWithExplicitTermsAndOptionalReference() throws {
        let base = try object()
        XCTAssertEqual(try decode(base).total.minorUnits, "1200")
        XCTAssertNil(try decode(base).externalReference)
        var value = base; value["externalReference"] = NSNull(); XCTAssertNil(try decode(value).externalReference)
        value["externalReference"] = "Synthetic ref"; XCTAssertEqual(try decode(value).externalReference, "Synthetic ref")
        for key in base.keys {
            value = base; value.removeValue(forKey: key); XCTAssertThrowsError(try decode(value), key)
        }
    }
    func testRejectsPolicyActorAndGeneratedStateClaims() throws {
        let base = try object()
        for key in ["actorID", "customerID", "baseRevisionID", "revisionID", "partnerID", "policyReference", "paymentTiming", "paymentRequirement", "confirmationMode", "deposit", "fee", "consented", "bookingID"] {
            var value = base; value[key] = "forged"; XCTAssertThrowsError(try decode(value), key)
        }
        for key in ["partnerName", "paymentTerms", "cancellationTerms"] {
            var value = base; value[key] = " \n"; XCTAssertThrowsError(try decode(value), key)
        }
        for version in ["01", "-1", "9223372036854775807"] {
            var value = base; value["expectedVersion"] = version; XCTAssertThrowsError(try decode(value))
        }
    }
    func testActualPostgresInitialQuoteReceipt() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "postgres-initial-quote-receipt-v1", withExtension: "json"))
        let data = try Data(contentsOf: url)
        let value = try JSONDecoder().decode(ReservationInitialManagedQuoteReceiptDTO.self, from: data)
        XCTAssertEqual(value.resultingVersion, "1")
        let roundTrip = try JSONDecoder().decode(ReservationInitialManagedQuoteReceiptDTO.self, from: JSONEncoder().encode(value))
        XCTAssertEqual(roundTrip.operationID, value.operationID); XCTAssertEqual(roundTrip.presentationDigest, value.presentationDigest)
        let base = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(base.keys), ["operationID", "requestID", "revisionID", "presentationID", "presentationDigest", "resultingVersion"])
        for key in ["baseRevisionID", "bookingID", "confirmed", "paid", "consented"] {
            var changed = base; changed[key] = "forged"
            XCTAssertThrowsError(try JSONDecoder().decode(ReservationInitialManagedQuoteReceiptDTO.self, from: JSONSerialization.data(withJSONObject: changed)))
        }
        for version in ["0", "01", "9223372036854775808"] {
            var changed = base; changed["resultingVersion"] = version
            XCTAssertThrowsError(try JSONDecoder().decode(ReservationInitialManagedQuoteReceiptDTO.self, from: JSONSerialization.data(withJSONObject: changed)))
        }
    }
}
