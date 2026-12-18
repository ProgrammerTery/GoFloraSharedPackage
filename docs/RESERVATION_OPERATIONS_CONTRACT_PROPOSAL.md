# Reservation operations contracts: review proposal

**Status: UNIMPLEMENTED proposal, 17 November 2026.** This document adds no Swift
DTO, route, database schema, permissions, credential, or operational capability.
All names, fields, enums, limits and HTTP mappings below are provisional until
reconciled with the actual reservation backend and exercised by contract tests.
Do not build a production client against this document alone.

## Inputs and boundaries

Reviewed:
- GoFloraAdminOperations-reservation/docs/RESERVATION_INTEGRATION.md
- GoFloraReservation/RESERVATION_MICROSERVICE_PLAN.md
- Service/Persistence/MANAGED_EXTERNAL_GATE.md and ATOMIC_CONFIRMATION.md
- Existing SharedPackage ReservationDTO and IdentityDTO contracts.

AdminOperations owns operator presentation/BFF. Reservation owns durable state,
pricing, permission enforcement, workflow, audit and final confirmation. SharedPackage
owns eventual additive wire types. Transport owns existing opaque-token identity.
No transport trip/invoice DTO is a substitute for a reservation request or booking.
The first integration gate is authenticated **read-only queue/detail**, not mutations.
The AdminOperations feature stays disabled/unavailable until that gate passes.

Owner-confirmed semantics to preserve:
- Accepting a request into processing is not a confirmed booking and normally does
  not consume inventory. Instant/review modes remain configurable per listing.
- Accommodation, tours and activities are the first-release categories.
- Manually sourced fulfillment requires **partner name**; external reference is
  **optional**. Partner portal enrollment, uploaded proof, supplier booking ID and
  a second approver are not invented requirements.
- GoFlora is the customer-facing booking entity; actual fulfillment partner is a
  distinct identity. Staff-attested availability is not provider-API verification.
- Material alternatives need customer consent to the exact immutable revision.
- Payonify is the online provider. No offline payment fallback is assumed.

## 1. Authentication, scope and transport envelope

Proposed internal API group remains `/api/v1/reservation`; exact methods/paths await
backend review. Use independently validated admin identity plus an active local
reservation grant. A transport admin role alone grants no reservation access.
Derive actor subject/realm, allowed tenant scope and operation permissions on the
server. Never accept authoritative actor IDs, roles, `verified` flags or confirmation
timestamps from forms, headers supplied by browsers, or DTO bodies.

If an operator can select among tenants, any scope selector is an untrusted resource
selection; the server resolves and rechecks membership. It is never an authority claim.
Service authentication for introspection is separate from the forwarded user bearer.
No token enters URLs, HTML, audit records or logs. Agree date encoding and credential
forwarding with actual handlers; configure ISO8601 instants and UTC consistently.

Every response may carry a safe correlation identifier. Correlation does not confer
idempotency. Server actor summaries expose a stable internal reference and permitted
display label only where audit access allows it; never copy public profile/token DTOs.

## 2. Read-only queue proposal

Candidate type: `ReservationOperationsQueueQuery`:

| Candidate field | Proposed semantics |
| --- | --- |
| `limit` | Positive bounded size; provisional default 25, maximum 100, backend-owned constants. |
| `cursor` | Opaque continuation; binds authorized scope, filter/sort and snapshot semantics. Not an authorization token. |
| `productKinds` | Optional subset of existing `ReservationProductKind`. |
| `workflowStates` | Optional backend-defined allowlist; do not invent a complete lifecycle enum yet. |
| `createdFrom`, `createdBefore` | Optional bounded UTC interval, inclusive/exclusive respectively. |
| `publicReference` | Optional exact lookup; avoid broad guest contact/name search in first slice. |

Recommend cursor pagination with stable `(createdAt, requestID)` order, newest first.
Changing filters resets the cursor. Cursor expiry, concurrent inserts/updates and
snapshot consistency must be specified before implementation. Existing page-based
`PaginatedResponse` must not be silently relabeled as cursor pagination.

Candidate response: `ReservationOperationsQueueResponse`:
- `items`: authorized `ReservationOperationsQueueItem` array.
- `nextCursor`: absent/null at end; no invented `total` count.
- `generatedAt`, `correlationID`.

Candidate item: `requestID`, `publicReference`, `version`, `currentRevisionID`,
`productKind`, minimal requested product/schedule/quantity summary, `workflowState`,
`createdAt`, `updatedAt`, relevant deadline, `attentionReasons`, and `capabilities`.
Separate `fulfillmentStatus`, `paymentStatus` and `bookingStatus` where necessary;
no single green "accepted" badge may imply settled payment or final confirmation.
Include a booking reference only when an actual booking exists.

