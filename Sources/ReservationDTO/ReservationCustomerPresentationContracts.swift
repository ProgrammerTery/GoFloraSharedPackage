import Foundation
import Vapor

public enum ReservationPresentationContractError: Error, Equatable {
    case invalidPresentation
}

private struct PresentationKey: CodingKey {
    let stringValue: String
    var intValue: Int? { nil }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { return nil }
}
private func requireKeys(_ decoder: Decoder, _ keys: Set<String>) throws {
    let container = try decoder.container(keyedBy: PresentationKey.self)
    guard Set(container.allKeys.map(\.stringValue)) == keys else {
        throw ReservationPresentationContractError.invalidPresentation
    }
}
private func require(_ valid: Bool) throws {
    guard valid else { throw ReservationPresentationContractError.invalidPresentation }
}
private func decimal(_ text: String, maximumAllowed: Bool = true) -> Bool {
    guard !text.isEmpty, text.utf8.count <= 19, text.utf8.allSatisfy({(48...57).contains($0)}),
          text == "0" || text.first != "0", let value = Int64(text) else { return false }
    return value >= 0 && (maximumAllowed || value < Int64.max)
}
private func nonblank(_ text: String, maximum: Int) -> Bool {
    // PostgreSQL length(text) counts Unicode code points, not Swift grapheme clusters.
    (1...maximum).contains(text.unicodeScalars.count) &&
    !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !text.contains("\0")
}
private func localDate(_ text: String) -> Bool {
    let bytes = Array(text.utf8)
    guard bytes.count == 10, bytes[4] == 45, bytes[7] == 45,
          bytes.enumerated().allSatisfy({ [4,7].contains($0.offset) || (48...57).contains($0.element) }),
          let year = Int(text.prefix(4)), year > 0,
          let month = Int(text.dropFirst(5).prefix(2)), let day = Int(text.suffix(2)) else { return false }
    var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let parts = DateComponents(year: year, month: month, day: day)
    guard let date = calendar.date(from: parts) else { return false }
    return calendar.dateComponents([.year, .month, .day], from: date) == parts
}
private func utcMicroseconds(_ text: String) -> Bool {
    let bytes = Array(text.utf8)
    guard bytes.count == 27, bytes[10] == 84, bytes[13] == 58, bytes[16] == 58,
          bytes[19] == 46, bytes[26] == 90, localDate(String(text.prefix(10))) else { return false }
    let positions = Array(11...12) + Array(14...15) + Array(17...18) + Array(20...25)
    guard positions.allSatisfy({(48...57).contains(bytes[$0])}),
          let hour = Int(String(text.dropFirst(11).prefix(2))),
          let minute = Int(String(text.dropFirst(14).prefix(2))),
          let second = Int(String(text.dropFirst(17).prefix(2))) else { return false }
    return hour < 24 && minute < 60 && second < 60
}
private func validDigest(_ text: String) -> Bool {
    text.utf8.count == 64 && text.utf8.allSatisfy({(48...57).contains($0) || (97...102).contains($0)})
}

/// Exact candidate wire money. Decimal string is intentional; do not convert through JS Number.
/// Currency format/exponent bounds are not a supported-currency or accounting policy.
public struct ReservationPresentationTotalDTO: Codable, Equatable, Sendable {
    public let minorUnits: String
    public let currency: String
    public let exponent: Int
    private enum CodingKeys: String, CodingKey { case minorUnits, currency, exponent }
    public init(minorUnits: String, currency: String, exponent: Int) throws {
        try require(decimal(minorUnits) && currency.utf8.count == 3 && currency.utf8.allSatisfy({(65...90).contains($0)}) && (0...6).contains(exponent))
        self.minorUnits = minorUnits; self.currency = currency; self.exponent = exponent
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["minorUnits", "currency", "exponent"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        minorUnits = try c.decode(String.self, forKey: .minorUnits)
        currency = try c.decode(String.self, forKey: .currency)
        exponent = try c.decode(Int.self, forKey: .exponent)
        try require(decimal(minorUnits) && currency.utf8.count == 3 && currency.utf8.allSatisfy({(65...90).contains($0)}) && (0...6).contains(exponent))
    }
}

/// Tagged, mutually exclusive exact schedule. UTC strings retain PostgreSQL microseconds.
public enum ReservationPresentationScheduleDTO: Codable, Equatable, Sendable {
    case stay(resourceID: UUID, resourceName: String, checkIn: String, checkOut: String)
    case slot(slotID: UUID, startsAt: String, endsAt: String)
    private enum CodingKeys: String, CodingKey { case kind, resourceID, resourceName, checkIn, checkOut, slotID, startsAt, endsAt }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        switch try c.decode(String.self, forKey: .kind) {
        case "stay":
            try requireKeys(decoder, ["kind", "resourceID", "resourceName", "checkIn", "checkOut"])
            let name = try c.decode(String.self, forKey: .resourceName)
            let start = try c.decode(String.self, forKey: .checkIn), end = try c.decode(String.self, forKey: .checkOut)
            try require(nonblank(name, maximum: 200) && localDate(start) && localDate(end) && start < end)
            self = .stay(resourceID: try c.decode(UUID.self, forKey: .resourceID), resourceName: name, checkIn: start, checkOut: end)
        case "slot":
            try requireKeys(decoder, ["kind", "slotID", "startsAt", "endsAt"])
            let start = try c.decode(String.self, forKey: .startsAt), end = try c.decode(String.self, forKey: .endsAt)
            try require(utcMicroseconds(start) && utcMicroseconds(end) && start < end)
            self = .slot(slotID: try c.decode(UUID.self, forKey: .slotID), startsAt: start, endsAt: end)
        default: throw ReservationPresentationContractError.invalidPresentation
        }
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case let .stay(id, name, start, end):
            try c.encode("stay", forKey: .kind); try c.encode(id, forKey: .resourceID)
            try c.encode(name, forKey: .resourceName); try c.encode(start, forKey: .checkIn); try c.encode(end, forKey: .checkOut)
        case let .slot(id, start, end):
            try c.encode("slot", forKey: .kind); try c.encode(id, forKey: .slotID)
            try c.encode(start, forKey: .startsAt); try c.encode(end, forKey: .endsAt)
        }
    }
}

/// Candidate-only strict customer projection of the persisted presentation document.
/// No guest contacts, identity/grant claims, inventory buckets or internal evidence.
/// Never regenerate the server digest from an encoding of this parsed value.
public struct ReservationCustomerPresentationDTO: Codable, Sendable {
    public let schemaVersion: Int
    public let presentationID, tenantID, requestID, revisionID, listingID: UUID
    public let capturedRequestVersion: String
    public let listingKind: ReservationProductKind
    public let title, description, timeZone: String
    public let units: Int
    public let schedule: ReservationPresentationScheduleDTO
    public let total: ReservationPresentationTotalDTO
    public let inclusions, paymentTerms, cancellationReference, cancellationTerms, policyReference: String
    public let fulfillmentMode, confirmationMode, paymentTiming, paymentRequirement, expiresAt: String

