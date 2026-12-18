import Foundation
import Vapor

/// First-release catalog categories. These are not interchangeable inventory strategies.
public enum ReservationProductKind: String, Codable, Sendable, CaseIterable {
    case accommodation
    case tour
    case activity
}

/// Timing for supplier-reviewed requests only. This is not a claim that funds settled,
/// or that a payment provider supports authorization/capture separation.
public enum SupplierReviewPaymentTiming: String, Codable, Sendable, CaseIterable {
    case atRequest
    case afterApproval
}

/// Listing policy, to be snapshotted on a request. A tagged union prevents invalid
/// combinations such as instant confirmation with payment after supplier approval.
/// Pending-review allocation, deadlines and instant-mode payment rules are not defined here.
public enum ReservationBookingPolicy: Content, Equatable {
    case instant
    case supplierReview(paymentTiming: SupplierReviewPaymentTiming)

    private enum CodingKeys: String, CodingKey { case mode, paymentTiming }
    private enum Mode: String, Codable { case instant, supplierReview }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(Mode.self, forKey: .mode) {
        case .instant:
            guard !container.contains(.paymentTiming) else {
                throw DecodingError.dataCorruptedError(forKey: .paymentTiming, in: container,
                    debugDescription: "paymentTiming is only valid for supplierReview")
            }
            self = .instant
        case .supplierReview:
            self = .supplierReview(paymentTiming: try container.decode(SupplierReviewPaymentTiming.self, forKey: .paymentTiming))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .instant:
            try container.encode(Mode.instant, forKey: .mode)
        case .supplierReview(let timing):
            try container.encode(Mode.supplierReview, forKey: .mode)
            try container.encode(timing, forKey: .paymentTiming)
        }
    }
}

/// Exact monetary wire value, not a client-authoritative quote.
/// Services must validate supported ISO currency, exponent, amount bounds and sign for
/// the operation. No default currency, two-decimal assumption or rounding policy is implied.
public struct ReservationMoneyDTO: Content, Equatable {
    public let amountMinor: Int64
    public let currency: String
    public let exponent: Int

    public init(amountMinor: Int64, currency: String, exponent: Int) {
        self.amountMinor = amountMinor
        self.currency = currency
        self.exponent = exponent
    }
}

/// A property's half-open [checkIn, checkOut) local-date interval.
/// Strings are YYYY-MM-DD, never UTC instants. Service validation must reject invalid
/// dates, non-increasing ranges and invalid IANA zones; DTO decoding is not validation.
public struct AccommodationStayDTO: Content, Equatable {
    public let checkIn: String
    public let checkOut: String
    public let timeZone: String

    public init(checkIn: String, checkOut: String, timeZone: String) {
        self.checkIn = checkIn
        self.checkOut = checkOut
        self.timeZone = timeZone
    }
}

/// Authoritative departure slot returned by the service, not a promise of availability.
/// Configure JSONEncoder/Decoder ISO8601 strategies consistently with other GoFlora APIs.
/// Service validation enforces endsAt > startsAt and a valid IANA time zone.
public struct ExperienceSlotDTO: Content, Equatable {
    public let id: UUID
    public let startsAt: Date
    public let endsAt: Date
    public let timeZone: String

    public init(id: UUID, startsAt: Date, endsAt: Date, timeZone: String) {
        self.id = id
        self.startsAt = startsAt
        self.endsAt = endsAt
        self.timeZone = timeZone
    }
}
