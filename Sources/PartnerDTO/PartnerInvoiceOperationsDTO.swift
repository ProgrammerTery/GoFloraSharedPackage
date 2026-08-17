import Foundation
import Vapor

// MARK: - Partner Invoice Operations DTOs

/// Request body for generating a new invoice over a date window.
public struct GenerateInvoiceRequest: Content {
    public let periodStart: Date
    public let periodEnd: Date
    public let currency: String?

    public init(periodStart: Date, periodEnd: Date, currency: String? = nil) {
        self.periodStart = periodStart
        self.periodEnd = periodEnd
        self.currency = currency
    }
}

/// Body for initiating a Payonify checkout session for an invoice.
public struct InvoiceCheckoutRequest: Content {
    public let successUrl: String
    public let cancelUrl: String
    public let customerEmail: String?

    public init(successUrl: String, cancelUrl: String, customerEmail: String? = nil) {
        self.successUrl = successUrl
        self.cancelUrl = cancelUrl
        self.customerEmail = customerEmail
    }
}

/// Returned when a checkout session is created — the partner is redirected to `checkoutUrl`.
public struct InvoiceCheckoutResponse: Content {
    public let checkoutUrl: String
    public let checkoutSessionId: String
    public let expiresAt: Date?

    public init(checkoutUrl: String, checkoutSessionId: String, expiresAt: Date? = nil) {
        self.checkoutUrl = checkoutUrl
        self.checkoutSessionId = checkoutSessionId
        self.expiresAt = expiresAt
    }
}

/// Body for verifying a completed checkout session.
public struct VerifyInvoiceCheckoutRequest: Content {
    public let checkoutSessionId: String

    public init(checkoutSessionId: String) {
        self.checkoutSessionId = checkoutSessionId
    }
}