Do not expose guest contacts, supplier contacts, raw evidence or payment references
in the queue. A valid authorized empty `items` response means empty; unavailable,
forbidden, timed-out or malformed results must never turn into empty success.

## 3. Detail proposal

Candidate `ReservationOperationsRequestDetail` fields:
- Identity/version: `requestID`, `publicReference`, `version`, `currentRevisionID`,
  `createdAt`, `updatedAt`, authoritative workflow state.
- Immutable terms: original request reference; current selected revision, offer/quote
  and policy snapshot IDs; exact product, accommodation stay or experience slot,
  occupancy/quantity, inclusions, cancellation terms, price breakdown and expiry.
  Reuse `ReservationMoneyDTO`, `AccommodationStayDTO`, `ExperienceSlotDTO` and
  `ReservationBookingPolicy` where they match actual backend storage/presentation.
- `capacityBasis`: explicit local-allocation versus staff-attested-external basis;
  provisional tagged representation, not an implemented enum. Pending intake need
  not have either final-confirmation basis yet.
- Fulfillment: partner internal reference/name snapshot if selected, provenance,
  relevant attestation state and server timestamp. Optional external reference is
  detail-only and permission-controlled. No fabricated local allocation for external stock.
- Consent: selected revision ID, status (not recorded/current/declined/superseded as
  candidates), authoritative acceptance receipt/time and expiry where applicable.
  This is read-only consent visibility, not authority for an operator to consent.
- Payment summary: required timing, expected/settled amount and explicit status,
  reconciliation/exception indicators. Never card details, raw provider payloads
  or reusable payment credentials. No UI-authoritative calculation or settlement claim.
- `capabilities`: server-computed available actions and safe unavailable reasons.
- `audit`: bounded first page or separate authorized continuation, not unbounded history.
- Minimal customer/guest contact information only behind separately checked operational
  need and field-level permissions. Define retention/redaction before release.

Candidate actions: view, review, source, proposeAlternative, publishOffer,
recordPartnerConfirmation, confirmBooking, cancel, refund. These are permission
categories for review, not committed enum cases or enabled operations. Read permission
never implies mutation permission; capability flags are UI hints, rechecked on submission.

## 4. Mutation envelope proposal (later gate)

Each operation gets its own typed body, not `setStatus`/arbitrary patch JSON.
Common candidate inputs: `expectedVersion`, `revisionID`, operation-specific business
fields and bounded `reason` where required. Require an `Idempotency-Key` header with
an agreed format/length; do not duplicate independent keys in body and header.
No `actorID`, authoritative `tenantID`, `verifiedBy`, `confirmedAt`, `paymentSettled`
or permission flags are accepted as proof.

Suggested scope for idempotency records: authenticated tenant + operation + target
request + key, with original actor retained and authorized replay checks. Exact scope
must be matched to backend constraints, including behavior after a user's grant is
revoked. Canonically hash all semantic command fields; same key/different payload
returns conflict. New key does not override version, consent or uniqueness checks.

Candidate receipt `ReservationOperationReceipt`: `operationID`, `requestID`,
`revisionID`, resulting `version`, outcome, resulting workflow state, server
`recordedAt`, authorized audit event reference, optional actual `bookingID`, and
`correlationID`. A replay returns the same operation/business result, not a second
mutation. Current authoritative request state can be fetched separately.

A timeout means unknown outcome. Reconcile by the original key/operation receipt
through a scoped read; never retry with a new key merely because the UI timed out.
Receipt lookup must not expose another actor/tenant's operations. An authoritative
"not found" result must have defined consistency before a retry decision. Document
receipt retention and retry window rather than deleting deduplication history blindly.

### Operator-recorded partner confirmation

Candidate `RecordPartnerConfirmationCommand`:
- `expectedVersion`, `revisionID`, immutable selected binding/offer reference.
- `partnerName`: required, trimmed nonblank, bounded Unicode text. Snapshot the
  recorded name; a name is not unique identity or evidence of a registered account.
- `fulfillmentPartnerID`: optional existing internal partner reference, authorized
  and checked for consistency; otherwise server creates/resolves an operational
  partner identity under an agreed policy. Do not auto-merge by name alone.
- `externalReference`: optional bounded text; omitted/null valid. Blank handling
  must be consistent; recommend normalize blank to absent.
- Optional bounded notes/evidence reference only when supplied and authorized;
  never require uploaded proof to accommodate an absent external reference.
