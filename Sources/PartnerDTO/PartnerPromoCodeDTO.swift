import Foundation
import Vapor

// MARK: - Partner Promo Code DTOs

/// Create a new promo code scoped to a partner's pool.
public struct PartnerCreatePromoCodeRequest: Content {
    public let code: String
    public let name: String
    public let description: String?
    public let tier: String
    public let maxUsages: Int
    public let maxUsagesPerUser: Int?
    public let validUntil: Date?

    public init(
        code: String,
        name: String,
        description: String? = nil,
        tier: String,
        maxUsages: Int,
        maxUsagesPerUser: Int? = nil,
        validUntil: Date? = nil
    ) {
        self.code = code
        self.name = name
        self.description = description
        self.tier = tier
        self.maxUsages = maxUsages
        self.maxUsagesPerUser = maxUsagesPerUser
        self.validUntil = validUntil
    }
}

/// Partial update for a partner promo code (activation and expiry only).
public struct PartnerUpdatePromoCodeRequest: Content {
    public let isActive: Bool?
    public let validUntil: Date?

    public init(isActive: Bool? = nil, validUntil: Date? = nil) {
        self.isActive = isActive
        self.validUntil = validUntil
    }
}

// MARK: - Partner Bid DTOs

/// Summary of one driver's bid on a partner-owned trip.
public struct PartnerBidSummary: Content {
    public let pivotId: UUID?
    public let driverId: UUID
    public let driverName: String
    public let bidAmount: Double?
    public let isApproved: Bool
    public let createdAt: Date?
    /// Where the partner must go to pay for this trip before it is dispatched.
    /// Nil when nothing is owed or the trip is already paid for.
    public let paymentUrl: String?

    public init(
        pivotId: UUID? = nil,
        driverId: UUID,
        driverName: String,
        bidAmount: Double? = nil,
        isApproved: Bool,
        createdAt: Date? = nil,
        paymentUrl: String? = nil
    ) {
        self.pivotId = pivotId
        self.driverId = driverId
        self.driverName = driverName
        self.bidAmount = bidAmount
        self.isApproved = isApproved
        self.createdAt = createdAt
        self.paymentUrl = paymentUrl
    }
}
