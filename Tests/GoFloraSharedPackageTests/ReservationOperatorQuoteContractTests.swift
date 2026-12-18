import Foundation
import XCTest
import ReservationDTO

final class ReservationOperatorQuoteContractTests: XCTestCase {
    func testActualPostgresProjectionAndUninitializedFixtures() throws {
        for name in ["postgres-managed-operator-projection-v1", "postgres-managed-operator-uninitialized-v1"] {
            let url = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json"))
            let data = try Data(contentsOf: url)
            let value = try JSONDecoder().decode(ReservationManagedOperatorQuoteDTO.self, from: data)
            let roundTrip = try JSONDecoder().decode(ReservationManagedOperatorQuoteDTO.self, from: JSONEncoder().encode(value))
            XCTAssertEqual(roundTrip.currentVersion, value.currentVersion)
            XCTAssertEqual(roundTrip.offer?.canonicalPayload, value.offer?.canonicalPayload)
            if name.contains("uninitialized") {
                XCTAssertNil(value.offer); XCTAssertEqual(value.revisionBlockers, [.uninitialized])
            } else {
                XCTAssertEqual(value.currentVersion, "1")
                XCTAssertNotNil(value.offer)
                XCTAssertEqual(value.offer?.digest, "bf34f7e220bca707c8ad6cbccfa285286aea26bc12e10b62c46cfc59083ab777")
            }
        }
    }
    private func envelope() throws -> ReservationManagedPresentationEnvelopeDTO {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "postgres-managed-presentation-v1", withExtension: "json"))
        return try JSONDecoder().decode(ReservationManagedPresentationEnvelopeDTO.self, from: Data(contentsOf: url))
    }
    private func object() throws -> [String: Any] {
        let offer = try envelope()
        let value = try ReservationManagedOperatorQuoteDTO(tenantID: offer.presentation.tenantID, requestID: offer.presentation.requestID,
            currentRevisionID: offer.presentation.revisionID, currentVersion: offer.expectedVersion,
            requestState: .awaitingConsent, offer: offer, revisionBlockers: [])
        return try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? [String: Any])
    }
    private func decode(_ value: [String: Any]) throws -> ReservationManagedOperatorQuoteDTO {
        try JSONDecoder().decode(ReservationManagedOperatorQuoteDTO.self, from: JSONSerialization.data(withJSONObject: value))
    }
    func testUninitializedReadRequiresExplicitNulls() throws {
        let value = try ReservationManagedOperatorQuoteDTO(tenantID: UUID(), requestID: UUID(), currentRevisionID: nil,
            currentVersion: "0", requestState: .processing, offer: nil, revisionBlockers: [.uninitialized])
        let data = try JSONEncoder().encode(value)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertTrue(object["offer"] is NSNull); XCTAssertTrue(object["currentRevisionID"] is NSNull)
        XCTAssertNil(try decode(object).offer)
        object.removeValue(forKey: "offer"); XCTAssertThrowsError(try decode(object))
    }
    func testScopeRevisionAndLiveVersionMustMatch() throws {
        let base = try object()
        for key in ["tenantID", "requestID", "currentRevisionID"] {
            var changed = base; changed[key] = UUID().uuidString
            XCTAssertThrowsError(try decode(changed), key)
        }
        var changed = base; changed["currentVersion"] = "9007199254740993"
        XCTAssertThrowsError(try decode(changed))
    }
    func testCapturedVersionRemainsDistinctAndExpiredOfferReadable() throws {
        var object = try object()
        var offer = try XCTUnwrap(object["offer"] as? [String: Any])
        offer["expectedVersion"] = "9007199254740993"
        object["offer"] = offer; object["currentVersion"] = "9007199254740993"
        let result = try decode(object)
        XCTAssertEqual(result.currentVersion, "9007199254740993")
        XCTAssertNotEqual(result.offer?.presentation.capturedRequestVersion, result.currentVersion)
        XCTAssertEqual(result.offer?.canonicalPayload, try envelope().canonicalPayload)
    }
    func testRejectsInconsistentSnapshotBlockers() throws {
        let base = try object()
        var changed = base
        changed["currentRevisionID"] = NSNull(); changed["offer"] = NSNull()
        XCTAssertThrowsError(try decode(changed))
        changed["revisionBlockers"] = ["uninitialized"]
        XCTAssertNil(try decode(changed).offer)
        changed = base; changed["offer"] = NSNull()
        XCTAssertThrowsError(try decode(changed))
        changed["revisionBlockers"] = ["unsupportedCurrentOffer"]
        XCTAssertNil(try decode(changed).offer)
        for blockers in [["uninitialized"], ["unsupportedCurrentOffer"], ["uninitialized", "unsupportedCurrentOffer"]] {
            changed = base; changed["revisionBlockers"] = blockers
            XCTAssertThrowsError(try decode(changed))
        }
        changed = base; changed["requestState"] = "confirmed"
        XCTAssertThrowsError(try decode(changed))
        changed["revisionBlockers"] = ["confirmed"]
        XCTAssertEqual(try decode(changed).requestState, .confirmed)
        // Producer also uses booking existence defensively; reverse implication is invalid.
        changed["requestState"] = "processing"
        XCTAssertEqual(try decode(changed).revisionBlockers, [.confirmed])
    }
    func testRejectsCapturedVersionAheadOfLiveVersion() throws {
        var value = try object()
        var offer = try XCTUnwrap(value["offer"] as? [String: Any])
        let raw = try XCTUnwrap(offer["canonicalPayload"] as? String)
        var payload = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any])
        payload["capturedRequestVersion"] = "9223372036854775807"
        offer["canonicalPayload"] = String(decoding: try JSONSerialization.data(withJSONObject: payload), as: UTF8.self)
        value["offer"] = offer
        XCTAssertThrowsError(try decode(value))
        // Digest authenticity is separately checked by the service, not inferred here.
    }
    func testStrictFieldsAndAdvisoryEnums() throws {
        let base = try object()
        for key in base.keys {
            var changed = base; changed.removeValue(forKey: key)
            XCTAssertThrowsError(try decode(changed), key)
        }
        for key in ["customerName", "paymentID", "actorID", "revisionAllowed", "audit"] {
            var changed = base; changed[key] = "forged"
            XCTAssertThrowsError(try decode(changed), key)
        }
        for blockers in [["uninitialized", "uninitialized"], ["providerVerified"]] {
            var changed = base; changed["revisionBlockers"] = blockers
            XCTAssertThrowsError(try decode(changed))
        }
        var changed = base; changed["currentVersion"] = 1; XCTAssertThrowsError(try decode(changed))
        changed = base; changed["requestState"] = "invented"; XCTAssertThrowsError(try decode(changed))
    }
}
