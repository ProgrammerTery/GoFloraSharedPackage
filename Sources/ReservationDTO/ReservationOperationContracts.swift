import Foundation
import Vapor

/// Wire validation failures contain no caller-provided values.
public enum ReservationOperationContractError: Error, Equatable {
    case invalidVersion
}

private func validateOperationVersion(_ value: String, allowsMaximum: Bool) throws {
    // Canonical ASCII decimal strings preserve the full Int64 range in JS clients.
    guard !value.isEmpty, value.utf8.count <= 19,
          value.utf8.allSatisfy({ $0 >= 48 && $0 <= 57 }),
          value == "0" || value.first != "0",
          let number = Int64(value), number >= 0,
          allowsMaximum || number < Int64.max else {
        throw ReservationOperationContractError.invalidVersion
    }
}

private struct OperationKey: CodingKey {
    let stringValue: String
    var intValue: Int? { nil }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { return nil }
}

/// Strict shape rejects extra authority/claim fields. JSONDecoder alone cannot detect
/// duplicate raw JSON keys; an HTTP boundary requiring that check must inspect bytes.
private struct OperationBody: Codable {
    let operationID: UUID
    let expectedVersion: String
    private enum CodingKeys: String, CodingKey { case operationID, expectedVersion }

    init(from decoder: Decoder) throws {
        let all = try decoder.container(keyedBy: OperationKey.self)
        guard Set(all.allKeys.map(\.stringValue)) == ["operationID", "expectedVersion"] else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath,
                debugDescription: "Operation body must contain exactly operationID and expectedVersion"))
        }
        let values = try decoder.container(keyedBy: CodingKeys.self)
        operationID = try values.decode(UUID.self, forKey: .operationID)
        expectedVersion = try values.decode(String.self, forKey: .expectedVersion)
        try validateOperationVersion(expectedVersion, allowsMaximum: false)
    }
}

/// Body only: tenant/request/revision are path selections, never authority claims.
/// operationID is the ONE idempotency identity; do not accept a competing header key.
/// Authenticated customer identity, consent ownership and current grant are server checked.
/// This contract does not implement a terms-presentation or customer acceptance UI.
public struct ReservationConsentRequestDTO: Content {
    public let operationID: UUID
    public let expectedVersion: String

    public init(operationID: UUID, expectedVersion: String) throws {
        try validateOperationVersion(expectedVersion, allowsMaximum: false)
        self.operationID = operationID
        self.expectedVersion = expectedVersion
    }

    public init(from decoder: Decoder) throws {
        let body = try OperationBody(from: decoder)
        try self.init(operationID: body.operationID, expectedVersion: body.expectedVersion)
    }
}

/// Direct local, no-payment confirmation only. Does not enable managed/external or
/// paid confirmation. Actor, tenant authorization, consent, stock and audit are server owned.
public struct ReservationDirectConfirmationRequestDTO: Content {
    public let operationID: UUID
    public let expectedVersion: String

    public init(operationID: UUID, expectedVersion: String) throws {
        try validateOperationVersion(expectedVersion, allowsMaximum: false)
        self.operationID = operationID
        self.expectedVersion = expectedVersion
    }

    public init(from decoder: Decoder) throws {
        let body = try OperationBody(from: decoder)
        try self.init(operationID: body.operationID, expectedVersion: body.expectedVersion)
    }
}

/// Receipt projection of a committed consent result, not a booking guarantee or
/// latest-current-version read. An authorized replay returns the original result.
public struct ReservationConsentReceiptDTO: Content {
    public let operationID: UUID
    public let requestID: UUID
    public let revisionID: UUID
    public let resultingVersion: String

    public init(operationID: UUID, requestID: UUID, revisionID: UUID, resultingVersion: String) throws {
        try validateOperationVersion(resultingVersion, allowsMaximum: true)
        self.operationID = operationID
        self.requestID = requestID
        self.revisionID = revisionID
        self.resultingVersion = resultingVersion
    }

    private enum CodingKeys: String, CodingKey { case operationID, requestID, revisionID, resultingVersion }
    public init(from decoder: Decoder) throws {
        let keys = try decoder.container(keyedBy: OperationKey.self)
        guard Set(keys.allKeys.map(\.stringValue)) == ["operationID", "requestID", "revisionID", "resultingVersion"] else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath,
                debugDescription: "Unexpected consent receipt fields"))
        }
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(operationID: values.decode(UUID.self, forKey: .operationID),
                      requestID: values.decode(UUID.self, forKey: .requestID),
                      revisionID: values.decode(UUID.self, forKey: .revisionID),
                      resultingVersion: values.decode(String.self, forKey: .resultingVersion))
    }
}

/// Receipt projection of a committed direct local booking UUID. The operation does
/// not currently return a resulting version, timestamp, replay flag or payment state.
public struct ReservationDirectConfirmationReceiptDTO: Content {
    public let operationID: UUID
    public let requestID: UUID
    public let revisionID: UUID
    public let bookingID: UUID

    public init(operationID: UUID, requestID: UUID, revisionID: UUID, bookingID: UUID) {
        self.operationID = operationID
        self.requestID = requestID
        self.revisionID = revisionID
        self.bookingID = bookingID
    }
}

/// Safe public categories. SQL states/messages and provider/identity payloads must
/// never be copied into errors. The HTTP boundary owns status mapping and safe UI copy.
public enum ReservationOperationErrorCode: String, Codable, Sendable, CaseIterable {
    case invalidRequest
    case unauthenticated
    case forbidden
    case conflict
    case inventoryUnavailable
    case identityUnavailable
    case unavailable
    case outcomeUnknown
}

/// An ambiguous outcome is NOT proof of failure. Keep the original operation ID
/// and payload for authorized reconciliation/replay; never invent a new retry key.
public struct ReservationOperationErrorDTO: Content {
    public let code: ReservationOperationErrorCode
    /// Include only after parsing a valid operation identity, never raw caller text.
    public let operationID: UUID?

    public init(code: ReservationOperationErrorCode, operationID: UUID? = nil) {
        self.code = code
        self.operationID = operationID
    }
}
