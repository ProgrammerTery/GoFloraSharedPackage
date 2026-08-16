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

    public init(
        token: String,
        staffId: UUID,
        partnerId: UUID,
        partnerName: String,
        name: String,
        email: String,
        role: PartnerStaffRole
    ) {
        self.token = token
        self.staffId = staffId
        self.partnerId = partnerId
        self.partnerName = partnerName
        self.name = name
        self.email = email
        self.role = role
    }
}
