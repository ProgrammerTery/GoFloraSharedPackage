# Candidate presentation DTO checkpoint

These additive, unexposed types match the candidate backend schema in
`GoFloraReservation/Service/Persistence/Candidates/008_customer_presentation.sql`.
That candidate is not part of the normal migration chain. No old offer is backfilled,
no existing consent DTO is weakened, and no customer UI or production route is claimed.
The earlier proposal remains design history; this checkpoint describes actual DTO code.

## Immutable authored content

`ReservationCustomerPresentationDTO` parses schema version 1. All fields are required:
presentation/tenant/request/revision/listing identity; captured version; listing kind,
title, description; explicit IANA time zone and units; tagged stay or slot schedule;
total; inclusions; payment terms; cancellation reference/full text; workflow policy
reference/modes/payment requirement; offer expiry.

Commercial values are supplied explicitly to the trusted authoring operation, never
inferred from `payment_requirement`, arbitrary legacy JSON, or defaults. Existing
catalog/binding/policy/expiry values are copied authoritatively at creation. GoFlora
may set or revise the final quoted price after sourcing per the owner's decision:
a changed price requires a new immutable offer/presentation and fresh customer
consent; preserve the prior history. This permission does not supply an amount,
fee, cancellation rule or offline-payment fallback.

Money `minorUnits` and version values are canonical nonnegative decimal strings,
not JSON numbers. Amounts fit Int64; currency is three uppercase ASCII letters and
exponent 0...6. These are wire-format bounds, NOT a supported-currency table or
proof that the currency/exponent pairing is commercially correct. The candidate backend now uses an immutable currency/exponent registry with no production defaults; its tests seed USD/2 only. Backend authoring must enforce policy consistency and complete accurate text.

Stay dates are real YYYY-MM-DD local dates with check-out after check-in. Slot/expiry
instants retain exact `YYYY-MM-DDTHH:mm:ss.SSSSSSZ` text, avoiding Swift Date precision
loss. Schedule variant must match listing kind. No implicit device time zone.
Unknown schema/keys, malformed binding, missing/blank required terms, invalid numeric
shape and invalid date/time/time-zone fields fail closed. PostgreSQL and platform
time-zone data sets can differ; unknown client zones must not become guessed offsets.

## Exact persisted bytes and digest

`ReservationPresentationEnvelopeDTO` wire fields are exactly `canonicalPayload`,
`digestAlgorithm`, `digest`, `expectedVersion`. `canonicalPayload` is a UTF8 JSON string
preserving the exact server-stored PostgreSQL jsonb-text bytes. The envelope retains
that string unchanged and exposes a parsed `.presentation` for full rendering;
`.presentation` is not a second serialized wire field.

Algorithm identifier is exactly `sha256-pg-jsonb-utf8-v1`; digest must be 64 lowercase
hex characters. The DTO validates shape only: it does **not** recompute SHA-256,
authenticate the producer, compare route ownership, assert expiry/freshness or prove
that a human saw terms. Never reconstruct a digest from DTO/JavaScript re-encoding.
Server consent compares the submitted digest with the immutable stored value under
authentication and scoped ownership/grant checks. Authenticated transport, complete
UI rendering, customer intent and database enforcement remain necessary.

Envelope payload cap is 128 KiB of UTF8, a defensive decoder bound; HTTP limits must
also bound escaped envelope bytes before decoding. JSONDecoder alone does not reject
duplicate raw keys. The trusted jsonb producer emits unique keys; the HTTP/untrusted
input boundary remains responsible for duplicate-key detection where required.

## New consent type, old paths unchanged

`ReservationPresentedConsentRequestDTO` contains exactly `operationID`, canonical
`expectedVersion`, `presentationID`, `presentationDigest`. No actor/time/price/terms
claims. Expected version must be below Int64.max so the transaction can increment it.
Existing `ReservationConsentRequestDTO` still accepts only its original two fields;
new presented bodies are rejected by that decoder. Activate the new operation only
with coordinated candidate migration/role/signature/adapter changes; never silently
send the new body to the old endpoint or treat old consent as presented consent.

This DTO layer does not turn a new consent digest into a booking, confirm an external
supplier, charge money, or validate provider settlement. Existing paid/managed gates
remain. Review SQL/runtime tests separately from shared serialization tests.

## Real producer fixture

`Tests/GoFloraSharedPackageTests/Fixtures/postgres-customer-presentation-v1.json`
is the actual synthetic private-PostgreSQL reader output supplied by the candidate
backend test run, not a handwritten Swift approximation. It contains explicitly
supplied synthetic USD/2 amount 1200 and synthetic cancellation/payment wording;
none of these are product defaults or approved real commercial terms. Random UUIDs
identify only temporary test rows. Fixture expiry is historical/fixed: decoder tests
check syntax/precision, not live validity.

An independent Python hashlib SHA-256 check verified the fixture digest against
`canonicalPayload.encode('utf-8')` when imported. Shared tests decode the actual
envelope and ensure those exact payload bytes survive an envelope encode/decode
round trip. This does not add digest verification to the production DTO itself.

Producer raw policy names are retained exactly, including policy combinations the
current SQL accepts. This is not a conversion through `ReservationBookingPolicy` or
endorsement of every combination as commercially coherent. Authoring and workflow
policy validation remain backend responsibilities.
