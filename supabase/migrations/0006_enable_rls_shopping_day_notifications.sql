-- Close the "Table publicly accessible / rls_disabled_in_public" advisor warning.
--
-- 0002 created `shopping_day_notifications` but never enabled RLS on it, so
-- anyone holding the anon key could read, insert, or delete its rows. Deleting
-- them is the interesting attack: the table is the dedupe ledger for the 9am
-- shopping-day push, so an empty table means every member gets re-notified on
-- each cron tick.
--
-- The table is internal bookkeeping. The only writer is the
-- `send-shopping-reminders` edge function, which connects with the
-- service-role key — and service role bypasses RLS entirely. So RLS with no
-- policies at all is the correct end state: deny every anon/authenticated
-- request, leave the edge function untouched.
--
-- Paste into Supabase SQL Editor after 0005_claim_pending_membership.sql.

alter table public.shopping_day_notifications enable row level security;

-- Belt and braces: RLS is only consulted for roles that hold the underlying
-- grant in the first place, and a future `grant ... to authenticated` plus a
-- careless permissive policy is the usual way a table like this leaks again.
-- Nothing in the app needs these grants, so drop them.
revoke all on public.shopping_day_notifications from anon, authenticated;
