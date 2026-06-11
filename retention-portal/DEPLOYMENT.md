# Deploying the Retention Sample Portal

Two clouds are involved: **Supabase** (database, login, photo storage) and
**Netlify** (hosts the web pages). Do Supabase first, then Netlify.

---

## Part A — Supabase (the data side)

**1. Create a project**
- Go to https://supabase.com → sign in → **New project**.
- Name it (e.g. `retention-portal`), pick a region close to WA (Sydney), set a
  database password (save it), **Create**.

**2. Create the database tables**
- Left sidebar → **SQL Editor** → **New query**.
- Open `supabase/schema.sql` from this folder, copy all of it, paste, click **Run**.
- You should see "Success". This builds the table, the auto-calculated columns,
  the security rules, the sign-off lock, and the private `retention-images` bucket.

**3. Create user logins**
- Left sidebar → **Authentication** → **Users** → **Add user** → **Create new user**.
- Enter each operator/reviewer's email + a password. Repeat for each person.
- (Optional) To show initials instead of email on sign-off, click the user →
  **User Metadata** → add `initials` = e.g. `RURI`.

**4. Copy your keys** (needed in Part B)
- Left sidebar → **Project Settings** → **API**.
- Copy two values: **Project URL** and the **anon / public** key.
- (Ignore the `service_role` key — never put that in a website.)

---

## Part B — Netlify (the web portal)

### Recommended: deploy from GitHub (auto-updates, generates config for you)

**5. Put the code on GitHub**
- Create a new repo on github.com (private is fine).
- Push this `retention-portal` folder to it. From the folder in a terminal:
  ```
  git init
  git add .
  git commit -m "Retention sample portal"
  git branch -M main
  git remote add origin https://github.com/YOURNAME/retention-portal.git
  git push -u origin main
  ```

**6. Connect it to Netlify**
- Go to https://app.netlify.com → **Add new site** → **Import an existing project**.
- Choose **GitHub**, authorise, pick your repo.
- Netlify reads `netlify.toml` automatically (publish folder = `public`). Leave the
  build settings as detected.

**7. Add your Supabase keys to Netlify**
- Before the first deploy finishes (or in **Site configuration → Environment
  variables**), add two variables:
  - `SUPABASE_URL` = the Project URL from step 4
  - `SUPABASE_ANON_KEY` = the anon/public key from step 4
- Then **Deploys → Trigger deploy → Deploy site** so the build picks them up.
  The build writes `config.js` for you from these variables.

**8. Open it**
- Netlify gives you a URL like `https://your-site.netlify.app`.
- You'll land on the login page → sign in with a user you made in step 3.

---

### Quick alternative: drag-and-drop (no GitHub, no auto-build)

Use this only for a fast trial. It skips the build step, so you must create the
config file yourself first:

1. In `public/`, copy `config.example.js` to `config.js` and paste in your
   Project URL and anon key.
2. Go to https://app.netlify.com → **Add new site → Deploy manually**.
3. Drag the **`public`** folder onto the drop zone (a folder is fine — no zip needed).
4. Netlify gives you a URL. Done.

To update later you re-drag the folder. (The GitHub route updates automatically on
every push, which is why it's preferred.)

---

## Part C — Put it on the iPad

- Open the Netlify URL in **Safari** on the iPad.
- Share button → **Add to Home Screen**. It now opens like an app, full screen,
  and the photo button uses the camera.

---

## Trying the full flow

1. **Capture** → enter a batch number → it says "new batch" → fill pack type,
   weight, densimeter, take a photo → **Save start**.
2. At best-before+1, **Capture** → enter the same batch → it offers the open
   sample → record end weight, densimeter, photo, result → **Save end**.
3. **Review** → open that sample → confirm the final result → **Sign off** (locks it).
4. **Dashboard** → the signed-off sample now appears in the charts and totals.

> A sample only appears on the Dashboard after sign-off (the dashboard defaults to
> "signed off only"). The Review page shows every sample at every stage.
