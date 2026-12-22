# FAIR Station publication leads in RAMS (Part 5)

Status: draft for v1, product decisions settled 18 Dec 2026 · Issue: CDLUC3/ngRAMS#272 · Pairs with: *FAIR Station outputs discovery: UI/UX Overview*

## 1. Summary

FAIR Station finds research outputs (papers, datasets, theses…) that probably came from work at a reserve, scores them, and **stores the leads and every decision on them**. RAMS is the place where people review them: **Annual Report → Part 5 (Publications)** reads the reserve's leads from FAIR Station's API and replaces the current Zotero instructions, which shrink to a collapsible "how to access Zotero" section. A reviewer **confirms** or **dismisses** each lead, and RAMS sends that decision straight back to FAIR Station. FAIR Station then writes confirmed outputs to the reserve's Zotero library. Once a month, RAMS emails each pilot reserve's opted-in staff about new leads.

**RAMS stores almost nothing about this:**
- a pilot flag on reserves;
- two per-person flags (who can review, who gets emails);
- `Log` rows for decisions.

Lead data and decisions live only in FAIR Station.

Until FAIR Station's API exists, RAMS uses a fake client. It serves `spec/fixtures/files/fair_station/leads_response.json`, which **is the API response** defined in §5. The FAIR Station developer writes the real HTTP client when the API is ready (D20).

## 2. Scope

### In v1
- Replace the Part 5 content with the leads interface for reserves where `leads_enabled` is on.
- Tabs: **To review**, **Deferred**, **Confirmed**, **Dismissed**.
- **Defer** ("Decide later"), with an optional note, available to anyone at the reserve (D15).
- Lead cards: collapsed view with the strongest reason, and an expanded view with all the evidence.
- Confirm (with a project choice), dismiss (with an optional reason), and restore from Dismissed.
- Per-person flags for reviewing and for email.
- A monthly new-leads email, sent by a RAMS task that runs on a schedule (§10).
- A collapsible "how to access Zotero" section on Part 5 (D1).
- `Log` rows for decisions.
- A FAIR Station client interface and a fake client backed by the fixture. The real HTTP client follows from the FAIR Station developer (D20).
- An error state for when FAIR Station is unavailable.

### Not in v1
- Bulk actions, filters and sort controls.
- Any RAMS table for leads or decisions.
- Any RAMS API endpoint for FAIR Station. RAMS only calls FAIR Station, including for the email (§10).
- Writing to Zotero from RAMS (FAIR Station does this).
- Managers adding outputs in RAMS (they keep using Zotero; Part 5 shows how to reach it).
- Undoing a confirm from RAMS.
- Merging duplicate leads.
- Notifying anyone when a lead is deferred (D15).
- A screen for turning leads on for a reserve (D19).
- Showing decision `Log` rows anywhere in the RAMS UI (§11).
- Fake lead data on any shared server (D19).

## 3. Decisions log

| # | Decision |
|---|---|
| D1 | The leads interface **replaces the Part 5 directions**. The Zotero URL, login and password move into a **collapsible "How to access Zotero" section** below the leads, closed by default, so managers can still add outputs FAIR Station missed (§9.1). The `zotero_*` columns on `reserves` **stay**: they're still edited on Reserve Info → Reserve details (`reserve_details_controller.rb`). (The Flex Zotero report doesn't read them; `ZoteroPublicationPresenter` hard-codes group ids.) Reserves without `leads_enabled` keep the current Part 5 page. |
| D2 | Approving Part 5 (`annual_reports.part_5_approved`, Administrator only, D18) stays, but as a **UCOP sign-off strip at the bottom of the page** with its own heading and button, not a tick box and Submit (21 Dec 2026). Submit looked like it submitted every decision on the page, when each one saves as soon as it's made. Reserves without leads, and the other report parts, keep the tick box and Submit. |
| D3 | Leads are **not tied to a report year**. Part 5 shows the reserve's current leads whichever fiscal year is open. Approving Part 5 for a year means the Administrator has worked through the leads available when they signed off. It doesn't require To review to be empty. Because of this, the fiscal year picker sits in the sign-off strip (§9.1). |
| D4 | **`reserve_personnel.review_publication_leads`** is set in Reserve Info → Staff and Notifications, as a checkbox below Role title in both the new and edit forms, shown only when the reserve has `leads_enabled`. (The staff form has no Role field: everyone added through it gets the database default, Administrator.) It's on for Administrators: existing ones through a backfill, new ones when `ReservePersonnelForm` creates them as Administrators. Changing someone's role later doesn't change the flag; whoever edits staff ticks or unticks it in the same form. Other personnel see leads read-only, apart from deferring (D15). Super admins can act on any reserve. |
| D5 | **A confirm can't be undone from RAMS.** It can still be corrected outside this screen, so the confirm window doesn't warn that it's permanent; it says what happens next (§9.4). Dismissed and deferred leads can be sent back to To review. |
| D6 | On confirm, the reviewer can link the lead to: a project FAIR Station suggested; any project with at least one visit at the reserve; any project that chose this reserve on page 5 of project creation; or **No project (reserve-level)**. The page 5 choice comes from **`mm/proposed-projects`** (`ProjectReserveInterest`, `Project#reserve_interests`), which hasn't merged yet, so that group is added after it merges (D21). |
| D7 | Dismissing takes one click, with an **optional** reason (`not_this_reserve`, `duplicate`, `not_research_output`, `other`) and a note. The reason can only be picked right after dismissing (§9.5), not later from the Dismissed tab. |
| D8 | **RAMS shows exactly what FAIR Station returns.** FAIR Station applies the cap of **30 pending per reserve**, the minimum score, and the Zotero exclusion. To review is always the **current** top 30: a lead nobody acts on can drop out when stronger ones arrive. A lead someone wants to keep should be deferred (D15). |
| D9 | Duplicate leads for works without a DOI are accepted in the pilot; managers dismiss them as `duplicate`. |
| D10 | **FAIR Station owns all lead and decision data.** RAMS reads leads and writes decisions through FAIR Station's API, and doesn't cache or copy them. |
| D11 | RAMS stores only: `reserves.leads_enabled` and `reserves.publication_lead_excluded_kinds` (D14); `reserve_personnel.review_publication_leads` and `receive_publication_leads_email`; and `Log` rows for decisions. FAIR Station keeps track of which leads have been emailed (`notified_at`, §5.5). |
| D12 | If FAIR Station is down or slow, Part 5 shows "Couldn't load publication leads. Try again later." The sign-off strip and the Zotero section still work. |
| D13 | **The new-leads email is in v1.** It follows the existing pattern (a `ManagerMailer` email and a `receive_*_email` flag). A RAMS rake task, run **monthly** by the scheduler on the production server, asks FAIR Station for leads nobody has been emailed about, emails each reserve's opted-in staff, then tells FAIR Station they were emailed (§5.5, §5.6, §10). |
| D14 | **Each reserve chooses which kinds of output it sees** (articles, books, theses, datasets…). The setting is stored in RAMS on `reserves`, so it applies to everyone at the reserve and persists between visits. RAMS sends it with every leads request, and **FAIR Station filters before the cap**, so the 30 are all kinds the reserve wants. It's set in **Reserve Info → Publications**, not on Part 5 (21 Dec 2026), and like the rest of Reserve Info, **only Administrators at the reserve and super admins can change it**. All kinds are shown by default. |
| D15 | **Defer.** Any reserve personnel can move a pending lead to **Deferred** with an optional note (e.g. "Not sure. Pat, can you check?"). This lets a manager who isn't comfortable deciding hand a lead to a colleague who is. Deferred leads: stay until someone decides, whatever their score; **don't count toward the 30**; show who deferred them, when, and the note. Only people with `review_publication_leads` can confirm or dismiss. Anyone who can defer can also send a deferred lead back to To review. Editing a deferral note replaces it, and the card then shows the editor as "Deferred by". **Nobody is notified** when a lead is deferred; colleagues see the note on the Deferred tab. |
| D16 | Confidence badges read **Strong match** (`confidence: "high"`) and **Possible match** (`"review"`). The spec's earlier "Needs review" clashed with the To review tab. |
| D17 | **Only dismissing takes a note, not confirming** (21 Dec 2026). A dismissal needs explaining to colleagues; a confirmation doesn't. The note shows on the Dismissed card (§9.2). |
| D18 | **Part 5 approval stays Administrators only**, as today: `ReportsController` runs `is_administrator!` on `update` with no super-admin bypass. Super admins can review leads but can't sign Part 5 off, so they don't see its button. |
| D19 | **Rollout.** Demos run locally with the fake client, and fake data never appears on a shared server. RAMS production keeps `leads_enabled` off until FAIR Station has a production environment; then a developer turns it on for chosen reserves by console or SQL. There's no screen for it. |
| D20 | **The FAIR Station developer writes `FairStation::HttpClient`** (§7) once their API is up. Until then RAMS ships with only the fake client, and shared servers show the error state. |
| D21 | **Build without `mm/proposed-projects`.** The RAMS branch starts from main. The page 5 project group (D6) is added in a follow-up commit once that branch merges. Both branches change the Staff and Notifications files, so whichever merges second resolves a small conflict. |

