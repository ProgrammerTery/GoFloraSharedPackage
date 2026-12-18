# Immutable customer offer presentation and digest-bound consent

**Proposal only, 17 November 2026. No DTO, route, migration or executable behavior
is added by this document.** Coordinate with the reservation backend before code.
Existing `ReservationConsentRequestDTO` and its paths are unchanged in this proposal.

## Current truth and gates

The current immutable `offer_revision.material_terms` is opaque JSON. Direct-local
bindings establish listing/resource/date-or-slot/quantity correspondence, but do not
supply authoritative price, tax, cancellation or complete customer-facing terms.
Neither `payment_requirement = none` nor missing money fields proves a free booking.
Do not produce a successful presentation by inventing USD, a zero amount, free
cancellation, check-in time, payment deadline or an empty "accepted terms" paragraph.

A trusted versioned writer must receive and validate those commercial facts and
persist a complete immutable presentation before a customer read/consent flow exists.
Missing/incomplete legacy offers remain unavailable for that flow. Paid and managed
confirmation gates remain unchanged. A draft presentation schema does not make the
trusted writer, API, UI or consent journey implemented.

## Candidate envelope (all fields provisional pending schema agreement)

- `schemaVersion`: explicit supported version, initially proposed `1`.
- `presentationID`: stable immutable record ID, not a transient render ID.
- `requestID`, `revisionID`: exact authoritative request and immutable offer revision.
- `capturedRequestVersion`: canonical decimal string recording version at generation;
  not silently used as the latest optimistic concurrency precondition.
- `expiresAt`: authoritative offer expiry with explicit canonical UTC precision.
- `bookingPolicy`: shared per-listing confirmation/payment-timing snapshot when its
  semantics match actual stored policy; no guessed timing for instant mode.
- `terms`: strict customer-facing structure below, including exact immutable binding.
- `digest`: algorithm/version identifier and canonical digest value, computed by
  the trusted producer over a specified domain-separated payload.

An authenticated read may separately provide `currentRequestVersion` needed by the
command. If included, it is clearly read-time metadata rather than rewriting the
immutable presentation or invalidating its digest on unrelated state changes.
Do not include arbitrary workflow/actor/grant/provider evidence in customer terms.

## Candidate customer terms

### Product and fulfillment identity

Require supplied customer-facing booking-entity and product/property/activity labels
and meaningful description/inclusions/limitations. Labels are frozen with the offer;
a mutable current catalog title must not change what a customer accepted.
Show the actual material supplier/property identity when relevant to the customer's
choice, without exposing internal contact details or operational audit notes.
Current implementation scope is direct-local only. No managed-binding surrogate.

### Exact local binding

Use a tagged union, not independently nullable accommodation and experience objects:

- Accommodation: listing ID, stay resource ID, units, `checkIn` and `checkOut` local
  YYYY-MM-DD dates with half-open semantics, IANA time zone and explicitly supplied
  room/occupancy terms when applicable. Do not convert dates into UTC midnight.
- Tour/activity: product kind, listing ID, slot ID, units, exact start/end instants
  at the agreed persisted precision and explicit IANA time zone. Do not infer a
  venue zone from the viewer's browser or device offset.

Binding must be server-derived from the immutable validated persisted binding, not
rebuilt from caller IDs. Exclude inventory-bucket IDs, secret scope assertions and
raw SQL JSON. Product kind, exact units and date/slot fields must match the terms.

### Financial terms

Require an explicitly supplied exact total using existing `ReservationMoneyDTO`
(amountMinor/currency/exponent), supported currency and nonnegative bounded amount.
Specify what the total includes, any additional payable amount, taxes/fees and when
payment is due. Missing information must fail validation, not imply "included".
Any structured line breakdown must reconcile exactly to the total in one currency,
with an explicit rounding rule where relevant. Do not invent a line breakdown from
an opaque total. No floating-point or browser-calculated authoritative amounts.

