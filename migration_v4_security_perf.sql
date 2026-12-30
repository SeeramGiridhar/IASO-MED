-- Migration v4: Security & Performance Advisor Remediation
-- Addresses qa-report.md Supabase Security & Performance findings

-- 1. Lock search_path on SECURITY DEFINER functions
ALTER FUNCTION public.is_admin() SET search_path = public;
ALTER FUNCTION public.handle_new_user() SET search_path = public;
ALTER FUNCTION public.guard_doctor_verification() SET search_path = public;
ALTER FUNCTION public.update_conversation_on_message() SET search_path = public;

-- 2. Revoke direct RPC execution of trigger functions from anon/authenticated
REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.guard_doctor_verification() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.update_conversation_on_message() FROM PUBLIC, anon, authenticated;

-- 3. Add missing foreign key indexes flagged by Performance Advisors
CREATE INDEX IF NOT EXISTS idx_conversations_appointment_id ON public.conversations(appointment_id);
CREATE INDEX IF NOT EXISTS idx_doctors_verified_by ON public.doctors(verified_by);
CREATE INDEX IF NOT EXISTS idx_messages_sender_id ON public.messages(sender_id);
