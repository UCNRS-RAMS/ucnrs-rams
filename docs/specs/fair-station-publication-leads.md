# FAIR Station publication leads in RAMS (Part 5)

Status: draft for v1 · Pairs with: *FAIR Station outputs discovery: UI/UX Overview*

## 1. Summary

FAIR Station finds research outputs (papers, datasets, theses…) that probably came from work at a reserve, scores them, and **stores the leads and every decision on them**. RAMS is the place where people review them: **Annual Report → Part 5 (Publications)** reads the reserve's leads from FAIR Station's API and replaces the current Zotero instructions. A reviewer **confirms** or **dismisses** each lead, and RAMS sends that decision straight back to FAIR Station. FAIR Station then writes confirmed outputs to the reserve's Zotero library.

**RAMS stores almost nothing about this:**
- a pilot flag on reserves;
- two per-person flags (who can review, who gets emails);
- `Log` rows for decisions.

Lead data and decisions live only in FAIR Station.

Until FAIR Station's API exists, RAMS uses a fake client. It serves `spec/fixtures/files/fair_station/leads_response.json`, which **is the API response** defined in §5. A developer swaps in the real HTTP client when the API is ready.

## 2. Scope

### In v1
- Replace the Part 5 content with the leads interface for reserves where `leads_enabled` is on.
- Tabs: **To review**, **Deferred**, **Confirmed**, **Dismissed**.
- **Defer** ("Decide later"), with an optional note, available to anyone at the reserve (D15).
- Lead cards: collapsed view with the strongest reason, and an expanded view with all the evidence.
- Confirm (with a project choice), dismiss (with an optional reason), and restore from Dismissed.
- Per-person flags for reviewing and for email.
- `Log` rows for decisions.
- A FAIR Station client interface, a fake client backed by the fixture, and the real HTTP client (dev).
- An error state for when FAIR Station is unavailable.

### Not in v1
- Bulk actions, filters and sort controls.
- Any RAMS table for leads or decisions.
- Any RAMS API endpoint for FAIR Station. *(Exception: if the email decision in §10 needs one.)*
- Writing to Zotero from RAMS (FAIR Station does this).
- Managers adding outputs themselves (they keep using Zotero).
- Undoing a confirm.
- Merging duplicate leads.

## 3. Decisions log

| # | Decision |
|---|---|
| D1 | The leads interface **replaces the Part 5 content**. The Zotero URL, login and password are **no longer shown** on Part 5. The `zotero_*` columns on `reserves` **stay**: they're still edited on Reserve Info → Reserve details (`reserve_details_controller.rb`), which is where managers can still find their Zotero login. (The Flex Zotero report doesn't read them; `ZoteroPublicationPresenter` hard-codes group ids.) Reserves without `leads_enabled` keep the current Part 5 page. |
| D2 | The Part 5 **approval box** (`annual_reports.part_5_approved`, Administrator only) stays, below the leads. |
| D3 | Leads are **not tied to a report year**. Part 5 shows the reserve's current leads whichever fiscal year is open. Approving Part 5 for a year means the Administrator has worked through the leads available when they signed off. It doesn't require To review to be empty. *(Assumption.)* |
| D4 | **`reserve_personnel.review_publication_leads`** is set in Reserve Info → Staff and Notifications. It's on for Administrators: existing ones through a backfill, new ones when `ReservePersonnelForm` creates them as Administrators. Other personnel see leads read-only. Super admins can act on any reserve. |
| D5 | **A confirm is final.** Dismissed and deferred leads can be sent back to To review. |
| D6 | On confirm, the reviewer can link the lead to: a project FAIR Station suggested; any project with at least one visit at the reserve; any project that chose this reserve on page 5 of project creation; or **No project (reserve-level)**. The page 5 choice comes from **`mm/proposed-projects`** (`ProjectReserveInterest`, `Project#reserve_interests`), which hasn't merged yet. |
| D7 | Dismissing takes one click, with an **optional** reason (`not_this_reserve`, `duplicate`, `not_research_output`, `other`) and a note. *(Assumption.)* |
| D8 | **RAMS shows exactly what FAIR Station returns.** FAIR Station applies the cap of **30 pending per reserve**, the minimum score, and the Zotero exclusion. To review is always the **current** top 30: a lead nobody acts on can drop out when stronger ones arrive. A lead someone wants to keep should be deferred (D15). |
| D9 | Duplicate leads for works without a DOI are accepted in the pilot; managers dismiss them as `duplicate`. |
| D10 | **FAIR Station owns all lead and decision data.** RAMS reads leads and writes decisions through FAIR Station's API, and doesn't cache or copy them. |
| D11 | RAMS stores only: `reserves.leads_enabled` and `reserves.publication_lead_excluded_kinds` (D14); `reserve_personnel.review_publication_leads` and `receive_publication_leads_email`; and `Log` rows for decisions. If email option 1 is chosen (§10), also `api_clients.can_send_publication_lead_notifications`. |
| D12 | If FAIR Station is down or slow, Part 5 shows "Couldn't load publication leads. Try again later." The approval box still works. |
| D13 | The emails follow the existing pattern (a `ManagerMailer` email, `deliver_later`, a `receive_*_email` flag). **How they're triggered is open** (§10). |
| D14 | **Each reserve chooses which kinds of output it sees** (articles, books, theses, datasets…). The setting is stored in RAMS on `reserves`, so it applies to everyone at the reserve and persists between visits. RAMS sends it with every leads request, and **FAIR Station filters before the cap**, so the 30 are all kinds the reserve wants. **Anyone who can see the leads page can change it.** All kinds are shown by default. |
| D15 | **Defer.** Any reserve personnel can move a pending lead to **Deferred** with an optional note (e.g. "Not sure. Pat, can you check?"). This lets a manager who isn't comfortable deciding hand a lead to a colleague who is. Deferred leads: stay until someone decides, whatever their score; **don't count toward the 30**; show who deferred them, when, and the note. Only people with `review_publication_leads` can confirm or dismiss. Anyone who can defer can also send a deferred lead back to To review. |

