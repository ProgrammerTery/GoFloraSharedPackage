//
//  AirportTransferDTO.swift
//  GoFloraSharedPackage
//
//  Created by Terence Changadeya
//  Airport Transfer feature DTOs
//

import Vapor
import Foundation

// MARK: - Assignment Mode

/// How a driver gets assigned to an airport transfer
public enum TransferAssignmentMode: String, Codable, Sendable {
    case adminAssign = "admin_assign"
    case broadcast = "broadcast"
}

// MARK: - Airport Transfer Details (Response)

/// Full airport transfer details returned to clients and admin
public struct AirportTransferDetailsDTO: Content {
    public let tripRequestID: UUID
    public let flightNumber: String?
    public let airlineName: String?
    public let terminalInfo: String?
    public let assignmentMode: TransferAssignmentMode?
    public let fixedPriceCents: Int
    public let fixedPriceCurrency: String              // "usd"
    public let isPaid: Bool
    public let paymentReference: String?
    public let checkoutSessionId: String?

    // Assigned driver info (visible to client after assignment)
    public let assignedDriverID: UUID?
    public let assignedDriverName: String?
    public let assignedDriverPhone: String?
    public let assignedVehicleDescription: String?     // e.g., "White Toyota Noah - ABC 1234"

    // Trip context
    public let pickupLocation: String
    public let dropoffLocation: String
    public let pickupTime: Date
    public let numberOfPassengers: Int
    public let status: String

    // MARK: Eligibility context (driver-facing)

    /// Service tier this transfer requires. A driver may only claim it with a vehicle
    /// registered in this tier — surfaced so the driver app can say WHICH tier, instead
    /// of showing an unexplained empty list.
    public let requiredServiceTypeID: UUID?
    /// Human name of the required tier, e.g. "GoFloraTransfer".
    public let requiredServiceTypeName: String?
    /// The requesting driver's own vehicles that qualify for this transfer. Populated
    /// only on the driver broadcast list; empty elsewhere. The driver picks one of these
    /// when claiming, so a multi-vehicle fleet is no longer reduced to an arbitrary car.
    public let eligibleVehicles: [EligibleVehicleDTO]

    public init(
        tripRequestID: UUID,
        flightNumber: String? = nil,
        airlineName: String? = nil,
        terminalInfo: String? = nil,
        assignmentMode: TransferAssignmentMode? = nil,
        fixedPriceCents: Int,
        fixedPriceCurrency: String = "usd",
        isPaid: Bool = false,
        paymentReference: String? = nil,
        checkoutSessionId: String? = nil,
        assignedDriverID: UUID? = nil,
        assignedDriverName: String? = nil,
        assignedDriverPhone: String? = nil,
        assignedVehicleDescription: String? = nil,
        pickupLocation: String,
        dropoffLocation: String,
        pickupTime: Date,
        numberOfPassengers: Int,
        status: String,
        requiredServiceTypeID: UUID? = nil,
        requiredServiceTypeName: String? = nil,
        eligibleVehicles: [EligibleVehicleDTO] = []
    ) {
        self.tripRequestID = tripRequestID
        self.flightNumber = flightNumber
        self.airlineName = airlineName
        self.terminalInfo = terminalInfo
        self.assignmentMode = assignmentMode
        self.fixedPriceCents = fixedPriceCents
        self.fixedPriceCurrency = fixedPriceCurrency
        self.isPaid = isPaid
        self.paymentReference = paymentReference
        self.checkoutSessionId = checkoutSessionId
        self.assignedDriverID = assignedDriverID
        self.assignedDriverName = assignedDriverName
        self.assignedDriverPhone = assignedDriverPhone
        self.assignedVehicleDescription = assignedVehicleDescription
        self.pickupLocation = pickupLocation
        self.dropoffLocation = dropoffLocation
        self.pickupTime = pickupTime
        self.numberOfPassengers = numberOfPassengers
        self.status = status
        self.requiredServiceTypeID = requiredServiceTypeID
        self.requiredServiceTypeName = requiredServiceTypeName
        self.eligibleVehicles = eligibleVehicles
    }
}

// MARK: - Driver: Vehicle eligible to serve a transfer

