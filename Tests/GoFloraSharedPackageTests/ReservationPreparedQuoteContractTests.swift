import Foundation
import XCTest
import ReservationDTO

final class ReservationPreparedQuoteContractTests: XCTestCase {
    func testActualPostgresLifecycleSnapshots() throws {
        for (name, state) in [("allocated", ReservationPreparedQuoteState.allocated), ("frozen", .prepared), ("completed", .completed), ("cancelled", .cancelled)] {
            let url = try XCTUnwrap(Bundle.module.url(forResource: "postgres-prepared-" + name + "-v1", withExtension: "json"))
            let value = try JSONDecoder().decode(ReservationPreparedQuoteOperationDTO.self, from: Data(contentsOf: url))
            XCTAssertEqual(value.state, state)
            let roundTrip = try JSONDecoder().decode(ReservationPreparedQuoteOperationDTO.self, from: JSONEncoder().encode(value))
            XCTAssertEqual(roundTrip.operationID, value.operationID)
            XCTAssertEqual(roundTrip.allocationID, value.allocationID)
            XCTAssertEqual(roundTrip.payloadDigest, value.payloadDigest)
            XCTAssertEqual(roundTrip.receipt?.presentationID, value.receipt?.presentationID)
        }
    }
    func testActualPostgresOwnAndEmptyDiscovery() throws {
        for empty in [false, true] {
            let name = "postgres-prepared-discovery" + (empty ? "-empty" : "") + "-v1"
            let url = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json"))
            let value = try JSONDecoder().decode(ReservationPreparedQuoteDiscoveryDTO.self, from: Data(contentsOf: url))
            let roundTrip = try JSONDecoder().decode(ReservationPreparedQuoteDiscoveryDTO.self, from: JSONEncoder().encode(value))
            XCTAssertEqual(roundTrip.operation?.operationID, value.operation?.operationID)
            XCTAssertEqual(roundTrip.operation?.allocationID, value.operation?.allocationID)
            if empty { XCTAssertNil(value.operation) }
            else { XCTAssertNotNil(value.operation); XCTAssertEqual(value.operation?.state, .allocated) }
        }
    }
    private func object(state: ReservationPreparedQuoteState = .allocated) throws -> [String: Any] {
        let op = UUID(), request = UUID(), base = UUID()
        let receipt = state == .completed ? try ReservationManagedQuoteRevisionReceiptDTO(operationID: op, requestID: request, baseRevisionID: base,
            revisionID: UUID(), presentationID: UUID(), presentationDigest: String(repeating: "b", count: 64), resultingVersion: "2") : nil
        let value = try ReservationPreparedQuoteOperationDTO(operationID: op, allocationID: UUID(), requestID: request, baseRevisionID: base,
            expectedVersion: "1", state: state, payloadDigest: state == .allocated ? nil : String(repeating: "a", count: 64), receipt: receipt)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? [String: Any])
    }
    private func decode(_ value: [String: Any]) throws -> ReservationPreparedQuoteOperationDTO {
        try JSONDecoder().decode(ReservationPreparedQuoteOperationDTO.self, from: JSONSerialization.data(withJSONObject: value))
    }
    func testAllDurableStatesAndRequiredNullKeys() throws {
        for state in [ReservationPreparedQuoteState.allocated, .prepared, .completed, .cancelled] {
            let value = try object(state: state)
            XCTAssertEqual(try decode(value).state, state)
            for key in value.keys {
                var changed = value; changed.removeValue(forKey: key)
                XCTAssertThrowsError(try decode(changed), key)
            }
        }
        var cancelled = try object(state: .cancelled); cancelled["payloadDigest"] = NSNull()
        XCTAssertNil(try decode(cancelled).payloadDigest)
        let allocated = try object()
        XCTAssertTrue(allocated["payloadDigest"] is NSNull); XCTAssertTrue(allocated["receipt"] is NSNull)
    }
    func testStateAndReceiptConsistency() throws {
        var value = try object(); value["payloadDigest"] = String(repeating: "a", count: 64)
        XCTAssertThrowsError(try decode(value))
        value = try object(state: .prepared); value["payloadDigest"] = NSNull(); XCTAssertThrowsError(try decode(value))
        value = try object(state: .completed); value["receipt"] = NSNull(); XCTAssertThrowsError(try decode(value))
        value = try object(state: .completed); value["state"] = "cancelled"; XCTAssertThrowsError(try decode(value))
        for key in ["operationID", "requestID", "baseRevisionID"] {
            value = try object(state: .completed); value[key] = UUID().uuidString; XCTAssertThrowsError(try decode(value))
        }
        value = try object(state: .completed); value["expectedVersion"] = "2"; XCTAssertThrowsError(try decode(value))
        for state in ["unknown", "rolledBack", "failed"] {
            value = try object(); value["state"] = state; XCTAssertThrowsError(try decode(value))
        }
        for key in ["actorID", "token", "terms", "customerName", "policy", "rollbackConfirmed"] {
            value = try object(); value[key] = "forged"; XCTAssertThrowsError(try decode(value))
        }
    }
    func testDiscoveryNullIsExplicitNotMissing() throws {
        let data = try JSONEncoder().encode(ReservationPreparedQuoteDiscoveryDTO(operation: nil))
        XCTAssertNil(try JSONDecoder().decode(ReservationPreparedQuoteDiscoveryDTO.self, from: data).operation)
        for json in ["{}", "{\"operation\":null,\"noHistory\":true}"] {
            XCTAssertThrowsError(try JSONDecoder().decode(ReservationPreparedQuoteDiscoveryDTO.self, from: Data(json.utf8)))
        }
        let value = ReservationPreparedQuoteDiscoveryDTO(operation: try decode(object()))
        XCTAssertNotNil(try JSONDecoder().decode(ReservationPreparedQuoteDiscoveryDTO.self, from: JSONEncoder().encode(value)).operation)
    }
    func testAllocationHasOneStableRetryKeyAndCanonicalVersion() throws {
        let value = try ReservationPreparedQuoteAllocationRequestDTO(allocationID: UUID(), expectedVersion: "9007199254740993")
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? [String: Any])
        XCTAssertEqual(Set(object.keys), ["allocationID", "expectedVersion"])
        for version in ["01", "-1", "9223372036854775807"] {
            XCTAssertThrowsError(try ReservationPreparedQuoteAllocationRequestDTO(allocationID: UUID(), expectedVersion: version))
        }
        object["operationID"] = UUID().uuidString
        XCTAssertThrowsError(try JSONDecoder().decode(ReservationPreparedQuoteAllocationRequestDTO.self, from: JSONSerialization.data(withJSONObject: object)))
    }
    func testPrepareTermsExcludeOperationAndPolicyMetadata() throws {
        let value = try ReservationPreparedQuoteTermsDTO(partnerName: "Synthetic partner", productKind: .accommodation, title: "Synthetic quote",
            serviceLocation: "Synthetic location", description: "Explicit description", timeZone: "UTC", units: 1,
            schedule: .stay(resourceLabel: "Room", checkIn: "2030-01-01", checkOut: "2030-01-02"),
            total: .init(minorUnits: "100", currency: "USD", exponent: 2), inclusions: "Explicit inclusions", paymentTerms: "Explicit payment terms",
            cancellationReference: "test-v1", cancellationTerms: "Explicit cancellation terms", expiresAt: "2029-01-01T12:00:00.123456Z")
        let data = try JSONEncoder().encode(value)
        XCTAssertEqual(try JSONDecoder().decode(ReservationPreparedQuoteTermsDTO.self, from: data).partnerName, value.partnerName)
        let base = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        for key in base.keys {
            var changed = base; changed.removeValue(forKey: key)
            XCTAssertThrowsError(try JSONDecoder().decode(ReservationPreparedQuoteTermsDTO.self, from: JSONSerialization.data(withJSONObject: changed)), key)
        }
        for key in ["operationID", "allocationID", "expectedVersion", "actorID", "policyReference", "customerID"] {
            var changed = base; changed[key] = "forged"
            XCTAssertThrowsError(try JSONDecoder().decode(ReservationPreparedQuoteTermsDTO.self, from: JSONSerialization.data(withJSONObject: changed)), key)
        }
    }
}
