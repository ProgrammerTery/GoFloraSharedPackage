import Foundation
import XCTest
import ReservationDTO

final class ReservationInitialIntakeOperatorContractTests: XCTestCase {
    func testActualPostgresInitialContextAndBlockedContext() throws {
        for blocked in [false, true] {
            let name = "postgres-initial-intake-reader" + (blocked ? "-blocked" : "")
            let url = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json"))
            let value = try JSONDecoder().decode(ReservationInitialIntakeOperatorDTO.self, from: Data(contentsOf: url))
            XCTAssertEqual(value.initialQuoteBlockers, blocked ? [.operationRecoveryRequired] : [])
            XCTAssertEqual(value.contextKind, "uninitializedManagedIntake")
            let roundTrip = try JSONDecoder().decode(ReservationInitialIntakeOperatorDTO.self, from: JSONEncoder().encode(value))
            XCTAssertEqual(roundTrip.requestID, value.requestID)
            XCTAssertEqual(roundTrip.currentVersion, value.currentVersion)
            XCTAssertEqual(roundTrip.requestedIntent.schedule, value.requestedIntent.schedule)
        }
    }
    func testActualPostgresSlotIntent() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "postgres-initial-intake-reader-slot", withExtension: "json"))
        let value = try JSONDecoder().decode(ReservationInitialIntakeOperatorDTO.self, from: Data(contentsOf: url))
        guard case .slot = value.requestedIntent.schedule else { return XCTFail("Expected requested slot") }
        XCTAssertNotEqual(value.requestedIntent.productKind, .accommodation)
    }
    private func object() throws -> [String: Any] {
        let value = try ReservationInitialIntakeOperatorDTO(tenantID: UUID(), requestID: UUID(), currentVersion: "0",
            requestedIntent: .init(productKind: .accommodation, destination: "Synthetic destination", timeZone: "Africa/Harare", quantity: 2,
                schedule: .stay(checkIn: "2030-01-01", checkOut: "2030-01-03")), initialQuoteBlockers: [])
        return try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? [String: Any])
    }
    private func decode(_ value: [String: Any]) throws -> ReservationInitialIntakeOperatorDTO {
        try JSONDecoder().decode(ReservationInitialIntakeOperatorDTO.self, from: JSONSerialization.data(withJSONObject: value))
    }
    func testExactUninitializedContextAndAdvisoryBlocker() throws {
        var value = try object()
        XCTAssertEqual(try decode(value).contextKind, "uninitializedManagedIntake")
        value["initialQuoteBlockers"] = ["operationRecoveryRequired"]
        XCTAssertEqual(try decode(value).initialQuoteBlockers, [.operationRecoveryRequired])
        for blockers in [["operationRecoveryRequired", "operationRecoveryRequired"], ["paymentAllowed"]] {
            value["initialQuoteBlockers"] = blockers; XCTAssertThrowsError(try decode(value))
        }
    }
    func testRequiredKeysDiscriminatorsAndNoFabricatedCommercialState() throws {
        let base = try object()
        for key in base.keys {
            var changed = base; changed.removeValue(forKey: key); XCTAssertThrowsError(try decode(changed), key)
        }
        for key in ["currentRevisionID", "baseRevisionID", "policyReference", "price", "total", "customerID", "actorID", "paymentID", "operationID"] {
            var changed = base; changed[key] = NSNull(); XCTAssertThrowsError(try decode(changed), key)
        }
        for (key, value) in [("contextKind", "managedOffer"), ("requestState", "confirmed"), ("currentVersion", "01"), ("currentVersion", "9223372036854775807")] {
            var changed = base; changed[key] = value; XCTAssertThrowsError(try decode(changed))
        }
        var changed = base; changed["schemaVersion"] = 2; XCTAssertThrowsError(try decode(changed))
    }
    func testIntentIsBusinessOnlyAndScheduleTyped() throws {
        let base = try object()
        var intent = try XCTUnwrap(base["requestedIntent"] as? [String: Any])
        XCTAssertEqual(Set(intent.keys), ["productKind", "destination", "timeZone", "quantity", "schedule"])
        for key in intent.keys {
            var missing = intent; missing.removeValue(forKey: key)
            var changed = base; changed["requestedIntent"] = missing; XCTAssertThrowsError(try decode(changed), key)
        }
        intent["operationID"] = UUID().uuidString
        var changed = base; changed["requestedIntent"] = intent; XCTAssertThrowsError(try decode(changed))
        intent.removeValue(forKey: "operationID"); intent["productKind"] = "tour"
        changed["requestedIntent"] = intent; XCTAssertThrowsError(try decode(changed))
        intent["schedule"] = ["kind": "slot", "startsAt": "2030-01-01T12:00:00.000000Z", "endsAt": "2030-01-01T13:00:00.000000Z"]
        changed["requestedIntent"] = intent; XCTAssertEqual(try decode(changed).requestedIntent.productKind, .tour)
        intent["quantity"] = 0; changed["requestedIntent"] = intent; XCTAssertThrowsError(try decode(changed))
    }
}