## 4. Architecture

```
RAMS (Part 5)                                         FAIR Station
─────────────                                         ────────────
page load / tab switch ──GET  /api/v1/reserves/:id/leads?status=…──▶  leads + decisions
confirm modal / server check ──GET /api/v1/leads/:match_id?rams_reserve_id=──▶  one lead
confirm / dismiss / restore ──POST /api/v1/leads/:match_id/decision──▶  stores decision
                                                                        → writes Zotero (confirmed)
```

- These calls run synchronously in the request. No jobs are needed.
- RAMS checks permissions and works out which projects are eligible. FAIR Station checks state transitions and handles two reviewers acting at once.
- `FairStation::Client` is an interface with two implementations:
  - `FairStation::FakeClient` (development and test) serves the fixture and keeps decisions in memory or `Rails.cache`.
  - `FairStation::HttpClient` (the real one) builds **its own Faraday connection**. It does **not** use `ExternalApis::HttpClient`, which hard-codes 60s/30s timeouts, retries POSTs up to 6 times, and swallows errors as nil.
  - `FairStation::UnavailableClient` always raises `Unavailable`.
- `FairStation.client` chooses as follows:

  | Environment | `FAIR_STATION_API_URL` set | Not set |
  |---|---|---|
  | development | `HttpClient` | `FakeClient` |
  | test | (specs inject the client) | `FakeClient` |
  | dev_server, staging, production | `HttpClient` | `UnavailableClient` |

  Outside development and test, **fixture data is never shown**: a missing URL just gives the error state. Nothing breaks at boot.
- **FAIR Station has no production environment yet**; its pipeline only builds dev and staging. The pilot runs RAMS **staging** against **FAIR Station staging** (set `FAIR_STATION_API_URL` there). Keep `leads_enabled` off for production reserves until FAIR Station production exists.

## 5. FAIR Station API contract (the JSON)

Auth: `Authorization: Bearer <token>`. RAMS reads the token from `FAIR_STATION_API_TOKEN` and the base URL from `FAIR_STATION_API_URL`; document both in `docs/startup_env_variables.md`.

### 5.1 `GET /api/v1/reserves/:rams_reserve_id/leads?status=pending|deferred|confirmed|dismissed&page=1&per_page=30&exclude_kinds[]=…`

