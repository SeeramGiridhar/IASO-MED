-- Additive, idempotent migration for L3 shared AI chat response cache (`public.ai_cache`).
-- Works both on fresh databases and on existing `ai_cache` tables created earlier
-- with only (prompt_hash, response_text, created_at).

create table if not exists public.ai_cache (
  prompt_hash text primary key,
  response_text text not null,
  created_at timestamptz not null default timezone('utc'::text, now())
);

alter table public.ai_cache
  add column if not exists preferred_language text not null default 'en',
  add column if not exists prompt_preview text,
  add column if not exists expires_at timestamptz not null default (now() + interval '30 days');

create index if not exists idx_ai_cache_lang_expires
  on public.ai_cache (preferred_language, expires_at);

alter table public.ai_cache enable row level security;

-- Authenticated users can read non-expired cached replies.
drop policy if exists "ai_cache_read_authenticated" on public.ai_cache;
create policy "ai_cache_read_authenticated"
  on public.ai_cache
  for select
  to authenticated
  using (expires_at > now());

-- Authenticated users can insert new cached replies.
drop policy if exists "ai_cache_insert_authenticated" on public.ai_cache;
create policy "ai_cache_insert_authenticated"
  on public.ai_cache
  for insert
  to authenticated
  with check (char_length(response_text) > 0);