## 4. Architecture

```
RAMS (Part 5)                                         FAIR Station
─────────────                                         ────────────
page load / tab switch ──GET  /api/v1/reserves/:id/leads?status=…──▶  leads + decisions
confirm modal / server check ──GET /api/v1/leads/:match_id?rams_reserve_id=──▶  one lead
confirm / dismiss / restore ──POST /api/v1/leads/:match_id/decision──▶  stores decision
                                                                        → writes Zotero (confirmed)

RAMS monthly email task
monthly (scheduler) ──GET  /api/v1/reserves/:id/new_leads──────────▶  leads not yet emailed
after sending ────────POST /api/v1/reserves/:id/new_leads/notified──▶  sets notified_at
```

- Page calls run synchronously in the request. The email task runs from the server's scheduler (§10). No job backend is needed.
- RAMS checks permissions and works out which projects are eligible. FAIR Station checks state transitions and handles two reviewers acting at once.
- `FairStation::Client` is an interface with three implementations:
  - `FairStation::FakeClient` (development and test) serves the fixture and keeps decisions in a `tmp/` file in development and in memory in tests (§7).
  - `FairStation::HttpClient` (the real one, written by the FAIR Station developer, D20) builds **its own Faraday connection**. It does **not** use `ExternalApis::HttpClient`, which hard-codes 60s/30s timeouts, retries POSTs up to 6 times, and swallows errors as nil.
  - `FairStation::UnavailableClient` always raises `Unavailable`.
- `FairStation.client` chooses as follows:

  | Environment | `FAIR_STATION_API_URL` set | Not set |
  |---|---|---|
  | development | `HttpClient` | `FakeClient` |
  | test | (specs inject the client) | `FakeClient` |
  | dev_server, staging, production | `HttpClient` | `UnavailableClient` |

  Outside development and test, **fixture data is never shown**: a missing URL just gives the error state. Nothing breaks at boot.

  **Until `HttpClient` exists (D20), every "`HttpClient`" cell gives `UnavailableClient`**, so setting the URL anywhere shows the error state rather than fixture data. In development, `FAIR_STATION_FAKE=unavailable` also gives `UnavailableClient`.
- **FAIR Station has no production environment yet**; its pipeline only builds dev and staging. Rollout (D19):
  1. Demo locally with the fake client.
  2. Integration-test RAMS staging against FAIR Station staging once the API and `HttpClient` exist (set `FAIR_STATION_API_URL` there).
  3. Turn `leads_enabled` on for chosen production reserves only once FAIR Station production exists. Until then the code ships to production with leads off everywhere.

## 5. FAIR Station API contract (the JSON)

Auth: `Authorization: Bearer <token>`. RAMS reads the token from `FAIR_STATION_API_TOKEN` and the base URL from `FAIR_STATION_API_URL`; document both in `docs/startup_env_variables.md`.

### 5.1 `GET /api/v1/reserves/:rams_reserve_id/leads?status=pending|deferred|confirmed|dismissed&page=1&per_page=30&exclude_kinds[]=…`

- `status=pending` returns FAIR Station's top 30 (D8), ordered by score desc.
- `deferred` returns every deferred lead, **not capped**, ordered by `deferred_at` desc and paged. These leads are never in the pending list.
- `confirmed` and `dismissed` return **only decisions made through RAMS** (those with `decided_by`), ordered by `decided_at` desc and paged. **They don't expire:** FAIR Station keeps returning them, and finding a dismissed output again doesn't put it back in the pending list. Only a restore does (§5.3).
- **All three statuses exclude candidates with `zotero_seed` evidence.** A trusted Zotero import auto-confirms its items with no reviewer: Quail Ridge alone has ~140. Without this rule they would fill the Confirmed tab.
- **`exclude_kinds[]`** (optional, repeatable) holds FAIR Station `Output::KINDS` values to leave out. It applies to **pending** (before the minimum score and the cap: a reserve that excludes articles still gets up to 30 leads of the kinds it wants) and to **deferred**. Confirmed and dismissed are never filtered, because decisions already made stay visible. Unknown values are ignored.
- `meta.counts` uses the same rules (`counts.pending` reflects `exclude_kinds`). `counts.pending` is the number **after** the cap and minimum score, so at most 30. It's what the tab label shows.
- `meta.exclude_kinds` echoes the kinds that were filtered out.
- **The fixture `leads_response.json` is the `status=pending` response.**

```jsonc
{
  "data": [ {
    "match_id": 9001,                 // FAIR Station CandidateMatch.id
    "status": "pending",              // "pending" | "deferred" | "confirmed" | "dismissed"
    "score": 0.92,                    // 0..1, ordering only; never shown
    "confidence": "high",             // "high" | "review"
    "first_found_at": "ISO8601",      // CandidateMatch.created_at
    "last_seen_at": "ISO8601",        // newest MatchEvidence.retrieved_at
    "output": {
      "kind": "article",              // one of FAIR Station Output::KINDS (19 values; unknown → "other")
      "title": "…",                   // never null: untitled outputs aren't returned
      "venue": "…" | null,
      "published_year": 2025 | null,
      "published_on": "YYYY-MM-DD" | null,
      "doi": "10.…" | null,
      "url": "https://…" | null,      // https://doi.org/<doi>, or the OpenAlex record (https://openalex.org/W…) when there's no DOI
      "authors": [ { "name": "…", "orcid": "…" | null } ]   // may be empty; when evidence rows disagree, from the newest retrieved_at
    },
    "projects": [ { "rams_project_id": 123, "title": "…" } ],   // suggested; may be several, or empty when only the reserve matched
    "evidence": [ {
      "signal": "pi_orcid",           // §5.4
      "points": 30,                   // weight; highest = headline reason
      "rams_project_id": 123 | null,
      "source": "FAIR Station Matching" | "openalex",   // shown to people as sent; "FAIR Station Matching" = found through DMP Works
      "details": { … }                // shape depends on signal, §5.4
    } ],
    "deferral": null | {              // set while status is "deferred"
      "note": "Not sure. Pat, can you check?" | null,
      "deferred_by": { "rams_user_id": 14, "name": "…" },
      "deferred_at": "ISO8601"
    },
    "decision": null | {              // null while pending or deferred (and after a restore)
      "status": "confirmed" | "dismissed",
      "rams_project_id": 123 | null,  // null = reserve-level
      "dismiss_reason": "duplicate" | null,
      "note": "…" | null,             // dismissed only; null when confirmed (D17)
      "decided_by": { "rams_user_id": 12, "name": "…" },
      "decided_at": "ISO8601",
      "zotero_status": "queued" | "added" | "failed" | null   // optional; confirmed only. RAMS doesn't display it in v1
    }
  } ],
  "meta": {
    "reserve": { "rams_reserve_id": 27, "name": "Quail Ridge Reserve" },
    "status": "pending",
    "counts": { "pending": 8, "deferred": 0, "confirmed": 0, "dismissed": 0 },   // for the tab labels
    "page": 1, "per_page": 30, "total_pages": 1,
    "generated_at": "ISO8601"
  }
}
```

### 5.2 `GET /api/v1/leads/:match_id?rams_reserve_id=27`

Returns one lead, in the same shape as an item in §5.1 `data`, whatever its status and whether or not it's still in the top 30. Returns 404 if it's unknown or belongs to another reserve.

RAMS uses it to:
- open the confirm modal (suggested projects, headline evidence);
- check the chosen project against the lead's **real** suggested projects in `PublicationLeadConfirmForm`, rather than trusting ids posted back from the browser.

