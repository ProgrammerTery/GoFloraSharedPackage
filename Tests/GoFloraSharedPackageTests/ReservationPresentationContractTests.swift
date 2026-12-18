import Foundation
import XCTest
import ReservationDTO

final class ReservationPresentationContractTests: XCTestCase {
    private let id = "11111111-1111-4111-8111-111111111111"
    private let digest = String(repeating: "a", count: 64)
    // Synthetic explicit terms, not real inventory, an authored business policy or defaults.
    private func payload(kind: String = "accommodation") -> [String: Any] {
        let schedule: [String: Any] = kind == "accommodation"
            ? ["kind": "stay", "resourceID": id, "resourceName": "Synthetic room", "checkIn": "2027-01-01", "checkOut": "2027-01-02"]
            : ["kind": "slot", "slotID": id, "startsAt": "2027-01-01T12:00:00.123456Z", "endsAt": "2027-01-01T13:00:00.123457Z"]
        return ["schemaVersion": 1, "presentationID": id, "tenantID": id, "requestID": id, "revisionID": id,
                "capturedRequestVersion": "9007199254740993", "listingID": id, "listingKind": kind,
                "title": "Synthetic test offer", "description": "Explicit test description", "timeZone": "Africa/Harare", "units": 1,
                "schedule": schedule, "total": ["minorUnits": "9007199254740993", "currency": "USD", "exponent": 2],
                "inclusions": "Explicit test inclusions", "paymentTerms": "Synthetic payment terms, not an approved payment flow",
                "cancellationReference": "test-policy-v1", "cancellationTerms": "Explicit test cancellation conditions",
                "policyReference": "test-workflow-v1", "fulfillmentMode": "direct", "confirmationMode": "instant",
                "paymentTiming": "at_request", "paymentRequirement": "none", "expiresAt": "2027-01-01T10:00:00.000001Z"]
    }
    private func decode(_ object: [String: Any]) throws -> ReservationCustomerPresentationDTO {
        try JSONDecoder().decode(ReservationCustomerPresentationDTO.self, from: JSONSerialization.data(withJSONObject: object))
    }
    private func envelope(_ object: [String: Any]) throws -> ReservationPresentationEnvelopeDTO {
        let raw = try XCTUnwrap(String(data: JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]), encoding: .utf8))
        return try ReservationPresentationEnvelopeDTO(canonicalPayload: raw, digestAlgorithm: "sha256-pg-jsonb-utf8-v1", digest: digest, expectedVersion: "9007199254740993")
    }

    func testActualPostgresProducerEnvelopeDecodesWithoutReencoding() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "postgres-customer-presentation-v1", withExtension: "json"))
        let data = try Data(contentsOf: url)
        let value = try JSONDecoder().decode(ReservationPresentationEnvelopeDTO.self, from: data)
        XCTAssertEqual(value.presentation.title, "Synthetic consent")
        XCTAssertEqual(value.presentation.total.minorUnits, "1200")
        XCTAssertEqual(value.presentation.total.currency, "USD")
        XCTAssertEqual(value.presentation.total.exponent, 2)
        XCTAssertEqual(value.presentation.cancellationTerms, "Synthetic cancellation: no refunds")
        XCTAssertEqual(value.presentation.expiresAt, "2026-11-17T20:25:25.631518Z")
        let original = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(value.canonicalPayload, original["canonicalPayload"] as? String)
        let replay = try JSONDecoder().decode(ReservationPresentationEnvelopeDTO.self, from: JSONEncoder().encode(value))
        XCTAssertEqual(Data(replay.canonicalPayload.utf8), Data(value.canonicalPayload.utf8))
        XCTAssertEqual(replay.digest, value.digest)
    }

    func testExactRequiredProjectionAndMicrosecondStringsForAllKinds() throws {
        for kind in ["accommodation", "tour", "activity"] {
            let value = try decode(payload(kind: kind))
            XCTAssertEqual(value.total.minorUnits, "9007199254740993")
            XCTAssertEqual(value.capturedRequestVersion, "9007199254740993")
            XCTAssertEqual(value.expiresAt, "2027-01-01T10:00:00.000001Z")
            XCTAssertEqual(value.timeZone, "Africa/Harare")
            XCTAssertEqual(value.listingKind.rawValue, kind)
        }
    }
    func testEveryMissingOrUnknownFieldFailsClosed() throws {
        let base = payload()
        for key in base.keys {
            var changed = base; changed.removeValue(forKey: key)
            XCTAssertThrowsError(try decode(changed), "Missing \(key)")
        }
        var changed = base; changed["actorID"] = id
        XCTAssertThrowsError(try decode(changed))
    }
    func testBlankCommercialTermsAndUnsupportedSchemaFailClosed() throws {
        for key in ["title", "description", "inclusions", "paymentTerms", "cancellationReference", "cancellationTerms", "policyReference"] {
            var changed = payload(); changed[key] = " \n\t"
            XCTAssertThrowsError(try decode(changed), key)
        }
        for (key, value) in [("schemaVersion", 2 as Any), ("units", 0 as Any), ("timeZone", "Not/AZone" as Any),
                             ("fulfillmentMode", "managed" as Any), ("paymentRequirement", "unresolved" as Any)] {
            var changed = payload(); changed[key] = value
            XCTAssertThrowsError(try decode(changed), key)
        }
    }
    func testMoneyAndVersionAreCanonicalStringsWithoutImplicitDefaults() throws {
        for money: [String: Any] in [[:], ["minorUnits": 1, "currency": "USD", "exponent": 2],
            ["minorUnits": "-1", "currency": "USD", "exponent": 2], ["minorUnits": "01", "currency": "USD", "exponent": 2],
            ["minorUnits": "9223372036854775808", "currency": "USD", "exponent": 2],
            ["minorUnits": "1", "currency": "usd", "exponent": 2], ["minorUnits": "1", "currency": "USD", "exponent": 7]] {
            var changed = payload(); changed["total"] = money
            XCTAssertThrowsError(try decode(changed))
        }
        var changed = payload(); changed["capturedRequestVersion"] = 1
        XCTAssertThrowsError(try decode(changed))
    }
    func testSchedulesRejectMixedBindingsInvalidDatesAndTimestampPrecision() throws {
        var changed = payload(); changed["listingKind"] = "activity"
        XCTAssertThrowsError(try decode(changed))
        var stay = try XCTUnwrap(payload()["schedule"] as? [String: Any])
        stay["checkIn"] = "2027-02-30"; changed = payload(); changed["schedule"] = stay
        XCTAssertThrowsError(try decode(changed))
        for stamp in ["2027-01-01T12:00:00Z", "2027-01-01T12:00:00.123456+00:00", "2027-01-01T24:00:00.123456Z", "2027-01-01T12:00:60.123456Z"] {
            var slot = try XCTUnwrap(payload(kind: "tour")["schedule"] as? [String: Any]); slot["startsAt"] = stamp
            changed = payload(kind: "tour"); changed["schedule"] = slot
            XCTAssertThrowsError(try decode(changed))
        }
        var mixed = try XCTUnwrap(payload()["schedule"] as? [String: Any]); mixed["slotID"] = id
        changed = payload(); changed["schedule"] = mixed
        XCTAssertThrowsError(try decode(changed))
    }
    func testEnvelopePreservesExactPayloadBytesAndDoesNotInventParsedWireField() throws {
        let value = try envelope(payload())
        let encoded = try JSONEncoder().encode(value)
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        XCTAssertEqual(Set(fields.keys), ["canonicalPayload", "digestAlgorithm", "digest", "expectedVersion"])
        let roundTrip = try JSONDecoder().decode(ReservationPresentationEnvelopeDTO.self, from: encoded)
        XCTAssertEqual(roundTrip.canonicalPayload, value.canonicalPayload)
        XCTAssertEqual(roundTrip.digest, digest)
        // Shape validation deliberately does not claim that this synthetic digest hashes the bytes.
        XCTAssertEqual(roundTrip.presentation.title, "Synthetic test offer")
        XCTAssertThrowsError(try ReservationPresentationEnvelopeDTO(canonicalPayload: value.canonicalPayload, digestAlgorithm: "sha256", digest: digest, expectedVersion: "1"))
        XCTAssertThrowsError(try ReservationPresentationEnvelopeDTO(canonicalPayload: value.canonicalPayload, digestAlgorithm: value.digestAlgorithm, digest: digest.uppercased(), expectedVersion: "1"))
        XCTAssertThrowsError(try ReservationPresentationEnvelopeDTO(canonicalPayload: String(repeating: " ", count: 131073), digestAlgorithm: value.digestAlgorithm, digest: digest, expectedVersion: "1"))
    }
    func testPresentedConsentIsAdditiveStrictAndActorFree() throws {
        let command = try ReservationPresentedConsentRequestDTO(operationID: UUID(), expectedVersion: "1", presentationID: UUID(), presentationDigest: digest)
        let data = try JSONEncoder().encode(command)
        var fields = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(fields.keys), ["operationID", "expectedVersion", "presentationID", "presentationDigest"])
        XCTAssertEqual(try JSONDecoder().decode(ReservationPresentedConsentRequestDTO.self, from: data).presentationDigest, digest)
        XCTAssertThrowsError(try JSONDecoder().decode(ReservationConsentRequestDTO.self, from: data))
        fields["actorID"] = id
        XCTAssertThrowsError(try JSONDecoder().decode(ReservationPresentedConsentRequestDTO.self, from: JSONSerialization.data(withJSONObject: fields)))
        XCTAssertThrowsError(try ReservationPresentedConsentRequestDTO(operationID: UUID(), expectedVersion: "9223372036854775807", presentationID: UUID(), presentationDigest: digest))
    }
}