/// One of the driver's vehicles, with just enough detail to pick it in a list.
public struct EligibleVehicleDTO: Content {
    public let vehicleID: UUID
    /// e.g. "White Toyota Noah - ABC 1234"
    public let label: String
    /// Tier this vehicle is registered under, e.g. "GoFloraTransfer".
    public let serviceTypeName: String?
    public let serviceTypeID: UUID?
    /// "approved" | "pending" | "rejected" | "unverified"
    public let verificationStatus: String
    public let isVerified: Bool
    /// The driver's currently-selected default vehicle.
    public let isActive: Bool

    public init(
        vehicleID: UUID,
        label: String,
        serviceTypeName: String? = nil,
        serviceTypeID: UUID? = nil,
        verificationStatus: String = "unverified",
        isVerified: Bool = false,
        isActive: Bool = false
    ) {
        self.vehicleID = vehicleID
        self.label = label
        self.serviceTypeName = serviceTypeName
        self.serviceTypeID = serviceTypeID
        self.verificationStatus = verificationStatus
        self.isVerified = isVerified
        self.isActive = isActive
    }
}

// MARK: - Driver: Transfer eligibility

/// Why the driver's broadcast list looks the way it does.
///
/// The broadcast endpoint returns a bare array and deliberately answers `[]` rather than
/// an error for every ineligibility (premium missing, no matching vehicle, unverified) so
/// that a polling client doesn't flood the logs. The cost was that the driver app could
/// not tell "nothing on offer right now" apart from "you are not allowed to see this",
/// and showed "no transfers available" in both cases. This DTO carries that distinction.
public struct TransferEligibilityDTO: Content {
    /// True when the driver may see and claim transfers.
    public let isEligible: Bool
    public let isPremium: Bool
    /// Driver owns at least one vehicle, whatever its tier.
    public let hasAnyVehicle: Bool
    /// Driver owns at least one vehicle in a transfer-capable tier.
    public let hasMatchingVehicle: Bool
    /// Driver owns a matching vehicle that has passed verification.
    public let hasVerifiedMatchingVehicle: Bool
    /// True when an unverified vehicle is actually blocking (ENFORCE_VEHICLE_VERIFICATION).
    public let verificationRequired: Bool
    /// Tiers that currently carry transfer work, e.g. ["GoFloraTransfer"].
    public let requiredServiceTypeNames: [String]
    /// Every vehicle the driver owns, flagged so the app can explain each one.
    public let vehicles: [EligibleVehicleDTO]
    /// Ready-to-display explanation of the current state.
    public let message: String
    /// Machine-readable reason: "eligible" | "not_premium" | "no_vehicle" |
    /// "no_matching_vehicle" | "vehicle_unverified" | "no_transfer_tiers"
    public let reason: String

    public init(
        isEligible: Bool,
        isPremium: Bool,
        hasAnyVehicle: Bool,
        hasMatchingVehicle: Bool,
        hasVerifiedMatchingVehicle: Bool,
        verificationRequired: Bool,
        requiredServiceTypeNames: [String],
        vehicles: [EligibleVehicleDTO],
        message: String,
        reason: String
    ) {
        self.isEligible = isEligible
        self.isPremium = isPremium
        self.hasAnyVehicle = hasAnyVehicle
        self.hasMatchingVehicle = hasMatchingVehicle
        self.hasVerifiedMatchingVehicle = hasVerifiedMatchingVehicle
        self.verificationRequired = verificationRequired
        self.requiredServiceTypeNames = requiredServiceTypeNames
        self.vehicles = vehicles
        self.message = message
        self.reason = reason
    }
}

// MARK: - Driver: Accept a broadcast transfer

/// Body for POST /api/driver/airport-transfers/:tripId/accept
public struct AcceptTransferRequest: Content {
    /// Vehicle the driver will serve the transfer with. Optional for older clients —
    /// the server then picks a qualifying vehicle (preferring the active, verified one).
    public let vehicleID: UUID?

    public init(vehicleID: UUID? = nil) {
        self.vehicleID = vehicleID
    }
}

// MARK: - Admin: Assign Driver Request

/// Admin assigns a specific driver to an airport transfer
public struct AssignDriverToTransferRequest: Content {
    public let driverID: UUID
    public let fixedPriceCents: Int?                   // Override price if needed

