-- Migration V4: Role Escalation Protection (P0), Message Read-Receipt Column Restriction (P1),
-- and Function Search-Path Hardening
-- Idempotent & safe to run on existing Supabase projects.

-- ============================================================================
-- 1. P0: PROTECT public.profiles.role FROM SELF-ESCALATION
-- ============================================================================

-- Harden RLS policy on profiles with explicit WITH CHECK
DROP POLICY IF EXISTS "Users can update own profile" ON public.profiles;
CREATE POLICY "Users can update own profile" ON public.profiles
FOR UPDATE TO authenticated
USING (auth.uid() = id)
WITH CHECK (auth.uid() = id);

-- Column-level privilege restriction: authenticated users can only update safe profile display fields
REVOKE UPDATE ON public.profiles FROM anon, authenticated;
GRANT UPDATE (full_name, avatar_url, updated_at) ON public.profiles TO authenticated;

-- Defense-in-depth trigger: reject role/id/email changes unless executed by admin or privileged backend
CREATE OR REPLACE FUNCTION public.guard_profile_role()
RETURNS TRIGGER AS $$
BEGIN
  IF auth.uid() IS NOT NULL AND NOT public.is_admin() THEN
    IF NEW.role IS DISTINCT FROM OLD.role
       OR NEW.id IS DISTINCT FROM OLD.id
       OR NEW.email IS DISTINCT FROM OLD.email THEN
      RAISE EXCEPTION 'Only administrators can modify user role or identity fields';
    END IF;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

DROP TRIGGER IF EXISTS trg_guard_profile_role ON public.profiles;
CREATE TRIGGER trg_guard_profile_role
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.guard_profile_role();

-- ============================================================================
-- 2. P1: RESTRICT public.messages UPDATES TO is_read ONLY
-- ============================================================================

DROP POLICY IF EXISTS "Recipients mark messages read" ON public.messages;
CREATE POLICY "Recipients mark messages read" ON public.messages
FOR UPDATE TO authenticated
USING (
  sender_id != auth.uid()
  AND EXISTS (
    SELECT 1 FROM public.conversations c
    WHERE c.id = messages.conversation_id
      AND (c.patient_id = auth.uid() OR c.doctor_id = auth.uid())
  )
)
WITH CHECK (
  sender_id != auth.uid()
  AND EXISTS (
    SELECT 1 FROM public.conversations c
    WHERE c.id = messages.conversation_id
      AND (c.patient_id = auth.uid() OR c.doctor_id = auth.uid())
  )
);

-- Column-level privilege restriction: authenticated recipients can only update is_read
REVOKE UPDATE ON public.messages FROM anon, authenticated;
GRANT UPDATE (is_read) ON public.messages TO authenticated;

-- Defense-in-depth trigger: ensure content, sender_id, conversation_id, and timestamps remain immutable
CREATE OR REPLACE FUNCTION public.guard_message_read_receipt()
RETURNS TRIGGER AS $$
BEGIN
  IF auth.uid() IS NOT NULL THEN
    IF NEW.id IS DISTINCT FROM OLD.id
       OR NEW.conversation_id IS DISTINCT FROM OLD.conversation_id
       OR NEW.sender_id IS DISTINCT FROM OLD.sender_id
       OR NEW.content IS DISTINCT FROM OLD.content
       OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
      RAISE EXCEPTION 'Only is_read can be updated on messages';
    END IF;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

DROP TRIGGER IF EXISTS trg_guard_message_read_receipt ON public.messages;
CREATE TRIGGER trg_guard_message_read_receipt
  BEFORE UPDATE ON public.messages
  FOR EACH ROW EXECUTE FUNCTION public.guard_message_read_receipt();

-- ============================================================================
-- 3. HARDEN SEARCH_PATH ON EXISTING SECURITY DEFINER FUNCTIONS
-- ============================================================================

ALTER FUNCTION public.is_admin() SET search_path = public;
ALTER FUNCTION public.handle_new_user() SET search_path = public;
ALTER FUNCTION public.guard_doctor_verification() SET search_path = public;
ALTER FUNCTION public.update_conversation_on_message() SET search_path = public;

REVOKE EXECUTE ON FUNCTION public.is_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_admin() TO authenticated;

REVOKE EXECUTE ON FUNCTION public.guard_doctor_verification() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.update_conversation_on_message() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.guard_profile_role() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.guard_message_read_receipt() FROM PUBLIC, anon, authenticated;