    private enum CodingKeys: String, CodingKey, CaseIterable {
        case schemaVersion, presentationID, tenantID, requestID, revisionID, capturedRequestVersion,
             listingID, listingKind, title, description, timeZone, units, schedule, total, inclusions,
             paymentTerms, cancellationReference, cancellationTerms, policyReference, fulfillmentMode,
             confirmationMode, paymentTiming, paymentRequirement, expiresAt
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, Set(CodingKeys.allCases.map(\.rawValue)))
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decode(Int.self, forKey: .schemaVersion)
        presentationID = try c.decode(UUID.self, forKey: .presentationID)
        tenantID = try c.decode(UUID.self, forKey: .tenantID)
        requestID = try c.decode(UUID.self, forKey: .requestID)
        revisionID = try c.decode(UUID.self, forKey: .revisionID)
        listingID = try c.decode(UUID.self, forKey: .listingID)
        capturedRequestVersion = try c.decode(String.self, forKey: .capturedRequestVersion)
        listingKind = try c.decode(ReservationProductKind.self, forKey: .listingKind)
        title = try c.decode(String.self, forKey: .title)
        description = try c.decode(String.self, forKey: .description)
        timeZone = try c.decode(String.self, forKey: .timeZone)
        units = try c.decode(Int.self, forKey: .units)
        schedule = try c.decode(ReservationPresentationScheduleDTO.self, forKey: .schedule)
        total = try c.decode(ReservationPresentationTotalDTO.self, forKey: .total)
        inclusions = try c.decode(String.self, forKey: .inclusions)
        paymentTerms = try c.decode(String.self, forKey: .paymentTerms)
        cancellationReference = try c.decode(String.self, forKey: .cancellationReference)
        cancellationTerms = try c.decode(String.self, forKey: .cancellationTerms)
        policyReference = try c.decode(String.self, forKey: .policyReference)
        fulfillmentMode = try c.decode(String.self, forKey: .fulfillmentMode)
        confirmationMode = try c.decode(String.self, forKey: .confirmationMode)
        paymentTiming = try c.decode(String.self, forKey: .paymentTiming)
        paymentRequirement = try c.decode(String.self, forKey: .paymentRequirement)
        expiresAt = try c.decode(String.self, forKey: .expiresAt)
        try require(schemaVersion == 1 && decimal(capturedRequestVersion) && units > 0 && units <= Int(Int32.max))
        try require(nonblank(title, maximum: 200) && nonblank(description, maximum: 8000) &&
                    nonblank(inclusions, maximum: 8000) && nonblank(paymentTerms, maximum: 8000) &&
                    nonblank(cancellationReference, maximum: 200) && nonblank(cancellationTerms, maximum: 16000) &&
                    nonblank(policyReference, maximum: 200))
        try require(timeZone == "UTC" || TimeZone.knownTimeZoneIdentifiers.contains(timeZone))
        try require(fulfillmentMode == "direct" && ["instant", "supplier_review"].contains(confirmationMode) &&
                    ["at_request", "after_approval"].contains(paymentTiming) &&
                    ["none", "settled"].contains(paymentRequirement) && utcMicroseconds(expiresAt))
        switch schedule {
        case .stay: try require(listingKind == .accommodation)
        case .slot: try require(listingKind == .tour || listingKind == .activity)
        }
    }
}

/// Candidate reader envelope: canonicalPayload is the EXACT persisted JSONB-text UTF8
/// string, not a re-encoded DTO. Digest is opaque server-issued evidence, not authorization.
/// This decoder validates shape, not SHA-256 equality, origin, freshness or ownership.
public struct ReservationPresentationEnvelopeDTO: Content {
    public let canonicalPayload, digestAlgorithm, digest, expectedVersion: String
    public let presentation: ReservationCustomerPresentationDTO
    private enum CodingKeys: String, CodingKey { case canonicalPayload, digestAlgorithm, digest, expectedVersion }
    public init(canonicalPayload: String, digestAlgorithm: String, digest: String, expectedVersion: String) throws {
        try require(canonicalPayload.utf8.count <= 131072 && digestAlgorithm == "sha256-pg-jsonb-utf8-v1" && validDigest(digest) && decimal(expectedVersion))
        self.presentation = try JSONDecoder().decode(ReservationCustomerPresentationDTO.self, from: Data(canonicalPayload.utf8))
        self.canonicalPayload = canonicalPayload
        self.digestAlgorithm = digestAlgorithm
        self.digest = digest
        self.expectedVersion = expectedVersion
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["canonicalPayload", "digestAlgorithm", "digest", "expectedVersion"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(canonicalPayload: c.decode(String.self, forKey: .canonicalPayload),
                      digestAlgorithm: c.decode(String.self, forKey: .digestAlgorithm),
                      digest: c.decode(String.self, forKey: .digest), expectedVersion: c.decode(String.self, forKey: .expectedVersion))
    }
}

/// Additive candidate consent body. Existing two-field consent DTO is unchanged.
/// Requires corresponding presented-consent backend; never send it to the old route.
public struct ReservationPresentedConsentRequestDTO: Content {
    public let operationID, presentationID: UUID
    public let expectedVersion, presentationDigest: String
    private enum CodingKeys: String, CodingKey { case operationID, expectedVersion, presentationID, presentationDigest }
    public init(operationID: UUID, expectedVersion: String, presentationID: UUID, presentationDigest: String) throws {
        try require(decimal(expectedVersion, maximumAllowed: false) && validDigest(presentationDigest))
        self.operationID = operationID; self.expectedVersion = expectedVersion
        self.presentationID = presentationID; self.presentationDigest = presentationDigest
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["operationID", "expectedVersion", "presentationID", "presentationDigest"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(operationID: c.decode(UUID.self, forKey: .operationID), expectedVersion: c.decode(String.self, forKey: .expectedVersion),
                      presentationID: c.decode(UUID.self, forKey: .presentationID), presentationDigest: c.decode(String.self, forKey: .presentationDigest))
    }
}

/// Managed supplier terms have no fabricated local resource/slot identifiers.
public enum ReservationManagedPresentationScheduleDTO: Codable, Equatable, Sendable {
    case stay(resourceLabel: String, checkIn: String, checkOut: String)
    case slot(startsAt: String, endsAt: String)
    private enum CodingKeys: String, CodingKey { case kind, resourceLabel, checkIn, checkOut, startsAt, endsAt }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        switch try c.decode(String.self, forKey: .kind) {
        case "stay":
            try requireKeys(decoder, ["kind", "resourceLabel", "checkIn", "checkOut"])
            let label = try c.decode(String.self, forKey: .resourceLabel)
            let start = try c.decode(String.self, forKey: .checkIn), end = try c.decode(String.self, forKey: .checkOut)
            try require(nonblank(label, maximum: 200) && localDate(start) && localDate(end) && start < end)
            self = .stay(resourceLabel: label, checkIn: start, checkOut: end)
        case "slot":
            try requireKeys(decoder, ["kind", "startsAt", "endsAt"])
            let start = try c.decode(String.self, forKey: .startsAt), end = try c.decode(String.self, forKey: .endsAt)
            try require(utcMicroseconds(start) && utcMicroseconds(end) && start < end)
            self = .slot(startsAt: start, endsAt: end)
        default: throw ReservationPresentationContractError.invalidPresentation
        }
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case let .stay(label, start, end):
            try c.encode("stay", forKey: .kind); try c.encode(label, forKey: .resourceLabel)
            try c.encode(start, forKey: .checkIn); try c.encode(end, forKey: .checkOut)
        case let .slot(start, end):
            try c.encode("slot", forKey: .kind); try c.encode(start, forKey: .startsAt); try c.encode(end, forKey: .endsAt)
        }
    }
}

