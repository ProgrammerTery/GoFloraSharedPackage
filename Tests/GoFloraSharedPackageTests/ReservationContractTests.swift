import XCTest
import Foundation
import ReservationDTO

final class ReservationContractTests: XCTestCase {
    private func object<T: Encodable>(_ value: T) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? [String: Any])
    }

    func testPolicyWireShapesAndRoundTrips() throws {
        let instant = try object(ReservationBookingPolicy.instant)
        XCTAssertEqual(Set(instant.keys), ["mode"])
        XCTAssertEqual(instant["mode"] as? String, "instant")
        for timing in SupplierReviewPaymentTiming.allCases {
            let policy = ReservationBookingPolicy.supplierReview(paymentTiming: timing)
            let data = try JSONEncoder().encode(policy)
            let json = try object(policy)
            XCTAssertEqual(Set(json.keys), ["mode", "paymentTiming"])
            XCTAssertEqual(json["mode"] as? String, "supplierReview")
            XCTAssertEqual(json["paymentTiming"] as? String, timing.rawValue)
            XCTAssertEqual(try JSONDecoder().decode(ReservationBookingPolicy.self, from: data), policy)
        }
        XCTAssertEqual(try JSONDecoder().decode(ReservationBookingPolicy.self,
            from: Data(#"{"mode":"instant"}"#.utf8)), .instant)
    }

    func testInvalidPolicyCombinationsFailClosed() {
        for json in [
            #"{"mode":"supplierReview"}"#,
            #"{"mode":"supplierReview","paymentTiming":null}"#,
            #"{"mode":"supplierReview","paymentTiming":"later"}"#,
            #"{"mode":"instant","paymentTiming":"afterApproval"}"#,
            #"{"mode":"instant","paymentTiming":null}"#,
            #"{"mode":"unknown"}"#
        ] {
            XCTAssertThrowsError(try JSONDecoder().decode(ReservationBookingPolicy.self, from: Data(json.utf8)))
        }
    }

    func testMoneyUsesIntegerMinorUnitsWithExplicitCurrencyAndExponent() throws {
        let value = ReservationMoneyDTO(amountMinor: 1234567890123, currency: "USD", exponent: 2)
        XCTAssertEqual(Set(try object(value).keys), ["amountMinor", "currency", "exponent"])
        XCTAssertEqual(try JSONDecoder().decode(ReservationMoneyDTO.self, from: JSONEncoder().encode(value)), value)
        XCTAssertThrowsError(try JSONDecoder().decode(ReservationMoneyDTO.self,
            from: Data(#"{"amountMinor":12.5,"currency":"USD","exponent":2}"#.utf8)))
    }

    func testAccommodationDatesRemainLocalCalendarDates() throws {
        let stay = AccommodationStayDTO(checkIn: "2027-03-13", checkOut: "2027-03-15", timeZone: "America/New_York")
        let json = try object(stay)
        XCTAssertEqual(json["checkIn"] as? String, "2027-03-13")
        XCTAssertEqual(json["checkOut"] as? String, "2027-03-15")
        XCTAssertEqual(try JSONDecoder().decode(AccommodationStayDTO.self, from: JSONEncoder().encode(stay)), stay)
    }

    func testExperienceInstantsUseISO8601WithStableID() throws {
        let slot = ExperienceSlotDTO(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            startsAt: Date(timeIntervalSince1970: 0), endsAt: Date(timeIntervalSince1970: 3600), timeZone: "Africa/Harare")
        let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        let data = try encoder.encode(slot)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["startsAt"] as? String, "1970-01-01T00:00:00Z")
        XCTAssertEqual(try decoder.decode(ExperienceSlotDTO.self, from: data), slot)
    }

    func testProductKindsHaveStableWireValues() throws {
        XCTAssertEqual(ReservationProductKind.allCases.map(\.rawValue), ["accommodation", "tour", "activity"])
        XCTAssertThrowsError(try JSONDecoder().decode(ReservationProductKind.self, from: Data(#""restaurant""#.utf8)))
    }
}
