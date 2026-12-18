# Candidate initial intake operator context

`ReservationInitialIntakeOperatorDTO` matches the separately scoped initial-intake reader, not the existing offer projection. Exact fields: schemaVersion 1, contextKind uninitializedManagedIntake, tenantID, requestID, currentVersion canonical decimal string below Int64.max, requestState processing, requestedIntent and initialQuoteBlockers. No missing/null base revision is interpreted: base and current revision fields are absent by design. Unknown/missing fields or contradictory discriminators are rejected.

`ReservationRequestedIntentDTO` contains only the stored five-field business intent: productKind, destination, timeZone, quantity, typed schedule. It has no intake operationID, customer identity or actor. Schedule/quantity retain intake semantics: desired accommodation dates and room quantity, or desired tour/activity times and participant quantity. These are not allocations, availability claims or quoted terms. Destination is authored free text and may contain personal information; the whole projection is not PII-free and must not be logged.

The reader rejects initialized, nonprocessing, non-intake and conflicting existing offer/booking/payment contexts rather than returning a contradictory initial context. Blockers are an empty array or unique operationRecoveryRequired. This coarse hint reveals no other actor's operation handle or identity. It is advisory; absence does not grant mutation permission, and commands revalidate transactionally. No policy, base revision, price, payment identifier or customer profile is fabricated.

DTOs do not activate a route. Scoped authorization, duplicate-key rejection, current identity/grants and race checks remain backend responsibilities. Existing operator and prepared lifecycle contracts remain unchanged.

Producer evidence: `postgres-initial-intake-reader.json` and `postgres-initial-intake-reader-blocked.json` are genuine synthetic candidate017 SQL-function exports from an isolated database. Tests crossdecode both, assert empty versus recovery-required blockers, and round-trip request/version/typed requested schedule. They are not handwritten response examples or proof of deployed access controls.

An additional genuine candidate017 slot-intent fixture, `postgres-initial-intake-reader-slot.json`, verifies the requested experience-slot branch without fabricating an allocated slot ID.
