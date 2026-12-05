-- Audit: which tables in `public` can the anon key reach with no RLS?
--
-- Supabase's default privileges grant `anon` and `authenticated` on every new
-- table in `public`, and the anon key is in the client bundle. RLS is the only
-- thing that makes such a table safe, so a table with grants and no RLS is
-- world-readable and world-writable.
--
-- Run this in the SQL Editor after any migration that creates a table.
-- ZERO ROWS IS THE PASS CONDITION. Any row returned is an exposed table:
-- either enable RLS and add policies, or (for internal bookkeeping written
-- only by a service-role edge function) enable RLS with no policies and
-- `revoke all on public.<table> from anon, authenticated`.
--
-- The `policies` column is there to catch the subtler case where someone has
-- enabled RLS but the table still holds grants — not a finding on its own,
-- just context for the row.

select
  c.relname as table_name,
  (select count(*) from pg_policy p where p.polrelid = c.oid) as policies
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and c.relkind in ('r', 'p')          -- ordinary + partitioned tables
  and not c.relrowsecurity
  and exists (
    select 1
    from information_schema.role_table_grants g
    where g.table_schema = 'public'
      and g.table_name = c.relname
      and g.grantee in ('anon', 'authenticated')
  )
order by c.relname;
