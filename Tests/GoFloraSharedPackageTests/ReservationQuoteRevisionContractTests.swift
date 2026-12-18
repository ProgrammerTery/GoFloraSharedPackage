import Foundation
import XCTest
import ReservationDTO

final class ReservationQuoteRevisionContractTests: XCTestCase {
    func testActualPostgresAuthorReceipt() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "postgres-managed-author-receipt-v1", withExtension: "json"))
        let receipt = try JSONDecoder().decode(ReservationManagedQuoteRevisionReceiptDTO.self, from: Data(contentsOf: url))
        XCTAssertEqual(receipt.resultingVersion, "2")
        XCTAssertNotEqual(receipt.baseRevisionID, receipt.revisionID)
        XCTAssertEqual(receipt.presentationDigest, "3a72bbdea218defd91d27ab6a00c1a180dc7880ed0109d8aa5c50c803991b63a")
    }
    private func request(reference: String? = nil, version: String = "9007199254740993") throws -> ReservationManagedQuoteRevisionRequestDTO {
        try .init(operationID: UUID(), expectedVersion: version, partnerName: "Synthetic sourced partner", externalReference: reference,
            productKind: .accommodation, title: "Synthetic revised quote", serviceLocation: "Synthetic location",
            description: "Explicit synthetic revised description", timeZone: "Africa/Harare", units: 2,
            schedule: .stay(resourceLabel: "Synthetic room", checkIn: "2030-01-01", checkOut: "2030-01-03"),
            total: .init(minorUnits: "9007199254740993", currency: "USD", exponent: 2), inclusions: "Explicit test inclusions",
            paymentTerms: "Explicit test payment terms", cancellationReference: "test-policy-v2",
            cancellationTerms: "Explicit test cancellation terms", expiresAt: "2029-01-01T12:00:00.123456Z")
    }
    private func object() throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(request())) as? [String: Any])
    }
    private func decode(_ object: [String: Any]) throws -> ReservationManagedQuoteRevisionRequestDTO {
        try JSONDecoder().decode(ReservationManagedQuoteRevisionRequestDTO.self, from: JSONSerialization.data(withJSONObject: object))
    }
    func testRevisionReceiptHasNoBookingConsentOrActorClaims() throws {
        let base = UUID(), revision = UUID()
        let value = try ReservationManagedQuoteRevisionReceiptDTO(operationID: UUID(), requestID: UUID(), baseRevisionID: base,
            revisionID: revision, presentationID: UUID(), presentationDigest: String(repeating: "a", count: 64), resultingVersion: "9223372036854775807")
        let data = try JSONEncoder().encode(value)
        let decoded = try JSONDecoder().decode(ReservationManagedQuoteRevisionReceiptDTO.self, from: data)
        XCTAssertEqual(decoded.baseRevisionID, base); XCTAssertEqual(decoded.revisionID, revision)
        XCTAssertEqual(decoded.resultingVersion, "9223372036854775807")
        var fields = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(fields.keys), ["operationID", "requestID", "baseRevisionID", "revisionID", "presentationID", "presentationDigest", "resultingVersion"])
        fields["bookingID"] = UUID().uuidString
        XCTAssertThrowsError(try JSONDecoder().decode(ReservationManagedQuoteRevisionReceiptDTO.self, from: JSONSerialization.data(withJSONObject: fields)))
        XCTAssertThrowsError(try ReservationManagedQuoteRevisionReceiptDTO(operationID: UUID(), requestID: UUID(), baseRevisionID: base,
            revisionID: base, presentationID: UUID(), presentationDigest: String(repeating: "a", count: 64), resultingVersion: "2"))
    }

    func testExplicitTermsRoundTripAndSingleOperationIdentity() throws {
        let input = try request(), data = try JSONEncoder().encode(input)
        let result = try JSONDecoder().decode(ReservationManagedQuoteRevisionRequestDTO.self, from: data)
        XCTAssertEqual(result.operationID, input.operationID)
        XCTAssertEqual(result.expectedVersion, "9007199254740993")
        XCTAssertEqual(result.total.minorUnits, "9007199254740993")
        XCTAssertEqual(result.cancellationTerms, input.cancellationTerms)
        let fields = try object()
        XCTAssertEqual(Set(fields.keys), ["operationID", "expectedVersion", "partnerName", "productKind", "title", "serviceLocation", "description", "timeZone", "units", "schedule", "total", "inclusions", "paymentTerms", "cancellationReference", "cancellationTerms", "expiresAt"])
    }
    func testEveryRequiredFieldRejectsOmission() throws {
        let base = try object()
        for key in base.keys {
            var changed = base; changed.removeValue(forKey: key)
            XCTAssertThrowsError(try decode(changed), key)
        }
    }
    func testActorPolicyCustomerAndGeneratedIdentityClaimsAreRejected() throws {
        for key in ["actorID", "role", "customerID", "partnerID", "partnerAccountID", "tenantID", "baseRevisionID", "newRevisionID", "presentationID", "digest", "policyReference", "paymentRequirement", "paymentTiming", "confirmationMode", "verified", "confirmedAt", "idempotencyKey"] {
            var changed = try object(); changed[key] = "forged"
            XCTAssertThrowsError(try decode(changed), key)
        }
    }
    func testPartnerNameRequiredReferenceOptionalAndBlankTermsRejected() throws {
        XCTAssertNil(try request().externalReference)
        XCTAssertEqual(try request(reference: "Synthetic ref").externalReference, "Synthetic ref")
        var changed = try object(); changed["externalReference"] = NSNull()
        XCTAssertNil(try decode(changed).externalReference)
        XCTAssertThrowsError(try request(reference: " \n"))
        for key in ["partnerName", "title", "serviceLocation", "description", "inclusions", "paymentTerms", "cancellationReference", "cancellationTerms"] {
            changed = try object(); changed[key] = " \n"
            XCTAssertThrowsError(try decode(changed), key)
        }
    }
    func testVersionMoneyAndScheduleValidation() throws {
        for version in ["-1", "01", "1e3", "9223372036854775807"] {
            XCTAssertThrowsError(try request(version: version))
        }
        XCTAssertThrowsError(try ReservationPresentationTotalDTO(minorUnits: "", currency: "USD", exponent: 2))
        XCTAssertThrowsError(try ReservationPresentationTotalDTO(minorUnits: "1", currency: "usd", exponent: 2))
        var changed = try object(); changed["expectedVersion"] = 1
        XCTAssertThrowsError(try decode(changed))
        changed = try object(); changed["productKind"] = "tour"
        XCTAssertThrowsError(try decode(changed))
        changed = try object(); changed["expiresAt"] = "2029-01-01T12:00:00Z"
        XCTAssertThrowsError(try decode(changed))
        changed = try object(); changed["schedule"] = ["kind": "stay", "resourceLabel": "Room", "checkIn": "2030-02-30", "checkOut": "2030-03-02"]
        XCTAssertThrowsError(try decode(changed))
    }
}
