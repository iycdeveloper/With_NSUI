# RO Access

RO Access (`lib/app/modules/ro_access/`) is the Returning Officer (RO) review
flow for Nomination submissions. Once nominations close, an RO is assigned a
set of candidates to review and Accept / On Hold / Reject. The module was
originally ported from the generic "With IYC" reference app's org-hierarchy
RO tooling and has since been reworked to fit Nomination's actual data model.

## Entry points

Opened from Home via `showRoAccessBottomSheet()`
(`lib/app/widgets/bottom_sheet/show_ro_access_bottom_sheet.dart`), which
offers three options:

- **Nomination** — the module described below.
- **Membership** — not implemented; shows a "Coming soon" message.
- **Complaints** — opens a WebView loading
  `https://api.iyc.in/ycea/ycea-api/service/nsui/api/v1.0/nComplaint.php?st=<STATE_CODE>`,
  where `STATE_CODE` comes from the RO's own `getRODetails.php` record.

Both **Nomination** and **Complaints** call `getRODetails.php` and check for
a non-null `response[0]['ID']` *before* doing anything else. If the check
fails, both show the same "You don't have RO Access — contact support"
dialog (`_showNoRoAccessDialog()` in the bottom sheet file). This is
intentional: keep both entry points behaving identically rather than one
showing an error snackbar and the other navigating to a blank page.

## Ballot types and the BALLOT/LEVEL distinction

Nomination has exactly four real levels, defined once in
`ro_access_controller.dart`'s `candidateLevelList`:

| Label | BALLOT value (RO filter) | LEVEL code (Nomination submit) |
|---|---|---|
| State President | `STATE PRESIDENT` | `10` |
| District President | `DISTRICT PRESIDENT` | `20` |
| College/University President | `COLLEGE` | `30` |
| State Committee | `STATE COMMITTEE`* | `50` |

**These are two different conventions on the same backend.** When a member
submits a nomination (`nominations_provider.dart` / `_phase2.dart`), the
payload's `"LEVEL"` field is the numeric code. When an RO searches for
nominations to review, `ro/getNomination.php`'s `"BALLOT"` parameter — and
the `"contesting_for"` field it returns — use the literal text name instead.
Do not assume one convention carries over to the other API on the same
feature; confirm against a live request/response.

\* `STATE COMMITTEE` is an unconfirmed guess at the exact string the backend
expects — verify with the backend team before relying on it.

Only the District President and College/University President ballots are
district-scoped (the filter screen shows a District picker); State President
and State Committee are state-wide.

### University/College picker

Shown only for the College/University President ballot, this is a **single
picker**, not a University→College cascade. It reuses the same live API
Nomination's own form uses (`ConstantApiRepo.getUniversityBallotApi(state,
district)`), and the selected item's `college_code` is sent as
`ASSEMBLY_CODE` in `getNomination.php` — not as a separate `assembly`
parameter. The old generic Assembly/Mandalam pickers (backed by an offline
electoral-boundaries DB) don't apply to any Nomination ballot type and were
removed from this screen.

## Access gating

`getRODetails.php` returns a list of records, e.g.:

```json
{"status":"SUCCESS","response":[{"ID":"2","FIRST_NAME":"Spurthi","STATE_CODE":"BR"}]}
```

A user is only treated as a registered RO if the call succeeds and
`response[0]['ID']` is present. `ROAccessController.hasRoAccess` captures
this (`null` while checking, then `true`/`false`); `ro_access_screen.dart`
shows a loading state, a "Contact support" state, or the real filter UI
accordingly. The bottom sheet performs the same check independently before
navigating at all (see Entry points above).

## Search results

Tapping Submit on the filter screen no longer appends results inline below
the form. On success with results, it pushes a separate
`RoNominationListScreen`; on no results (or an error such as
`error_code: 1000` "No data found"), it shows a "No data" popup instead.
This keeps the filter screen reusable for a follow-up search rather than
growing a long list underneath it.

## Nomination detail view

`nomination_detailed_page.dart` renders whatever fields are present on the
nomination object passed to it — **there is no separate detail-fetch API
call**; the detail screen receives the exact same map `ro/getNomination.php`
returned for that record in the list response. Fields are grouped into
compact "Status" and "Candidate Details" cards (one card per section, not
one per field) with empty values skipped automatically, except for fields
like Last Name that should always display (as `--`) even when empty, since
they're a signal to the reviewer rather than optional metadata.

`ro/getNomination.php`'s field set grew over the course of building this —
`email`, `id_value`, `student_id_value`, `course`, then `student_id_doc` /
`student_id_back` were all added by the backend on request. As of this
writing, still missing: `SOCIAL`, `AMOUNT`, `EDUCATION`, `ID_TYPE`,
`BLOOD_GROUP`, `BLOCK_CODE`/`BLOCK_NAME`, `BOOTH_CODE`, `POST`, and the
`BPL_CARD`/`CONVICT`/`CASE_PENDING` yes/no flags (only their doc links or
text equivalents come back). Re-check a live response before assuming this
list is still accurate — the backend has been actively iterating on this
endpoint.

## Known gap: the edit screen

The RO "edit nomination" screen (`ro_access_edit_screen.dart`,
`editInitcall` in `ro_access_controller.dart`) still assumes every
nomination has a matching District/Assembly/Mandalam entry in the generic
offline electoral-boundaries DB, which is never true for Nomination records
(a college name, or an empty string for State-level nominations, won't
match). The lookups were made crash-safe, but the edit entry point (the
pencil icon on the nomination list) was hidden rather than fully reworking
the screen's field visibility and validation for Nomination's real levels.
If edit is re-enabled, it needs the same ballot-aware rework the filter
screen already got.
