# Groceries — project conventions

## Supabase migrations

Migrations in `supabase/migrations/` are **applied by hand**: there is no
`supabase db push`, no CLI link, and no CI step. Each file is pasted into the
Supabase SQL Editor, in filename order, and each header comment names the
migration it follows.

Consequences:

- Committing, merging, or a green CI run says **nothing** about whether a
  migration has run. Never report a schema change as done because it landed in
  git — say that it still has to be pasted into the SQL Editor.
- To find out whether something is applied, query the live schema
  (`pg_class`, `information_schema`, or the table itself), don't read the
  migration file.
- Write statements idempotently where the syntax allows it
  (`create or replace`, `if not exists`, `enable row level security`), because
  re-pasting a file is the normal way to recover from a half-applied migration.

## Row-level security on new tables

**Every `create table public.*` in a migration must be followed, in the same
statement block, by `alter table ... enable row level security`** — plus either
its policies or an explicit comment saying no policies are intended and why.

This is not optional hardening. Supabase's default privileges grant `anon` and
`authenticated` on new tables in `public`, and the anon key ships in the client
bundle, so a table without RLS is readable and writable by anyone who loads the
app. RLS is the only thing standing between the two.

`0002_push_notifications.sql` got this wrong once: it created
`push_subscriptions` with RLS and four policies, then created
`shopping_day_notifications` immediately below with neither, leaving the
shopping-day dedupe ledger open to deletion by any visitor.
`0006_enable_rls_shopping_day_notifications.sql` closed it.

Two shapes are correct, depending on who reads the table:

- **App-facing table** — RLS on, plus policies. Household tables gate on
  `public.is_member()`; per-user tables gate on `user_id = auth.uid()`
  (see `0001_init.sql` and `push_subscriptions` in `0002`).
- **Internal bookkeeping, written only by an edge function** — RLS on with *no
  policies at all*, and `revoke all ... from anon, authenticated`. Edge
  functions connect with the service-role key, which bypasses both RLS and
  grants, so deny-all costs nothing. The `revoke` matters: it stops a future
  careless policy from re-opening the table.

After applying any migration that creates a table, run
`supabase/audit_rls.sql` in the SQL Editor. Zero rows is the pass condition.
Supabase's own Database → Advisors catches the same class of mistake, and is
what surfaced the `0002` bug.
