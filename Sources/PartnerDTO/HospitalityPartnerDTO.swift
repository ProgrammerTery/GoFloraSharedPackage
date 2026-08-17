import Foundation
import Vapor

// MARK: - Hospitality Partner DTOs

/// Hospitality partner (hotel / resort / concierge company) DTO
public struct HospitalityPartnerDTO: Content {
    public let id: UUID?
    public let code: String
    public let name: String
    public let contactEmail: String?
    public let contactPhone: String?
    public let isActive: Bool
    public let platformFeeCents: Int
    public let createdAt: Date?
    public let updatedAt: Date?

    public init(
        id: UUID? = nil,
        code: String,
        name: String,
        contactEmail: String? = nil,
        contactPhone: String? = nil,
        isActive: Bool = true,
        platformFeeCents: Int = 350,
        createdAt: Date? = nil,
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.code = code
        self.name = name
        self.contactEmail = contactEmail
        self.contactPhone = contactPhone
        self.isActive = isActive
        self.platformFeeCents = platformFeeCents
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

/// Create hospitality partner request
public struct CreateHospitalityPartnerRequest: Content {
    public let code: String
    public let name: String
    public let contactEmail: String?
    public let contactPhone: String?
    public let isActive: Bool
    public let platformFeeCents: Int?

    public init(
        code: String,
        name: String,
        contactEmail: String? = nil,
        contactPhone: String? = nil,
        isActive: Bool = true,
        platformFeeCents: Int? = nil
    ) {
        self.code = code
        self.name = name
        self.contactEmail = contactEmail
        self.contactPhone = contactPhone
        self.isActive = isActive
        self.platformFeeCents = platformFeeCents
    }
}

/// Update hospitality partner request
public struct UpdateHospitalityPartnerRequest: Content {
    public let code: String?
    public let name: String?
    public let contactEmail: String?
    public let contactPhone: String?
    public let isActive: Bool?
    public let platformFeeCents: Int?

    public init(
        code: String? = nil,
        name: String? = nil,
        contactEmail: String? = nil,
        contactPhone: String? = nil,
        isActive: Bool? = nil,
        platformFeeCents: Int? = nil
    ) {
        self.code = code
        self.name = name
        self.contactEmail = contactEmail
        self.contactPhone = contactPhone
        self.isActive = isActive
        self.platformFeeCents = platformFeeCents
    }
}

/// Hospitality partner list response
public struct HospitalityPartnerListResponse: Content {
    public let items: [HospitalityPartnerDTO]
    public let total: Int
    public let page: Int
    public let perPage: Int

    public init(items: [HospitalityPartnerDTO], total: Int, page: Int, perPage: Int) {
        self.items = items
        self.total = total
        self.page = page
        self.perPage = perPage
    }
}

/// Hospitality partner query filters
public struct HospitalityPartnerQueryFilters: Content {
    public let isActive: Bool?
    public let code: String?
    public let searchTerm: String?
    public let page: Int?
    public let perPage: Int?

    public init(
        isActive: Bool? = nil,
        code: String? = nil,
        searchTerm: String? = nil,
        page: Int? = nil,
        perPage: Int? = nil
    ) {
        self.isActive = isActive
        self.code = code
        self.searchTerm = searchTerm
        self.page = page
        self.perPage = perPage
    }
}
