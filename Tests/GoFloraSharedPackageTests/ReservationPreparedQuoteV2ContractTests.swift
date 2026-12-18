import Foundation
import XCTest
import ReservationDTO

final class ReservationPreparedQuoteV2ContractTests: XCTestCase {
    private func data(_ name: String) throws -> Data {
        try Data(contentsOf: XCTUnwrap(Bundle.module.url(forResource: "postgres-" + name, withExtension: "json")))
    }
    private func object(_ name: String = "initial-prepared-completed") throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: data(name)) as? [String: Any])
    }
    private func decode(_ object: [String: Any]) throws -> ReservationPreparedQuoteOperationV2DTO {
        try JSONDecoder().decode(ReservationPreparedQuoteOperationV2DTO.self, from: JSONSerialization.data(withJSONObject: object))
    }
    func testActualPostgresInitialStatesAndRevisionV2() throws {
        for name in ["initial-prepared-allocated", "initial-prepared-frozen", "initial-prepared-completed", "initial-prepared-cancelled", "revision-prepared-v2"] {
            let value = try JSONDecoder().decode(ReservationPreparedQuoteOperationV2DTO.self, from: data(name))
            let roundTrip = try JSONDecoder().decode(ReservationPreparedQuoteOperationV2DTO.self, from: JSONEncoder().encode(value))
            XCTAssertEqual(roundTrip.operationID, value.operationID)
            XCTAssertEqual(roundTrip.baseRevisionID, value.baseRevisionID)
            if name.hasPrefix("initial") { XCTAssertEqual(value.operationKind, .initial); XCTAssertNil(value.baseRevisionID) }
            else { XCTAssertEqual(value.operationKind, .revision); XCTAssertNotNil(value.baseRevisionID) }
            if case .initial(let receipt) = value.receipt { XCTAssertEqual(receipt.resultingVersion, "1") }
            XCTAssertThrowsError(try JSONDecoder().decode(ReservationPreparedQuoteOperationDTO.self, from: data(name)))
        }
    }
    func testActualPostgresDiscoveryWithExplicitNull() throws {
        for name in ["initial-prepared-discovery", "initial-prepared-discovery-empty"] {
            let value = try JSONDecoder().decode(ReservationPreparedQuoteDiscoveryV2DTO.self, from: data(name))
            let roundTrip = try JSONDecoder().decode(ReservationPreparedQuoteDiscoveryV2DTO.self, from: JSONEncoder().encode(value))
            XCTAssertEqual(roundTrip.operation?.operationID, value.operation?.operationID)
            if name.hasSuffix("empty") { XCTAssertNil(value.operation) } else { XCTAssertNotNil(value.operation) }
        }
        XCTAssertThrowsError(try JSONDecoder().decode(ReservationPreparedQuoteDiscoveryV2DTO.self, from: Data("{}".utf8)))
    }
    func testRejectsAmbiguousKindBaseAndReceipt() throws {
        let base = try object()
        for key in base.keys {
            var value = base; value.removeValue(forKey: key); XCTAssertThrowsError(try decode(value), key)
        }
        var value = base; value["baseRevisionID"] = UUID().uuidString; XCTAssertThrowsError(try decode(value))
        value = base; value["operationKind"] = "revision"; XCTAssertThrowsError(try decode(value))
        value["baseRevisionID"] = UUID().uuidString; XCTAssertThrowsError(try decode(value)) // initial receipt isn't revision receipt
        value = base; value["operationKind"] = "unknown"; XCTAssertThrowsError(try decode(value))
        value = try object("revision-prepared-v2"); value["baseRevisionID"] = NSNull(); XCTAssertThrowsError(try decode(value))
        for key in ["actorID", "terms", "policy", "token"] {
            value = base; value[key] = "forged"; XCTAssertThrowsError(try decode(value))
        }
    }
    func testRevisionCompletedDiscriminatorBranch() throws {
        // Synthetic v2 wrapper around genuine candidate014 completed data, not a candidate016 producer fixture.
        var value = try object("prepared-completed-v1")
        value["operationKind"] = "revision"
        let decoded = try decode(value)
        guard case .revision(let receipt) = decoded.receipt else { return XCTFail("Expected typed revision receipt") }
        XCTAssertEqual(receipt.baseRevisionID, decoded.baseRevisionID)
        let roundTrip = try JSONDecoder().decode(ReservationPreparedQuoteOperationV2DTO.self, from: JSONEncoder().encode(decoded))
        XCTAssertEqual(roundTrip.operationKind, .revision)
        value["operationKind"] = "initial"; value["baseRevisionID"] = NSNull()
        XCTAssertThrowsError(try decode(value))
    }
    func testStateAndReceiptScopeRemainStrict() throws {
        let base = try object()
        for key in ["operationID", "requestID"] {
            var value = base; value[key] = UUID().uuidString; XCTAssertThrowsError(try decode(value))
        }
        var value = base; value["expectedVersion"] = "2"; XCTAssertThrowsError(try decode(value))
        for state in ["allocated", "prepared", "cancelled", "unknown"] {
            value = base; value["state"] = state; XCTAssertThrowsError(try decode(value))
        }
        value = base; value["payloadDigest"] = NSNull(); XCTAssertThrowsError(try decode(value))
        value = base; value["receipt"] = NSNull(); XCTAssertThrowsError(try decode(value))
    }
}