### 5.3 `POST /api/v1/leads/:match_id/decision`

Request:
```json
{
  "rams_reserve_id": 27,
  "status": "confirmed",
  "rams_project_id": 90001,
  "dismiss_reason": null,
  "note": null,
  "decided_by": { "rams_user_id": 12, "name": "Pat Manager" },
  "exclude_kinds": ["software"]          // only so meta.counts in the response matches the reserve's filter
}
```

| `status` sent | Allowed from | Meaning |
|---|---|---|
| `confirmed` | pending | Confirm. Final. RAMS never sends a `note` with it (D17). |
| `dismissed` | pending | Dismiss. |
| `dismissed` | dismissed | Add or change the reason and note on an existing dismissal (the inline reason picker, §9.5). |
| `deferred` | pending | Defer (any reserve personnel). `note` holds the deferral note. |
| `deferred` | deferred | Change the deferral note. The new note replaces the old one, and `deferred_by`/`deferred_at` become the sender and now (D15). |
| `confirmed` | deferred | Confirm a deferred lead. Final. |
| `dismissed` | deferred | Dismiss a deferred lead. |
| `pending` | dismissed, deferred | Send back to To review (restore). |

Responses:
- `200` with `{ "data": <updated lead>, "meta": { "counts": { … } } }`. The lead has the same shape as §5.1, and the counts let RAMS refresh the tab labels without a second call.
- `409` with `{ "error": "already_decided", "lead": { … } }` when the transition isn't allowed. This covers two reviewers acting at once. RAMS shows "Already decided by NAME".
- `404` for an unknown match, or one belonging to a different reserve than `rams_reserve_id`.
- `422` for an invalid body.

- FAIR Station checks the transition **inside `candidate.with_lock`** (the same lock `SaveMatch` and `ScoreMatch` use). Without it, two reviewers acting at once could both get 200.
- FAIR Station records its review snapshot (`reviewed_score`, `reviewed_evidence`) from its own data when the decision arrives. A rescore between the page load and the click could store slightly different evidence from what the reviewer saw. With live reads that window is seconds, which is fine for the pilot.
- A restore clears the snapshot, as FAIR Station's check constraint requires. Accepted for the pilot.
- The POST **doesn't wait on Zotero**. A confirm returns once the decision is stored, and the Zotero write happens later (`zotero_status: "queued"`).

### 5.4 Signals

| `signal` | Points | `details` | Reason text (RAMS `en.yml`) |
|---|---|---|---|
| `station_name` | 40 | `{ station_name, highlights? }` (highlights when the signal comes from DMP Works) | "%{station_name} is named in this work" |
| `pi_orcid` | 30 | `{ person: {name, orcid} }` | "Written by your project PI, %{name} (matched by ORCID)" |
| `team_authors` | 15 | `{ people: [{name, orcid}] }` | "Two or more authors are on your project team: %{names}" |
| `pi_name` | 10 | `{ person: {name, orcid} }` | "An author's name matches your project PI, %{name}" |
| `activity_title` | 10 | `{ matched_on: [], highlights: {title: [], abstract_text: []} }` | "Title or abstract matches your project's title" |
| `topic` | 10 | same as `activity_title` | "Title or abstract matches your project's topics, taxa or keywords" |
| `pi_institution` | 5 | `{ person, institution: {name, ror} }` | "An author's name and institution match your project PI" |

- **Points aren't additive.** `ScoreMatch` counts only the strongest signal in each group, so a lead's points won't add up to its score. RAMS uses points only to pick the headline reason.
- Highlights contain `<em>` markup. Render them with `sanitize(fragment, tags: %w[em])`, and style `.lead-evidence em` as **bold, not italic** (`font-style: normal; font-weight: 600`, optionally with a light highlight background), so the matched words stand out.
- An unknown `signal` gets a generic reason ("Matched by FAIR Station") and must not raise.
- The signals in the UI/UX overview that FAIR Station hasn't built yet (grant, station DOI, geospatial, registered sample, full-text section) are added here when they ship. **`grant` is the next likely one.** Its details would carry award ids and funders (`{ awards: [{ id, funder }] }`), shown in the expanded card as "Award: NSF 1149056 (National Science Foundation)". Leave room for it in the evidence partials.

### 5.5 `GET /api/v1/reserves/:rams_reserve_id/new_leads?exclude_kinds[]=…`

Used by the monthly email task (§10). Returns the leads nobody has been emailed about:
- Leads that are **pending and in the current top 30** (the same rules as §5.1 `status=pending`, including `exclude_kinds[]`) and have **no `notified_at`**.
- "In the top 30" matters because the email sends people to To review, so every emailed lead must be there. A lead first found months ago that has only just made the top 30 counts as new, which is why `first_found_at` can't be used.
- Deferred, confirmed and dismissed leads are never returned. A lead that was emailed, then deferred and sent back to review, keeps its `notified_at`, so it isn't emailed again.
- Items have the §5.1 shape, ordered by score desc. Not paged (at most 30).

```jsonc
{
  "data": [ /* §5.1 items */ ],
  "meta": {
    "reserve": { "rams_reserve_id": 27, "name": "Quail Ridge Reserve" },
    "count": 3,
    "exclude_kinds": ["software"],
    "generated_at": "ISO8601"
  }
}
```

### 5.6 `POST /api/v1/reserves/:rams_reserve_id/new_leads/notified`

Request: `{ "match_ids": [9001, 9003, 9007] }`

- Sets `notified_at` to now on each listed candidate of this reserve that doesn't have one yet. Repeating the call changes nothing.
- Ids that are unknown or belong to another reserve are ignored and listed in the response.
- `200` with `{ "data": { "notified": [9001, 9003], "ignored": [9007] } }`; `422` for an invalid body.
- RAMS calls it only after the email has been handed to the mail server. If this call fails, the same leads go out again next month, which is acceptable.

## 6. What RAMS stores

| Table | Column | Default | Purpose |
|---|---|---|---|
| `reserves` | `leads_enabled` boolean | false | Pilot switch (Quail Ridge on) |
| `reserves` | `publication_lead_excluded_kinds` json | `[]` (show everything) | D14. Stores **group keys** from §9.6 (e.g. `["software", "other"]`), not FAIR Station kinds |
| `reserve_personnel` | `review_publication_leads` boolean | false; backfill true for Administrators | D4 |
| `reserve_personnel` | `receive_publication_leads_email` boolean | false; backfill true for Administrators | D13 |
| `logs` (existing) | one row per decision | – | Audit trail, not shown in the UI (§11) |

Backfill (in the migration): `UPDATE reserve_personnel SET review_publication_leads = TRUE, receive_publication_leads_email = TRUE WHERE role = 'Administrator'`. `role` is a MySQL enum compared as a string, as in `is_administrator!`. `ReservePersonnelForm` sets both flags when it creates an Administrator.

**Nothing else.** No lead table, no cache of lead data, no decision copies.

The first migration (`20261218205555_add_publication_leads_to_reserves_and_personnel.rb`, part of the demo slice in §14.1) adds only `reserves.leads_enabled` and `reserve_personnel.review_publication_leads`, with the Administrator backfill for the review flag. `publication_lead_excluded_kinds` has its own migration (`20261221173059_add_publication_lead_excluded_kinds_to_reserves.rb`), and `receive_publication_leads_email` will come in its own with the email step.

## 7. FAIR Station client in RAMS

Files follow the `app/services/external_apis/ror/` layout: `app/services/external_apis/fair_station/`, with `client.rb` (interface and factory), `http_client.rb`, `fake_client.rb`, `config.rb` and `lead.rb`. That folder makes the classes `ExternalApis::FairStation::*` (as with `ExternalApis::Ror::Client`); this spec writes `FairStation::*` for short.

**Interface:**
- `leads(reserve_id:, status:, page:)` → `FairStation::LeadPage` (leads, counts, paging).
- `lead(match_id:, reserve_id:)` → `FairStation::Lead` (§5.2).
- `decide(match_id:, reserve_id:, status:, project_id:, dismiss_reason:, note:, user:)` → `FairStation::DecisionResult` (the updated `lead` and the tab `counts`, §5.3).
- `leads` and `decide` take `exclude_kinds:` (an array of FAIR Station kinds, default `[]`) for D14.
- `new_leads(reserve_id:)` → an array of `FairStation::Lead` (§5.5).
- `mark_notified(reserve_id:, match_ids:)` → the ids FAIR Station marked (§5.6).
- Errors:
  - `FairStation::Unavailable` for a timeout, connection failure or 5xx.
  - `FairStation::AlreadyDecided` for a 409; it carries the lead.
  - `FairStation::NotFound` for a 404.
  - `FairStation::Invalid` for a 422.