    public init(driverID: UUID, fixedPriceCents: Int? = nil) {
        self.driverID = driverID
        self.fixedPriceCents = fixedPriceCents
    }
}

/// Admin self-assigns (admin is the driver)
public struct SelfAssignTransferRequest: Content {
    public let adminDriverProfileID: UUID              // Admin's driver profile ID
    public let fixedPriceCents: Int?

    public init(adminDriverProfileID: UUID, fixedPriceCents: Int? = nil) {
        self.adminDriverProfileID = adminDriverProfileID
        self.fixedPriceCents = fixedPriceCents
    }
}

// MARK: - Admin: Set Price

/// Admin sets or overrides the fixed price for an airport transfer
public struct SetTransferPriceRequest: Content {
    public let fixedPriceCents: Int                    // Amount in cents (USD)

    public init(fixedPriceCents: Int) {
        self.fixedPriceCents = fixedPriceCents
    }
}

// MARK: - Checkout (Upfront Payment)

/// Request to initiate a Payonify checkout session for upfront payment
public struct InitiateTransferCheckoutRequest: Content {
    public let tripId: UUID
    public let customerEmail: String
    public let successUrl: String                      // Where to redirect after payment
    public let cancelUrl: String                       // Where to redirect if cancelled

    public init(tripId: UUID, customerEmail: String, successUrl: String, cancelUrl: String) {
        self.tripId = tripId
        self.customerEmail = customerEmail
        self.successUrl = successUrl
        self.cancelUrl = cancelUrl
    }
}

/// Response after initiating checkout — contains the redirect URL
public struct TransferCheckoutResponse: Content {
    public let checkoutUrl: String                     // Redirect client to Payonify checkout
    public let checkoutSessionId: String
    public let expiresAt: Date?

    public init(checkoutUrl: String, checkoutSessionId: String, expiresAt: Date? = nil) {
        self.checkoutUrl = checkoutUrl
        self.checkoutSessionId = checkoutSessionId
        self.expiresAt = expiresAt
    }
}

/// Verify checkout payment status
public struct VerifyTransferCheckoutRequest: Content {
    /// Optional: Payonify strips the query string from the return URL, so the
    /// caller usually has no session id to send. The server resolves it from
    /// the trip instead, which cannot be altered by editing the return URL.
    public let checkoutSessionId: String?

    public init(checkoutSessionId: String? = nil) {
        self.checkoutSessionId = checkoutSessionId
    }
}

/// Result of checkout verification
public struct TransferCheckoutStatusDTO: Content {
    public let isPaid: Bool
    public let paymentStatus: String                   // "paid", "unpaid", "expired"
    public let amountPaidCents: Int?
    public let currency: String?
    public let paymentReference: String?

    public init(isPaid: Bool, paymentStatus: String, amountPaidCents: Int? = nil, currency: String? = nil, paymentReference: String? = nil) {
        self.isPaid = isPaid
        self.paymentStatus = paymentStatus
        self.amountPaidCents = amountPaidCents
        self.currency = currency
        self.paymentReference = paymentReference
    }
}

// MARK: - Broadcast (Premium Feature)

/// Broadcast an airport transfer to available drivers (first-come-first-served)
public struct BroadcastTransferRequest: Content {
    public let fixedPriceCents: Int                    // Drivers see the fixed price
    public let maxAcceptTimeMinutes: Int?              // How long drivers have to accept (default: 30)

    public init(fixedPriceCents: Int, maxAcceptTimeMinutes: Int? = nil) {
        self.fixedPriceCents = fixedPriceCents
        self.maxAcceptTimeMinutes = maxAcceptTimeMinutes
    }
}

/// Driver accepts a broadcast airport transfer
public struct AcceptBroadcastTransferRequest: Content {
    public let driverID: UUID

    public init(driverID: UUID) {
        self.driverID = driverID
    }
}

// MARK: - Paginated Airport Transfers

public struct PaginatedAirportTransfersResponse: Content {
    public let transfers: [AirportTransferDetailsDTO]
    public let total: Int
    public let page: Int
    public let perPage: Int

    public init(transfers: [AirportTransferDetailsDTO], total: Int, page: Int, perPage: Int) {
        self.transfers = transfers
        self.total = total
        self.page = page
        self.perPage = perPage
    }
}
