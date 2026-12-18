import Foundation
import XCTest
import IdentityDTO

/// Opt-in fixture generation uses the actual producer DTO's Encodable implementation.
/// Run with IDENTITY_FIXTURE_OUTPUT_DIR set to an explicitly approved test fixture directory.
final class IdentityFixtureProducerTests: XCTestCase {
    func testGenerateISO8601ConsumerFixtures() throws {
        guard let path = ProcessInfo.processInfo.environment["IDENTITY_FIXTURE_OUTPUT_DIR"] else {
            throw XCTSkip("Fixture generation is opt-in; no filesystem writes by default")
        }
        let directory = URL(fileURLWithPath: path, isDirectory: true)
        let formatter = ISO8601DateFormatter()
        let checkedAt = try XCTUnwrap(formatter.date(from: "2026-11-17T12:00:00Z"))
        let expiresAt = try XCTUnwrap(formatter.date(from: "2026-11-17T12:05:00Z"))
        let admin = try XCTUnwrap(UUID(uuidString: "11111111-1111-4111-8111-111111111111"))
        let client = try XCTUnwrap(UUID(uuidString: "22222222-2222-4222-8222-222222222222"))
        let staff = try XCTUnwrap(UUID(uuidString: "33333333-3333-4333-8333-333333333333"))
        let partner = try XCTUnwrap(UUID(uuidString: "44444444-4444-4444-8444-444444444444"))
        let fixtures: [(String, IdentityIntrospectionResponse)] = [
            ("identity-active-admin.json", .active(identity: .init(realm: .admin,
                subjectID: admin, expiresAt: expiresAt, role: "admin",
                mustChangePassword: false), checkedAt: checkedAt)),
            ("identity-active-client.json", .active(identity: .init(realm: .client,
                subjectID: client, expiresAt: expiresAt, mustChangePassword: false,
                emailVerified: true, proxyAccount: false), checkedAt: checkedAt)),
            ("identity-active-partner-staff.json", .active(identity: .init(realm: .partnerStaff,
                subjectID: staff, expiresAt: expiresAt, role: "concierge", partnerID: partner,
                mustChangePassword: false), checkedAt: checkedAt)),
            ("identity-inactive.json", .inactive(checkedAt: checkedAt))
        ]
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for (name, fixture) in fixtures {
            let encoded = try encoder.encode(fixture)
            let decoded = try decoder.decode(IdentityIntrospectionResponse.self, from: encoded)
            XCTAssertEqual(decoded.active, fixture.active)
            XCTAssertEqual(decoded.checkedAt, checkedAt)
            XCTAssertEqual(decoded.identity?.subjectID, fixture.identity?.subjectID)
            XCTAssertEqual(decoded.identity?.expiresAt, fixture.identity?.expiresAt)
            try (encoded + Data([0x0a])).write(to: directory.appendingPathComponent(name), options: .atomic)
        }
    }
}
