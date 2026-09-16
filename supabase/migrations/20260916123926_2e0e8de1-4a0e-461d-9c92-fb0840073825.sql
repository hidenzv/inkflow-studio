REVOKE ALL ON FUNCTION public.update_updated_at_column() FROM anon, authenticated;
REVOKE ALL ON FUNCTION public.handle_new_user() FROM anon, authenticated;
REVOKE ALL ON FUNCTION public.handle_new_studio_subscription() FROM anon, authenticated;
REVOKE ALL ON FUNCTION public.enforce_artist_limit() FROM anon, authenticated;
REVOKE ALL ON FUNCTION public.enforce_member_limit() FROM anon, authenticated;
REVOKE ALL ON FUNCTION public.enforce_invite_limit() FROM anon, authenticated;
REVOKE ALL ON FUNCTION public.plan_limit_for(uuid, text) FROM anon, authenticated;