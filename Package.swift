// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "GoFloraSharedPackage",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        // Main product with all DTOs
        .library(
            name: "GoFloraSharedPackage",
            targets: ["ClientDTO", "DriversDTO", "PaymentDTO", "TripDTO", "SharedModels", "LocationService", "AdminDTO", "RevenueDTO", "PartnerDTO", "ReservationDTO", "IdentityDTO"]
        ),
        // Individual products for granular imports
        .library(name: "ClientDTO", targets: ["ClientDTO"]),
        .library(name: "DriversDTO", targets: ["DriversDTO"]),
        .library(name: "PaymentDTO", targets: ["PaymentDTO"]),
        .library(name: "TripDTO", targets: ["TripDTO"]),
        .library(name: "SharedModels", targets: ["SharedModels"]),
        .library(name: "LocationService", targets: ["LocationService"]),
        .library(name: "AdminDTO", targets: ["AdminDTO"]),
        .library(name: "RevenueDTO", targets: ["RevenueDTO"]),
        .library(name: "PartnerDTO", targets: ["PartnerDTO"]),
        .library(name: "ReservationDTO", targets: ["ReservationDTO"]),
        .library(name: "IdentityDTO", targets: ["IdentityDTO"])
    ],
    dependencies: [
        // Vapor for Content protocol
        .package(url: "https://github.com/vapor/vapor.git", from: "4.99.0")
    ],
    targets: [
        .target(name: "IdentityDTO", dependencies: [.product(name: "Vapor", package: "vapor")]),
        .target(name: "ReservationDTO", dependencies: [.product(name: "Vapor", package: "vapor")]),
        .target(
            name: "ClientDTO",
            dependencies: [
                .product(name: "Vapor", package: "vapor")
            ]
        ),
        .target(
            name: "DriversDTO",
            dependencies: [
                .product(name: "Vapor", package: "vapor")
            ]
        ),
        .target(
            name: "PaymentDTO",
            dependencies: [
                .product(name: "Vapor", package: "vapor")
            ]
        ),
        .target(
            name: "TripDTO",
            dependencies: [
                .product(name: "Vapor", package: "vapor")
            ]
        ),
        .target(
            name: "LocationService",
            dependencies: [
                .product(name: "Vapor", package: "vapor")
            ]
        ),
        .target(
            name: "AdminDTO",
            dependencies: [
                .product(name: "Vapor", package: "vapor")
            ]
        ),
        .target(
            name: "RevenueDTO",
            dependencies: [
                .product(name: "Vapor", package: "vapor")
            ]
        ),
        .target(
            name: "PartnerDTO",
            dependencies: [
                .product(name: "Vapor", package: "vapor")
            ]
        ),
        .target(
            name: "SharedModels",
            dependencies: [
                .product(name: "Vapor", package: "vapor"),
                "ClientDTO",
                "DriversDTO",
                "PaymentDTO",
                "TripDTO"
            ]
        ),
        .testTarget(
            name: "GoFloraSharedPackageTests",
            dependencies: ["ClientDTO", "DriversDTO", "PaymentDTO", "TripDTO", "SharedModels", "ReservationDTO", "IdentityDTO"],
            resources: [
                .process("Fixtures/postgres-customer-presentation-v1.json"),
                .process("Fixtures/postgres-managed-presentation-v1.json"),
                .process("Fixtures/postgres-managed-receipt-v1.json"),
                .process("Fixtures/postgres-managed-author-receipt-v1.json"),
                .process("Fixtures/postgres-managed-operator-projection-v1.json"),
                .process("Fixtures/postgres-managed-operator-uninitialized-v1.json"),
                .process("Fixtures/postgres-managed-intake-receipt-v1.json"),
                .process("Fixtures/postgres-prepared-allocated-v1.json"),
                .process("Fixtures/postgres-prepared-frozen-v1.json"),
                .process("Fixtures/postgres-prepared-completed-v1.json"),
                .process("Fixtures/postgres-prepared-cancelled-v1.json"),
                .process("Fixtures/postgres-prepared-discovery-v1.json"),
                .process("Fixtures/postgres-prepared-discovery-empty-v1.json"),
                .process("Fixtures/postgres-initial-quote-receipt-v1.json"),
                .process("Fixtures/postgres-initial-prepared-allocated.json"),
                .process("Fixtures/postgres-initial-prepared-frozen.json"),
                .process("Fixtures/postgres-initial-prepared-completed.json"),
                .process("Fixtures/postgres-initial-prepared-cancelled.json"),
                .process("Fixtures/postgres-revision-prepared-v2.json"),
                .process("Fixtures/postgres-initial-prepared-discovery.json"),
                .process("Fixtures/postgres-initial-prepared-discovery-empty.json"),
                .process("Fixtures/postgres-initial-intake-reader.json"),
                .process("Fixtures/postgres-initial-intake-reader-blocked.json"),
                .process("Fixtures/postgres-initial-intake-reader-slot.json"),
                .process("Fixtures/postgres-partner-approved.json"),
                .process("Fixtures/postgres-partner-revoked.json"),
                .process("Fixtures/postgres-trusted-payment-receipt.json")
            ]
        )
    ]
)
