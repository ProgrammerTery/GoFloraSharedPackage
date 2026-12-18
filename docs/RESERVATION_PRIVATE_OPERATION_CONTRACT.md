# Minimal private operation DTO checkpoint

These additive DTOs describe only the trusted operations currently provided by
`PrivateReservationOperations.recordConsent` (Int64 version result) and
`confirmDirect` (UUID booking result). DTO availability does not register a route,
prove credential provisioning, or implement a customer terms-presentation flow.
Default-deny deployment/feature gates remain outside this package.

## Single idempotency source and scope

Tenant, request and revision UUIDs are path resource selections. A tenant path value
is untrusted scope, not membership: the service must validate the current identity
and the transaction's tenant/action grant. Actor/realm/timestamps are server derived.

Both request bodies contain exactly:

```json
{"operationID":"11111111-1111-4111-8111-111111111111","expectedVersion":"9007199254740993"}
```

The body `operationID` is the one idempotency identity for this narrow boundary.
Do not accept an independent `Idempotency-Key` header. This explicitly differs from
the earlier broad operations **proposal**; that proposal did not implement a contract.
The HTTP adapter must reject competing idempotency/authority inputs rather than
silently choose one. Database authorization/audit retains operation type, tenant,
request/revision, actor and expected version; changed-payload reuse conflicts.
Replays require fresh authentication/current grant and return the original business
result when the backend accepts replay. They are not a way around revoked access.

`expectedVersion` is an ASCII canonical decimal **string**, `0` through
`9223372036854775806`, avoiding JS number precision loss and allowing one increment.
Reject numbers, signs, whitespace, leading zeros, exponent/decimal notation and
out-of-range values. `ReservationConsentRequestDTO` and
`ReservationDirectConfirmationRequestDTO` validate constructor and decoder inputs.
Unknown or authority-shaped body fields are rejected, not used or ignored.
Foundation JSONDecoder can collapse duplicate keys; the HTTP boundary must enforce
raw duplicate-key rejection separately. These DTO tests do not claim to do that.

## Receipts and meaning

- `ReservationConsentReceiptDTO`: operationID, requestID, revisionID, resultingVersion
  (canonical decimal string, permitting Int64.max as a resulting value). This is
  committed consent recording, not a booking or proof the UI presented those terms.
- `ReservationDirectConfirmationReceiptDTO`: operationID, requestID, revisionID,
  bookingID. No unreturned current version, timestamp, actor, status, replay flag or
  payment result is invented. Direct local **no-payment** scope only; paid and
  managed/external confirmation remain gated.

Never generate a success receipt before the trusted operation commits successfully.
Receipts are original operation projections, not authoritative current-state reads.
No new receipt-read endpoint or full reconciliation workflow is promised here.

## Safe errors

`ReservationOperationErrorDTO` encodes only `code` and optional valid UUID
`operationID`. Codes: invalidRequest, unauthenticated, forbidden, conflict,
inventoryUnavailable, identityUnavailable, unavailable, outcomeUnknown.
No free-text backend/SQL/provider error field is available for accidental forwarding.
The adapter owns reviewed HTTP mappings and fixed safe presentation copy.
An identity outage is not an inactive user or invalid credential. Resource denial
must not leak another tenant's existence. Unsupported workflows stay unavailable.

A mutation timeout/outcomeUnknown is not proof of rollback. Preserve the original
operation identity and body; do not automatically submit a new operation UUID.
Any authorized reconciliation/replay uses current backend capability; no automatic
retry or retryability guarantee is supplied by these DTOs.

## Tests and remaining gates

Serialization tests cover exact body/receipt/error keys, Int64/JS precision boundaries,
canonical version validation, missing/invalid fields and unknown authority inputs.
They do not verify live credentials, HTTP routing/statuses, duplicate raw keys,
CSRF, server tenant/actor authorization, terms presentation, database persistence,
stock allocation or provider payments. Those remain service/integration gates.
