# Candidate managed operator quote read

`ReservationManagedOperatorQuoteDTO` matches candidate012 only, not a production endpoint or a complete sourcing UI. The service must authenticate the admin, resolve the tenant grant and enforce sourceRequest capability. IDs in paths or this document are not authority.

Exact outer fields are tenantID, requestID, currentRevisionID (required nullable), currentVersion (canonical decimal string), requestState (processing / awaiting_consent / confirmed), offer (required nullable existing managed presentation envelope), revisionBlockers (unique advisory enum array). Blockers are uninitialized, unsupportedCurrentOffer, confirmed, paymentReviewRequired. They are a point-in-time hint, not permission to write. Commands repeat checks transactionally.

When offer exists, its tenant/request/revision must match outer scope and its expectedVersion must equal currentVersion. The immutable payload capturedRequestVersion is deliberately separate and may be older. Expired offers remain readable for revision work. The payload contains editable quote terms and read-only inherited policy; clients must not send the whole read object as an authoring request. Only the explicit quote-revision request DTO is accepted for writing. No policy override, actor, customer profile, payment identifiers or audit log is included.

An uninitialized or unsupported request may lack an offer. This read does not enable initial quote creation, invent commercial defaults or authorize settlement handling. Explicit price/currency/exponent, payment terms and cancellation terms are retained exactly. A changed quote produces a new immutable revision requiring fresh consent; it never mutates the old snapshot.

The nested canonicalPayload string preserves exact producer bytes. DTO parsing does not itself authenticate or hash the payload; service adapters must verify its digest. JSONDecoder cannot detect duplicate raw JSON keys; the HTTP boundary scanner remains required. Advisory blocker/state combinations are interpreted by the backend, not reconstructed by client guesses.

## Producer evidence

Synthetic isolated PostgreSQL candidate012 reader fixtures are checked in as `postgres-managed-operator-projection-v1.json` and `postgres-managed-operator-uninitialized-v1.json`. These were exported by the backend regression, not handwritten DTO output. Shared tests decode both and preserve canonicalPayload through an outer round trip. Independent SHA256 over the projection's exact UTF-8 canonicalPayload matched its digest. Candidate011's successful author receipt likewise crossdecodes from `postgres-managed-author-receipt-v1.json`. These fixtures prove format compatibility, not production authorization or readiness.

Structural invariants match candidate012: null current revision requires a null offer and the uninitialized blocker; a nonnull revision with no supported offer requires unsupportedCurrentOffer. Present offers exclude both blockers. A confirmed request must carry confirmed, but the reverse is not enforced because an existing booking also adds that blocker defensively. A presentation's captured version cannot exceed the live request version. These are consistency checks, not a substitute for backend authorization or fresh transactional checks.