/// Candidate010 managed customer terms. partnerID is an internal operational identity,
/// NOT proof of a partner account. capacityBasis describes the intended confirmation
/// basis; presentation alone does not establish that staff has confirmed availability.
public struct ReservationManagedCustomerPresentationDTO: Codable, Sendable {
    public let schemaVersion: Int
    public let presentationKind: String
    public let presentationID, tenantID, requestID, revisionID, partnerID: UUID
    public let capturedRequestVersion, partnerName: String
    public let externalReference: String?
    public let productKind: ReservationProductKind
    public let title, serviceLocation, description, timeZone: String
    public let units: Int
    public let schedule: ReservationManagedPresentationScheduleDTO
    public let total: ReservationPresentationTotalDTO
    public let inclusions, paymentTerms, cancellationReference, cancellationTerms, policyReference: String
    public let fulfillmentMode, confirmationMode, paymentTiming, paymentRequirement, expiresAt, capacityBasis: String
    private enum CodingKeys: String, CodingKey, CaseIterable {
        case schemaVersion, presentationKind, presentationID, tenantID, requestID, revisionID, capturedRequestVersion,
             partnerID, partnerName, externalReference, productKind, title, serviceLocation, description, timeZone,
             units, schedule, total, inclusions, paymentTerms, cancellationReference, cancellationTerms,
             policyReference, fulfillmentMode, confirmationMode, paymentTiming, paymentRequirement, expiresAt, capacityBasis
    }
    public init(from decoder: Decoder) throws {
        let all = try decoder.container(keyedBy: PresentationKey.self)
        let actual = Set(all.allKeys.map(\.stringValue))
        let required = Set(CodingKeys.allCases.map(\.rawValue)).subtracting(["externalReference"])
        try require(actual == required || actual == required.union(["externalReference"]))
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decode(Int.self, forKey: .schemaVersion)
        presentationKind = try c.decode(String.self, forKey: .presentationKind)
        presentationID = try c.decode(UUID.self, forKey: .presentationID)
        tenantID = try c.decode(UUID.self, forKey: .tenantID)
        requestID = try c.decode(UUID.self, forKey: .requestID)
        revisionID = try c.decode(UUID.self, forKey: .revisionID)
        partnerID = try c.decode(UUID.self, forKey: .partnerID)
        capturedRequestVersion = try c.decode(String.self, forKey: .capturedRequestVersion)
        partnerName = try c.decode(String.self, forKey: .partnerName)
        externalReference = try c.decodeIfPresent(String.self, forKey: .externalReference)
        productKind = try c.decode(ReservationProductKind.self, forKey: .productKind)
        title = try c.decode(String.self, forKey: .title)
        serviceLocation = try c.decode(String.self, forKey: .serviceLocation)
        description = try c.decode(String.self, forKey: .description)
        timeZone = try c.decode(String.self, forKey: .timeZone)
        units = try c.decode(Int.self, forKey: .units)
        schedule = try c.decode(ReservationManagedPresentationScheduleDTO.self, forKey: .schedule)
        total = try c.decode(ReservationPresentationTotalDTO.self, forKey: .total)
        inclusions = try c.decode(String.self, forKey: .inclusions)
        paymentTerms = try c.decode(String.self, forKey: .paymentTerms)
        cancellationReference = try c.decode(String.self, forKey: .cancellationReference)
        cancellationTerms = try c.decode(String.self, forKey: .cancellationTerms)
        policyReference = try c.decode(String.self, forKey: .policyReference)
        fulfillmentMode = try c.decode(String.self, forKey: .fulfillmentMode)
        confirmationMode = try c.decode(String.self, forKey: .confirmationMode)
        paymentTiming = try c.decode(String.self, forKey: .paymentTiming)
        paymentRequirement = try c.decode(String.self, forKey: .paymentRequirement)
        expiresAt = try c.decode(String.self, forKey: .expiresAt)
        capacityBasis = try c.decode(String.self, forKey: .capacityBasis)
        try require(schemaVersion == 1 && presentationKind == "managed_external" &&
                    capacityBasis == "staff_attested_external" && decimal(capturedRequestVersion) &&
                    units > 0 && units <= Int(Int32.max))
        try require(nonblank(partnerName, maximum: 200) &&
                    (externalReference == nil || nonblank(externalReference!, maximum: 200)) &&
                    nonblank(title, maximum: 200) && nonblank(serviceLocation, maximum: 2000) &&
                    nonblank(description, maximum: 8000) && nonblank(inclusions, maximum: 8000) &&
                    nonblank(paymentTerms, maximum: 8000) && nonblank(cancellationReference, maximum: 200) &&
                    nonblank(cancellationTerms, maximum: 16000) && nonblank(policyReference, maximum: 200))
        try require(timeZone == "UTC" || TimeZone.knownTimeZoneIdentifiers.contains(timeZone))
        try require(fulfillmentMode == "managed" && ["instant", "supplier_review"].contains(confirmationMode) &&
                    ["at_request", "after_approval"].contains(paymentTiming) &&
                    ["none", "settled"].contains(paymentRequirement) && utcMicroseconds(expiresAt))
        switch schedule {
        case .stay: try require(productKind == .accommodation)
        case .slot: try require(productKind == .tour || productKind == .activity)
        }
    }
}

