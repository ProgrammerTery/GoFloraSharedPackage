import Foundation
import XCTest
import ReservationDTO

final class ReservationClientIntakeContractTests: XCTestCase {
    func testActualPostgresIntakeReceipt() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "postgres-managed-intake-receipt-v1", withExtension: "json"))
        let data = try Data(contentsOf: url)
        let receipt = try JSONDecoder().decode(ReservationClientRequestIntakeReceiptDTO.self, from: data)
        XCTAssertEqual(receipt.requestID.uuidString.lowercased(), "8ec755e7-e7f7-46ee-85ee-a329511c97d8")
        XCTAssertEqual(receipt.operationID.uuidString.lowercased(), "1439a96b-9a27-4c6f-82e4-26dbfc39ae73")
        XCTAssertEqual(receipt.resultingVersion, "0")
        let roundTrip = try JSONDecoder().decode(ReservationClientRequestIntakeReceiptDTO.self, from: JSONEncoder().encode(receipt))
        XCTAssertEqual(roundTrip.requestID, receipt.requestID)
        XCTAssertEqual(roundTrip.operationID, receipt.operationID)
        XCTAssertEqual(roundTrip.resultingVersion, receipt.resultingVersion)
    }
    private func request() throws -> ReservationClientRequestIntakeDTO {
        try .init(operationID: UUID(), productKind: .accommodation, destination: "Synthetic destination", timeZone: "Africa/Harare",
                  quantity: 2, schedule: .stay(checkIn: "2030-01-01", checkOut: "2030-01-03"))
    }
    private func object() throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(request())) as? [String: Any])
    }
    private func decode(_ object: [String: Any]) throws -> ReservationClientRequestIntakeDTO {
        try JSONDecoder().decode(ReservationClientRequestIntakeDTO.self, from: JSONSerialization.data(withJSONObject: object))
    }
    func testAllProductKindsRoundTripWithoutInventedResource() throws {
        XCTAssertEqual(try decode(object()).quantity, 2)
        for kind in [ReservationProductKind.tour, .activity] {
            let value = try ReservationClientRequestIntakeDTO(operationID: UUID(), productKind: kind, destination: "Synthetic destination", timeZone: "UTC",
                quantity: 4, schedule: .slot(startsAt: "2030-01-01T12:00:00.123456Z", endsAt: "2030-01-01T13:00:00.123456Z"))
            let result = try JSONDecoder().decode(ReservationClientRequestIntakeDTO.self, from: JSONEncoder().encode(value))
            XCTAssertEqual(result.schedule, value.schedule)
        }
    }
    func testExactRequiredKeysAndNoAuthorityOrCommercialInputs() throws {
        let base = try object()
        for key in base.keys {
            var value = base; value.removeValue(forKey: key); XCTAssertThrowsError(try decode(value), key)
        }
        for key in ["customerID", "actorID", "tenantID", "requestID", "partnerID", "price", "total", "policy", "paymentRequirement", "expectedVersion", "idempotencyKey"] {
            var value = base; value[key] = "forged"; XCTAssertThrowsError(try decode(value), key)
        }
        var value = base
        value["schedule"] = ["kind": "stay", "checkIn": "2030-01-01", "checkOut": "2030-01-03", "resourceID": UUID().uuidString]
        XCTAssertThrowsError(try decode(value))
    }
    func testRejectsInvalidScheduleQuantityAndLocation() throws {
        let base = try object()
        for quantity in [0, -1, Int(Int32.max) + 1] {
            var value = base; value["quantity"] = quantity; XCTAssertThrowsError(try decode(value))
        }
        for destination in [" \n", String(repeating: "a", count: 2001), "x\0y"] {
            var value = base; value["destination"] = destination; XCTAssertThrowsError(try decode(value))
        }
        var value = base; value["timeZone"] = "Not/AZone"; XCTAssertThrowsError(try decode(value))
        value = base; value["productKind"] = "activity"; XCTAssertThrowsError(try decode(value))
        for dates in [("2030-02-30", "2030-03-02"), ("2030-01-02", "2030-01-01"), ("2030-01-01", "2030-01-01")] {
            value = base; value["schedule"] = ["kind": "stay", "checkIn": dates.0, "checkOut": dates.1]
            XCTAssertThrowsError(try decode(value))
        }
        XCTAssertThrowsError(try ReservationClientRequestIntakeDTO(operationID: UUID(), productKind: .tour, destination: "Test", timeZone: "UTC",
            quantity: 1, schedule: .slot(startsAt: "2030-01-01T12:00:00Z", endsAt: "2030-01-01T13:00:00Z")))
    }
    func testReceiptOnlyAcknowledgesImmutableIntakeVersion() throws {
        let receipt = try ReservationClientRequestIntakeReceiptDTO(operationID: UUID(), requestID: UUID())
        let data = try JSONEncoder().encode(receipt)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(object.keys), ["operationID", "requestID", "resultingVersion"])
        XCTAssertEqual(try JSONDecoder().decode(ReservationClientRequestIntakeReceiptDTO.self, from: data).resultingVersion, "0")
        for key in ["bookingID", "confirmed", "price", "paid", "state"] {
            var value = object; value[key] = "forged"
            XCTAssertThrowsError(try JSONDecoder().decode(ReservationClientRequestIntakeReceiptDTO.self, from: JSONSerialization.data(withJSONObject: value)))
        }
        object["resultingVersion"] = "1"
        XCTAssertThrowsError(try JSONDecoder().decode(ReservationClientRequestIntakeReceiptDTO.self, from: JSONSerialization.data(withJSONObject: object)))
    }
}