- An explicit operator affirmation of the displayed selected terms may be a UI
  action; it is not a `verified: true` proof accepted by the backend.

Derive confirming actor and timestamp from trusted auth/server clock. Persist the
staff attestation with exact partner-name snapshot, selected revision/binding and
provenance `staffAttested` (provisional spelling). Staff attestation does not establish
an API-verified supplier guarantee and cannot substitute for customer consent.

**Unresolved operation boundary:** whether this command records an intermediate
attestation or is part of the final confirmation command must be matched to the new
managed backend transaction. Final confirmation must atomically persist/consume the
appropriate authoritative attestation, validate current grant/consent/revision/payment,
record honest capacity basis, booking, audit/outbox and replayable receipt. Never
wire this proposal to the current generic caller-populated `verified_evidence` rows.

### Alternatives and consent

Candidate `ProposeReservationAlternativeCommand`: `expectedVersion`, `baseRevisionID`,
selected typed product/binding inputs and reason. Server validates and computes a new
immutable revision/quote/policy presentation; it does not accept client-computed totals
as authoritative. Retain original request and all superseded revisions.

Publish/deliver an offer only under the separately authorized workflow. Material
supplier/property/date/room/occupancy/activity/quantity/price/currency/cancellation-term
changes invalidate reliance on earlier consent. Customer acceptance/rejection must
come from the authorized customer flow, bound to exact presented revision/terms;
an operator cannot assert `customerConsented: true`. Revision expiry, changed terms,
revoked grants and payment consequences are checked again at final confirmation.
Do not auto-collect extra money after a material alternative without required consent.

## 5. Error and conflict proposal

Candidate safe envelope: `code`, `message`, `correlationID`, optional allowlisted
`fieldErrors`, optional `retryAfterSeconds`. No SQL errors, tokens, raw backend
payloads, guest data or private existence hints. Suggested HTTP mappings await handlers:

| Class | Candidate status | Required UI behavior |
| --- | --- | --- |
| Missing/invalid/expired/revoked identity | 401 | Discard protected data; safe sign-in flow. |
| No operation grant | 403 | No actionable controls; no hidden details. |
| Missing/inaccessible resource | 404 | Uniform authorized-scope lookup; choose/document existence policy. |
| Stale version/revision | 409 | Reload and reconfirm; never silently overwrite or auto-resubmit. |
| Idempotency payload mismatch | 409 | Retain original operation identity; no automatic new key. |
| Invalid bounded input | 422 | Map safe field errors, preserve nonsecret input. |
| Missing consent/ineligible transition/expired offer/capacity unavailable | 409 or 422 | Explicit machine codes; exact mapping decided with backend. |
| Rate limit | 429 | Respect retry guidance, maintain original operation identity. |
| Dependency unavailable/malformed upstream | 503 | Fail closed; not empty queue, inactive-account fiction or successful mutation. |

Internal PostgreSQL codes are implementation detail until safely mapped and tested.
No blanket retry of 409 or 5xx mutations; receipt reconciliation and policy decide.

## 6. Matching and acceptance checklist

Before converting any proposal into Swift contracts or HTTP handlers:
1. Backend and AdminOperations agree exact DTO names, methods/paths, date strategy,
   cursor semantics, null/omitted behavior, field limits, enum evolution and errors.
2. Prove introspection/service authentication, realm/subject/freshness validation,
   local tenant/action grants, field-level visibility and non-enumerating reads.
3. Match queue/detail projections to actual persisted states and immutable terms.
   Unknown states must fail safely or display non-actionable unknown, never infer success.
4. Match managed binding/capacity representation and transaction; preserve required
   partner name/optional reference. Paid confirmation remains gated until settlement
   uniqueness/consumption and Payonify reconciliation are implemented and verified.
5. Add contract fixtures, negative auth/cross-tenant tests, safe payload limits,
   pagination/concurrent change tests, expired and superseded consent tests.
6. Add mutation race/idempotency tests, stale/revoked grant tests, missing-reference
   success, blank-name rejection, spoofed-actor rejection, no fake external allocation,
   rollback on audit/outbox failure and ambiguous outcome reconciliation.
7. AdminOperations adds CSRF, durable sessions, escaped templates, safe return URLs,
   bounded API timeouts, unavailable/empty distinctions and repeated-submit/back/reload QA.
8. Keep flags off, no production calls or deployment; record coordinated commit/schema
   revisions and actual QA results before calling the integration operational.

This is documentation only. Existing focused DTO/persistence tests do not verify
these proposed operations, a working admin queue, or a production booking workflow.
