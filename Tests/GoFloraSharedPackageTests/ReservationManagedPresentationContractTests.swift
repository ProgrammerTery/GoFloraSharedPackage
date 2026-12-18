import Foundation
import XCTest
import ReservationDTO

final class ReservationManagedPresentationContractTests: XCTestCase {
    private let id = "11111111-1111-4111-8111-111111111111"
    private func payload(kind: String = "accommodation") -> [String: Any] {
        let schedule: [String: Any] = kind == "accommodation"
            ? ["kind": "stay", "resourceLabel": "Synthetic partner room", "checkIn": "2030-01-01", "checkOut": "2030-01-02"]
            : ["kind": "slot", "startsAt": "2030-01-01T12:00:00.123456Z", "endsAt": "2030-01-01T13:00:00.123457Z"]
        return ["schemaVersion": 1, "presentationKind": "managed_external", "presentationID": id,
                "tenantID": id, "requestID": id, "revisionID": id, "capturedRequestVersion": "1",
                "partnerID": id, "partnerName": "Synthetic independent partner", "externalReference": NSNull(),
                "productKind": kind, "title": "Synthetic managed offer", "serviceLocation": "Synthetic location",
                "description": "Explicit synthetic terms", "timeZone": "Africa/Harare", "units": 1, "schedule": schedule,
                "total": ["minorUnits": "9007199254740993", "currency": "USD", "exponent": 2],
                "inclusions": "Explicit test inclusions", "paymentTerms": "No real payment instruction",
                "cancellationReference": "synthetic-policy", "cancellationTerms": "Explicit test conditions",
                "policyReference": "synthetic-workflow", "fulfillmentMode": "managed", "confirmationMode": "supplier_review",
                "paymentTiming": "after_approval", "paymentRequirement": "none", "expiresAt": "2029-01-01T00:00:00.000001Z",
                "capacityBasis": "staff_attested_external"]
    }
    private func decode(_ object: [String: Any]) throws -> ReservationManagedCustomerPresentationDTO {
        try JSONDecoder().decode(ReservationManagedCustomerPresentationDTO.self, from: JSONSerialization.data(withJSONObject: object))
    }
    func testActualPostgresManagedEnvelopePreservesExactProducerBytes() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "postgres-managed-presentation-v1", withExtension: "json"))
        let data = try Data(contentsOf: url)
        let value = try JSONDecoder().decode(ReservationManagedPresentationEnvelopeDTO.self, from: data)
        XCTAssertEqual(value.presentation.partnerName, "Synthetic unregistered partner")
        XCTAssertNil(value.presentation.externalReference)
        XCTAssertEqual(value.presentation.total.minorUnits, "0") // Explicit authored test value, not fallback.
        XCTAssertEqual(value.presentation.capacityBasis, "staff_attested_external")
        XCTAssertEqual(value.presentation.expiresAt, "2026-11-17T21:13:27.435731Z")
        let original = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(value.canonicalPayload, original["canonicalPayload"] as? String)
        let replay = try JSONDecoder().decode(ReservationManagedPresentationEnvelopeDTO.self, from: JSONEncoder().encode(value))
        XCTAssertEqual(Data(value.canonicalPayload.utf8), Data(replay.canonicalPayload.utf8))
        XCTAssertEqual(value.digest, replay.digest)
        XCTAssertThrowsError(try JSONDecoder().decode(ReservationPresentationEnvelopeDTO.self, from: data))
    }

    func testActualPostgresManagedReceiptProjectionDecodes() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "postgres-managed-receipt-v1", withExtension: "json"))
        let data = try Data(contentsOf: url)
        let value = try JSONDecoder().decode(ReservationManagedConfirmationReceiptDTO.self, from: data)
        XCTAssertEqual(value.capacityBasis, .staffAttestedExternal)
        XCTAssertEqual(value.provenance, .staffAttestedNotProviderVerified)
        let original = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(value.bookingID, UUID(uuidString: try XCTUnwrap(original["bookingID"] as? String)))
        XCTAssertEqual(value.operationID, UUID(uuidString: try XCTUnwrap(original["operationID"] as? String)))
    }

    func testRequiredPartnerOptionalReferenceAndNoAccountAssumption() throws {
        var object = payload()
        XCTAssertNil(try decode(object).externalReference)
        object.removeValue(forKey: "externalReference")
        XCTAssertNil(try decode(object).externalReference)
        object["externalReference"] = "synthetic-reference"
        XCTAssertEqual(try decode(object).externalReference, "synthetic-reference")
        object["externalReference"] = " \n"
        XCTAssertThrowsError(try decode(object))
        for value in ["", " \n", String(repeating: "x", count: 201)] {
            object = payload(); object["partnerName"] = value
            XCTAssertThrowsError(try decode(object))
        }
        object = payload(); object["partnerAccountID"] = id
        XCTAssertThrowsError(try decode(object))
    }
    func testAllKindsStrictlyDistinguishManagedFromLocalAndProviderVerified() throws {
        for kind in ["accommodation", "tour", "activity"] {
            let object = payload(kind: kind)
            XCTAssertEqual(try decode(object).productKind.rawValue, kind)
            XCTAssertEqual(try decode(object).total.minorUnits, "9007199254740993")
            XCTAssertThrowsError(try JSONDecoder().decode(ReservationCustomerPresentationDTO.self, from: JSONSerialization.data(withJSONObject: object)))
        }
        for (key, value) in [("capacityBasis", "provider_verified"), ("presentationKind", "direct_local"), ("fulfillmentMode", "direct")] {
            var object = payload(); object[key] = value
            XCTAssertThrowsError(try decode(object))
        }
        var object = payload(); var schedule = try XCTUnwrap(object["schedule"] as? [String: Any]); schedule["resourceID"] = id
        object["schedule"] = schedule; XCTAssertThrowsError(try decode(object))
    }
    func testMissingRequiredTermsAndInvalidTimeFailClosed() throws {
        let base = payload()
        for key in base.keys where key != "externalReference" {
            var object = base; object.removeValue(forKey: key)
            XCTAssertThrowsError(try decode(object), key)
        }
        for key in ["title", "serviceLocation", "description", "inclusions", "paymentTerms", "cancellationReference", "cancellationTerms"] {
            var object = base; object[key] = " "
            XCTAssertThrowsError(try decode(object), key)
        }
        var object = base; object["expiresAt"] = "2029-01-01T00:00:00Z"
        XCTAssertThrowsError(try decode(object))
        object = base; object["timeZone"] = "Not/AZone"
        XCTAssertThrowsError(try decode(object))
    }
    func testEnvelopePreservesBytesAndReusesPresentedConsentWithoutInventingClaims() throws {
        let raw = try XCTUnwrap(String(data: JSONSerialization.data(withJSONObject: payload(), options: [.sortedKeys]), encoding: .utf8))
        let digest = String(repeating: "a", count: 64) // Shape-only synthetic digest.
        let envelope = try ReservationManagedPresentationEnvelopeDTO(canonicalPayload: raw, digestAlgorithm: "sha256-pg-jsonb-utf8-v1", digest: digest, expectedVersion: "1")
        let decoded = try JSONDecoder().decode(ReservationManagedPresentationEnvelopeDTO.self, from: JSONEncoder().encode(envelope))
        XCTAssertEqual(Data(decoded.canonicalPayload.utf8), Data(raw.utf8))
        XCTAssertNil(decoded.presentation.externalReference)
        let command = try ReservationPresentedConsentRequestDTO(operationID: UUID(), expectedVersion: decoded.expectedVersion,
            presentationID: decoded.presentation.presentationID, presentationDigest: decoded.digest)
        XCTAssertEqual(command.presentationDigest, digest)
    }
    func testReceiptCannotClaimProviderVerificationOrFakeAllocation() throws {
        let receipt = ReservationManagedConfirmationReceiptDTO(operationID: UUID(), requestID: UUID(), revisionID: UUID(), bookingID: UUID())
        let data = try JSONEncoder().encode(receipt)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(object.keys), ["operationID", "requestID", "revisionID", "bookingID", "capacityBasis", "provenance"])
        XCTAssertEqual(try JSONDecoder().decode(ReservationManagedConfirmationReceiptDTO.self, from: data).provenance, .staffAttestedNotProviderVerified)
        object["provenance"] = "provider_verified"
        XCTAssertThrowsError(try JSONDecoder().decode(ReservationManagedConfirmationReceiptDTO.self, from: JSONSerialization.data(withJSONObject: object)))
        object["provenance"] = "staff_attested_not_provider_verified"; object["allocationBatchID"] = id
        XCTAssertThrowsError(try JSONDecoder().decode(ReservationManagedConfirmationReceiptDTO.self, from: JSONSerialization.data(withJSONObject: object)))
    }
}
