import Foundation
import Vapor

// MARK: - Promo Program Enums

/// Promo program tier governing how a code participates in the partner program
public enum PromoTier: String, Content {
    case t1Marketing = "t1_marketing"
    case t2ClosedLoop = "t2_closed_loop"
    case t3OpenFleet = "t3_open_fleet"
}

/// Who funds the discount granted by a promo code
public enum PromoFundingSource: String, Content {
    case goflora
    case partner
}

/// Which drivers a promo-scoped booking may dispatch to
public enum DispatchScope: String, Content {
    case allDrivers = "all_drivers"
    case partnerDrivers = "partner_drivers"
}

// MARK: - Promo Code DTOs

/// Promo code DTO
public struct PromoCodeDTO: Content {
    public let id: UUID?
    public let code: String
    public let description: String?
    public let discountType: String // "percentage" or "fixed"
    public let discountValue: Double
    public let maxDiscountAmount: Double?
    public let usageLimit: Int?
    public let usedCount: Int
    public let perUserLimit: Int?
    public let isActive: Bool
    public let validFrom: Date?
    public let validUntil: Date?
    public let minTripAmount: Double?
    public let maxTripAmount: Double?
    public let serviceTypes: [String]? // ["sedan", "suv", "van"]
    public let firstTripOnly: Bool
    public let tier: PromoTier
    public let fundingSource: PromoFundingSource
    public let partnerId: UUID?
    public let dispatchScope: DispatchScope
    public let createdAt: Date?
    public let updatedAt: Date?