**`FairStation::Lead`** is a plain Ruby object built from the §5.1 JSON, with `Data` value types for authors, evidence, the deferral and the decision. It has `#headline_evidence` (the most points; on a tie, the first in the array), `#suggested_projects`, `#decision` and `#openalex_only?` (no DOI, and the URL is OpenAlex). It isn't persisted.

**`HttpClient`** (written by the FAIR Station developer against their staging API, as a follow-up commit or PR, D20):
- Builds its own `Faraday.new` connection; **not** `ExternalApis::HttpClient` (see §4).
- Timeouts: open 2s, read 5s.
- Retries GET once, on connection failure or 5xx only, and **never retries POST**.
- Maps every failure to a typed error: timeout, connection failure or 5xx → `Unavailable`, plus 404/409/422 as above. Never returns nil.
- Worst case for a confirm during an outage: about 7 seconds, then one "Couldn't reach FAIR Station" flash.
- Logs the request id and duration.

**`FakeClient`**:
- Reads `spec/fixtures/files/fair_station/leads_response.json`. `lead(match_id:)` finds the lead in it.
- In development, keeps decisions in `tmp/fair_station_fake_decisions.json`, so they survive server restarts. (Development's `:memory_store` cache wouldn't.) Delete the file to reset.
- In test, keeps decisions in memory and resets between examples. (Test uses `:null_store`, so don't use `Rails.cache`.)
- Builds the Confirmed and Dismissed responses from those decisions, and applies the same transition rules and 409 as §5.3.
- Sorts the fixture's leads by score desc, as FAIR Station does. (The fixture itself isn't in score order.)
- `new_leads` returns pending leads it hasn't marked notified; `mark_notified` records the ids in the same decisions store, so deleting the file also resets the email.
- `FAIR_STATION_FAKE=unavailable` makes it raise `Unavailable`, for testing the error state.

## 8. Permissions

Helpers in `Manager::ApplicationController`:
- `can_review_publication_leads?` (for `current_reserve`, also a view helper): super admin, or the user's `reserve_personnel` row for this reserve has `review_publication_leads`.
- `confirm_can_review_publication_leads!`: before_action on the decision actions.
- `confirm_current_reserve_manager!` doesn't let super admins through, so use it with `unless: -> { super_admin? }`, as the existing controllers do.

| Who | See leads | Change output kinds (§9.6) | Defer / send back to To review | Confirm / dismiss | Part 5 approval |
|---|---|---|---|---|---|
| Super admin | ✓ | ✓ | ✓ | ✓ | ✗ unless an Administrator at the reserve (D18) |
| Personnel with `review_publication_leads` | ✓ | Administrators only | ✓ | ✓ | Administrators only (as today) |
| Other personnel | ✓ | Administrators only | ✓ | ✗ | Administrators only |
| Not personnel at this reserve | ✗ | ✗ | ✗ | ✗ | ✗ |

RAMS sends `decided_by` from `current_user`; FAIR Station trusts RAMS for who decided.

## 9. UI

Built with existing RAMS pieces: ERB with presenters, Stimulus controllers in TypeScript, Turbo Frames, and custom SCSS (`pill`, `tab_bar`, `toggle_controller`, modal partials, `stimulus-autocomplete`).

### 9.1 Part 5 page
The URL is `/manager/reserves/:reserve_id/reports/:id/report_part_5`, where `:id` is the fiscal year ending. No `annual_reports` row is needed to view it (`first_or_initialize`); one is saved only when someone signs off. When `leads_enabled` is on:

```
Part 5 · Publications
"FAIR Station searches different research sources for works that may be based on
 field work at <Reserve>.

 Confirm the ones that are; they'll be added to your Zotero library."
┌ turbo-frame id="publication_leads" src=reserve-scoped index (lazy) ┐
│ [ To review (8) ] [ Deferred (n) ] [ Confirmed (n) ] [ Dismissed (n) ] │
│ lead cards …                                                       │
└────────────────────────────────────────────────────────────────────┘
▸ Know of a publication that isn't here? How to access Zotero      (collapsed, D1)
┌────────────────────────────────────────────────────────────────────┐
│ UCOP sign-off  Fiscal Year: [2026-2027 ▾]  (Not ready yet)         │
│                                      [Mark Part 5 ready for UCOP]  │
│ Mark Part 5 ready once you've reviewed the publications above.     │
│ Each one saves as soon as you confirm or dismiss it.               │
└────────────────────────────────────────────────────────────────────┘
```

- **UCOP sign-off strip (D2, `_part_5_sign_off.html.erb`):** its own area at the bottom of the page, holding everything that belongs to one report year.
  - One button does one thing: "Mark Part 5 ready for UCOP". Once it's ready, the badge turns green ("Ready for UCOP") and the button becomes "Mark as not ready". It saves through the existing `ReportsController#update`.
  - People who can't sign off (D18) see the status without a button, and "An Administrator at the reserve marks Part 5 ready for UCOP."
  - **Fiscal year picker (D3):** in the strip, since the year only matters for the sign-off. Reserves without leads keep it at the top of the page, as before.
  - Changing the year or signing off reloads Part 5 for that year, so the report menu follows along. The leads stay loaded (`data-turbo-permanent`, with an id per reserve), and the page stays at the strip instead of jumping to the top.
