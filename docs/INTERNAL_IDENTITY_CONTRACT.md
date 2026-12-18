# Internal identity introspection contract

`IdentityDTO` is an additive wire-contract module. It is not a public endpoint, an
issuer, a verifier, or a reservation authorization policy. Existing DTOs are unchanged.

- Request: explicit `realm` (`admin`, `client`, `partnerStaff`) and opaque `token`.
  The issuer must check exactly that realm, never opportunistically try other realms.
- Authenticate and authorize the calling service separately. Default deny when
  service authentication is unconfigured. No credentials are provisioned here.
- Transport validates token expiry/revocation and current account state before
  returning `active`. Partner staff additionally requires current active staff and
  partner. Inactive results contain only `active: false` and `checkedAt`; no reason
  or identity, preventing account-state enumeration through response bodies.
- Active identity contains `realm`, `subjectID`, `expiresAt`, `mustChangePassword`,
  optional issuer `role` and `partnerID`, and client-only `emailVerified` and
  `proxyAccount`. Client issuers must supply actual Boolean flags. Other realms
  omit client flags. `partnerID` is present only for partner staff. A pending
  password change is not automatically an inactive token, but must restrict actions.
- Consumers must authenticate the issuer, compare returned realm against requested
  realm, enforce required realm-specific fields, check expiry/freshness, and apply
  their own reservation membership and action authorization. Issuer roles and
  partner IDs must not become implicit reservation-tenant or administrator grants.
  Missing flags never mean verified. Do not infer a nonexistent `isBlocked` field.
- `checkedAt` is generated after the authoritative lookup. Caching must not bypass
  the agreed revocation window; token expiry is an upper bound, not cache policy.
- Use HTTPS and request bodies, not URL/query tokens. Disable body logging/traces
  at clients, server, proxies, error reporters and persistence. Request descriptions
  and reflection redact the token, but JSON serialization and `.token` necessarily
  contain it. Do not persist or echo requests. Protect response subjects as personal
  data; responses contain no names, contact details, tokens or other secrets.

Wire dates use the application's explicitly configured Codable date strategy;
consumers and issuer must agree the strategy before exposing a route. The DTO does
not choose a runtime strategy. Malformed active/identity combinations are rejected
by decoding. Service-auth failures and issuer outages must fail closed, not be
cached or misreported as an authoritative inactive-account decision.