A schema decision is needed on structured financial components versus authoritative
bounded text for the first gated slice. Either representation must be complete,
explicit and included in the digest. Provider settlement state is separate from
price/payment obligations; an expected price is not proof that money moved.

### Cancellation and material conditions

Require a stable policy/snapshot reference and the full supplied customer-facing
cancellation/refund/no-show conditions, including relevant deadlines, time zones,
fees and exclusions when applicable. A reference alone is insufficient for display;
a mutable URL cannot be the only accepted terms. Empty text is not a free-cancellation
policy. Plain terms text is not permission to calculate or execute refunds.

## Digest definition to settle before implementation

Recommended: persist exact, producer-created canonical presentation bytes, together
with a versioned schema/canonicalization identifier, and hash a domain-separated
payload binding presentation/request/revision IDs and every material displayed field.
The actual backend must select and test the algorithm (e.g. SHA-256) rather than
letting the client choose it. Include authoritative expiry and binding. Exclude the
digest field itself and explicitly defined read-time metadata.

Do not hash an incidental re-encoding: Swift JSONEncoder, PostgreSQL jsonb text and
JavaScript JSON.stringify can disagree on key order, number spelling, escaping and
date precision. Either return the persisted bytes under an agreed transport encoding
or specify/test canonicalization on both sides. Bound payload size before decode.
No normalization should collapse materially different text or quantities. Unknown
schema/algorithm, malformed digest or partial payload must fail closed.

The digest is not a signature, bearer credential, proof of rendering or proof of
user consent. HTTPS/authenticated issuer, correct ownership, revision checks and
explicit user action are still required. A client simply echoing a digest does not
prove it showed all terms; the actual UI must render the complete versioned structure.

## Additive consent command proposal

Use a new explicitly versioned request contract rather than weakening the old
strict body decoder. Candidate fields:
- `operationID`: existing sole idempotency identity.
- `expectedVersion`: canonical decimal current optimistic concurrency precondition.
- `presentationID` and `presentationDigest`: exact server-issued presentation accepted.

Path tenant/request/revision UUIDs remain untrusted resource selections and must match
the stored presentation and authenticated customer's current ownership/grant. No
caller actor, timestamp, price, acceptance snapshot, `verified` flag or new independent
idempotency header. Server snapshots accepted authoritative bytes/digest and actor/time.

Consent transaction verifies current revision/version, complete immutable presentation,
matching digest, expiry, exact binding/policy/terms, current authenticated owner/grant,
and idempotent payload equality. A material alternative requires a new revision and
presentation, hence fresh consent. Replays retain original accepted evidence and must
not become consent to a newer revision; current authorization still applies.

Migration/activation must coordinate legacy consent callers. If old signatures cannot
prove presentation-bound consent, gate them explicitly once the new boundary activates;
never silently upgrade legacy records into digest-bound acceptance. Keep unrelated
direct-confirmation wire contracts unchanged unless their backend contract changes.

## Verification before promoting to shared code

- Producer-generated fixtures for accommodation/tour/activity and supported schemas.
- Exact Int64 money/version round-trips above JavaScript safe-integer range.
- Explicit date-only/time-zone semantics and PostgreSQL-to-wire precision tests.
- Reject missing commercial terms, unsupported currency/exponent, inconsistent totals,
  blank cancellation terms, malformed mixed bindings and invalid dates/quantities.
- Digest fixtures across actual storage/producer/consumer boundary; tamper each
  material field, binding, expiry and revision; reject unknown algorithm/schema.
- Consent rejects mismatched presentation/digest, stale revision/version, expiry,
  wrong owner/tenant, revoked grant and changed-payload operation reuse.
- Replay yields original receipt/evidence; atomic failure leaves no partial consent.
- Actual UI complete terms rendering, no hidden material fields, accessible explicit
  acceptance, interrupted navigation, and no auto-consent after refresh/sign-in.

No tests were run for this documentation-only proposal. Existing operation/identity
contract tests do not establish a complete presentation or digest-consent workflow.
