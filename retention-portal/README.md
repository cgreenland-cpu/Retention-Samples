# Retention Sample Portal

A mobile-first portal for capturing and signing off prepack avocado retention samples
(SQF Form 7/28 9a). Built as a static site on **Netlify** with **Supabase** for the
database, image storage and authentication. No build framework — Supabase is called
directly from the browser, protected by Row Level Security.

## What it does

**Two-phase sample lifecycle**, matching the spreadsheet form:

1. **Start** (packing day) — grower, customer, pack type (1 Kg / 5 Pk), storage
   condition (Ambient / Cool Room), packing date, target life, start weight, start
   pressure (densimeter), correct-label check, and a start photo.
2. **End** (best-before + 1) — end weight, end pressure, end photo, condition comment
   and result. Weight loss, % weight loss and pressure loss are calculated
   automatically, and a result is **suggested** from the pack-type weight thresholds
   (the operator confirms based on internal condition).
3. **Sign-off** — a reviewer locks the completed record. Once signed off it is
   immutable (enforced by a database trigger) for SQF data integrity.

**Capture page (`index.html`)** — the floor/iPad page. You enter a batch number and it
checks for an open sample:

- No open sample → starts a **new** sample (Start measurement).
- One or more open samples exist → it asks *"is this one of these open samples, or a
  new sample?"* Pick the open one to record its End measurement, or force a new one.
  This is the human-error guard you asked for.

Photos use the device camera (`capture="environment"`) and are compressed client-side
before upload.

**Review page (`review.html`)** — filterable list (status / pack / condition / month),
monthly summary tiles, detail view with both photos and all metrics, sign-off button,
and CSV export.

## Files

```
retention-portal/
├── netlify.toml              Netlify config (publish dir, config.js generation, headers)
├── scripts/build-config.sh   Writes config.js from Netlify env vars at deploy
├── supabase/schema.sql       Database schema, RLS, storage bucket, sign-off lock
└── public/
    ├── index.html            Capture page (Start / End)
    ├── review.html           Review + sign-off
    ├── login.html            Email/password sign-in
    ├── config.example.js     Copy to config.js for local dev
    ├── css/styles.css
    └── js/
        ├── db.js             Supabase client + data access + image upload/compress
        └── calc.js           Loss calcs, end-date + result suggestions, thresholds
```

## Setup

### 1. Supabase

1. Create a project at https://supabase.com.
2. **SQL Editor → New query** → paste the contents of `supabase/schema.sql` → **Run**.
   This creates the table, calculated columns, RLS policies, the sign-off lock trigger,
   and the private `retention-images` storage bucket.
3. **Authentication → Users → Add user** for each operator/reviewer (email + password).
   - Optional: set a `initials` value under user metadata so the sign-off shows initials
     (e.g. "RURI") instead of the email. The app reads `user_metadata.initials`, then
     `full_name`, then falls back to the email.
   - If you'd rather let staff self-register, enable email sign-ups under
     **Authentication → Providers → Email** (and consider turning off "Confirm email"
     for an internal tool, or keep it on for stronger control).
4. **Project Settings → API** → copy the **Project URL** and the **anon public** key.

> The anon key is designed to be public — it is safe in the browser. Your data is
> protected by Row Level Security (only authenticated users can read/write). Never put
> the `service_role` key in the front end.

### 2. Netlify

1. Push this folder to a Git repo (GitHub/GitLab) and **Import** it in Netlify, or drag
   the folder into Netlify. The publish directory is `public`.
2. **Site settings → Environment variables** → add:
   - `SUPABASE_URL` = your project URL
   - `SUPABASE_ANON_KEY` = your anon public key
3. Deploy. `scripts/build-config.sh` runs during the build and writes
   `public/config.js` from those variables, so no keys are committed.

### 3. Local development

```bash
cp public/config.example.js public/config.js   # then paste your URL + anon key
cd public && python3 -m http.server 8080        # open http://localhost:8080
```
(Use a server rather than opening the file directly — ES module imports need http.)

## Acceptance thresholds

Defined in `public/js/calc.js` (not the database, so they're easy to change):

| Pack | Acceptable | With conditions | Rejected |
|------|-----------|-----------------|----------|
| 1 Kg | end ≥ 1000 g | (weight ok but condition poor — operator sets) | < 1000 g |
| 5 Pk | end ≥ 700 g  | 650–700 g | < 650 g |

The app suggests a result from end weight; the operator can always override based on
internal condition (rots, bruising, etc.).

## Notes to verify before going live

- Confirm the **end-date rule**. The app uses *packing date + target life + 1*
  ("Best Before + 1") and the date is editable on the End form — check this matches
  your QA procedure.
- The "with conditions" suggestion is weight-based only; the final call on internal
  condition is the operator's. Confirm that matches how your team grades.
- Decide whether to require email confirmation / who can create accounts.
- This portal records data only — it does not replace the monthly summary graphs in
  your spreadsheet. The CSV export is there to feed reporting; a dashboard could be
  added later.

*General implementation guidance — your SQF practitioner should confirm the workflow,
thresholds and record-retention settings meet your certification requirements before
relying on it for audits.*
