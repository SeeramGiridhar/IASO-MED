# IASO Med

AI-powered medical report analysis and patient–doctor healthcare management platform built with React, TypeScript, Tailwind CSS, Supabase, and Vercel Serverless Functions.

## Supported Deployment Host

- **Primary / Supported Host:** **Vercel** (required for the serverless endpoints `/api/analyze` and `/api/chat` in `api/`).
- Static-only hosts (such as GitHub Pages) do not execute `api/` serverless functions and are not supported for live AI report analysis or AI chat.

## Environment Variables

Configure these in `.env.local` for local development (with `vercel dev`) and in **Vercel Project Settings → Environment Variables**:

| Variable | Scope | Description |
|---|---|---|
| `VITE_SUPABASE_URL` | Client (`VITE_`) | Supabase project URL |
| `VITE_SUPABASE_ANON_KEY` | Client (`VITE_`) | Supabase anon/publishable key |
| `GEMINI_API_KEY` | **Server-side only** | Google Gemini API key read by `api/analyze.js` and `api/chat.js` (never prefix with `VITE_`) |

## Database Migration Order

Apply the SQL scripts in your Supabase project in this exact order:

1. `supabase_schema.sql` — core tables (`profiles`, `patients`, `doctors`, `reports`, `appointments`), storage bucket, and base RLS
2. `migration_v2.sql` — multi-file report columns, doctor discovery policies, and performance indexes
3. `migration_v3.sql` — `admin` role, `is_admin()`, doctor credential verification workflow, and `conversations` / `messages` tables
4. `migration_v4.sql` — column-level + trigger protection blocking `profiles.role` escalation, restricting `messages` updates to `is_read`, and hardening `SECURITY DEFINER` function `search_path`

## Local Development & Release Checks

```bash
npm ci
npm run lint
npm run build
npm run dev
```

For full end-to-end, security, accessibility, performance, and staging workflow tests (signup, doctor verification, report upload, and messaging), see `qa-suite/README.md`.
