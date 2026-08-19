import Foundation
import Vapor

// MARK: - Partner Proxy Booking DTOs

/// Full booking request sent by a partner concierge (superset of the base ProxyBookingRequest
/// in TripDTO — adds guest email, driver pre-assignment, offered rate, and open-fleet toggle).
public struct PartnerProxyBookingRequest: Content {
    public let clientId: UUID?
    public let guestName: String?
    public let guestPhone: String?
    public let guestEmail: String?
    public let pickupTime: Date
    public let pickupLatitude: Double
    public let pickupLongitude: Double
    public let pickupLocationName: String
    public let dropoffLatitude: Double
    public let dropoffLongitude: Double
    public let dropoffLocationName: String
    public let flightNumber: String?
    public let promoCode: String?
    public let numberOfPassengers: Int?
    public let specialInstructions: String?
    /// Optional driver pre-assignment — skips bidding, trip starts as driverChosen.
    public let preAssignedDriverId: UUID?
    /// Fixed rate offered to the driver in cents. nil = open bidding within partner pool.
    public let offeredRateCents: Int?
    /// When true and no driver is pre-assigned, trip is visible to all platform drivers.
    public let openToAllDrivers: Bool?

    public init(
        clientId: UUID? = nil,
        guestName: String? = nil,
        guestPhone: String? = nil,
        guestEmail: String? = nil,
        pickupTime: Date,
        pickupLatitude: Double,
        pickupLongitude: Double,
        pickupLocationName: String,
        dropoffLatitude: Double,
        dropoffLongitude: Double,
        dropoffLocationName: String,
        flightNumber: String? = nil,
        promoCode: String? = nil,
        numberOfPassengers: Int? = nil,
        specialInstructions: String? = nil,
        preAssignedDriverId: UUID? = nil,
        offeredRateCents: Int? = nil,
        openToAllDrivers: Bool? = nil
    ) {
        self.clientId = clientId
        self.guestName = guestName
        self.guestPhone = guestPhone
        self.guestEmail = guestEmail
        self.pickupTime = pickupTime
        self.pickupLatitude = pickupLatitude
        self.pickupLongitude = pickupLongitude
        self.pickupLocationName = pickupLocationName
        self.dropoffLatitude = dropoffLatitude
        self.dropoffLongitude = dropoffLongitude
        self.dropoffLocationName = dropoffLocationName
        self.flightNumber = flightNumber
        self.promoCode = promoCode
        self.numberOfPassengers = numberOfPassengers
        self.specialInstructions = specialInstructions
        self.preAssignedDriverId = preAssignedDriverId
        self.offeredRateCents = offeredRateCents
        self.openToAllDrivers = openToAllDrivers
    }
}

/// Response returned after a successful partner proxy booking.
public struct PartnerProxyBookingResponse: Content {
    public let tripRequestId: UUID?
    public let label: String?
    public let pickupTime: Date?
    public let pickupLocation: String?
    public let dropoffLocation: String?
    public let flightNumber: String?
    public let status: String?
    public let driverName: String?
    public let vehicleInfo: String?
    public let etaMinutes: Int?
    public let claimToken: String?
    public let claimUrl: String?
    /// Where the partner must go to pay before this trip is dispatched.
    /// Nil when nothing is owed yet — a biddable trip is paid for at approval.
    public let paymentUrl: String?

    public init(
        tripRequestId: UUID? = nil,
        label: String? = nil,
        pickupTime: Date? = nil,
        pickupLocation: String? = nil,
        dropoffLocation: String? = nil,
        flightNumber: String? = nil,
        status: String? = nil,
        driverName: String? = nil,
        vehicleInfo: String? = nil,
        etaMinutes: Int? = nil,
        claimToken: String? = nil,
        claimUrl: String? = nil,
        paymentUrl: String? = nil
    ) {
        self.tripRequestId = tripRequestId
        self.label = label
        self.pickupTime = pickupTime
        self.pickupLocation = pickupLocation
        self.dropoffLocation = dropoffLocation
        self.flightNumber = flightNumber
        self.status = status
        self.driverName = driverName
        self.vehicleInfo = vehicleInfo
        self.etaMinutes = etaMinutes
        self.claimToken = claimToken
        self.claimUrl = claimUrl
        self.paymentUrl = paymentUrl
    }
}