- `status=pending` returns FAIR Station's top 30 (D8), ordered by score desc.
- `deferred` returns every deferred lead, **not capped**, ordered by `deferred_at` desc and paged. These leads are never in the pending list.
- `confirmed` and `dismissed` return **only decisions made through RAMS** (those with `decided_by`), ordered by `decided_at` desc and paged.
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
    "projects": [ { "rams_project_id": 123, "title": "…" } ],   // suggested; may be empty or several
    "evidence": [ {
      "signal": "pi_orcid",           // §5.4
      "points": 30,                   // weight; highest = headline reason
      "rams_project_id": 123 | null,
      "source": "dmp_works" | "openalex",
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
      "note": "…" | null,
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
| `confirmed` | pending | Confirm. Final. |
| `dismissed` | pending | Dismiss. |
| `dismissed` | dismissed | Add or change the reason and note on an existing dismissal (the inline reason picker, §9.5). |
| `deferred` | pending | Defer (any reserve personnel). `note` holds the deferral note. |
| `deferred` | deferred | Change the deferral note. |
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

## 6. What RAMS stores

| Table | Column | Default | Purpose |
|---|---|---|---|
| `reserves` | `leads_enabled` boolean | false | Pilot switch (Quail Ridge on) |
| `reserves` | `publication_lead_excluded_kinds` json | `[]` (show everything) | D14. Stores **group keys** from §9.6 (e.g. `["software", "other"]`), not FAIR Station kinds |
| `reserve_personnel` | `review_publication_leads` boolean | false; backfill true for Administrators | D4 |
| `reserve_personnel` | `receive_publication_leads_email` boolean | false; backfill true for Administrators | D13 |
| `logs` (existing) | one row per decision | – | Activity feed (§11) |

Backfill (in the migration): `UPDATE reserve_personnel SET review_publication_leads = TRUE, receive_publication_leads_email = TRUE WHERE role = 'Administrator'`. `role` is a MySQL enum compared as a string, as in `is_administrator!`. `ReservePersonnelForm` sets both flags when it creates an Administrator.

**Nothing else.** No lead table, no cache of lead data, no decision copies.

## 7. FAIR Station client in RAMS

Files follow the `app/services/external_apis/ror/` layout: `app/services/external_apis/fair_station/`, with `client.rb` (interface and factory), `http_client.rb`, `fake_client.rb`, `config.rb` and `lead.rb`.

**Interface:**
- `leads(reserve_id:, status:, page:)` → `FairStation::LeadPage` (leads, counts, paging).
- `lead(match_id:, reserve_id:)` → `FairStation::Lead` (§5.2).
- `decide(match_id:, reserve_id:, status:, project_id:, dismiss_reason:, note:, user:)` → `FairStation::Lead`.
- Errors:
  - `FairStation::Unavailable` for a timeout, connection failure or 5xx.
  - `FairStation::AlreadyDecided` for a 409; it carries the lead.
  - `FairStation::NotFound` for a 404.
  - `FairStation::Invalid` for a 422.

**`FairStation::Lead`** is a plain Ruby object (`ActiveModel::Model`) built from the §5.1 JSON. It has `#headline_evidence` (the most points; on a tie, the first in the array), `#suggested_projects`, `#decision` and `#openalex_only?` (no DOI, and the URL is OpenAlex). It isn't persisted.

**`HttpClient`** (last item in the RAMS ticket, or a follow-up commit by the dev):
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
- `FAIR_STATION_FAKE=unavailable` makes it raise `Unavailable`, for testing the error state.

## 8. Permissions

Helpers in `Manager::ApplicationController`:
- `can_review_publication_leads?(reserve)`: super admin, or the user's `reserve_personnel` row for this reserve has `review_publication_leads`.
- `confirm_can_review_publication_leads!`: before_action on the decision actions.
- `confirm_current_reserve_manager!` doesn't let super admins through, so use it with `unless: -> { super_admin? }`, as the existing controllers do.

| Who | See leads | Change output kinds (§9.6) | Defer / send back to To review | Confirm / dismiss | Part 5 approval |
|---|---|---|---|---|---|
| Super admin | ✓ | ✓ | ✓ | ✓ | ✓ |
| Personnel with `review_publication_leads` | ✓ | ✓ | ✓ | ✓ | Administrators only (as today) |
| Other personnel | ✓ | ✓ | ✓ | ✗ | Administrators only |
| Not personnel at this reserve | ✗ | ✗ | ✗ | ✗ | ✗ |

RAMS sends `decided_by` from `current_user`; FAIR Station trusts RAMS for who decided.

## 9. UI

Built with existing RAMS pieces: ERB with presenters, Stimulus controllers in TypeScript, Turbo Frames, and custom SCSS (`pill`, `tab_bar`, `toggle_controller`, modal partials, `stimulus-autocomplete`).

### 9.1 Part 5 page
The URL is `/manager/reserves/:reserve_id/reports/:id/report_part_5`, where `:id` is the fiscal year ending. No `annual_reports` row is needed to view it (`first_or_initialize`); one is saved only when someone presses Save on the approval box. When `leads_enabled` is on:

```
Part 5 · Publications
"FAIR Station found these outputs that may come from research at <Reserve>.
 Confirm the ones that do; they'll be added to your Zotero library."
┌ turbo-frame id="publication_leads" src=reserve-scoped index (lazy) ┐
│ Showing: Articles, Books, Theses, Datasets… · Change      (§9.6)   │
│ [ To review (8) ] [ Deferred (n) ] [ Confirmed (n) ] [ Dismissed (n) ] │
│ lead cards …                                                       │
└────────────────────────────────────────────────────────────────────┘
Report has been reviewed: [ ] Yes   [Save]     "Tick once you've reviewed the publication leads available for this year's report."
```

- The current `form_with` wraps the Zotero directions. **Restructure it so the form wraps only the approval checkbox and Save**, and the leads frame sits outside it.
- The leads frame loads **lazily** (`loading: :lazy`), so a slow FAIR Station never delays the rest of Part 5 or the approval box.
- **Error state (D12):** on `Unavailable`, the frame shows "Couldn't load publication leads. Try again later." with a Retry link.
- **The tabs sit inside the frame**, because their counts come from `meta.counts` in the same API response. Putting them outside would mean a synchronous FAIR Station call on page load.
  - Tabs switch with `?status=` inside the frame.
  - Confirm, dismiss and restore Turbo Streams replace the tab bar (`publication_leads_tabs`) as well as the card, so the counts stay correct. The counts come back in the decision response (§5.3). If not, refetch.
- **To review ignores paging** (FAIR Station never returns more than 30). Deferred, Confirmed and Dismissed are paged by FAIR Station (`meta.page`/`total_pages`), with simple Prev/Next links.
- Confirmed tab: load the RAMS project titles for the whole page in one query (`Project.where(id: ids).pluck(:id, :title)`), not once per card.
- **Empty states:**
  - To review: "No leads to review. FAIR Station will add new ones as it finds them."
  - Confirmed: "Nothing confirmed yet."
  - Deferred: "Nothing deferred. Use Decide later on a lead you're not sure about."
  - Dismissed: "Nothing dismissed."
- There's no "N to review" badge in the sidebar: it would need a FAIR Station call on every report page.

### 9.2 Collapsed card (`_lead_card.html.erb` + `PublicationLeadPresenter`)

```
Title (links to doi.org, new tab)                             [High] or [Needs review]
doi: 10.5555/…                         (or a "View OpenAlex record" link when there's no DOI)
Venue · 2025 · Article                 (omit missing parts; "Other" for unknown kind)
W. Halloway, D. Okafor-Reyes, P. Vantongeren +9 more        (first 3; omit if empty)
★ Written by your project PI, Wren Halloway (matched by ORCID)        ← headline reason
Project: Tick-borne allergy dynamics… (+2)   ·   First found 10 Nov 2026
[Show evidence ▾]                       [Decide later]  [Dismiss]  [Confirm]
                                        (everyone)      (reviewers only)
```

- With no DOI, the title isn't a link. The OpenAlex record isn't the publisher's page, so it gets its own small "View OpenAlex record" link.
- Project line: the first suggested project's title, "+N" for the rest, or "Reserve-level match" when there are none.
- No abstract and no numeric score.
- Long titles wrap. The fixture has a ~300-character title with 12 authors to test this.
- Deferred tab: "Deferred by NAME on DATE", the note in a quote block, then [Back to review] for everyone and [Dismiss] [Confirm] for reviewers.
- Confirmed tab: "Confirmed by NAME on DATE · Project: X / Reserve-level". Project titles come from RAMS by `rams_project_id`.
- Dismissed tab: "Dismissed by NAME on DATE · Reason", plus **Restore** for reviewers.

### 9.3 Expanded evidence
`toggle_controller` shows every evidence item, sorted by points desc. Each item has:
- its reason text (§5.4);
- the linked project title;
- signal-specific detail: people with ORCID links, sanitized highlight fragments labelled "In title" / "In abstract", or the institution with its ROR link;
- the source, in small text.

The full author list also appears here when there are more than 3.

### 9.4 Confirm
The modal opens with `respond_to_modal_turbo_frame`:

```
Confirm this output came from research at <Reserve>
Link to project:
  ( ) No project (reserve-level)
  -- Suggested by FAIR Station --
  (•) Tick-borne allergy dynamics…        ← preselected: project of headline evidence, else first suggested
  ( ) Lone star tick surveillance…
  -- Other projects at this reserve --
  [ search projects… ]                    ← stimulus-autocomplete
Note (optional) [__________]
This can't be undone. FAIR Station will add it to the reserve's Zotero library.
[Cancel] [Confirm]
```

- **Eligible projects** (D6) are worked out in RAMS by `PublicationLeads::EligibleProjects.for(reserve, lead)` and checked on the server by `PublicationLeadConfirmForm`:
  - suggested projects that exist in RAMS;
  - projects with ≥1 visit at the reserve that isn't `incomplete`, `cancelled` or `denied`. The existing `Project.with_visits_at_reserve` (`project.rb:241`) counts every visit, so add a scope rather than reuse it. This matches how `mm/proposed-projects` treats "submitted" (`where.not(status: :incomplete)`). *(Assumption: excluding cancelled and denied visits too.)*
  - projects that chose this reserve on page 5: `Project.joins(:reserve_interests).where(project_reserve_interests: { reserve_id: })`. This is available once `mm/proposed-projects` merges.
- The confirm modal and the server check both get the lead from `FairStation.client.lead(...)` (§5.2). That gives the lead's real suggested projects, even if it has dropped out of the top 30 since the page loaded.
- Suggested projects that aren't in RAMS (e.g. the fixture's 90001–90004 before seeding) are shown but can't be selected.
- Autocomplete: `GET /manager/reserves/:reserve_id/publication_leads/project_options?q=`. Copy the `stimulus-autocomplete` pattern from `shared/projects/team_memberships/_form.html.erb`; don't reuse `VisitProjectMoveForm`.
- On success: the card leaves the frame, a flash says "Confirmed. FAIR Station will add it to Zotero.", and a `Log` row is written.
- On `AlreadyDecided`: a flash says "Already decided by NAME" and the frame refreshes.
- On `Unavailable`: a flash says "Couldn't reach FAIR Station. Your decision wasn't saved. Try again."

### 9.5 Defer, dismiss and restore
- **Decide later** opens a small inline form: "Note for your colleagues (optional)" with [Cancel] [Defer]. It sends `deferred` with the note, and the card moves to Deferred.
  - The note can be edited from the Deferred tab (sends `deferred` again).
  - **Back to review** sends `pending`, and the lead rejoins To review. It may not appear there if it's no longer in the top 30. Say so in the flash: "Sent back to review. It will show if it's still among the top 30 leads."
- **Dismiss** happens immediately. The card is replaced by an inline panel: "Dismissed. Why? [Not at this reserve] [Duplicate] [Not research output] [Other…] · [Undo]".
  - Picking a reason sends `dismissed` again with that reason (§5.3).
  - **Undo** sends `pending`.
- **Restore** (Dismissed tab) sends `pending`, and the lead returns to To review, with the same top-30 caveat as above.
- Each decision writes a `Log` row. The same error handling applies as for confirm.

### 9.6 Output kinds setting

A "Showing: Articles, Books, Theses, Datasets… · **Change**" line sits at the top of the frame, above the tabs. **Change** opens a modal (`respond_to_modal_turbo_frame`) with one checkbox per group:

| Group key | Label | FAIR Station kinds |
|---|---|---|
| `articles` | Articles and preprints | article, preprint, conference_paper |
| `books` | Books and chapters | book, book_chapter |
| `theses` | Theses and dissertations | dissertation |
| `datasets` | Datasets | dataset |
| `reports` | Reports | report |
| `software` | Software | software |
| `other` | Everything else | audio_visual, event, image, interactive_resource, other, output_management_plan, peer_review, physical_object, sound, standard |

- The groups live in one constant, `PublicationLeads::KindGroups`. RAMS stores **unchecked group keys** in `reserves.publication_lead_excluded_kinds`, and expands them into FAIR Station kinds for `exclude_kinds[]`.
- Storing what's **excluded** means anything new defaults to shown. FAIR Station maps unknown kinds to `other`, so a new kind falls under "Everything else".
- At least one group must stay checked (validation error otherwise).
- Saving PATCHes `/manager/reserves/:reserve_id/publication_lead_settings`, then reloads the frame. Changes apply right away:
  - Pending leads of excluded kinds disappear from To review.
  - They come back if the kind is turned on again.
  - Confirmed and Dismissed are unaffected.
- Permission: anyone who passes `confirm_current_reserve_manager!` (with `unless: super_admin?`). It doesn't need `review_publication_leads`.
- It writes a `publication_lead_settings_updated` `Log` row (record: reserve; metadata: before and after group keys).
- It works when FAIR Station is down, since it's a RAMS-only save. The frame then shows the error state as usual.

### 9.7 Routes and controller

```ruby
namespace :manager do
  resources :reserves do
    resources :publication_leads, only: [:index], param: :match_id do
      member { post :confirm; post :dismiss; post :defer; post :restore }
      collection { get :project_options }
    end
    resource :publication_lead_settings, only: [:edit, :update]
  end
end
```

`Manager::PublicationLeadsController`:
- Runs `confirm_current_reserve_manager!` (with `unless: super_admin?`) on everything, plus `confirm_can_review_publication_leads!` on `confirm` and `dismiss` only. `defer` and `restore` from Deferred are open to all reserve personnel. Restore from **Dismissed** needs the review flag.
- Returns 404 unless `leads_enabled`.
- `index` renders the frame for `?status=&page=`.
- Member actions call `FairStation.client.decide` and answer with Turbo Streams, or redirect otherwise.
- Every FairStation call passes the reserve's `exclude_kinds` (via `PublicationLeads::KindGroups.excluded_kinds_for(reserve)`).

`Manager::PublicationLeadSettingsController` handles `edit`/`update` for §9.6, with `confirm_current_reserve_manager!` and the `leads_enabled` 404.

## 10. Email (trigger open)

The mailer follows the existing pattern: `ManagerMailer.with(reserve:, leads:).publication_leads_ready.deliver_later`, one email to all the reserve's personnel with `receive_publication_leads_email`. The body has the count, the top 3 titles with their headline reasons, and a button to Part 5.

**Open: what triggers it.** Neither RAMS nor FAIR Station schedules anything today. RAMS has no job backend or recurring jobs, and FAIR Station matching runs from rake tasks by hand. Prod RAMS runs on a separate Mac Mini, so someone with access to that machine has to check for cron or launchd jobs (`crontab -l`, `launchctl list`, `/Library/LaunchDaemons`); it can't be checked from a dev checkout.

Options:
Whatever the trigger, the email covers only leads nobody has seen before. Deferred leads are never emailed again.

1. **FAIR Station calls a small RAMS endpoint (recommended).** After a matching run that finds new leads, FAIR Station sends `POST /api/v1/reserves/:id/publication_leads_notifications` with them. RAMS sends the email and stores nothing.
   - RAMS **drops leads whose kind the reserve excludes** (D14), and sends nothing if none are left. FAIR Station doesn't need to know the setting.
   - It needs `api_clients.can_send_publication_lead_notifications` (D11).
   - FAIR Station needs a `notified_at` on the candidate to know what's new. `first_found_at` would miss an older lead that has only just made the top 30.
   - FAIR Station knows when leads are new, so this doesn't depend on RAMS scheduling.
2. **A RAMS rake task on cron.** It needs cron on the Mac Mini, and a stored "last run" that breaks D11 unless FAIR Station tracks `notified_at` and offers an endpoint to mark leads as notified.
3. **FAIR Station sends the email itself.** It's simple, but it means sending personnel email addresses to FAIR Station.
4. **No email in v1.** This is reasonable with only Quail Ridge in the pilot; managers check Part 5.

## 11. Logging

Each successful decision writes one `Log` row. Write it only after FAIR Station returns 200.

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

1. **The read and write API (§5):** the list GET, the **single-lead GET** (§5.2), and the decision POST, which returns counts. Bearer auth for a RAMS token (nothing exists in this direction yet).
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
   - **Scheduled matching.** The overview's workflow assumes nightly or weekly runs, but matching only runs from rake tasks today. This needs the same job backend as the Zotero writes (item 9).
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
10. **A production environment.** The pipeline in `docs/architecture_decisions.md` only builds dev and staging. The pilot can run against staging; production RAMS needs production FAIR Station.
11. Whatever triggers the email (§10), including `notified_at` for options 1 and 2.

## 13. Testing

- **`FairStation::Lead`:** parsing the fixture, `headline_evidence` tie-break, unknown signal, missing venue/authors/DOI, `openalex_only?`.
- **`PublicationLeads::KindGroups`:** every FAIR Station kind is in exactly one group, and group keys expand to the right kinds.
- **`FakeClient`:** applies `exclude_kinds` to pending and to the counts; transitions including defer and back-to-review, deferred leads excluded from pending and not capped, 409, Deferred/Confirmed/Dismissed responses built from decisions, `lead(match_id:)`, the `tmp/` file in development, reset between examples in test, the forced-unavailable mode.
- **`FairStation.client` selection:** for each environment and URL combination in §4. Outside development and test, a missing URL gives `UnavailableClient`, never fixture data.
- **`HttpClient`** (dev): stubbed with WebMock or the existing `stub_http_getter` pattern. Cover the request shape, error mapping (timeout → `Unavailable`, 409 → `AlreadyDecided`), that POST isn't retried, the 2s/5s timeouts, and that it never returns nil.
- **Migration and personnel:** backfill for Administrators only; a new Administrator gets both flags.
- **`dev:fair_station`** (`spec/tasks/dev_fair_station_spec.rb`, modelled on `spec/seeds/development_spec.rb`): it creates everything in §16; running it twice changes nothing; it aborts when id 27 or 90001–90003 already exist with a different name or title; it refuses to run outside development.
- **Request specs** (`spec/requests/manager/publication_leads_spec.rb`):
  - each permission row in §8, including a super admin who isn't personnel, and personnel without the flag able to defer but not confirm or dismiss;
  - the `leads_enabled` 404;
  - an ineligible project is rejected on confirm;
  - a `Log` row is written only on success, with the reserve as record, the project as `record_about`, and JSON metadata including `doi`;
  - a project not among the lead's suggested projects (from `lead(...)`), with no visit and no page 5 interest, is rejected;
  - decision responses replace the tab bar with the new counts;
  - output kinds settings: any personnel can save, unchecking every group fails validation, a `Log` row is written, and the leads request sends the expanded `exclude_kinds`;
  - the flash messages for `Unavailable` and `AlreadyDecided`.
- **System spec** (Capybara + axe, `FakeClient`):
  - review the fixture, expand evidence;
  - confirm with a project, dismiss with a reason, restore;
  - a user **without** the review flag defers with a note; a reviewer sees the note in Deferred and confirms it;
  - read-only view without the flag, where the output kinds setting can still be changed;
  - turning off Articles hides article leads and the To review count drops;
  - the error state when unavailable;
  - the approval box still saves.

## 14. Tickets

There's one ticket in each repo. Each is built on a single branch and tested there. The checklists are in build order; tick them off as commits on the branch.

### 14.1 RAMS: `feat(leads): FAIR Station publication leads on Part 5`

Branch: `feature/issue-N-fair-station-leads`. The PR title uses the same Conventional Commit format (release-please builds the changelog from it).

**Before starting:** merge `mm/proposed-projects` (or branch from it). It changes the same files (`reserve_personnel.rb`, the Staff and Notifications partials and controller, the personnel specs) and adds the `EMAIL_FLAGS` list and `Project#reserve_interests`.

**Build order**
- [ ] **Storage:** migration for `reserves.leads_enabled` and `publication_lead_excluded_kinds`, plus `reserve_personnel.review_publication_leads` and `receive_publication_leads_email`, with the Administrator backfill. `ReservePersonnelForm` sets both flags for new Administrators. Add the email flag to `EMAIL_FLAGS`, and add both checkboxes to Staff and Notifications (§6).
- [ ] **Client:** the `FairStation::Client` interface, `Lead`/`LeadPage`, the errors, `FakeClient` (fixture, `tmp/` decisions file in development, in-memory store in tests), `UnavailableClient`, and the environment selection (§4, §7). Fixture: `spec/fixtures/files/fair_station/leads_response.json`.
- [ ] **Dev setup:** the `dev:fair_station` rake task and its spec (§16), so every later step can be checked in the browser.
- [ ] **Part 5:** restructure the approval form, add the lazy `publication_leads` frame with tabs, counts, error state and empty states, and the approval help text (§9.1).
- [ ] **Card and evidence:** presenter, collapsed card, expanded evidence with bold highlights, reason text in `en.yml` (§5.4, §9.2, §9.3).
- [ ] **Confirm:** single-lead fetch, `EligibleProjects` (suggested, visited, page 5 interest), `PublicationLeadConfirmForm`, modal with autocomplete, `Log` row (§9.4, §11).
- [ ] **Dismiss and restore:** inline reason panel, undo, restore from Dismissed (§9.5).
- [ ] **Defer:** the Decide later form with a note, the Deferred tab, back to review, permissions for everyone (§9.5, D15).
- [ ] **Output kinds setting:** `KindGroups`, the settings modal and controller, `exclude_kinds` on every call (§9.6).
- [ ] **Permissions:** helpers with `unless: super_admin?`, and each row of §8.
- [ ] **Tests:** everything in §13, including the system spec with axe.
- [ ] **HTTP client:** `FairStation::HttpClient` with its own Faraday connection, 2s/5s timeouts, GET-only retry and typed errors (§7). Build it on this branch against FAIR Station staging once §5 is live. Otherwise the dev adds it as a follow-up commit; nothing else changes.
- [ ] **Docs:** `FAIR_STATION_API_URL` and `FAIR_STATION_API_TOKEN` in `docs/startup_env_variables.md`, and a "FAIR Station leads" section in `README.md` with the §16 steps.

**Done when**
- After `bin/rails db:drop dev:prime && bin/rails db:migrate dev:fair_station`, signing in as `manager@single-tree.test` and opening `/manager/reserves/27/reports/2027/report_part_5` shows all 8 fixture leads.
- A reviewer can confirm (with a project), dismiss (with a reason), restore and defer. A user without the flag can defer and change the output kinds, but can't confirm or dismiss.
- Turning off a kind hides its leads and updates the To review count.
- Stopping the fake client (`FAIR_STATION_FAKE=unavailable`) shows the error state, and the approval box still saves.
- Reserves without `leads_enabled` see the old Part 5 page unchanged.
- CI is green (RuboCop, RSpec, Jest, YARD).

**Not in this ticket:** the new-leads email (§10, waiting on the trigger decision).

### 14.2 FAIR Station: `feat: publication leads API for RAMS`

This is §12 as one ticket. Settle the §5 contract with RAMS before building.

- [ ] **API:** list GET (`status` = pending, deferred, confirmed or dismissed; `exclude_kinds`; `meta.counts`), single-lead GET, decision POST (all §5.3 transitions under `with_lock`, 409, counts in the response), bearer auth for a RAMS token.
- [ ] **Selection rules:** exclude `zotero_seed` everywhere; pending = titled, kind filter, minimum score, top 30; deferred outside the cap; confirmed and dismissed only with `decided_by`.
- [ ] **Serializer:** signal mapping (§12.4), confidence levels, `last_seen_at`, `url` rule, authors rule, `station_name` highlights.
- [ ] **Decision and deferral storage:** `rams_project_id` as a plain integer, reason, note, who and when, the deferral fields, restore clearing the snapshot.
- [ ] **Data protection:** backups, and no destructive migrations on decision data.
- [ ] **Venue and authors:** OpenAlex `authorships` and `primary_location`; DMP Works authors lifted out of the evidence signals.
- [ ] **Job backend:** for scheduled matching and Zotero writes. Zotero writes need a write key, and failures are reported through `zotero_status`.
- [ ] **Environments:** staging for the pilot; production before RAMS production can turn leads on.
- [ ] **Email trigger support** (§10), once decided.

## 15. Open items
- **Email trigger** (§10). Option 1 is recommended, or no email for the Quail Ridge pilot. Someone with Mac Mini access should check cron and launchd.
- **Settle §5 with FAIR Station before it builds the API**, especially the single-lead GET (§5.2) and the decision response that includes counts.
- **Minimum score** for the pending list (FAIR Station).
- **`mm/proposed-projects`** hasn't merged. Its last commit was 10 Nov, and its history shows a revert and a re-apply. The RAMS ticket needs it merged first (shared files, and the page 5 group). Find out when it will land.
- FAIR Station API auth details (how RAMS's token is issued and stored on the FAIR Station side).
- **FAIR Station production environment.** It isn't planned yet, and it blocks turning leads on in production RAMS.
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
| Personnel: another `people.rb` user | View Only at 27, **without** `review_publication_leads`. This is the defer-only path. |
| Projects **90001, 90002, 90003** | Fixed ids, with the fixture's titles: "Tick-borne allergy dynamics in large bipedal mammals", "Diet reconstruction from Sasquatch scat", "Lone star tick surveillance on oak savanna trails". Research projects built like `project_defaults` + the research project in `db/seeds/development/projects.rb` (owner, applicant, `project_type`, title, abstract, method fields, end date after start date, an `involves_*`, `status: :open`). |
| **No project 90004** ("Occupancy modelling of elusive large mammals") | Skipped on purpose, to test "suggested but not in RAMS, so not selectable". |
| One extra project (auto-increment id) | e.g. "Acorn woodpecker granary census", so the "Other projects at this reserve" autocomplete has a result. |
| One approved visit per project at 27 | Copy the visit in `projects.rb` (~line 128): `user`, `project`, `reserve`, `purpose_of_visit`, `project_type: "research"` (Visit's own lowercase enum), times, end date after start date, `starts_at`/`ends_at`, **`sign_token`** (NOT NULL, set with `SecureRandom`), `status: :approved`. |

At the end it prints the sign-in details and the URLs.

Notes:
- Creating projects with fixed ids moves MySQL's `AUTO_INCREMENT` for `projects` to 90004+, so later local projects get ids in the 90000s. That's harmless and resets on `db:drop dev:prime`.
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
- **Reset decisions:** `rm tmp/fair_station_fake_decisions.json`
- **Test the error state:** `FAIR_STATION_FAKE=unavailable bin/dev`
