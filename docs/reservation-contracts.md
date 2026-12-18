# ReservationDTO foundation (draft)

Import `ReservationDTO`. This additive module is a first contract slice, not a complete booking API or a released wire specification.

It provides product categories (accommodation, tour, activity), exact monetary transport values, local-calendar accommodation stays, UTC experience departure instants and a tagged listing policy. Existing DTO modules are unchanged.

The policy shape currently represents the earlier confirmed instant and supplier-review options. New guidance adds GoFlora-mediated request acceptance and sourcing/rerouting alternatives. **This is not yet modelled by the policy enum**: request receipt/acceptance is not booking confirmation, supplier review must not be collapsed into GoFlora sourcing, and materially changed price/dates/experience require customer agreement. When no supplier is directly connected, GoFlora can book under itself using a trusted partner. Keep the customer-facing booking operator distinct from the internal fulfillment partner; direct supplier integration is not required. These relationships are deliberately not encoded yet. Resolve these distinctions before adopting/publishing the policy wire shape. No default confirmation policy is selected here. Pending requests do not block inventory by default; a hold applies only when explicitly specified. Confirmation must recheck capacity atomically. No inventory-hold contract is introduced in this draft.

`instant` has no payment-timing field; `supplierReview` requires `atRequest` or `afterApproval`. Unknown modes/timings and invalid combinations fail decoding rather than silently triggering a booking action. Adding future enum values requires a coordinated consumer compatibility review. These values do not authorize/capture funds or describe settlement.

DTO decoding does not replace domain validation. The future service must validate date syntax/calendar intervals and zones; supported currency/exponent and monetary bounds; identity/ownership; inventory; and policy combinations. ISO8601 encoding/decoding must be configured by clients for Date fields. Stay dates deliberately remain date-only strings, not UTC timestamps. Monetary integer values must stay within the agreed client JSON numeric precision limits; no currency or exponent defaults are inferred.

Deferred: listing CRUD, quotes, holds, booking requests/statuses, guest and tenant identity, pending-review inventory allocations, deadlines, cancellation/refund rules and complete errors. These need domain decisions and service contract review first. There are no database models, provider credentials, persistence dependencies or copied transport wire types.

Focused serialization tests cover keys, policy combinations, integer amounts, local dates, UTC instants and stable product enum values. They do not prove service business rules or integration correctness.
