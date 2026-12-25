<div align="center">
<img width="1200" height="475" alt="GHBanner" src="https://ai.google.dev/static/site-assets/images/share-ais-513315318.png" />
</div>

# Run and deploy your AI Studio app

This contains everything you need to run your app locally.

View your app in AI Studio: https://ai.studio/apps/52491d68-da05-4b27-acb5-3511e7d85fe3

## Run Locally

**Prerequisites:**  Node.js


1. Install dependencies:
   `npm install`
2. Copy [.env.example](.env.example) to `.env` and configure `GEMINI_API_KEY`,
   `VITE_SUPABASE_URL`, and `VITE_SUPABASE_ANON_KEY`. The `.env` file is ignored
   by Git; use the Supabase anon key only in `VITE_` variables.
3. Run the app:
   `npm run dev` (PowerShell: `npm.cmd run dev`)

## Supabase database deployment

The `Supabase database sync` GitHub Actions workflow applies ordered files in
`supabase/migrations/` to the linked Supabase project when those files change on
`main`. Add these GitHub repository secrets to enable automatic sync:

- `SUPABASE_ACCESS_TOKEN` — a Supabase personal access token
- `SUPABASE_PROJECT_ID` — the project reference (not the project URL)
- `SUPABASE_DB_PASSWORD` — the database password

If any secret is missing, the workflow reports a notice and skips the database
push without failing the GitHub run. To apply the complete catalog setup
manually instead, run `supabase/MASTER_SYNC_AND_SEED.sql` once in the Supabase
SQL Editor.
