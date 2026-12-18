# Operator sourcing/quote authoring contract checkpoint

Status: additive candidate shared DTOs now match the coordinated managed quote-revision operation. No endpoint is enabled by these types. Existing managed presentation/consent/confirmation contracts remain unchanged. Scope is strictly revising an already initialized managed request, not creating its initial workflow/payment policy.

The owner permits GoFlora to set/revise the final quote after sourcing. That authority
does not specify prices, currencies, fees, cancellation rules or payment fallback.
An authored quote must therefore supply complete explicit terms, not use defaults
or reinterpret missing values as zero/free/refundable.

The shared/backend contract must jointly enforce:
- Authenticated operator and current tenant-scoped sourceRequest permission, derived
  server-side. Never accept actor/role/grant/identity timestamps or proof booleans.
- Path tenant/request selections are untrusted until authorized. Current customer
  ownership is retained; no caller customer/account or reassignment field.
- One operationID idempotency identity and canonical decimal expectedVersion.
  Changed-payload key reuse conflicts. Replay remains currently authorized.
- Required partner name and optional external reference. Operational partner identity
  is not a supplier user account. No invented external reference or proof upload.
- Explicit product/location/title/description, IANA time zone, units and typed
  accommodation dates/resource label or tour/activity instants.
- Explicit exact minor-unit decimal-string amount, currency/exponent, inclusions,
  payment terms, cancellation reference/full terms and expiry. Supported currency,
  policy selection and deadline bounds must be checked against trusted backend rules.
- Server-generated immutable revision/presentation identifiers, policy/binding
  association and digest. No caller-provided accepted snapshot or display digest.
- Atomic new revision/presentation, request version transition, operation receipt,
  actor audit and other required durable effects. Do not modify historical accepted
  bytes or transfer old consent to a revised price/supplier/date/terms selection.
- A quote-authoring receipt is not booking confirmation, provider availability,
  customer acceptance, checkout creation or payment settlement. Fresh customer
  consent to the exact new presentation remains required.
- Paid and external-fulfillment gates remain enforced. No local inventory is invented
  for the sourced partner and no offline-payment fallback is inferred.

## Matched request and receipt

`ReservationManagedQuoteRevisionRequestDTO` accepts exactly operationID,
expectedVersion, partnerName, optional externalReference, productKind, title,
serviceLocation, description, timeZone, units, schedule, total, inclusions,
paymentTerms, cancellationReference, cancellationTerms and expiresAt.

Tenant/request/baseRevisionID are path selections, not body authority. Schedule uses
the existing managed tagged stay/slot schema (no fabricated local IDs). Total uses
canonical string minorUnits plus explicit currency/exponent. Time instants retain
exact UTC six-fraction precision. Required terms are nonblank and bounded; numeric
bounds, real local dates, schedule/kind matching and IANA time zones are checked.
Unknown fields, including actor/customer/policy/generated IDs, are rejected. Raw
JSON duplicate checks and HTTP size bounds remain service responsibilities.

`ReservationManagedQuoteRevisionReceiptDTO` contains exactly operationID, requestID,
baseRevisionID, revisionID (the newly generated distinct revision), presentationID,
presentationDigest and canonical-string resultingVersion. No digest algorithm field
is added; the full presentation read retains the versioned algorithm. No booking,
customer consent, payment or provider verification success is implied.

The trusted transaction inherits locked current immutable policy and payment
requirement. Callers cannot downgrade a paid/review flow or choose a new initial
policy via this body. Scope/current version, generated IDs, currency registry,
expiry policy, fresh consent requirement, audit and idempotent replay are backend
responsibilities, not established by constructing a DTO.

This is not an initial quote operation for a policy-less request. No complete
production authoring flow, deployability or real payment capability is claimed.