- **Zotero section (D1):** a collapsed section (`<details>`, or `toggle_controller`) below the leads frame. Open, it shows the existing access line (step 1: library URL, username and password from the reserve's `zotero_*` columns) and the existing tip about the Zotero browser connector (step 5), reusing their `en.yml` text. The old search tips (steps 2–4 and 6) are dropped, since FAIR Station does that searching now. It sits outside the frame, so it works when FAIR Station is down.
- The leads frame loads **lazily** (`loading: :lazy`), so a slow FAIR Station never delays the rest of Part 5 or the sign-off.
- **Error state (D12):** on `Unavailable`, the frame shows "Couldn't load publication leads. Try again later." with a Retry link.
- **The tabs sit inside the frame**, because their counts come from `meta.counts` in the same API response. Putting them outside would mean a synchronous FAIR Station call on page load.
  - Tabs switch with `?status=` inside the frame.
  - Confirm, dismiss and restore Turbo Streams replace the tab bar (`publication_leads_tabs`) as well as the card, so the counts stay correct. The counts come back in the decision response (§5.3). If not, refetch.
- **To review ignores paging** (FAIR Station never returns more than 30). Deferred, Confirmed and Dismissed are paged by FAIR Station (`meta.page`/`total_pages`), with simple Prev/Next links.
- Load the RAMS projects for the whole page in one query (`LeadPresenter.wrap`), not once per card.
- **Empty states:**
  - To review: "No leads to review. FAIR Station will add new ones as it finds them."
  - Confirmed: "Nothing confirmed yet."
  - Deferred: "Nothing deferred. Use Decide later on a lead you're not sure about."
  - Dismissed: "Nothing dismissed."
- There's no "N to review" badge in the sidebar: it would need a FAIR Station call on every report page.

### 9.2 Collapsed card (`_lead_card.html.erb` + `PublicationLeadPresenter`)

```
Title (links to doi.org, new tab)                    [Strong match] or [Possible match]
doi: 10.5555/…                         (or a "View OpenAlex record" link when there's no DOI)
Venue · 2025 · Article                 (omit missing parts; "Other" for unknown kind)
W. Halloway (ORCID), D. Okafor-Reyes, P. Vantongeren (ORCID) +9 more   (first 3; omit if empty)
Written by your project PI, Wren Halloway (matched by ORCID)          ← headline reason
Possible RAMS projects: Tick-borne allergy…; Lone star tick…
[Show evidence ▾]                       [Decide later]  [Dismiss]  [Confirm]
                                        (everyone)      (reviewers only)
```

- With no DOI, the title isn't a link. The OpenAlex record isn't the publisher's page, so it gets its own small "View OpenAlex record" link.
- People: wherever a person is listed (the author line and the evidence), "(ORCID)" follows the name and links to their ORCID record (new tab) when FAIR Station sends an ORCID. The link says "ORCID" rather than being the name itself, so people get to know ORCID. A name without one has no link. The headline reason only repeats the names. When a match is by name only, the evidence has no ORCID, but the author line may, so the reviewer can check whether it's the same person.
- Project line: "Possible RAMS projects:", since nobody has confirmed them yet, then the first 3 suggested projects, then "+N more". Each links to its RAMS project page in a new tab. Project links on the other report parts open in the same tab; this one is different on purpose, so reviewers keep their place in the list. RAMS looks up the whole page's projects in one query.
- **Reserve matched, project not:** when a lead has no suggested projects (the reserve is named in the work, but nothing ties it to a project record), the project line says "Matched to the reserve, but not to a project record". The confirm window starts at "Don't link to a RAMS project", and the reviewer can search for the right project.
- FAIR Station gets its projects from RAMS, so every suggestion should exist there. If one has since gone from RAMS, the card and the confirm window leave it out.
- Badge (D16): "Strong match" for `confidence: "high"`, "Possible match" for `"review"`.
- No abstract and no numeric score.
- Long titles wrap. The fixture has a ~300-character title with 12 authors to test this.
- Deferred tab: "Deferred by NAME on DATE" (whoever last deferred it or edited the note, D15), the note in a quote block, then [Edit note] and [Back to review] for everyone and [Dismiss] [Confirm] for reviewers.
- Confirmed tab: "Confirmed by NAME on DATE · Project: X / Reserve-level". There is no note (D17). The project title comes from RAMS by `rams_project_id` and links to the project page.
- Dismissed tab: "Dismissed by NAME on DATE · Reason", then the note in a quote block if there is one (D17), plus **Restore** for reviewers. The reason can't be changed here (D7).

### 9.3 Expanded evidence
`toggle_controller` shows every evidence item, sorted by points desc. Each item has:
- its reason text (§5.4);
- the project title, linked to its RAMS project page as on the collapsed card;
- signal-specific detail: people with "(ORCID)" links (§9.2), sanitized highlight fragments labelled "In title" / "In abstract", or the institution with its ROR link;
- the source, in small text, exactly as FAIR Station sends it. Matches found through DMP Works are sent as "FAIR Station Matching" (§5.1). To change a name later, FAIR Station only has to send different text; RAMS doesn't need to change.
- After all the reasons, "First found by FAIR Station on 10 Nov 2026". It isn't on the collapsed card, where it read as if the project had just been found.

The full author list also appears here when there are more than 3.

### 9.4 Confirm
The modal opens with `respond_to_modal_turbo_frame`:

```
Confirm this output came from research at <Reserve>
Title (links to doi.org, new tab)
doi: 10.5555/…
Link to a RAMS project suggested by FAIR Station
  (•) #90001 Tick-borne allergy dynamics…   View project      ← preselected: project of headline evidence, else first suggested
  ( ) #90003 Lone star tick surveillance…   View project
Link to another RAMS project at this reserve
  ( ) Another project
  [ Search by project title, number or URL ]                  ← stimulus-autocomplete
Don't link to a RAMS project
  ( ) The work came from <Reserve>, but isn't tied to a project in RAMS.     ← reserve-level; preselected when there are no suggested projects
Once confirmed, FAIR Station will add it to the reserve's Zotero library.
[Cancel] [Confirm]
```

- The title and the line under it match the card: a linked title with the DOI, or a plain title with a "View OpenAlex record" link when there's no DOI.
- Each suggested project has a separate "View project" link (new tab). The project's name isn't the link, because clicking the name selects that project.
- **Eligible projects** (D6) are worked out in RAMS by `PublicationLeads::EligibleProjects.new(reserve:, lead:)` (with `EligibleProjects.search(reserve, q)` for the autocomplete) and checked on the server by `PublicationLeadConfirmForm`:
  - suggested projects that exist in RAMS;
  - projects with ≥1 visit at the reserve that is `approved` or `in_review` (not `incomplete`, `cancelled` or `denied`), from any year. The existing `Project.with_visits_at_reserve` (`project.rb:241`) counts every visit, so add a scope rather than reuse it. This is close to how `mm/proposed-projects` treats "submitted" (`where.not(status: :incomplete)`), but also leaves out cancelled and denied visits.
  - projects that chose this reserve on page 5: `Project.joins(:reserve_interests).where(project_reserve_interests: { reserve_id: })`. **Added in a follow-up commit once `mm/proposed-projects` merges (D21).** Until then the picker has the other groups only.
- The confirm modal and the server check both get the lead from `FairStation.client.lead(...)` (§5.2). That gives the lead's real suggested projects, even if it has dropped out of the top 30 since the page loaded.
- Suggested projects that aren't in RAMS (e.g. the fixture's 90001–90003 before seeding) are left out (§9.2).
- Autocomplete: `GET /manager/reserves/:reserve_id/publication_leads/project_options?q=`. `q` is part of a title, a project number, or the URL of any RAMS page of a project (the number is read from `/projects/<id>`). A URL finds only eligible projects, like any other search, and the reviewer still picks the result, so they see which project it is before confirming. Copy the `stimulus-autocomplete` pattern from `shared/projects/team_memberships/_form.html.erb`; don't reuse `VisitProjectMoveForm`.
- On success: the card leaves the frame, a flash says "Confirmed. FAIR Station will add it to Zotero.", and a `Log` row is written.
- On `AlreadyDecided`: a flash says "Already decided by NAME" and the frame refreshes.
- On `Unavailable`: a flash says "Couldn't reach FAIR Station. Your decision wasn't saved. Try again."

### 9.5 Defer, dismiss and restore
- **Decide later** opens a small inline form: "Note for your colleagues (optional)" with [Cancel] [Defer]. It sends `deferred` with the note, and the card moves to Deferred. Nobody is notified (D15).
  - The note can be edited from the Deferred tab (sends `deferred` again). The new note replaces the old one, and the editor becomes "Deferred by".
  - **Back to review** sends `pending`, and the lead rejoins To review. It may not appear there if it's no longer in the top 30. Say so in the flash: "Sent back to review. It will show if it's still among the top 30 leads."
- **Dismiss** happens immediately. The card is replaced by an inline panel: "Dismissed. Why? [Not at this reserve] [Duplicate] [Not research output] [Other…] · [Undo]".
  - Picking a reason sends `dismissed` again with that reason (§5.3).
  - **Other…** opens a short note field with [Save]; it sends `dismissed` with reason `other` and the note.
  - This panel is the only place to pick a reason (D7). Once the page moves on, the reason stays as it was.
  - **Undo** sends `pending`.
- **Restore** (Dismissed tab) sends `pending`, and the lead returns to To review, with the same top-30 caveat as above.
- Each decision writes a `Log` row. The same error handling applies as for confirm.

### 9.6 Output kinds setting

Reserve Info has a **Publications** page, in the menu below "Staff & Notifications", for reserves with `leads_enabled`. (Who can review is set on Staff & Notifications, D4.) It has one checkbox per group under "Types to review", and the note "FAIR Station suggests these types on Part 5 of the annual report, for everyone at the reserve. Anything already confirmed or dismissed isn't affected." Part 5 itself doesn't mention the setting.

| Group key | Label | FAIR Station kinds |
|---|---|---|
| `articles` | Articles and preprints | article, preprint, conference_paper |
| `books` | Books and chapters | book, book_chapter |
| `theses` | Theses and dissertations | dissertation |
| `datasets` | Datasets | dataset |
| `reports` | Reports | report |
| `software` | Software | software |
| `other` | Everything else | audio_visual, event, image, interactive_resource, other, output_management_plan, peer_review, physical_object, sound, standard |

- The groups live in one place, `PublicationLeads::KindGroups`. RAMS stores **unchecked group keys** in `reserves.publication_lead_excluded_kinds`, and expands them into FAIR Station kinds for `exclude_kinds[]`.
- Storing what's **excluded** means anything new defaults to shown. FAIR Station maps unknown kinds to `other`, so a new kind falls under "Everything else".
- At least one group must stay checked ("Choose at least one type." otherwise).
- Saving PATCHes `/manager/reserves/:reserve_id/reserve_info/publications` and returns to the page. The next time Part 5 loads its leads:
  - Pending leads of excluded kinds disappear from To review.
  - They come back if the kind is turned on again.
  - Confirmed and Dismissed are unaffected.