    public init(
        id: UUID? = nil,
        code: String,
        description: String? = nil,
        discountType: String,
        discountValue: Double,
        maxDiscountAmount: Double? = nil,
        usageLimit: Int? = nil,
        usedCount: Int = 0,
        perUserLimit: Int? = nil,
        isActive: Bool = true,
        validFrom: Date? = nil,
        validUntil: Date? = nil,
        minTripAmount: Double? = nil,
        maxTripAmount: Double? = nil,
        serviceTypes: [String]? = nil,
        firstTripOnly: Bool = false,
        tier: PromoTier = .t1Marketing,
        fundingSource: PromoFundingSource = .goflora,
        partnerId: UUID? = nil,
        dispatchScope: DispatchScope = .allDrivers,
        createdAt: Date? = nil,
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.code = code
        self.description = description
        self.discountType = discountType
        self.discountValue = discountValue
        self.maxDiscountAmount = maxDiscountAmount
        self.usageLimit = usageLimit
        self.usedCount = usedCount
        self.perUserLimit = perUserLimit
        self.isActive = isActive
        self.validFrom = validFrom
        self.validUntil = validUntil
        self.minTripAmount = minTripAmount
        self.maxTripAmount = maxTripAmount
        self.serviceTypes = serviceTypes
        self.firstTripOnly = firstTripOnly
        self.tier = tier
        self.fundingSource = fundingSource
        self.partnerId = partnerId
        self.dispatchScope = dispatchScope
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

/// Create promo code request
public struct CreatePromoCodeRequest: Content {
    public let code: String
    public let description: String?
    public let discountType: String
    public let discountValue: Double
    public let maxDiscountAmount: Double?
    public let usageLimit: Int?
    public let perUserLimit: Int?
    public let isActive: Bool
    public let validFrom: Date?
    public let validUntil: Date?
    public let minTripAmount: Double?
    public let maxTripAmount: Double?
    public let serviceTypes: [String]?
    public let firstTripOnly: Bool
    public let tier: PromoTier
    public let fundingSource: PromoFundingSource
    public let partnerId: UUID?
    public let dispatchScope: DispatchScope

    public init(
        code: String,
        description: String? = nil,
        discountType: String,
        discountValue: Double,
        maxDiscountAmount: Double? = nil,
        usageLimit: Int? = nil,
        perUserLimit: Int? = nil,
        isActive: Bool = true,
        validFrom: Date? = nil,
        validUntil: Date? = nil,
        minTripAmount: Double? = nil,
        maxTripAmount: Double? = nil,
        serviceTypes: [String]? = nil,
        firstTripOnly: Bool = false,
        tier: PromoTier = .t1Marketing,
        fundingSource: PromoFundingSource = .goflora,
        partnerId: UUID? = nil,
        dispatchScope: DispatchScope = .allDrivers
    ) {
        self.code = code
        self.description = description
        self.discountType = discountType
        self.discountValue = discountValue
        self.maxDiscountAmount = maxDiscountAmount
        self.usageLimit = usageLimit
        self.perUserLimit = perUserLimit
        self.isActive = isActive
        self.validFrom = validFrom
        self.validUntil = validUntil
        self.minTripAmount = minTripAmount
        self.maxTripAmount = maxTripAmount
        self.serviceTypes = serviceTypes
        self.firstTripOnly = firstTripOnly
        self.tier = tier
        self.fundingSource = fundingSource
        self.partnerId = partnerId
        self.dispatchScope = dispatchScope
    }
}

/// Update promo code request
public struct UpdatePromoCodeRequest: Content {
    public let code: String?
    public let description: String?
    public let discountType: String?
    public let discountValue: Double?
    public let maxDiscountAmount: Double?
    public let usageLimit: Int?
    public let perUserLimit: Int?
    public let isActive: Bool?
    public let validFrom: Date?
    public let validUntil: Date?
    public let minTripAmount: Double?
    public let maxTripAmount: Double?
    public let serviceTypes: [String]?
    public let firstTripOnly: Bool?
    public let tier: PromoTier?
    public let fundingSource: PromoFundingSource?
    public let partnerId: UUID?
    public let dispatchScope: DispatchScope?

    public init(
        code: String? = nil,
        description: String? = nil,
        discountType: String? = nil,
        discountValue: Double? = nil,
        maxDiscountAmount: Double? = nil,
        usageLimit: Int? = nil,
        perUserLimit: Int? = nil,
        isActive: Bool? = nil,
        validFrom: Date? = nil,
        validUntil: Date? = nil,
        minTripAmount: Double? = nil,
        maxTripAmount: Double? = nil,
        serviceTypes: [String]? = nil,
        firstTripOnly: Bool? = nil,
        tier: PromoTier? = nil,
        fundingSource: PromoFundingSource? = nil,
        partnerId: UUID? = nil,
        dispatchScope: DispatchScope? = nil
    ) {
        self.code = code
        self.description = description
        self.discountType = discountType
        self.discountValue = discountValue
        self.maxDiscountAmount = maxDiscountAmount
        self.usageLimit = usageLimit
        self.perUserLimit = perUserLimit
        self.isActive = isActive
        self.validFrom = validFrom
        self.validUntil = validUntil
        self.minTripAmount = minTripAmount
        self.maxTripAmount = maxTripAmount
        self.serviceTypes = serviceTypes
        self.firstTripOnly = firstTripOnly
        self.tier = tier
        self.fundingSource = fundingSource
        self.partnerId = partnerId
        self.dispatchScope = dispatchScope
    }
}

/// Promo code list response
public struct PromoCodeListResponse: Content {
    public let promoCodes: [PromoCodeDTO]
    public let total: Int
    public let page: Int
    public let perPage: Int
    
    public init(promoCodes: [PromoCodeDTO], total: Int, page: Int, perPage: Int) {
        self.promoCodes = promoCodes
        self.total = total
        self.page = page
        self.perPage = perPage
    }
}

/// Promo code query filters
public struct PromoCodeQueryFilters: Content {
    public let isActive: Bool?
    public let discountType: String?
    public let code: String?
    public let validAt: Date?
    public let hasUsageRemaining: Bool?
    public let serviceType: String?
    public let firstTripOnly: Bool?
    public let searchTerm: String?
    public let page: Int?
    public let perPage: Int?
    
    public init(
        isActive: Bool? = nil,
        discountType: String? = nil,
        code: String? = nil,
        validAt: Date? = nil,
        hasUsageRemaining: Bool? = nil,
        serviceType: String? = nil,
        firstTripOnly: Bool? = nil,
        searchTerm: String? = nil,
        page: Int? = nil,
        perPage: Int? = nil
    ) {
        self.isActive = isActive
        self.discountType = discountType
        self.code = code
        self.validAt = validAt
        self.hasUsageRemaining = hasUsageRemaining
        self.serviceType = serviceType
        self.firstTripOnly = firstTripOnly
        self.searchTerm = searchTerm
        self.page = page
        self.perPage = perPage
    }
}

/// Validate promo code request
public struct ValidatePromoCodeRequest: Content {
    public let code: String
    public let clientId: UUID
    public let tripAmount: Double
    public let serviceType: String
    
    public init(code: String, clientId: UUID, tripAmount: Double, serviceType: String) {
        self.code = code
        self.clientId = clientId
        self.tripAmount = tripAmount
        self.serviceType = serviceType
    }
}

/// Validate promo code response
public struct ValidatePromoCodeResponse: Content {
    public let isValid: Bool
    public let promoCode: PromoCodeDTO?
    public let discountAmount: Double?
    public let errorMessage: String?
    public let tier: PromoTier
    public let fundingSource: PromoFundingSource
    public let dispatchScope: DispatchScope
    public let partnerId: UUID?
    public let partnerName: String?

    public init(
        isValid: Bool,
        promoCode: PromoCodeDTO? = nil,
        discountAmount: Double? = nil,
        errorMessage: String? = nil,
        tier: PromoTier = .t1Marketing,
        fundingSource: PromoFundingSource = .goflora,
        dispatchScope: DispatchScope = .allDrivers,
        partnerId: UUID? = nil,
        partnerName: String? = nil
    ) {
        self.isValid = isValid
        self.promoCode = promoCode
        self.discountAmount = discountAmount
        self.errorMessage = errorMessage
        self.tier = tier
        self.fundingSource = fundingSource
        self.dispatchScope = dispatchScope
        self.partnerId = partnerId
        self.partnerName = partnerName
    }
}
