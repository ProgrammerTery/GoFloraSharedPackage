import Foundation
import XCTest
import ReservationDTO

final class ReservationPartnerApprovalContractTests: XCTestCase {
    func testActualPostgresHistoricalApprovalAndRevocationReceipts() throws {
        for (name, kind) in [("partner-approved", ReservationPartnerApprovalEventKind.approved), ("partner-revoked", .revoked)] {
            let url = try XCTUnwrap(Bundle.module.url(forResource: "postgres-" + name, withExtension: "json"))
            let value = try JSONDecoder().decode(ReservationPartnerApprovalEventReceiptDTO.self, from: Data(contentsOf: url))
            XCTAssertEqual(value.eventKind, kind)
            XCTAssertEqual(value.provenance, .staffAttestedNotProviderVerified)
            let roundTrip = try JSONDecoder().decode(ReservationPartnerApprovalEventReceiptDTO.self, from: JSONEncoder().encode(value))
            XCTAssertEqual(roundTrip.operationID, value.operationID)
            XCTAssertEqual(roundTrip.resultingVersion, value.resultingVersion)
        }
    }
    func testApprovalAndTargetedRevocationRoundTrip() throws {
        let operation = UUID(), presentation = UUID(), target = UUID(), digest = String(repeating: "a", count: 64)
        let approve = try ReservationPartnerApprovalRequestDTO(operationID: operation, expectedVersion: "9007199254740993", presentationID: presentation, presentationDigest: digest)
        let decoded = try JSONDecoder().decode(ReservationPartnerApprovalRequestDTO.self, from: JSONEncoder().encode(approve))
        XCTAssertEqual(decoded.expectedVersion, "9007199254740993")
        let revoke = try ReservationPartnerApprovalRevocationRequestDTO(operationID: operation, expectedVersion: "2", presentationID: presentation, presentationDigest: digest, approvalOperationID: target)
        let data = try JSONEncoder().encode(revoke)
        XCTAssertEqual(try JSONDecoder().decode(ReservationPartnerApprovalRevocationRequestDTO.self, from: data).approvalOperationID, target)
        XCTAssertThrowsError(try JSONDecoder().decode(ReservationPartnerApprovalRequestDTO.self, from: data))
    }
    func testRevocationCannotTargetItself() throws {
        let id = UUID(), digest = String(repeating: "a", count: 64)
        XCTAssertThrowsError(try ReservationPartnerApprovalRevocationRequestDTO(operationID: id, expectedVersion: "1", presentationID: UUID(), presentationDigest: digest, approvalOperationID: id))
        let value = try ReservationPartnerApprovalRevocationRequestDTO(operationID: id, expectedVersion: "1", presentationID: UUID(), presentationDigest: digest, approvalOperationID: UUID())
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? [String: Any])
        object["approvalOperationID"] = id.uuidString
        XCTAssertThrowsError(try JSONDecoder().decode(ReservationPartnerApprovalRevocationRequestDTO.self, from: JSONSerialization.data(withJSONObject: object)))
    }
    func testStrictCommandKeysAndBindings() throws {
        let request = try ReservationPartnerApprovalRevocationRequestDTO(operationID: UUID(), expectedVersion: "0", presentationID: UUID(), presentationDigest: String(repeating: "b", count: 64), approvalOperationID: UUID())
        let base = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? [String: Any])
        func decode(_ value: [String: Any]) throws -> ReservationPartnerApprovalRevocationRequestDTO {
            try JSONDecoder().decode(ReservationPartnerApprovalRevocationRequestDTO.self, from: JSONSerialization.data(withJSONObject: value))
        }
        for key in base.keys {
            var value = base; value.removeValue(forKey: key); XCTAssertThrowsError(try decode(value), key)
        }
        for key in ["actorID", "providerVerified", "approvedAt", "policy", "partnerID", "effectiveStatus", "idempotencyKey"] {
            var value = base; value[key] = "forged"; XCTAssertThrowsError(try decode(value), key)
        }
        for version in ["01", "-1", "9223372036854775807"] {
            var value = base; value["expectedVersion"] = version; XCTAssertThrowsError(try decode(value))
        }
        var value = base; value["presentationDigest"] = String(repeating: "A", count: 64); XCTAssertThrowsError(try decode(value))
    }
    func testHistoricalReceiptNoEffectiveOrProviderVerifiedClaims() throws {
        for kind in [ReservationPartnerApprovalEventKind.approved, .revoked] {
            let receipt = try ReservationPartnerApprovalEventReceiptDTO(operationID: UUID(), eventKind: kind, resultingVersion: "2")
            let data = try JSONEncoder().encode(receipt)
            XCTAssertEqual(try JSONDecoder().decode(ReservationPartnerApprovalEventReceiptDTO.self, from: data).eventKind, kind)
            let base = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            XCTAssertEqual(Set(base.keys), ["operationID", "eventKind", "resultingVersion", "provenance"])
            for (key, val) in [("provenance", "provider_verified"), ("eventKind", "effective"), ("resultingVersion", "0"), ("effectiveStatus", "approved")] {
                var value = base; value[key] = val
                XCTAssertThrowsError(try JSONDecoder().decode(ReservationPartnerApprovalEventReceiptDTO.self, from: JSONSerialization.data(withJSONObject: value)))
            }
        }
    }
}
