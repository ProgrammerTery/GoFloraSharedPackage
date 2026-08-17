import Foundation
import Vapor

// MARK: - Partner Invoice Status

/// Lifecycle status of a partner billing record or invoice
public enum PartnerInvoiceStatus: String, Content {
    case draft
    case issued
    case settled
    case void
}

// MARK: - Partner Billing DTOs

/// A single accrued billing line for a partner-funded trip (money in cents)
public struct PartnerBillingRecordDTO: Content {
    public let id: UUID?
    public let partnerId: UUID
    public let tripId: UUID
    public let amountCents: Int
    public let platformFeeCents: Int
    public let currency: String
    public let status: PartnerInvoiceStatus
    public let accruedAt: Date?

    public init(
        id: UUID? = nil,
        partnerId: UUID,
        tripId: UUID,
        amountCents: Int,
        platformFeeCents: Int = 0,
        currency: String = "usd",
        status: PartnerInvoiceStatus = .draft,
        accruedAt: Date? = nil
    ) {
        self.id = id
        self.partnerId = partnerId
        self.tripId = tripId
        self.amountCents = amountCents
        self.platformFeeCents = platformFeeCents
        self.currency = currency
        self.status = status
        self.accruedAt = accruedAt
    }
}

/// An invoice covering a billing period for a partner (money in cents)
public struct PartnerInvoiceDTO: Content {
    public let id: UUID?
    public let partnerId: UUID
    public let periodStart: Date
    public let periodEnd: Date
    public let totalCents: Int
    public let currency: String
    public let status: PartnerInvoiceStatus
    public let lineItemCount: Int
    public let issuedAt: Date?
    public let checkoutUrl: String?
    public let checkoutSessionId: String?
    public let checkoutExpiresAt: Date?

    public init(
        id: UUID? = nil,
        partnerId: UUID,
        periodStart: Date,
        periodEnd: Date,
        totalCents: Int,
        currency: String = "usd",
        status: PartnerInvoiceStatus = .draft,
        lineItemCount: Int = 0,
        issuedAt: Date? = nil,
        checkoutUrl: String? = nil,
        checkoutSessionId: String? = nil,
        checkoutExpiresAt: Date? = nil
    ) {
        self.id = id
        self.partnerId = partnerId
        self.periodStart = periodStart
        self.periodEnd = periodEnd
        self.totalCents = totalCents
        self.currency = currency
        self.status = status
        self.lineItemCount = lineItemCount
        self.issuedAt = issuedAt
        self.checkoutUrl = checkoutUrl
        self.checkoutSessionId = checkoutSessionId
        self.checkoutExpiresAt = checkoutExpiresAt
    }
}

/// A single line item within a partner invoice (money in cents)
public struct PartnerInvoiceLineItemDTO: Content {
    public let tripId: UUID
    public let riderName: String?
    public let amountCents: Int
    public let occurredAt: Date?

    public init(
        tripId: UUID,
        riderName: String? = nil,
        amountCents: Int,
        occurredAt: Date? = nil
    ) {
        self.tripId = tripId
        self.riderName = riderName
        self.amountCents = amountCents
        self.occurredAt = occurredAt
    }
}

/// Partner invoice list response
public struct PartnerInvoiceListResponse: Content {
    public let items: [PartnerInvoiceDTO]
    public let total: Int
    public let page: Int
    public let perPage: Int

    public init(items: [PartnerInvoiceDTO], total: Int, page: Int, perPage: Int) {
        self.items = items
        self.total = total
        self.page = page
        self.perPage = perPage
    }
}
