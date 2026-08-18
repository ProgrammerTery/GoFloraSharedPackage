import Foundation
import Vapor

// MARK: - Partner Staff Role

/// Role of a staff member within a hospitality partner organisation
public enum PartnerStaffRole: String, Content {
    case admin
    case dispatcher
    case concierge
}

// MARK: - Partner Staff DTOs

/// Staff member belonging to a hospitality partner
public struct PartnerStaffDTO: Content {
    public let id: UUID?
    public let partnerId: UUID
    public let name: String
    public let email: String
    public let role: PartnerStaffRole
    public let isActive: Bool

    public init(
        id: UUID? = nil,
        partnerId: UUID,
        name: String,
        email: String,
        role: PartnerStaffRole,
        isActive: Bool = true
    ) {
        self.id = id
        self.partnerId = partnerId
        self.name = name
        self.email = email
        self.role = role
        self.isActive = isActive
    }
}

/// Create partner staff request.
/// `password` is optional: when omitted/blank the backend generates a temporary
/// password, emails it to the staff member, and forces a change on first login.
public struct CreatePartnerStaffRequest: Content {
    public let partnerId: UUID
    public let name: String
    public let email: String
    public let password: String?
    public let role: PartnerStaffRole
    public let isActive: Bool

    public init(
        partnerId: UUID,
        name: String,
        email: String,
        password: String? = nil,
        role: PartnerStaffRole,
        isActive: Bool = true
    ) {
        self.partnerId = partnerId
        self.name = name
        self.email = email
        self.password = password
        self.role = role
        self.isActive = isActive
    }
}

/// Update partner staff request
public struct UpdatePartnerStaffRequest: Content {
    public let name: String?
    public let email: String?
    public let role: PartnerStaffRole?
    public let isActive: Bool?

    public init(
        name: String? = nil,
        email: String? = nil,
        role: PartnerStaffRole? = nil,
        isActive: Bool? = nil
    ) {
        self.name = name
        self.email = email
        self.role = role
        self.isActive = isActive
    }
}
