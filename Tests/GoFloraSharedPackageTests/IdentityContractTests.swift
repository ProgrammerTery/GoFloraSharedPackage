import XCTest
import IdentityDTO

final class IdentityContractTests: XCTestCase {
    func testRequestRoundTripAndRedaction() throws {
        let request = IdentityIntrospectionRequest(realm: .partnerStaff, token: "test-only-opaque-secret")
        let data = try JSONEncoder().encode(request)
        let decoded = try JSONDecoder().decode(IdentityIntrospectionRequest.self, from: data)
        XCTAssertEqual(decoded.realm, .partnerStaff)
        XCTAssertEqual(decoded.token, request.token)
        XCTAssertFalse(String(describing: request).contains(request.token))
        XCTAssertFalse(String(reflecting: request).contains(request.token))
        var dumpText = ""
        dump(request, to: &dumpText)
        XCTAssertFalse(dumpText.contains(request.token))
    }

    func testExplicitRealmsRejectUnknownAndMissingRealm() throws {
        for realm in IdentityRealm.allCases {
            XCTAssertEqual(try JSONDecoder().decode(IdentityRealm.self, from: JSONEncoder().encode(realm)), realm)
        }
        for raw in [#"{"realm":"driver","token":"x"}"#, #"{"token":"x"}"#] {
            XCTAssertThrowsError(try JSONDecoder().decode(IdentityIntrospectionRequest.self, from: Data(raw.utf8)))
        }
    }

    func testInactiveContainsNoIdentityOrSensitiveFields() throws {
        let response = IdentityIntrospectionResponse.inactive(checkedAt: Date(timeIntervalSince1970: 100))
        let data = try JSONEncoder().encode(response)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(json.keys), ["active", "checkedAt"])
        XCTAssertEqual(json["active"] as? Bool, false)
        XCTAssertNil(try JSONDecoder().decode(IdentityIntrospectionResponse.self, from: data).identity)
    }

    func testActiveRoundTripAndMinimalPayload() throws {
        let id = UUID()
        let response = IdentityIntrospectionResponse.active(identity: .init(
            realm: .client, subjectID: id, expiresAt: Date(timeIntervalSince1970: 200),
            mustChangePassword: false, emailVerified: true, proxyAccount: false),
            checkedAt: Date(timeIntervalSince1970: 100))
        let data = try JSONEncoder().encode(response)
        let decoded = try JSONDecoder().decode(IdentityIntrospectionResponse.self, from: data)
        XCTAssertTrue(decoded.active)
        XCTAssertEqual(decoded.identity?.subjectID, id)
        XCTAssertEqual(decoded.identity?.emailVerified, true)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let identity = try XCTUnwrap(json["identity"] as? [String: Any])
        XCTAssertEqual(Set(identity.keys), ["realm", "subjectID", "expiresAt", "mustChangePassword", "emailVerified", "proxyAccount"])
    }

    func testInconsistentResponsesFailClosed() throws {
        let active = IdentityIntrospectionResponse.active(identity: .init(
            realm: .admin, subjectID: UUID(), expiresAt: Date(timeIntervalSince1970: 200),
            mustChangePassword: false), checkedAt: Date(timeIntervalSince1970: 100))
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(active)) as? [String: Any])
        json["active"] = false
        XCTAssertThrowsError(try JSONDecoder().decode(IdentityIntrospectionResponse.self, from: JSONSerialization.data(withJSONObject: json)))
        json["active"] = true
        json.removeValue(forKey: "identity")
        XCTAssertThrowsError(try JSONDecoder().decode(IdentityIntrospectionResponse.self, from: JSONSerialization.data(withJSONObject: json)))
    }
}
