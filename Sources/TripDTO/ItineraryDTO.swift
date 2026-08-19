//
//  ItineraryDTO.swift
//  GoFloraSharedPackage
//
//  Created by Terence Changadeya
//  Scheduled-ride / itinerary DTOs for partner concierge proxy bookings
//

import Vapor
import Foundation

// MARK: - Itinerary (Response)

/// A guest itinerary: an ordered set of scheduled rides managed by a partner or client
public struct ItineraryDTO: Content {
    public let id: UUID?
    public let clientId: UUID
    /// The guest this itinerary belongs to. Partners book on behalf of named
    /// guests, so a portal grouping rides by client needs something readable —
    /// a clientId UUID identifies nobody.
    public let clientName: String?
    public let partnerId: UUID?
    public let items: [ItineraryItemDTO]

    public init(
        id: UUID? = nil,
        clientId: UUID,
        clientName: String? = nil,
        partnerId: UUID? = nil,
        items: [ItineraryItemDTO]
    ) {
        self.id = id
        self.clientId = clientId
        self.clientName = clientName
        self.partnerId = partnerId
        self.items = items
    }
}

/// A single scheduled ride within an itinerary
public struct ItineraryItemDTO: Content {
    public let tripRequestId: UUID?
    public let label: String
    public let pickupTime: Date
    public let pickupLocation: String?
    public let dropoffLocation: String?
    public let flightNumber: String?
    public let status: String
    public let driverName: String?
    public let vehicleInfo: String?
    public let etaMinutes: Int?

    public init(
        tripRequestId: UUID? = nil,
        label: String,
        pickupTime: Date,
        pickupLocation: String? = nil,
        dropoffLocation: String? = nil,
        flightNumber: String? = nil,
        status: String,
        driverName: String? = nil,
        vehicleInfo: String? = nil,
        etaMinutes: Int? = nil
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
    }
}

// MARK: - Proxy Booking (Partner staff books on behalf of a guest)

/// Partner staff schedules a ride on behalf of a guest.
/// Provide `clientId` for an existing rider, or the guest fields for an ad-hoc guest.
public struct ProxyBookingRequest: Content {
    public let clientId: UUID?
    public let guestName: String?
    public let guestPhone: String?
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

    public init(
        clientId: UUID? = nil,
        guestName: String? = nil,
        guestPhone: String? = nil,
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
        specialInstructions: String? = nil
    ) {
        self.clientId = clientId
        self.guestName = guestName
        self.guestPhone = guestPhone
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
    }
}

/// Update an existing proxy booking (all fields optional)
public struct UpdateProxyBookingRequest: Content {
    public let pickupTime: Date?
    public let pickupLatitude: Double?
    public let pickupLongitude: Double?
    public let pickupLocationName: String?
    public let dropoffLatitude: Double?
    public let dropoffLongitude: Double?
    public let dropoffLocationName: String?
    public let flightNumber: String?
    public let promoCode: String?
    public let numberOfPassengers: Int?
    public let specialInstructions: String?

    public init(
        pickupTime: Date? = nil,
        pickupLatitude: Double? = nil,
        pickupLongitude: Double? = nil,
        pickupLocationName: String? = nil,
        dropoffLatitude: Double? = nil,
        dropoffLongitude: Double? = nil,
        dropoffLocationName: String? = nil,
        flightNumber: String? = nil,
        promoCode: String? = nil,
        numberOfPassengers: Int? = nil,
        specialInstructions: String? = nil
    ) {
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
    }
}
