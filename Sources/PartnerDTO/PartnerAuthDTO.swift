import Foundation
import Vapor

// MARK: - Partner Authentication DTOs

/// Partner staff sign-in request
public struct PartnerSignInRequest: Content {
    public let email: String
    public let password: String

    public init(email: String, password: String) {
        self.email = email
        self.password = password
    }
}

/// Partner staff authentication token response
public struct PartnerStaffTokenResponse: Content {
    public let token: String
    public let staffId: UUID
    public let partnerId: UUID
    public let partnerName: String
    public let name: String
    public let email: String
    public let role: PartnerStaffRole
    /// When true the portal should redirect to a change-password screen before
    /// allowing any other action (set after a temp-password sign-in).
    public let mustChangePassword: Bool

    public init(
        token: String,
        staffId: UUID,
        partnerId: UUID,
        partnerName: String,
        name: String,
        email: String,
        role: PartnerStaffRole,
        mustChangePassword: Bool = false
    ) {
        self.token = token
        self.staffId = staffId
        self.partnerId = partnerId
        self.partnerName = partnerName
        self.name = name
        self.email = email
        self.role = role
        self.mustChangePassword = mustChangePassword
    }
}

/// Partner staff change-password request (authenticated).
public struct PartnerChangePasswordRequest: Content {
    public let currentPassword: String
    public let newPassword: String

    public init(currentPassword: String, newPassword: String) {
        self.currentPassword = currentPassword
        self.newPassword = newPassword
    }
}
