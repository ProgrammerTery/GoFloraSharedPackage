import Foundation
import Vapor

/// Explicit token namespace. A token must never be tried against multiple realms.
public enum IdentityRealm: String, Codable, Sendable, CaseIterable {
    case admin
    case client
    case partnerStaff
}

/// Internal service-to-service contract, never a public profile endpoint.
/// The opaque token is deliberately transmitted only in the request body, not a URL.
/// Authenticate the calling service separately; possession of this DTO grants no access.
/// Description/reflection are redacted, but encoded bytes and `.token` remain sensitive:
/// disable request-body logging, tracing and persistence at every HTTP/proxy boundary.
public struct IdentityIntrospectionRequest: Content, CustomStringConvertible,
    CustomDebugStringConvertible, CustomReflectable {
    public let realm: IdentityRealm
    public let token: String

    public init(realm: IdentityRealm, token: String) {
        self.realm = realm
        self.token = token
    }

    public var description: String { "IdentityIntrospectionRequest(realm: \(realm.rawValue), token: [REDACTED])" }
    public var debugDescription: String { description }
    public var customMirror: Mirror {
        Mirror(self, children: ["realm": realm.rawValue, "token": "[REDACTED]"])
    }
}

/// Minimal result of authoritative token AND current account checks.
/// This value is not itself proof: only accept it from an authenticated trusted issuer.
/// No name, email, phone, token, or reservation-tenant permissions are included.
public struct IntrospectedIdentity: Content {
    public let realm: IdentityRealm
    public let subjectID: UUID
    public let expiresAt: Date
    /// Current issuer role, not a reservation permission grant.
    public let role: String?
    /// Present only for partnerStaff; the issuer must verify partner activity.
    public let partnerID: UUID?
    public let mustChangePassword: Bool
    /// Client-only flags; nil means not applicable, never "verified".
    public let emailVerified: Bool?
    public let proxyAccount: Bool?

    public init(realm: IdentityRealm, subjectID: UUID, expiresAt: Date,
                role: String? = nil, partnerID: UUID? = nil,
                mustChangePassword: Bool, emailVerified: Bool? = nil,
                proxyAccount: Bool? = nil) {
        self.realm = realm
        self.subjectID = subjectID
        self.expiresAt = expiresAt
        self.role = role
        self.partnerID = partnerID
        self.mustChangePassword = mustChangePassword
        self.emailVerified = emailVerified
        self.proxyAccount = proxyAccount
    }
}

/// Inactive results deliberately reveal no subject, realm, or reason. Active means
/// the issuer checked expiry/revocation and current account/partner activity, not
/// that the caller is authorized to perform a reservation action. Do not cache
/// beyond policy or token expiry; revocation freshness is a caller responsibility.
public struct IdentityIntrospectionResponse: Content {
    public let active: Bool
    public let checkedAt: Date
    public let identity: IntrospectedIdentity?

    private init(active: Bool, checkedAt: Date, identity: IntrospectedIdentity?) {
        self.active = active
        self.checkedAt = checkedAt
        self.identity = identity
    }

    public static func inactive(checkedAt: Date) -> Self {
        .init(active: false, checkedAt: checkedAt, identity: nil)
    }

    public static func active(identity: IntrospectedIdentity, checkedAt: Date) -> Self {
        .init(active: true, checkedAt: checkedAt, identity: identity)
    }

    private enum CodingKeys: String, CodingKey { case active, checkedAt, identity }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let active = try container.decode(Bool.self, forKey: .active)
        let identity = try container.decodeIfPresent(IntrospectedIdentity.self, forKey: .identity)
        guard active == (identity != nil) else {
            throw DecodingError.dataCorruptedError(forKey: .identity, in: container,
                debugDescription: "Identity must be present exactly when active is true")
        }
        self.init(active: active, checkedAt: try container.decode(Date.self, forKey: .checkedAt), identity: identity)
    }
}
