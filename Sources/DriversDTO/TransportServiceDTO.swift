//
//  TransportServiceDTO.swift
//  GoFloraSharedPackage
//
//  Created by Terence Changadeya on 13/12/2025.
//
import Vapor

// MARK: - Transport Service

public struct TransportServiceDTO: Content {
    public let transportServiceType: String
    public let id: UUID?
    public let baseFare: Double?
    public let description: String?
    public let isTransfer: Bool // Indicates if the service is a transfer type or available for regular trips
    public let defaultCommissionPercent: Double? // Commission percentage for this service tier
    public let minCommissionCents: Int? // Minimum commission in cents
    public let maxCommissionCents: Int? // Maximum commission cap in cents
    /// True if the tier has an active CommissionConfig row (should always be true after auto-create).
    public let commissionConfigured: Bool?
    /// True if this tier has a transfer price defined — either its own transferPriceCents
    /// or a legacy priced CommissionConfig. Only meaningful when isTransfer == true.
    public let transferPriceSet: Bool?
    /// The tier's own fixed airport-transfer fare in cents (one price per tier).
    /// Kept separate from CommissionConfig.min_trip_amount, which is a commission-rule
    /// floor and cannot double as a fare for a tier that needs both.
    public let transferPriceCents: Int?

    public init(
        transportServiceType: String,
        id: UUID?,
        baseFare: Double? = nil,
        description: String? = nil,
        isTransfer: Bool = false,
        defaultCommissionPercent: Double? = nil,
        minCommissionCents: Int? = nil,
        maxCommissionCents: Int? = nil,
        commissionConfigured: Bool? = nil,
        transferPriceSet: Bool? = nil,
        transferPriceCents: Int? = nil
    ) {
        self.transportServiceType = transportServiceType
        self.id = id
        self.baseFare = baseFare
        self.description = description
        self.isTransfer = isTransfer
        self.defaultCommissionPercent = defaultCommissionPercent
        self.minCommissionCents = minCommissionCents
        self.maxCommissionCents = maxCommissionCents
        self.commissionConfigured = commissionConfigured
        self.transferPriceSet = transferPriceSet
        self.transferPriceCents = transferPriceCents
    }
}

// MARK: - Transfer Tier (client-facing airport transfer picker)

/// One selectable airport-transfer **package** — i.e. one priced CommissionConfig,
/// not one service type. A service type can carry several priced packages (e.g.
/// GoFloraTransfer → "Goflora Standard" $10 and "GoFlora Premium" $35), and every
/// one of them is offered to the client. Unpriced packages are hidden by the backend.
public struct TransferTierDTO: Content {
    public let serviceTypeId: UUID
    /// The CommissionConfig this price comes from. The client sends it back on create so
    /// the server pins the exact package rather than re-resolving by priority — with two
    /// same-priority packages, re-resolving could charge $10 for a $35 selection.
    /// Optional so responses from an older backend still decode.
    public let packageId: UUID?
    /// Package name, e.g. "GoFlora Premium". This is the label the client picks.
    public let name: String
    /// Owning service type's name, e.g. "GoFloraTransfer" — shown as context beneath
    /// the package name so several packages of one tier are distinguishable.
    public let serviceTypeName: String?
    public let description: String?
    /// Fixed transfer price in cents. Sourced from this package's CommissionConfig.minTripAmount.
    public let fixedPriceCents: Int
    public let currency: String  // "USD"

    public init(
        serviceTypeId: UUID,
        packageId: UUID? = nil,
        name: String,
        serviceTypeName: String? = nil,
        description: String? = nil,
        fixedPriceCents: Int,
        currency: String = "USD"
    ) {
        self.serviceTypeId = serviceTypeId
        self.packageId = packageId
        self.name = name
        self.serviceTypeName = serviceTypeName
        self.description = description
        self.fixedPriceCents = fixedPriceCents
        self.currency = currency
    }
}
