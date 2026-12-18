import Foundation
import XCTest
import ReservationDTO

final class ReservationOperationContractTests: XCTestCase {
    private let operation = UUID(uuidString: "11111111-1111-4111-8111-111111111111")!

    func testConsentAndConfirmationHaveOnlyAgreedBodyKeys() throws {
        let consent = try ReservationConsentRequestDTO(operationID: operation, expectedVersion: "9007199254740993")
        let confirmation = try ReservationDirectConfirmationRequestDTO(operationID: operation, expectedVersion: "9007199254740993")
        for data in [try JSONEncoder().encode(consent), try JSONEncoder().encode(confirmation)] {
            let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            XCTAssertEqual(Set(json.keys), ["operationID", "expectedVersion"])
            XCTAssertEqual(json["expectedVersion"] as? String, "9007199254740993")
            XCTAssertEqual(try JSONDecoder().decode(ReservationConsentRequestDTO.self, from: data).operationID, operation)
            XCTAssertEqual(try JSONDecoder().decode(ReservationDirectConfirmationRequestDTO.self, from: data).expectedVersion, "9007199254740993")
        }
    }

    func testCanonicalVersionBoundaries() throws {
        for value in ["0", "1", "9007199254740993", "9223372036854775806"] {
            XCTAssertNoThrow(try ReservationConsentRequestDTO(operationID: operation, expectedVersion: value))
            XCTAssertNoThrow(try ReservationDirectConfirmationRequestDTO(operationID: operation, expectedVersion: value))
        }
        for value in ["", "00", "01", "-1", "+1", " 1", "1 ", "1.0", "1e3", "١", "9223372036854775807", "9223372036854775808"] {
            XCTAssertThrowsError(try ReservationConsentRequestDTO(operationID: operation, expectedVersion: value))
            XCTAssertThrowsError(try ReservationDirectConfirmationRequestDTO(operationID: operation, expectedVersion: value))
            let json = try JSONSerialization.data(withJSONObject: ["operationID": operation.uuidString, "expectedVersion": value])
            XCTAssertThrowsError(try JSONDecoder().decode(ReservationConsentRequestDTO.self, from: json))
            XCTAssertThrowsError(try JSONDecoder().decode(ReservationDirectConfirmationRequestDTO.self, from: json))
        }
    }

    func testRejectsExtraAuthorityAndUnknownFields() throws {
        for key in ["actorID", "tenantID", "requestID", "revisionID", "realm", "verified", "confirmedAt", "idempotencyKey", "unknown"] {
            let data = try JSONSerialization.data(withJSONObject: ["operationID": operation.uuidString, "expectedVersion": "0", key: "forged"])
            XCTAssertThrowsError(try JSONDecoder().decode(ReservationConsentRequestDTO.self, from: data))
            XCTAssertThrowsError(try JSONDecoder().decode(ReservationDirectConfirmationRequestDTO.self, from: data))
        }
    }

    func testRejectsMissingNullNumericVersionAndInvalidUUID() throws {
        let bodies: [[String: Any]] = [[:], ["operationID": operation.uuidString], ["expectedVersion": "0"],
            ["operationID": "not-uuid", "expectedVersion": "0"],
            ["operationID": operation.uuidString, "expectedVersion": 0],
            ["operationID": operation.uuidString, "expectedVersion": NSNull()]]
        for body in bodies {
            let data = try JSONSerialization.data(withJSONObject: body)
            XCTAssertThrowsError(try JSONDecoder().decode(ReservationConsentRequestDTO.self, from: data))
            XCTAssertThrowsError(try JSONDecoder().decode(ReservationDirectConfirmationRequestDTO.self, from: data))
        }
    }

    func testReceiptsProjectOnlyActualOperationResults() throws {
        let request = UUID(), revision = UUID(), booking = UUID()
        let consent = try ReservationConsentReceiptDTO(operationID: operation, requestID: request, revisionID: revision, resultingVersion: "9223372036854775807")
        let data = try JSONEncoder().encode(consent)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(json.keys), ["operationID", "requestID", "revisionID", "resultingVersion"])
        XCTAssertEqual(try JSONDecoder().decode(ReservationConsentReceiptDTO.self, from: data).resultingVersion, "9223372036854775807")
        var unexpected = json
        unexpected["bookingID"] = booking.uuidString
        XCTAssertThrowsError(try JSONDecoder().decode(
            ReservationConsentReceiptDTO.self, from: JSONSerialization.data(withJSONObject: unexpected)
        ))
        XCTAssertThrowsError(try ReservationConsentReceiptDTO(operationID: operation, requestID: request, revisionID: revision, resultingVersion: "01"))
        let receipt = ReservationDirectConfirmationReceiptDTO(operationID: operation, requestID: request, revisionID: revision, bookingID: booking)
        let booked = try JSONEncoder().encode(receipt)
        let bookedJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: booked) as? [String: Any])
        XCTAssertEqual(Set(bookedJSON.keys), ["operationID", "requestID", "revisionID", "bookingID"])
        XCTAssertEqual(try JSONDecoder().decode(ReservationDirectConfirmationReceiptDTO.self, from: booked).bookingID, booking)
    }

    func testSafeErrorShapeAndStableCodes() throws {
        XCTAssertEqual(Set(ReservationOperationErrorCode.allCases.map(\.rawValue)), ["invalidRequest", "unauthenticated", "forbidden", "conflict", "inventoryUnavailable", "identityUnavailable", "unavailable", "outcomeUnknown"])
        for code in ReservationOperationErrorCode.allCases {
            let data = try JSONEncoder().encode(ReservationOperationErrorDTO(code: code, operationID: operation))
            let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            XCTAssertEqual(Set(json.keys), ["code", "operationID"])
            XCTAssertEqual(try JSONDecoder().decode(ReservationOperationErrorDTO.self, from: data).code, code)
        }
        let anonymous = try JSONEncoder().encode(ReservationOperationErrorDTO(code: .invalidRequest))
        XCTAssertEqual(Set(try XCTUnwrap(JSONSerialization.jsonObject(with: anonymous) as? [String: Any]).keys), ["code"])
    }
}