- Permission: the same as the other Reserve Info pages. All personnel can open it; only Administrators at the reserve and super admins can save. Everyone else sees the boxes disabled, with "An Administrator at the reserve can change these."
- It writes a `publication_lead_settings_updated` `Log` row (record: reserve; metadata: the hidden group keys before and after). Saving without a change writes nothing.
- Restoring a dismissed lead whose type is now hidden sends it back to pending, but it won't show in To review until the type is turned on again. The message after a restore says so.
- It works when FAIR Station is down, since it's a RAMS-only save.

### 9.7 Routes and controller

As built, decisions are small nested resources rather than member actions, following the RESTful-routes guideline in `docs/rails_guidelines.md`:

```ruby
namespace :manager do
  resources :reserves do
    resources :publication_leads, only: [:index], param: :match_id do
      get :project_options, on: :collection
      scope module: :publication_leads do
        resource :confirmation, only: [:new, :create]   # modal, then confirm
        resource :dismissal, only: [:create, :update]   # dismiss, then add a reason
        resource :restoration, only: [:create]          # Undo and Restore
        # later: resource :deferral, only: [:create, :update]
      end
    end
    namespace :reserve_info do
      resource :publications, only: [:edit, :update]    # which types to review (§9.6)
    end
  end
end
```

Controllers: `Manager::PublicationLeadsController` (index and project_options) and `Manager::PublicationLeads::{Confirmations,Dismissals,Restorations}Controller`, sharing `Manager::PublicationLeads::BaseController`. Presenters: `Manager::PublicationLeads::{Index,Lead,Evidence}Presenter`. `PublicationLeadDecision` makes the FAIR Station call and writes the `Log` row.

The original plan, for reference:

`Manager::PublicationLeadsController`:
- Runs `confirm_current_reserve_manager!` (with `unless: super_admin?`) on everything, plus `confirm_can_review_publication_leads!` on `confirm` and `dismiss` only. `defer` and `restore` from Deferred are open to all reserve personnel. Restore from **Dismissed** needs the review flag.
- Returns 404 unless `leads_enabled`.
- `index` renders the frame for `?status=&page=`.
- Member actions call `FairStation.client.decide` and answer with Turbo Streams, or redirect otherwise.
- Every FairStation call passes the reserve's `exclude_kinds` (via `PublicationLeads::KindGroups.excluded_kinds_at(reserve)`).

`Manager::ReserveInfo::PublicationsController` handles `edit`/`update` for §9.6, with the same checks as the other Reserve Info controllers and a 404 unless `leads_enabled`. `PublicationLeadSettingsForm` validates, saves and logs the choice.

## 10. Monthly new-leads email

**Decided (D13):** RAMS sends it, from a task the production server's scheduler runs monthly. RAMS stores nothing about it; FAIR Station tracks what has been emailed (`notified_at`, §5.5, §5.6). The email only ever covers leads nobody has been emailed about, and deferred leads are never emailed again.

### 10.1 The task: `bin/rails publication_leads:send_new_leads_email`

In `lib/tasks/publication_leads.rake`. For each reserve with `leads_enabled`:
1. Skip the reserve if none of its personnel have `receive_publication_leads_email`. Its leads stay un-emailed, so whoever opts in first gets them the next month.
2. Call `FairStation.client.new_leads(reserve_id:)`, passing the reserve's `exclude_kinds` like every other call (D14).
3. Skip the reserve if there are none.
4. Send `ManagerMailer.with(reserve:, leads:).publication_leads_ready` with **`deliver_now`**: one email to all the opted-in personnel. Not `deliver_later`: RAMS has no job backend, and the default in-process queue can drop jobs when a rake task exits.
5. Call `mark_notified` with the emailed leads' `match_id`s.

- A failure at one reserve (`Unavailable`, a mail error) is logged and doesn't stop the others. Its leads go out next month.
- It prints one line per reserve (emailed N leads to M people, or skipped and why) for the scheduler's log.
- It's safe in every environment: with no `leads_enabled` reserves it does nothing, and without `FAIR_STATION_API_URL` it logs `Unavailable` for each reserve.

### 10.2 The email
- Subject: "N new publication leads for <Reserve>".
- Body: the count, the top 3 titles with their headline reasons (§5.4 text), "and N more" when there are more, and a button to Part 5 for the current fiscal year.
- Same layout as the other `ManagerMailer` emails. Send the copy to the group reviewing RAMS's automated messages.
- Recipients: personnel at the reserve with `receive_publication_leads_email`. The flag joins `ReservePersonnel::EMAIL_FLAGS` once `mm/proposed-projects` merges; until then it's added to the Staff and Notifications table and form the same way as the current email flags (D21).

### 10.3 Scheduling
Someone with access to the production Mac Mini adds a monthly entry to the scheduler that already runs there (cron or launchd). This can't be checked from a dev checkout. With cron, for 7am on the 1st:

```
0 7 1 * * cd /path/to/rams && RAILS_ENV=production bin/rails publication_leads:send_new_leads_email >> log/publication_leads_email.log 2>&1
```

- FAIR Station's matching should run before then, so the email includes the month's new leads (§12).
- The entry is harmless before any production reserve has leads on, so it can go in with the release.
- Document it in `README.md`.

## 11. Logging

Each successful decision writes one `Log` row. Write it only after FAIR Station returns 200.

These rows are an **audit trail only**: they aren't shown anywhere in the RAMS UI. RAMS has no reserve activity page, and a project's Activity tab only lists logs whose `record` is that project. That's intended for v1.

