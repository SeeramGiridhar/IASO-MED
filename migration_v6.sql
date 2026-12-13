-- Migration V6: Private 3x3 Security Pattern Lock Table & RPCs
-- Idempotent & safe to run on existing Supabase projects.

CREATE TABLE IF NOT EXISTS public.user_security_settings (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  pattern_hash TEXT NOT NULL,
  pattern_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

ALTER TABLE public.user_security_settings ENABLE ROW LEVEL SECURITY;

-- Keep pattern_hash private: no direct client SELECT/INSERT/UPDATE/DELETE policies.
-- All reads/writes go strictly through scoped SECURITY DEFINER RPCs for auth.uid().

CREATE OR REPLACE FUNCTION public.get_pattern_lock_status()
RETURNS BOOLEAN AS $$
DECLARE
  uid UUID := auth.uid();
BEGIN
  IF uid IS NULL THEN
    RETURN FALSE;
  END IF;

  RETURN COALESCE(
    (SELECT pattern_enabled FROM public.user_security_settings WHERE user_id = uid),
    FALSE
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

CREATE OR REPLACE FUNCTION public.set_security_pattern(p_hash TEXT)
RETURNS VOID AS $$
DECLARE
  uid UUID := auth.uid();
BEGIN
  IF uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF p_hash IS NULL OR length(trim(p_hash)) <> 64 THEN
    RAISE EXCEPTION 'Invalid security pattern hash';
  END IF;

  INSERT INTO public.user_security_settings (user_id, pattern_hash, pattern_enabled, updated_at)
  VALUES (uid, trim(p_hash), TRUE, timezone('utc'::text, now()))
  ON CONFLICT (user_id) DO UPDATE
    SET pattern_hash = EXCLUDED.pattern_hash,
        pattern_enabled = TRUE,
        updated_at = timezone('utc'::text, now());
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

CREATE OR REPLACE FUNCTION public.verify_security_pattern(p_hash TEXT)
RETURNS BOOLEAN AS $$
DECLARE
  uid UUID := auth.uid();
BEGIN
  IF uid IS NULL OR p_hash IS NULL THEN
    RETURN FALSE;
  END IF;

  RETURN EXISTS (
    SELECT 1
    FROM public.user_security_settings
    WHERE user_id = uid
      AND pattern_enabled = TRUE
      AND pattern_hash = trim(p_hash)
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

CREATE OR REPLACE FUNCTION public.disable_security_pattern()
RETURNS VOID AS $$
DECLARE
  uid UUID := auth.uid();
BEGIN
  IF uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  DELETE FROM public.user_security_settings WHERE user_id = uid;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

REVOKE EXECUTE ON FUNCTION public.get_pattern_lock_status() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_pattern_lock_status() TO authenticated;

REVOKE EXECUTE ON FUNCTION public.set_security_pattern(TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_security_pattern(TEXT) TO authenticated;

REVOKE EXECUTE ON FUNCTION public.verify_security_pattern(TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.verify_security_pattern(TEXT) TO authenticated;

REVOKE EXECUTE ON FUNCTION public.disable_security_pattern() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.disable_security_pattern() TO authenticated;