/// Exact persisted managed envelope, distinct from the direct-local envelope.
/// Shape validation does not recompute SHA256, authenticate the issuer or attest stock.
public struct ReservationManagedPresentationEnvelopeDTO: Content {
    public let canonicalPayload, digestAlgorithm, digest, expectedVersion: String
    public let presentation: ReservationManagedCustomerPresentationDTO
    private enum CodingKeys: String, CodingKey { case canonicalPayload, digestAlgorithm, digest, expectedVersion }
    public init(canonicalPayload: String, digestAlgorithm: String, digest: String, expectedVersion: String) throws {
        try require(canonicalPayload.utf8.count <= 131072 && digestAlgorithm == "sha256-pg-jsonb-utf8-v1" && validDigest(digest) && decimal(expectedVersion))
        presentation = try JSONDecoder().decode(ReservationManagedCustomerPresentationDTO.self, from: Data(canonicalPayload.utf8))
        self.canonicalPayload = canonicalPayload; self.digestAlgorithm = digestAlgorithm
        self.digest = digest; self.expectedVersion = expectedVersion
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["canonicalPayload", "digestAlgorithm", "digest", "expectedVersion"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(canonicalPayload: c.decode(String.self, forKey: .canonicalPayload), digestAlgorithm: c.decode(String.self, forKey: .digestAlgorithm),
                      digest: c.decode(String.self, forKey: .digest), expectedVersion: c.decode(String.self, forKey: .expectedVersion))
    }
}

public enum ReservationManagedCapacityBasis: String, Codable, Sendable {
    case staffAttestedExternal = "staff_attested_external"
}
public enum ReservationManagedConfirmationProvenance: String, Codable, Sendable {
    case staffAttestedNotProviderVerified = "staff_attested_not_provider_verified"
}

/// Projection ONLY after successful confirm_managed_staff. No provider verification,
/// local allocation, supplier account, actor timestamp or current version is fabricated.
public struct ReservationManagedConfirmationReceiptDTO: Content {
    public let operationID, requestID, revisionID, bookingID: UUID
    public let capacityBasis: ReservationManagedCapacityBasis
    public let provenance: ReservationManagedConfirmationProvenance
    private enum CodingKeys: String, CodingKey { case operationID, requestID, revisionID, bookingID, capacityBasis, provenance }
    public init(operationID: UUID, requestID: UUID, revisionID: UUID, bookingID: UUID) {
        self.operationID = operationID; self.requestID = requestID
        self.revisionID = revisionID; self.bookingID = bookingID
        capacityBasis = .staffAttestedExternal; provenance = .staffAttestedNotProviderVerified
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["operationID", "requestID", "revisionID", "bookingID", "capacityBasis", "provenance"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        operationID = try c.decode(UUID.self, forKey: .operationID)
        requestID = try c.decode(UUID.self, forKey: .requestID)
        revisionID = try c.decode(UUID.self, forKey: .revisionID)
        bookingID = try c.decode(UUID.self, forKey: .bookingID)
        capacityBasis = try c.decode(ReservationManagedCapacityBasis.self, forKey: .capacityBasis)
        provenance = try c.decode(ReservationManagedConfirmationProvenance.self, forKey: .provenance)
    }
}

/// Candidate: revise an ALREADY initialized managed request. Tenant/request/base revision
/// are path selections. Policy/payment requirement/customer ownership are inherited by
/// the trusted transaction; no account, actor, generated IDs or policy override is accepted.
public struct ReservationManagedQuoteRevisionRequestDTO: Content {
    public let operationID: UUID
    public let expectedVersion: String
    public let partnerName: String
    public let externalReference: String?
    public let productKind: ReservationProductKind
    public let title, serviceLocation, description, timeZone: String
    public let units: Int
    public let schedule: ReservationManagedPresentationScheduleDTO
    public let total: ReservationPresentationTotalDTO
    public let inclusions, paymentTerms, cancellationReference, cancellationTerms, expiresAt: String
    private enum CodingKeys: String, CodingKey, CaseIterable {
        case operationID, expectedVersion, partnerName, externalReference, productKind, title,
             serviceLocation, description, timeZone, units, schedule, total, inclusions,
             paymentTerms, cancellationReference, cancellationTerms, expiresAt
    }
    public init(operationID: UUID, expectedVersion: String, partnerName: String, externalReference: String? = nil,
                productKind: ReservationProductKind, title: String, serviceLocation: String, description: String,
                timeZone: String, units: Int, schedule: ReservationManagedPresentationScheduleDTO,
                total: ReservationPresentationTotalDTO, inclusions: String, paymentTerms: String,
                cancellationReference: String, cancellationTerms: String, expiresAt: String) throws {
        try require(decimal(expectedVersion, maximumAllowed: false) && units > 0 && units <= Int(Int32.max))
        try require(nonblank(partnerName, maximum: 200) &&
                    (externalReference == nil || nonblank(externalReference!, maximum: 200)) &&
                    nonblank(title, maximum: 200) && nonblank(serviceLocation, maximum: 2000) &&
                    nonblank(description, maximum: 8000) && nonblank(inclusions, maximum: 8000) &&
                    nonblank(paymentTerms, maximum: 8000) && nonblank(cancellationReference, maximum: 200) &&
                    nonblank(cancellationTerms, maximum: 16000))
        try require((timeZone == "UTC" || TimeZone.knownTimeZoneIdentifiers.contains(timeZone)) && utcMicroseconds(expiresAt))
        switch schedule {
        case let .stay(label, start, end):
            try require(productKind == .accommodation && nonblank(label, maximum: 200) && localDate(start) && localDate(end) && start < end)
        case let .slot(start, end):
            try require((productKind == .tour || productKind == .activity) && utcMicroseconds(start) && utcMicroseconds(end) && start < end)
        }
        self.operationID = operationID; self.expectedVersion = expectedVersion
        self.partnerName = partnerName; self.externalReference = externalReference
        self.productKind = productKind; self.title = title; self.serviceLocation = serviceLocation
        self.description = description; self.timeZone = timeZone; self.units = units
        self.schedule = schedule; self.total = total; self.inclusions = inclusions
        self.paymentTerms = paymentTerms; self.cancellationReference = cancellationReference
        self.cancellationTerms = cancellationTerms; self.expiresAt = expiresAt
    }
    public init(from decoder: Decoder) throws {
        let all = try decoder.container(keyedBy: PresentationKey.self)
        let actual = Set(all.allKeys.map(\.stringValue))
        let required = Set(CodingKeys.allCases.map(\.rawValue)).subtracting(["externalReference"])
        try require(actual == required || actual == required.union(["externalReference"]))
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(operationID: c.decode(UUID.self, forKey: .operationID), expectedVersion: c.decode(String.self, forKey: .expectedVersion),
                      partnerName: c.decode(String.self, forKey: .partnerName), externalReference: c.decodeIfPresent(String.self, forKey: .externalReference),
                      productKind: c.decode(ReservationProductKind.self, forKey: .productKind), title: c.decode(String.self, forKey: .title),
                      serviceLocation: c.decode(String.self, forKey: .serviceLocation), description: c.decode(String.self, forKey: .description),
                      timeZone: c.decode(String.self, forKey: .timeZone), units: c.decode(Int.self, forKey: .units),
                      schedule: c.decode(ReservationManagedPresentationScheduleDTO.self, forKey: .schedule), total: c.decode(ReservationPresentationTotalDTO.self, forKey: .total),
                      inclusions: c.decode(String.self, forKey: .inclusions), paymentTerms: c.decode(String.self, forKey: .paymentTerms),
                      cancellationReference: c.decode(String.self, forKey: .cancellationReference), cancellationTerms: c.decode(String.self, forKey: .cancellationTerms),
                      expiresAt: c.decode(String.self, forKey: .expiresAt))
    }
}

/// Successful quote-revision projection only. revisionID is NEW; baseRevisionID identifies
/// the previous immutable revision. This receipt grants no consent, booking or settlement.
public struct ReservationManagedQuoteRevisionReceiptDTO: Content {
    public let operationID, requestID, baseRevisionID, revisionID, presentationID: UUID
    public let presentationDigest, resultingVersion: String
    private enum CodingKeys: String, CodingKey {
        case operationID, requestID, baseRevisionID, revisionID, presentationID, presentationDigest, resultingVersion
    }
    public init(operationID: UUID, requestID: UUID, baseRevisionID: UUID, revisionID: UUID,
                presentationID: UUID, presentationDigest: String, resultingVersion: String) throws {
        try require(baseRevisionID != revisionID && validDigest(presentationDigest) && decimal(resultingVersion))
        self.operationID = operationID; self.requestID = requestID; self.baseRevisionID = baseRevisionID
        self.revisionID = revisionID; self.presentationID = presentationID
        self.presentationDigest = presentationDigest; self.resultingVersion = resultingVersion
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["operationID", "requestID", "baseRevisionID", "revisionID", "presentationID", "presentationDigest", "resultingVersion"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(operationID: c.decode(UUID.self, forKey: .operationID), requestID: c.decode(UUID.self, forKey: .requestID),
                      baseRevisionID: c.decode(UUID.self, forKey: .baseRevisionID), revisionID: c.decode(UUID.self, forKey: .revisionID),
                      presentationID: c.decode(UUID.self, forKey: .presentationID), presentationDigest: c.decode(String.self, forKey: .presentationDigest),
                      resultingVersion: c.decode(String.self, forKey: .resultingVersion))
    }
}

/// Advisory snapshot only; command authorization and state must be rechecked transactionally.
public enum ReservationManagedQuoteRevisionBlocker: String, Codable, Sendable, CaseIterable {
    case uninitialized, unsupportedCurrentOffer, confirmed, paymentReviewRequired
}
public enum ReservationOperatorRequestState: String, Codable, Sendable {
    case processing, awaitingConsent = "awaiting_consent", confirmed
}

/// Candidate operator read. currentVersion is live request version, not the immutable
/// offer.presentation.capturedRequestVersion. An expired offer remains readable.
/// Contains no customer profile, payment identifiers or operator identity.
public struct ReservationManagedOperatorQuoteDTO: Content {
    public let tenantID, requestID: UUID
    public let currentRevisionID: UUID?
    public let currentVersion: String
    public let requestState: ReservationOperatorRequestState
    public let offer: ReservationManagedPresentationEnvelopeDTO?
    public let revisionBlockers: [ReservationManagedQuoteRevisionBlocker]
    private enum CodingKeys: String, CodingKey {
        case tenantID, requestID, currentRevisionID, currentVersion, requestState, offer, revisionBlockers
    }
    public init(tenantID: UUID, requestID: UUID, currentRevisionID: UUID?, currentVersion: String,
                requestState: ReservationOperatorRequestState, offer: ReservationManagedPresentationEnvelopeDTO?,
                revisionBlockers: [ReservationManagedQuoteRevisionBlocker]) throws {
        try require(decimal(currentVersion) && Set(revisionBlockers.map(\.rawValue)).count == revisionBlockers.count)
        // Match the producer's structural branches, without treating advisory blockers as authority.
        try require((currentRevisionID == nil) == revisionBlockers.contains(.uninitialized))
        try require((currentRevisionID != nil && offer == nil) == revisionBlockers.contains(.unsupportedCurrentOffer))
        try require(currentRevisionID != nil || offer == nil)
        try require(requestState != .confirmed || revisionBlockers.contains(.confirmed))
        // The converse is deliberately not required: an existing booking also blocks revision.
        if let offer {
            guard let captured = Int64(offer.presentation.capturedRequestVersion), let current = Int64(currentVersion) else {
                throw ReservationPresentationContractError.invalidPresentation
            }
            try require(captured <= current)
            try require(offer.presentation.tenantID == tenantID && offer.presentation.requestID == requestID &&
                        offer.presentation.revisionID == currentRevisionID && offer.expectedVersion == currentVersion)
        }
        self.tenantID = tenantID; self.requestID = requestID; self.currentRevisionID = currentRevisionID
        self.currentVersion = currentVersion; self.requestState = requestState; self.offer = offer
        self.revisionBlockers = revisionBlockers
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["tenantID", "requestID", "currentRevisionID", "currentVersion", "requestState", "offer", "revisionBlockers"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(tenantID: c.decode(UUID.self, forKey: .tenantID), requestID: c.decode(UUID.self, forKey: .requestID),
                      currentRevisionID: c.decodeIfPresent(UUID.self, forKey: .currentRevisionID), currentVersion: c.decode(String.self, forKey: .currentVersion),
                      requestState: c.decode(ReservationOperatorRequestState.self, forKey: .requestState),
                      offer: c.decodeIfPresent(ReservationManagedPresentationEnvelopeDTO.self, forKey: .offer),
                      revisionBlockers: c.decode([ReservationManagedQuoteRevisionBlocker].self, forKey: .revisionBlockers))
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(tenantID, forKey: .tenantID); try c.encode(requestID, forKey: .requestID)
        try c.encode(currentRevisionID, forKey: .currentRevisionID); try c.encode(currentVersion, forKey: .currentVersion)
        try c.encode(requestState, forKey: .requestState); try c.encode(offer, forKey: .offer)
        try c.encode(revisionBlockers, forKey: .revisionBlockers)
    }
}

/// Requested dates/times, not an allocated resource or confirmed provider slot.
public enum ReservationClientRequestScheduleDTO: Codable, Equatable, Sendable {
    case stay(checkIn: String, checkOut: String)
    case slot(startsAt: String, endsAt: String)
    private enum CodingKeys: String, CodingKey { case kind, checkIn, checkOut, startsAt, endsAt }
    fileprivate func validate() throws {
        switch self {
        case let .stay(start, end): try require(localDate(start) && localDate(end) && start < end)
        case let .slot(start, end): try require(utcMicroseconds(start) && utcMicroseconds(end) && start < end)
        }
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        switch try c.decode(String.self, forKey: .kind) {
        case "stay":
            try requireKeys(decoder, ["kind", "checkIn", "checkOut"])
            self = .stay(checkIn: try c.decode(String.self, forKey: .checkIn), checkOut: try c.decode(String.self, forKey: .checkOut))
        case "slot":
            try requireKeys(decoder, ["kind", "startsAt", "endsAt"])
            self = .slot(startsAt: try c.decode(String.self, forKey: .startsAt), endsAt: try c.decode(String.self, forKey: .endsAt))
        default: throw ReservationPresentationContractError.invalidPresentation
        }
        try validate()
    }
    public func encode(to encoder: Encoder) throws {
        try validate()
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case let .stay(start, end):
            try c.encode("stay", forKey: .kind); try c.encode(start, forKey: .checkIn); try c.encode(end, forKey: .checkOut)
        case let .slot(start, end):
            try c.encode("slot", forKey: .kind); try c.encode(start, forKey: .startsAt); try c.encode(end, forKey: .endsAt)
        }
    }
}

/// Candidate nonblocking, no-charge intake. quantity means requested rooms for accommodation,
/// requested participants for tours/activities. No inventory, partner, quote or policy is inferred.
public struct ReservationClientRequestIntakeDTO: Content {
    public let operationID: UUID
    public let productKind: ReservationProductKind
    public let destination, timeZone: String
    public let quantity: Int
    public let schedule: ReservationClientRequestScheduleDTO
    private enum CodingKeys: String, CodingKey { case operationID, productKind, destination, timeZone, quantity, schedule }
    public init(operationID: UUID, productKind: ReservationProductKind, destination: String, timeZone: String,
                quantity: Int, schedule: ReservationClientRequestScheduleDTO) throws {
        try require(nonblank(destination, maximum: 2000) && (TimeZone.knownTimeZoneIdentifiers.contains(timeZone) || timeZone == "UTC") &&
                    quantity > 0 && quantity <= Int32.max)
        try schedule.validate()
        switch schedule {
        case .stay: try require(productKind == .accommodation)
        case .slot: try require(productKind == .tour || productKind == .activity)
        }
        self.operationID = operationID; self.productKind = productKind; self.destination = destination
        self.timeZone = timeZone; self.quantity = quantity; self.schedule = schedule
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["operationID", "productKind", "destination", "timeZone", "quantity", "schedule"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(operationID: c.decode(UUID.self, forKey: .operationID), productKind: c.decode(ReservationProductKind.self, forKey: .productKind),
                      destination: c.decode(String.self, forKey: .destination), timeZone: c.decode(String.self, forKey: .timeZone),
                      quantity: c.decode(Int.self, forKey: .quantity), schedule: c.decode(ReservationClientRequestScheduleDTO.self, forKey: .schedule))
    }
}

/// Immutable intake receipt: received for processing, NOT confirmed, priced, paid or allocated.
/// Replay retains resultingVersion "0" even when the current request has subsequently advanced.
public struct ReservationClientRequestIntakeReceiptDTO: Content {
    public let operationID, requestID: UUID
    public let resultingVersion: String
    private enum CodingKeys: String, CodingKey { case operationID, requestID, resultingVersion }
    public init(operationID: UUID, requestID: UUID, resultingVersion: String = "0") throws {
        try require(resultingVersion == "0")
        self.operationID = operationID; self.requestID = requestID; self.resultingVersion = resultingVersion
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["operationID", "requestID", "resultingVersion"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(operationID: c.decode(UUID.self, forKey: .operationID), requestID: c.decode(UUID.self, forKey: .requestID),
                      resultingVersion: c.decode(String.self, forKey: .resultingVersion))
    }
}

/// Candidate014 exact authored terms only. No operation metadata, actor or policy overrides.
public struct ReservationPreparedQuoteTermsDTO: Content {
    public let partnerName: String
    public let externalReference: String?
    public let productKind: ReservationProductKind
    public let title, serviceLocation, description, timeZone: String
    public let units: Int
    public let schedule: ReservationManagedPresentationScheduleDTO
    public let total: ReservationPresentationTotalDTO
    public let inclusions, paymentTerms, cancellationReference, cancellationTerms, expiresAt: String
    private enum CodingKeys: String, CodingKey, CaseIterable {
        case partnerName, externalReference, productKind, title,
             serviceLocation, description, timeZone, units, schedule, total, inclusions,
             paymentTerms, cancellationReference, cancellationTerms, expiresAt
    }
    public init(partnerName: String, externalReference: String? = nil,
                productKind: ReservationProductKind, title: String, serviceLocation: String, description: String,
                timeZone: String, units: Int, schedule: ReservationManagedPresentationScheduleDTO,
                total: ReservationPresentationTotalDTO, inclusions: String, paymentTerms: String,
                cancellationReference: String, cancellationTerms: String, expiresAt: String) throws {
        try require(units > 0 && units <= Int(Int32.max))
        try require(nonblank(partnerName, maximum: 200) &&
                    (externalReference == nil || nonblank(externalReference!, maximum: 200)) &&
                    nonblank(title, maximum: 200) && nonblank(serviceLocation, maximum: 2000) &&
                    nonblank(description, maximum: 8000) && nonblank(inclusions, maximum: 8000) &&
                    nonblank(paymentTerms, maximum: 8000) && nonblank(cancellationReference, maximum: 200) &&
                    nonblank(cancellationTerms, maximum: 16000))
        try require((timeZone == "UTC" || TimeZone.knownTimeZoneIdentifiers.contains(timeZone)) && utcMicroseconds(expiresAt))
        switch schedule {
        case let .stay(label, start, end):
            try require(productKind == .accommodation && nonblank(label, maximum: 200) && localDate(start) && localDate(end) && start < end)
        case let .slot(start, end):
            try require((productKind == .tour || productKind == .activity) && utcMicroseconds(start) && utcMicroseconds(end) && start < end)
        }
        self.partnerName = partnerName; self.externalReference = externalReference
        self.productKind = productKind; self.title = title; self.serviceLocation = serviceLocation
        self.description = description; self.timeZone = timeZone; self.units = units
        self.schedule = schedule; self.total = total; self.inclusions = inclusions
        self.paymentTerms = paymentTerms; self.cancellationReference = cancellationReference
        self.cancellationTerms = cancellationTerms; self.expiresAt = expiresAt
    }
    public init(from decoder: Decoder) throws {
        let all = try decoder.container(keyedBy: PresentationKey.self)
        let actual = Set(all.allKeys.map(\.stringValue))
        let required = Set(CodingKeys.allCases.map(\.rawValue)).subtracting(["externalReference"])
        try require(actual == required || actual == required.union(["externalReference"]))
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(partnerName: c.decode(String.self, forKey: .partnerName), externalReference: c.decodeIfPresent(String.self, forKey: .externalReference),
                      productKind: c.decode(ReservationProductKind.self, forKey: .productKind), title: c.decode(String.self, forKey: .title),
                      serviceLocation: c.decode(String.self, forKey: .serviceLocation), description: c.decode(String.self, forKey: .description),
                      timeZone: c.decode(String.self, forKey: .timeZone), units: c.decode(Int.self, forKey: .units),
                      schedule: c.decode(ReservationManagedPresentationScheduleDTO.self, forKey: .schedule), total: c.decode(ReservationPresentationTotalDTO.self, forKey: .total),
                      inclusions: c.decode(String.self, forKey: .inclusions), paymentTerms: c.decode(String.self, forKey: .paymentTerms),
                      cancellationReference: c.decode(String.self, forKey: .cancellationReference), cancellationTerms: c.decode(String.self, forKey: .cancellationTerms),
                      expiresAt: c.decode(String.self, forKey: .expiresAt))
    }
}

/// Stable caller allocation retry key; the distinct operation handle is generated by the server.
/// Tenant/request/base revision are scoped selectors outside this body, not authorization.
public struct ReservationPreparedQuoteAllocationRequestDTO: Content {
    public let allocationID: UUID
    public let expectedVersion: String
    private enum CodingKeys: String, CodingKey { case allocationID, expectedVersion }
    public init(allocationID: UUID, expectedVersion: String) throws {
        try require(decimal(expectedVersion, maximumAllowed: false))
        self.allocationID = allocationID; self.expectedVersion = expectedVersion
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["allocationID", "expectedVersion"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(allocationID: c.decode(UUID.self, forKey: .allocationID), expectedVersion: c.decode(String.self, forKey: .expectedVersion))
    }
}

public enum ReservationPreparedQuoteState: String, Codable, Sendable { case allocated, prepared, completed, cancelled }

/// Minimal candidate014 durable snapshot. No quote text, customer data, actor or credentials.
/// State is observed server state, not a guarantee about a later concurrent command.
public struct ReservationPreparedQuoteOperationDTO: Content {
    public let operationID, allocationID, requestID, baseRevisionID: UUID
    public let expectedVersion: String
    public let state: ReservationPreparedQuoteState
    public let payloadDigest: String?
    public let receipt: ReservationManagedQuoteRevisionReceiptDTO?
    private enum CodingKeys: String, CodingKey {
        case operationID, allocationID, requestID, baseRevisionID, expectedVersion, state, payloadDigest, receipt
    }
    public init(operationID: UUID, allocationID: UUID, requestID: UUID, baseRevisionID: UUID, expectedVersion: String,
                state: ReservationPreparedQuoteState, payloadDigest: String?, receipt: ReservationManagedQuoteRevisionReceiptDTO?) throws {
        try require(decimal(expectedVersion, maximumAllowed: false))
        if let payloadDigest { try require(validDigest(payloadDigest)) }
        switch state {
        case .allocated: try require(payloadDigest == nil && receipt == nil)
        case .prepared: try require(payloadDigest != nil && receipt == nil)
        case .completed: try require(payloadDigest != nil && receipt != nil)
        case .cancelled: try require(receipt == nil) // A prepared operation retains its frozen digest after cancellation.
        }
        if let receipt {
            try require(receipt.operationID == operationID && receipt.requestID == requestID && receipt.baseRevisionID == baseRevisionID)
            guard let version = Int64(expectedVersion) else { throw ReservationPresentationContractError.invalidPresentation }
            try require(receipt.resultingVersion == String(version + 1))
        }
        self.operationID = operationID; self.allocationID = allocationID; self.requestID = requestID; self.baseRevisionID = baseRevisionID
        self.expectedVersion = expectedVersion; self.state = state; self.payloadDigest = payloadDigest; self.receipt = receipt
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["operationID", "allocationID", "requestID", "baseRevisionID", "expectedVersion", "state", "payloadDigest", "receipt"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(operationID: c.decode(UUID.self, forKey: .operationID), allocationID: c.decode(UUID.self, forKey: .allocationID),
                      requestID: c.decode(UUID.self, forKey: .requestID), baseRevisionID: c.decode(UUID.self, forKey: .baseRevisionID),
                      expectedVersion: c.decode(String.self, forKey: .expectedVersion), state: c.decode(ReservationPreparedQuoteState.self, forKey: .state),
                      payloadDigest: c.decodeIfPresent(String.self, forKey: .payloadDigest), receipt: c.decodeIfPresent(ReservationManagedQuoteRevisionReceiptDTO.self, forKey: .receipt))
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(operationID, forKey: .operationID); try c.encode(allocationID, forKey: .allocationID)
        try c.encode(requestID, forKey: .requestID); try c.encode(baseRevisionID, forKey: .baseRevisionID)
        try c.encode(expectedVersion, forKey: .expectedVersion); try c.encode(state, forKey: .state)
        try c.encode(payloadDigest, forKey: .payloadDigest); try c.encode(receipt, forKey: .receipt)
    }
}

/// Own latest operation, preferring open. Null is not proof of no historical or other-actor work,
/// nor proof of rollback after an uncertain command. Missing operation key is malformed, not null.
public struct ReservationPreparedQuoteDiscoveryDTO: Content {
    public let operation: ReservationPreparedQuoteOperationDTO?
    private enum CodingKeys: String, CodingKey { case operation }
    public init(operation: ReservationPreparedQuoteOperationDTO?) { self.operation = operation }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["operation"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        operation = try c.decodeIfPresent(ReservationPreparedQuoteOperationDTO.self, forKey: .operation)
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(operation, forKey: .operation)
    }
}

/// Candidate015 initial quote for an existing no-policy intake. No caller policy or base revision.
public struct ReservationInitialManagedQuoteRequestDTO: Content {
    public let operationID: UUID
    public let expectedVersion: String
    public let partnerName: String
    public let externalReference: String?
    public let productKind: ReservationProductKind
    public let title, serviceLocation, description, timeZone: String
    public let units: Int
    public let schedule: ReservationManagedPresentationScheduleDTO
    public let total: ReservationPresentationTotalDTO
    public let inclusions, paymentTerms, cancellationReference, cancellationTerms, expiresAt: String
    private enum CodingKeys: String, CodingKey, CaseIterable {
        case operationID, expectedVersion, partnerName, externalReference, productKind, title,
             serviceLocation, description, timeZone, units, schedule, total, inclusions,
             paymentTerms, cancellationReference, cancellationTerms, expiresAt
    }
    public init(operationID: UUID, expectedVersion: String, partnerName: String, externalReference: String? = nil,
                productKind: ReservationProductKind, title: String, serviceLocation: String, description: String,
                timeZone: String, units: Int, schedule: ReservationManagedPresentationScheduleDTO,
                total: ReservationPresentationTotalDTO, inclusions: String, paymentTerms: String,
                cancellationReference: String, cancellationTerms: String, expiresAt: String) throws {
        try require(decimal(expectedVersion, maximumAllowed: false) && units > 0 && units <= Int(Int32.max))
        try require(nonblank(partnerName, maximum: 200) &&
                    (externalReference == nil || nonblank(externalReference!, maximum: 200)) &&
                    nonblank(title, maximum: 200) && nonblank(serviceLocation, maximum: 2000) &&
                    nonblank(description, maximum: 8000) && nonblank(inclusions, maximum: 8000) &&
                    nonblank(paymentTerms, maximum: 8000) && nonblank(cancellationReference, maximum: 200) &&
                    nonblank(cancellationTerms, maximum: 16000))
        try require((timeZone == "UTC" || TimeZone.knownTimeZoneIdentifiers.contains(timeZone)) && utcMicroseconds(expiresAt))
        switch schedule {
        case let .stay(label, start, end):
            try require(productKind == .accommodation && nonblank(label, maximum: 200) && localDate(start) && localDate(end) && start < end)
        case let .slot(start, end):
            try require((productKind == .tour || productKind == .activity) && utcMicroseconds(start) && utcMicroseconds(end) && start < end)
        }
        self.operationID = operationID; self.expectedVersion = expectedVersion
        self.partnerName = partnerName; self.externalReference = externalReference
        self.productKind = productKind; self.title = title; self.serviceLocation = serviceLocation
        self.description = description; self.timeZone = timeZone; self.units = units
        self.schedule = schedule; self.total = total; self.inclusions = inclusions
        self.paymentTerms = paymentTerms; self.cancellationReference = cancellationReference
        self.cancellationTerms = cancellationTerms; self.expiresAt = expiresAt
    }
    public init(from decoder: Decoder) throws {
        let all = try decoder.container(keyedBy: PresentationKey.self)
        let actual = Set(all.allKeys.map(\.stringValue))
        let required = Set(CodingKeys.allCases.map(\.rawValue)).subtracting(["externalReference"])
        try require(actual == required || actual == required.union(["externalReference"]))
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(operationID: c.decode(UUID.self, forKey: .operationID), expectedVersion: c.decode(String.self, forKey: .expectedVersion),
                      partnerName: c.decode(String.self, forKey: .partnerName), externalReference: c.decodeIfPresent(String.self, forKey: .externalReference),
                      productKind: c.decode(ReservationProductKind.self, forKey: .productKind), title: c.decode(String.self, forKey: .title),
                      serviceLocation: c.decode(String.self, forKey: .serviceLocation), description: c.decode(String.self, forKey: .description),
                      timeZone: c.decode(String.self, forKey: .timeZone), units: c.decode(Int.self, forKey: .units),
                      schedule: c.decode(ReservationManagedPresentationScheduleDTO.self, forKey: .schedule), total: c.decode(ReservationPresentationTotalDTO.self, forKey: .total),
                      inclusions: c.decode(String.self, forKey: .inclusions), paymentTerms: c.decode(String.self, forKey: .paymentTerms),
                      cancellationReference: c.decode(String.self, forKey: .cancellationReference), cancellationTerms: c.decode(String.self, forKey: .cancellationTerms),
                      expiresAt: c.decode(String.self, forKey: .expiresAt))
    }
}

/// Initial offer created only: no supplier approval, consent, payment or booking is implied.
public struct ReservationInitialManagedQuoteReceiptDTO: Content {
    public let operationID, requestID, revisionID, presentationID: UUID
    public let presentationDigest, resultingVersion: String
    private enum CodingKeys: String, CodingKey { case operationID, requestID, revisionID, presentationID, presentationDigest, resultingVersion }
    public init(operationID: UUID, requestID: UUID, revisionID: UUID, presentationID: UUID,
                presentationDigest: String, resultingVersion: String) throws {
        try require(validDigest(presentationDigest) && decimal(resultingVersion) && resultingVersion != "0")
        self.operationID = operationID; self.requestID = requestID; self.revisionID = revisionID; self.presentationID = presentationID
        self.presentationDigest = presentationDigest; self.resultingVersion = resultingVersion
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["operationID", "requestID", "revisionID", "presentationID", "presentationDigest", "resultingVersion"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(operationID: c.decode(UUID.self, forKey: .operationID), requestID: c.decode(UUID.self, forKey: .requestID),
                      revisionID: c.decode(UUID.self, forKey: .revisionID), presentationID: c.decode(UUID.self, forKey: .presentationID),
                      presentationDigest: c.decode(String.self, forKey: .presentationDigest), resultingVersion: c.decode(String.self, forKey: .resultingVersion))
    }
}

public enum ReservationPreparedQuoteOperationKind: String, Codable, Sendable { case initial, revision }

/// Receipt interpretation is selected by the containing operationKind, never by guessing keys.
public enum ReservationPreparedQuoteReceiptV2: Sendable {
    case initial(ReservationInitialManagedQuoteReceiptDTO)
    case revision(ReservationManagedQuoteRevisionReceiptDTO)
}

/// Candidate016 additive snapshot. Legacy candidate014 DTO remains revision-only and unchanged.
public struct ReservationPreparedQuoteOperationV2DTO: Content {
    public let operationID, allocationID, requestID: UUID
    public let operationKind: ReservationPreparedQuoteOperationKind
    public let baseRevisionID: UUID?
    public let expectedVersion: String
    public let state: ReservationPreparedQuoteState
    public let payloadDigest: String?
    public let receipt: ReservationPreparedQuoteReceiptV2?
    private enum CodingKeys: String, CodingKey {
        case operationID, allocationID, requestID, operationKind, baseRevisionID, expectedVersion, state, payloadDigest, receipt
    }
    public init(operationID: UUID, allocationID: UUID, requestID: UUID, operationKind: ReservationPreparedQuoteOperationKind,
                baseRevisionID: UUID?, expectedVersion: String, state: ReservationPreparedQuoteState,
                payloadDigest: String?, receipt: ReservationPreparedQuoteReceiptV2?) throws {
        try require(decimal(expectedVersion, maximumAllowed: false))
        try require((operationKind == .initial) == (baseRevisionID == nil))
        if let payloadDigest { try require(validDigest(payloadDigest)) }
        switch state {
        case .allocated: try require(payloadDigest == nil && receipt == nil)
        case .prepared: try require(payloadDigest != nil && receipt == nil)
        case .completed: try require(payloadDigest != nil && receipt != nil)
        case .cancelled: try require(receipt == nil)
        }
        if let receipt {
            guard let version = Int64(expectedVersion) else { throw ReservationPresentationContractError.invalidPresentation }
            switch receipt {
            case .initial(let value):
                try require(operationKind == .initial && value.operationID == operationID && value.requestID == requestID && value.resultingVersion == String(version + 1))
            case .revision(let value):
                try require(operationKind == .revision && value.operationID == operationID && value.requestID == requestID &&
                            value.baseRevisionID == baseRevisionID && value.resultingVersion == String(version + 1))
            }
        }
        self.operationID = operationID; self.allocationID = allocationID; self.requestID = requestID
        self.operationKind = operationKind; self.baseRevisionID = baseRevisionID; self.expectedVersion = expectedVersion
        self.state = state; self.payloadDigest = payloadDigest; self.receipt = receipt
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["operationID", "allocationID", "requestID", "operationKind", "baseRevisionID", "expectedVersion", "state", "payloadDigest", "receipt"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let kind = try c.decode(ReservationPreparedQuoteOperationKind.self, forKey: .operationKind)
        let receipt: ReservationPreparedQuoteReceiptV2?
        if try c.decodeNil(forKey: .receipt) { receipt = nil }
        else {
            switch kind {
            case .initial: receipt = .initial(try c.decode(ReservationInitialManagedQuoteReceiptDTO.self, forKey: .receipt))
            case .revision: receipt = .revision(try c.decode(ReservationManagedQuoteRevisionReceiptDTO.self, forKey: .receipt))
            }
        }
        try self.init(operationID: c.decode(UUID.self, forKey: .operationID), allocationID: c.decode(UUID.self, forKey: .allocationID),
                      requestID: c.decode(UUID.self, forKey: .requestID), operationKind: kind,
                      baseRevisionID: c.decodeIfPresent(UUID.self, forKey: .baseRevisionID), expectedVersion: c.decode(String.self, forKey: .expectedVersion),
                      state: c.decode(ReservationPreparedQuoteState.self, forKey: .state), payloadDigest: c.decodeIfPresent(String.self, forKey: .payloadDigest), receipt: receipt)
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(operationID, forKey: .operationID); try c.encode(allocationID, forKey: .allocationID)
        try c.encode(requestID, forKey: .requestID); try c.encode(operationKind, forKey: .operationKind)
        try c.encode(baseRevisionID, forKey: .baseRevisionID); try c.encode(expectedVersion, forKey: .expectedVersion)
        try c.encode(state, forKey: .state); try c.encode(payloadDigest, forKey: .payloadDigest)
        switch receipt {
        case .initial(let value): try c.encode(value, forKey: .receipt)
        case .revision(let value): try c.encode(value, forKey: .receipt)
        case nil: try c.encodeNil(forKey: .receipt)
        }
    }
}

/// Own latest/open operation only. Explicit null never proves rollback or absence of others' work.
public struct ReservationPreparedQuoteDiscoveryV2DTO: Content {
    public let operation: ReservationPreparedQuoteOperationV2DTO?
    private enum CodingKeys: String, CodingKey { case operation }
    public init(operation: ReservationPreparedQuoteOperationV2DTO?) { self.operation = operation }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["operation"])
        operation = try decoder.container(keyedBy: CodingKeys.self).decodeIfPresent(ReservationPreparedQuoteOperationV2DTO.self, forKey: .operation)
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(operation, forKey: .operation)
    }
}

/// Stored business intent only. Destination is user-authored text and must not be logged.
public struct ReservationRequestedIntentDTO: Content {
    public let productKind: ReservationProductKind
    public let destination, timeZone: String
    public let quantity: Int
    public let schedule: ReservationClientRequestScheduleDTO
    private enum CodingKeys: String, CodingKey { case productKind, destination, timeZone, quantity, schedule }
    public init(productKind: ReservationProductKind, destination: String, timeZone: String,
                quantity: Int, schedule: ReservationClientRequestScheduleDTO) throws {
        try require(nonblank(destination, maximum: 2000) && (TimeZone.knownTimeZoneIdentifiers.contains(timeZone) || timeZone == "UTC") &&
                    quantity > 0 && quantity <= Int32.max)
        try schedule.validate()
        switch schedule {
        case .stay: try require(productKind == .accommodation)
        case .slot: try require(productKind == .tour || productKind == .activity)
        }
        self.productKind = productKind; self.destination = destination
        self.timeZone = timeZone; self.quantity = quantity; self.schedule = schedule
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["productKind", "destination", "timeZone", "quantity", "schedule"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(productKind: c.decode(ReservationProductKind.self, forKey: .productKind),
                      destination: c.decode(String.self, forKey: .destination), timeZone: c.decode(String.self, forKey: .timeZone),
                      quantity: c.decode(Int.self, forKey: .quantity), schedule: c.decode(ReservationClientRequestScheduleDTO.self, forKey: .schedule))
    }
}


public enum ReservationInitialQuoteBlocker: String, Codable, Sendable { case operationRecoveryRequired }

/// Candidate initial-only operator context, not an offer or permission to execute a command.
public struct ReservationInitialIntakeOperatorDTO: Content {
    public let schemaVersion: Int
    public let contextKind: String
    public let tenantID, requestID: UUID
    public let currentVersion: String
    public let requestState: String
    public let requestedIntent: ReservationRequestedIntentDTO
    public let initialQuoteBlockers: [ReservationInitialQuoteBlocker]
    private enum CodingKeys: String, CodingKey {
        case schemaVersion, contextKind, tenantID, requestID, currentVersion, requestState, requestedIntent, initialQuoteBlockers
    }
    public init(tenantID: UUID, requestID: UUID, currentVersion: String, requestedIntent: ReservationRequestedIntentDTO,
                initialQuoteBlockers: [ReservationInitialQuoteBlocker]) throws {
        try require(decimal(currentVersion, maximumAllowed: false) && Set(initialQuoteBlockers.map(\.rawValue)).count == initialQuoteBlockers.count)
        schemaVersion = 1; contextKind = "uninitializedManagedIntake"; requestState = "processing"
        self.tenantID = tenantID; self.requestID = requestID; self.currentVersion = currentVersion
        self.requestedIntent = requestedIntent; self.initialQuoteBlockers = initialQuoteBlockers
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["schemaVersion", "contextKind", "tenantID", "requestID", "currentVersion", "requestState", "requestedIntent", "initialQuoteBlockers"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try require(c.decode(Int.self, forKey: .schemaVersion) == 1 && c.decode(String.self, forKey: .contextKind) == "uninitializedManagedIntake" &&
                    c.decode(String.self, forKey: .requestState) == "processing")
        try self.init(tenantID: c.decode(UUID.self, forKey: .tenantID), requestID: c.decode(UUID.self, forKey: .requestID),
                      currentVersion: c.decode(String.self, forKey: .currentVersion), requestedIntent: c.decode(ReservationRequestedIntentDTO.self, forKey: .requestedIntent),
                      initialQuoteBlockers: c.decode([ReservationInitialQuoteBlocker].self, forKey: .initialQuoteBlockers))
    }
}

/// Staff attestation command only; identity and event time are server-derived.
public struct ReservationPartnerApprovalRequestDTO: Content {
    public let operationID, presentationID: UUID
    public let expectedVersion, presentationDigest: String
    private enum CodingKeys: String, CodingKey { case operationID, expectedVersion, presentationID, presentationDigest }
    public init(operationID: UUID, expectedVersion: String, presentationID: UUID, presentationDigest: String) throws {
        try require(decimal(expectedVersion, maximumAllowed: false) && validDigest(presentationDigest))
        self.operationID = operationID; self.expectedVersion = expectedVersion
        self.presentationID = presentationID; self.presentationDigest = presentationDigest
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["operationID", "expectedVersion", "presentationID", "presentationDigest"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(operationID: c.decode(UUID.self, forKey: .operationID), expectedVersion: c.decode(String.self, forKey: .expectedVersion),
                      presentationID: c.decode(UUID.self, forKey: .presentationID), presentationDigest: c.decode(String.self, forKey: .presentationDigest))
    }
}

/// Revokes the named historical approval, not an arbitrary effective-status toggle.
public struct ReservationPartnerApprovalRevocationRequestDTO: Content {
    public let operationID, presentationID, approvalOperationID: UUID
    public let expectedVersion, presentationDigest: String
    private enum CodingKeys: String, CodingKey { case operationID, expectedVersion, presentationID, presentationDigest, approvalOperationID }
    public init(operationID: UUID, expectedVersion: String, presentationID: UUID, presentationDigest: String, approvalOperationID: UUID) throws {
        try require(operationID != approvalOperationID && decimal(expectedVersion, maximumAllowed: false) && validDigest(presentationDigest))
        self.approvalOperationID = approvalOperationID; self.operationID = operationID; self.expectedVersion = expectedVersion
        self.presentationID = presentationID; self.presentationDigest = presentationDigest
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["operationID", "expectedVersion", "presentationID", "presentationDigest", "approvalOperationID"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(operationID: c.decode(UUID.self, forKey: .operationID), expectedVersion: c.decode(String.self, forKey: .expectedVersion),
                      presentationID: c.decode(UUID.self, forKey: .presentationID), presentationDigest: c.decode(String.self, forKey: .presentationDigest), approvalOperationID: c.decode(UUID.self, forKey: .approvalOperationID))
    }
}

public enum ReservationPartnerApprovalEventKind: String, Codable, Sendable { case approved, revoked }

/// Historical event receipt, never current effective approval or provider verification.
/// A replay may describe an approval that has subsequently been revoked or superseded.
public struct ReservationPartnerApprovalEventReceiptDTO: Content {
    public let operationID: UUID
    public let eventKind: ReservationPartnerApprovalEventKind
    public let resultingVersion: String
    public let provenance: ReservationManagedConfirmationProvenance
    private enum CodingKeys: String, CodingKey { case operationID, eventKind, resultingVersion, provenance }
    public init(operationID: UUID, eventKind: ReservationPartnerApprovalEventKind, resultingVersion: String) throws {
        try require(decimal(resultingVersion) && resultingVersion != "0")
        self.operationID = operationID; self.eventKind = eventKind; self.resultingVersion = resultingVersion
        provenance = .staffAttestedNotProviderVerified
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["operationID", "eventKind", "resultingVersion", "provenance"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        _ = try c.decode(ReservationManagedConfirmationProvenance.self, forKey: .provenance)
        try self.init(operationID: c.decode(UUID.self, forKey: .operationID), eventKind: c.decode(ReservationPartnerApprovalEventKind.self, forKey: .eventKind),
                      resultingVersion: c.decode(String.self, forKey: .resultingVersion))
    }
}

/// Synthetic preparation only. All payment/account/approval/consent evidence is server-derived.
public struct ReservationManagedPaymentPreparationRequestDTO: Content {
    public let operationID, presentationID: UUID
    public let expectedVersion, presentationDigest: String
    private enum CodingKeys: String, CodingKey { case operationID, expectedVersion, presentationID, presentationDigest }
    public init(operationID: UUID, expectedVersion: String, presentationID: UUID, presentationDigest: String) throws {
        try require(decimal(expectedVersion, maximumAllowed: false) && validDigest(presentationDigest))
        self.operationID = operationID; self.expectedVersion = expectedVersion
        self.presentationID = presentationID; self.presentationDigest = presentationDigest
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["operationID", "expectedVersion", "presentationID", "presentationDigest"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(operationID: c.decode(UUID.self, forKey: .operationID), expectedVersion: c.decode(String.self, forKey: .expectedVersion),
                      presentationID: c.decode(UUID.self, forKey: .presentationID), presentationDigest: c.decode(String.self, forKey: .presentationDigest))
    }
}

public enum ReservationManagedPaymentPreparationKind: String, Codable, Sendable { case syntheticNoDispatch = "synthetic_no_dispatch" }

/// Durable synthetic preparation receipt, NOT checkout, dispatch, payment or booking.
/// operationID is the stored preparation attempt identity; there is no separate session or URL.
public struct ReservationManagedPaymentPreparationReceiptDTO: Content {
    public let operationID, requestID, revisionID: UUID
    public let preparationKind: ReservationManagedPaymentPreparationKind
    private enum CodingKeys: String, CodingKey { case operationID, requestID, revisionID, preparationKind }
    public init(operationID: UUID, requestID: UUID, revisionID: UUID) {
        self.operationID = operationID; self.requestID = requestID; self.revisionID = revisionID
        preparationKind = .syntheticNoDispatch
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["operationID", "requestID", "revisionID", "preparationKind"])
        let c = try decoder.container(keyedBy: CodingKeys.self)
        _ = try c.decode(ReservationManagedPaymentPreparationKind.self, forKey: .preparationKind)
        try self.init(operationID: c.decode(UUID.self, forKey: .operationID), requestID: c.decode(UUID.self, forKey: .requestID), revisionID: c.decode(UUID.self, forKey: .revisionID))
    }
}

/// A current managed-intake status, never a booking, price, or payment receipt.
public struct ReservationCustomerRequestStatusDTO: Content {
    public enum Status: String, Codable, Sendable {
        case received, quoteAvailable, quoteAccepted, quoteExpired
    }
    public let schemaVersion: Int
    public let tenantID, requestID: UUID
    public let status: Status
    private enum CodingKeys: String, CodingKey { case schemaVersion, tenantID, requestID, status }

    public init(tenantID: UUID, requestID: UUID, status: Status) {
        schemaVersion = 1; self.tenantID = tenantID; self.requestID = requestID; self.status = status
    }
    public init(from decoder: Decoder) throws {
        try requireKeys(decoder, ["schemaVersion", "tenantID", "requestID", "status"])
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try require(values.decode(Int.self, forKey: .schemaVersion) == 1)
        self.init(tenantID: try values.decode(UUID.self, forKey: .tenantID),
                  requestID: try values.decode(UUID.self, forKey: .requestID),
                  status: try values.decode(Status.self, forKey: .status))
    }
}