| Field | Value |
|---|---|
| `user` | `current_user` (always present; `logs.user_id` is NOT NULL) |
| `record` | the **reserve** (`logs.record_type`/`record_id` are NOT NULL, and there's no lead record) |
| `record_about` | the chosen **project**, when there is one |
| `metadata` | JSON-serialized (the column is text): `{ match_id, title, doi, url, status, rams_project_id, dismiss_reason, note }` |

| Action | When |
|---|---|
| `publication_lead_confirmed` | pending → confirmed |
| `publication_lead_dismissed` | pending → dismissed |
| `publication_lead_dismiss_reason_updated` | dismissed → dismissed (reason or note added) |
| `publication_lead_deferred` | pending → deferred, or the note is changed |
| `publication_lead_restored` | dismissed or deferred → pending |

Including `doi` and `title` makes these rows a cheap fallback record of decisions if FAIR Station's data is ever lost.

## 12. What FAIR Station needs to build

1. **The read and write API (§5):** the list GET, the **single-lead GET** (§5.2), the decision POST, which returns counts, and the two email endpoints (§5.5, §5.6). Bearer auth for a RAMS token (nothing exists in this direction yet).
2. **Lead selection:**
   - **All statuses:** exclude every candidate with `zotero_seed` evidence. Untrusted-library items sit pending at 1.0 and would fill the top 30; trusted-library items are auto-confirmed and would fill Confirmed.
   - **Pending:** no untitled outputs, then **`exclude_kinds[]`** (by `Output.kind`), then a **minimum score (TBD)**, then the top 30 by `CandidateMatch.ranked`. The kind filter must come before the cap.
   - **Deferred:** every deferred lead, outside the cap, after `exclude_kinds[]`.
   - **Confirmed and dismissed:** only decisions with `decided_by` (made through RAMS).
   - `meta.counts` follows the same rules; pending is the capped count.
3. **Field rules:**
   - `last_seen_at` = newest `MatchEvidence.retrieved_at`.
   - `url` = `https://doi.org/<doi>` when there's a DOI, otherwise the OpenAlex record.
   - `authors`: when DMP Works evidence rows disagree, use the row with the newest `retrieved_at`.
   - `station_name` evidence includes `highlights` when it comes from DMP Works.
4. **Signal mapping** from `matched_queries` to the §5.4 codes. Replace local ids with RAMS project ids and person names; `points` from `ScoreMatch::POINTS`.

   | §5.4 code | From |
   |---|---|
   | `station_name` | `station_name` |
   | `pi_orcid` | `pi_orcid_<person_id>` |
   | `pi_name` | `pi_name_<person_id>`, `pi_name_with_context` |
   | `pi_institution` | `pi_name_with_institution_<person_id>` |
   | `team_authors` | `two_team_authors`; the people come from the `team_name_<person_id>` sub-clauses |
   | `activity_title` | `activity_title` |
   | `topic` | `activity_topic`, `topic_title_phrase`, `taxon_<n>`, `project_keyword_<n>` |
   | *(dropped)* | `activity_start` (a date filter) |

5. **Confidence levels** derived from score.
   - **A `deferred` status** with `deferral_note`, `deferred_by_rams_user_id`, `deferred_by_name` and `deferred_at`, plus the §5.3 transitions. Deferred leads are a useful "uncertain" signal for tuning. Exclude them from the pending top 30.
   - **Scheduled matching.** The overview's workflow assumes nightly or weekly runs, but matching only runs from rake tasks today. This needs the same job backend as the Zotero writes (item 9). It should run at least monthly, before RAMS's email task on the 1st (§10.3).
6. **Decision storage:**
   - `CandidateMatch` (or a new decisions table) needs `rams_project_id`, `dismiss_reason`, `note`, `decided_by_rams_user_id`, `decided_by_name` and `decided_at`.
   - Apply the §5.3 transition rules, checked inside `candidate.with_lock`, returning 409.
   - Map `dismissed` to `rejected` internally if needed.
   - **Store `rams_project_id` as a plain integer, not a foreign key to a FAIR Station activity.** FAIR Station only imports projects with a visit at the reserve, so projects picked through page 5 (D6) may not exist there.
7. **Protect the decision data.** FAIR Station is now the only record of every manager's decision. It needs:
   - database backups;
   - a rule against destructive migrations on decision columns or tables (#145 dropped columns without a backfill, which was fine for matching data but isn't for this);
   - a plan for keeping decisions through any reset of the matching data.
8. **Venue and authors:** add `authorships` and `primary_location` to the OpenAlex station search `FIELDS`, and lift DMP Works authors out of the evidence signals.
9. **Writing to Zotero** on confirm:
   - It needs a **job backend** (FAIR Station's Gemfile has none), so the POST doesn't wait on Zotero.
   - It needs a **Zotero API key with write access** to each reserve's group, in encrypted credentials. Today's client only reads public groups, with no key.
   - Failures should be recorded and reported through `decision.zotero_status`.
   - Only Quail Ridge (group 323576) is configured.
10. **A production environment.** The pipeline in `docs/architecture_decisions.md` only builds dev and staging. No production RAMS reserve turns leads on until FAIR Station production exists (D19); staging is for integration testing.
11. **Email support (§10):** a `notified_at` on candidates, set only through §5.6, plus the §5.5 and §5.6 endpoints.
12. **`FairStation::HttpClient` in RAMS** (§7, D20), built against FAIR Station staging.

## 13. Testing

- **`FairStation::Lead`:** parsing the fixture, `headline_evidence` tie-break, unknown signal, missing venue/authors/DOI, `openalex_only?`.
- **`PublicationLeads::KindGroups`:** every FAIR Station kind is in exactly one group, and group keys expand to the right kinds.
- **`FakeClient`:** pending sorted by score; applies `exclude_kinds` to pending and to the counts; transitions including defer and back-to-review, deferred leads excluded from pending and not capped, 409, Deferred/Confirmed/Dismissed responses built from decisions, `lead(match_id:)`, `new_leads` and `mark_notified`, the `tmp/` file in development, reset between examples in test, the forced-unavailable mode.
- **`FairStation.client` selection:** for each environment and URL combination in §4. Outside development and test, a missing URL gives `UnavailableClient`, never fixture data.
- **`HttpClient`** (FAIR Station developer, D20): WebMock isn't installed, so stub with the existing `stub_http_getter` pattern or Faraday's test adapter. Cover the request shape, error mapping (timeout → `Unavailable`, 409 → `AlreadyDecided`), that POST isn't retried, the 2s/5s timeouts, and that it never returns nil.
- **Migration and personnel:** backfill for Administrators only; a new Administrator gets both flags; changing an existing person's role leaves the flags alone.
- **Email task** (`spec/tasks/publication_leads_spec.rb`): skips reserves without `leads_enabled`, without opted-in personnel, or with no new leads; sends one email to the opted-in personnel only; passes `exclude_kinds`; marks leads notified only after sending; a second run sends nothing; `Unavailable` at one reserve doesn't stop the others.
- **Mailer** (`ManagerMailer#publication_leads_ready`): subject with the count, the top 3 titles with reasons, "and N more", the Part 5 link.
- **`dev:fair_station`** (`spec/seeds/fair_station_leads_spec.rb`, modelled on `spec/seeds/development_spec.rb`): it creates everything in §16; running it twice changes nothing; it aborts when id 27 or 90001–90003 already exist with a different name or title; it refuses to run outside development.
- **Request specs** (`spec/requests/manager/publication_leads_spec.rb`):
  - each permission row in §8, including a super admin who isn't personnel, and personnel without the flag able to defer but not confirm or dismiss;
  - the `leads_enabled` 404;
  - an ineligible project is rejected on confirm;
  - a `Log` row is written only on success, with the reserve as record, the project as `record_about`, and JSON metadata including `doi`;
  - a project not among the lead's suggested projects (from `lead(...)`), with no visit and no page 5 interest, is rejected;
  - decision responses replace the tab bar with the new counts;
  - output kinds settings: only Administrators and super admins can save, others see the choices, unchecking every group fails validation, a `Log` row is written, and the leads request sends the expanded `exclude_kinds`;
  - the flash messages for `Unavailable` and `AlreadyDecided`;
  - UCOP sign-off: an Administrator can mark a year ready and undo it; a super admin who isn't an Administrator at the reserve sees no button (D18).
- **System spec** (Capybara + axe, `FakeClient`):
  - review the fixture (with "Strong match" and "Possible match" badges), expand evidence;
  - confirm with a project, and see it on the Confirmed card; dismiss with "Other…" and a note, and see it on the Dismissed card; restore;
  - the Zotero section starts collapsed and opens to show the reserve's login;
  - a user **without** the review flag defers with a note; a reviewer sees the note in Deferred and confirms it;
  - read-only view without the flag; changing the output kinds in Reserve Info, then going back to Part 5;
  - turning off Articles hides article leads and the To review count drops;
  - the error state when unavailable;
  - signing off marks only the year shown, keeps the leads loaded, and can be undone.

## 14. Build plan

This spec is the plan for the whole feature, and CDLUC3/ngRAMS#272 is the only issue tracking it. The RAMS side is built on `feature/issue-272-publication-matching`. FAIR Station's side is §12; settle the §5 contract with its developer before they build it.

The PR title uses the Conventional Commit format, e.g. `feat(leads): FAIR Station publication leads on Part 5` (release-please builds the changelog from it).

**`mm/proposed-projects` (D21):** this branch starts from main without it. That branch changes the same files (`reserve_personnel.rb`, the Staff and Notifications partials and controller, the personnel specs) and adds the `EMAIL_FLAGS` list and `Project#reserve_interests`. Keep changes to those files small; whichever branch merges second resolves the conflict.

### 14.1 RAMS build order

One commit per item, in this order.

**Demo slice (built first, 18 Dec 2026):** the first seven items below, so Quail Ridge can try reviewing leads locally before the rest is built. Defer and the email wait until they've seen it. The output kinds setting was going to wait too, but was added on 21 Dec 2026 because reserves differ in what they want to review. The demo slice leaves out of its items: the `publication_lead_excluded_kinds` and `receive_publication_leads_email` columns, the client's `new_leads`/`mark_notified`, and the Deferred tab (hidden until defer lands). Restore needs the review flag for now; when defer lands, sending a lead back from Deferred is open to everyone (D15).

- [x] **Storage** (so far: everything but `receive_publication_leads_email`)**:** migration for `reserves.leads_enabled` and `publication_lead_excluded_kinds`, plus `reserve_personnel.review_publication_leads` and `receive_publication_leads_email`, with the Administrator backfill. `ReservePersonnelForm` sets both flags for new Administrators. Add the review checkbox next to Role in the staff edit form, and the email flag to the Staff and Notifications table and form like the current email flags (§6, D4).
- [x] **Client** (demo slice: without `new_leads`/`mark_notified`)**:** the `FairStation::Client` interface, `Lead`/`LeadPage`, the errors, `FakeClient` (fixture, `tmp/` decisions file in development, in-memory store in tests), `UnavailableClient`, and the environment selection (§4, §7). Fixture: `spec/fixtures/files/fair_station/leads_response.json`.
- [x] **Dev setup:** the `dev:fair_station` rake task and its spec (§16), so every later step can be checked in the browser.
- [x] **Part 5:** give the UCOP sign-off its own strip, add the lazy `publication_leads` frame with tabs, counts, error state and empty states, and the collapsible Zotero section (§9.1).
- [x] **Card and evidence:** presenter, collapsed card with the Strong/Possible match badge, expanded evidence with bold highlights, reason text in `en.yml` (§5.4, §9.2, §9.3).
- [x] **Confirm:** single-lead fetch, `EligibleProjects` (suggested and visited), `PublicationLeadConfirmForm`, modal with autocomplete, `Log` row (§9.4, §11).
- [x] **Dismiss and restore:** inline reason panel with the "Other…" note, undo, restore from Dismissed, note on the Dismissed card (§9.5).
- [ ] **Defer:** the Decide later form with a note, the Deferred tab, editing the note, back to review, permissions for everyone (§9.5, D15).
- [x] **Output kinds setting** (21 Dec 2026)**:** `KindGroups`, the Reserve Info → Publications page, `exclude_kinds` on every call (§9.6).
- [ ] **Permissions:** helpers with `unless: super_admin?`, and each row of §8.
- [ ] **Email:** `new_leads` and `mark_notified` on the client interface and `FakeClient`, `ManagerMailer#publication_leads_ready`, and the `publication_leads:send_new_leads_email` task (§10).
- [ ] **Tests:** everything in §13, including the system spec with axe.
- [ ] **Docs:** `FAIR_STATION_API_URL` and `FAIR_STATION_API_TOKEN` in `docs/startup_env_variables.md`, and a "FAIR Station leads" section in `README.md` with the §16 steps and the monthly scheduler entry (§10.3).

### 14.2 Ready to merge when

- After `bin/rails db:drop dev:prime && bin/rails db:migrate dev:fair_station`, signing in as `manager@single-tree.test` and opening `/manager/reserves/27/reports/2027/report_part_5` shows all 8 fixture leads.
- A reviewer can confirm (with a project), dismiss (with a reason), restore and defer. A user without the flag can defer, but can't confirm or dismiss. An Administrator can change the output kinds.
- Turning off a kind hides its leads and updates the To review count.
- Stopping the fake client (`FAIR_STATION_FAKE=unavailable`) shows the error state, and the sign-off strip and Zotero section still work.
- Running `bin/rails publication_leads:send_new_leads_email` locally sends one email (visible at `/letter_opener`), and a second run sends nothing.
- Reserves without `leads_enabled` see the old Part 5 page unchanged.
- CI is green (RuboCop, RSpec, Jest, YARD).

### 14.3 After the first merge

These land later, under the same issue:

- [ ] **Page 5 projects** (after `mm/proposed-projects` merges): add the page 5 group to `EligibleProjects` and the picker, with a spec (D6, D21).
- [ ] **HTTP client** (FAIR Station developer, D20): `FairStation::HttpClient` with its own Faraday connection, 2s/5s timeouts, GET-only retry and typed errors (§7), built against FAIR Station staging once §5 is live. Nothing else changes.
- [ ] **Scheduler entry** for the monthly email on the production Mac Mini (§10.3).
- [ ] **Turn leads on** for chosen production reserves, once FAIR Station production exists (D19).

## 15. Open items
- **Scheduler on the production Mac Mini** (§10.3). Someone with access confirms what runs scheduled jobs there (`crontab -l`, `launchctl list`, `/Library/LaunchDaemons`) and adds the monthly email entry.
- **Settle §5 with FAIR Station before it builds the API**, especially the single-lead GET (§5.2), the decision response that includes counts, and the email endpoints (§5.5, §5.6).
- **Minimum score** for the pending list (FAIR Station).
- **`mm/proposed-projects`** hasn't merged (last commit 10 Nov). The RAMS build no longer waits for it (D21); only the page 5 project group does (§14.3). Find out when it will land.
- **Email copy** (§10.2) goes to the group reviewing RAMS's automated messages.
- FAIR Station API auth details (how RAMS's token is issued and stored on the FAIR Station side).
- **FAIR Station production environment.** It isn't planned yet, and it blocks turning leads on in production RAMS (D19).
- Whether RAMS should show `zotero_status` (e.g. "Zotero write failed") after v1.

## 16. Local development

Everything runs locally without FAIR Station. With `FAIR_STATION_API_URL` unset in development, the fake client serves the fixture and stores decisions in `tmp/fair_station_fake_decisions.json`.

### 16.1 `bin/rails dev:fair_station`

This task goes in the `dev` namespace in `lib/tasks/dev.rake`, next to `dev:prime`. It needs the leads migration to have run first.

- **Guard:** copy `dev:prime`'s `abort "... only available in development" unless Rails.env.development?`.
- **Idempotent:** use the `DevelopmentSeeds.record(model, lookup, attrs)` find-or-initialize pattern. Move the `DevelopmentSeeds` module out of `db/seeds/development.rb` into its own file (e.g. `db/seeds/development_seeds.rb`), so the task can use it without running the whole primer.
- **Safe on a database copied from production:** look records up by fixed id, but **abort** if an existing row has a different name or title. Never rename.

What it creates or updates:

| Record | Details |
|---|---|
| Reserve **id 27**, "Quail Ridge Reserve" | Set `address_country` (required) and `managing_campus` (the report presenter needs it), plus `leads_enabled: true`. Seeds have no reserve 27 (a fresh DB has ids 1–7), so the task creates it with a fixed id. |
| Personnel: `manager@single-tree.test` | Administrator at 27, with `review_publication_leads` and `receive_publication_leads_email` true. This is the reviewer path as a non-admin. |
| Personnel: `river@researcher.test` | View Only at 27, **without** `review_publication_leads`. This is the read-only (later, defer-only) path. |
| Projects **90001, 90002, 90003** | Fixed ids, with the fixture's titles: "Tick-borne allergy dynamics in large bipedal mammals", "Diet reconstruction from Sasquatch scat", "Lone star tick surveillance on oak savanna trails". Research projects built like `project_defaults` + the research project in `db/seeds/development/projects.rb` (owner, applicant, `project_type`, title, abstract, method fields, end date after start date, an `involves_*`, `status: :open`). |
| Project **90010** | "Acorn woodpecker granary census", so the "Link to another RAMS project at this reserve" search has a result. |
| One approved visit per project at 27 | Copy the visit in `projects.rb` (~line 128): `user`, `project`, `reserve`, `purpose_of_visit`, `project_type: "research"` (Visit's own lowercase enum), times, end date after start date, `starts_at`/`ends_at`, **`sign_token`** (NOT NULL; a fixed `development-fair-station-<project id>` so reruns find the same visit), `status: :approved`. |

At the end it prints the sign-in details and the URLs.

Notes:
- Creating projects with fixed ids moves MySQL's `AUTO_INCREMENT` for `projects` to 90011+, so later local projects get ids in the 90000s. That's harmless and resets on `db:drop dev:prime`.
- No emails are sent: personnel, projects and visits have no mail callbacks.
- Users created by hand would hit the profile-completion redirect (`application_controller.rb:135`). The task only uses seeded users, which pass it.

### 16.2 Steps

```bash
bin/rails db:drop dev:prime        # clean DB (not db:reset: it skips DbRoutinesLoader)
bin/rails db:migrate               # if dev:prime didn't already pick up the leads migration
bin/rails dev:fair_station
bin/dev                            # or however you normally start the app
```

With Docker, prefix the commands with `docker compose exec web`.

- **Sign in** at `/users/sign_in` with password `Password1` (see `README.md`):
  - `manager@single-tree.test`: reviewer
  - the View Only user from §16.1: can defer but not confirm or dismiss
  - `admin@rams.test`: super admin, no personnel rows
- **Open** `http://localhost:3000/manager/reserves/27/reports/2027/report_part_5` (FY 2026–27). The Reports link in the navbar goes to `/2026` (FY 2025–26), which shows the same leads.
- **Reset decisions:** `rm tmp/fair_station_fake_decisions.json` (this also resets which leads have been emailed)
- **Test the error state:** `FAIR_STATION_FAKE=unavailable bin/dev`
- **Test the email:** `bin/rails publication_leads:send_new_leads_email`, then open `http://localhost:3000/letter_opener`. Running it again sends nothing until you reset decisions.
