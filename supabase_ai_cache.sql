-- Additive migration for L3 shared AI chat response cache (`public.ai_cache`).
-- Review and run manually in the Supabase SQL Editor when ready.
-- Safe & idempotent: uses IF NOT EXISTS.

create table if not exists public.ai_cache (
  prompt_hash text primary key,
  preferred_language text not null default 'en',
  prompt_preview text,
  response_text text not null,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '30 days')
);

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
