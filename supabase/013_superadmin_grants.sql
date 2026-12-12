-- 013: grant superadmin by email, including to people who have not signed
-- in yet.
--
-- Run after 012. Safe to re-run.
--
-- profiles rows are created by handle_new_user() on first sign-in, so an
-- account that does not exist yet has no row to flag. superadmin_grants
-- holds the emails; handle_new_user() now checks it as the profile is
-- created, and existing profiles are flagged here directly.
--
-- Nobody can write this table through the API: RLS is on and there is no
-- insert, update or delete policy. Superadmins may read it. Grants are
-- added here, in SQL, on purpose.

create table if not exists public.superadmin_grants (
  email text primary key check (email = lower(email)),
  note text,
  created_at timestamptz not null default now()
);

alter table public.superadmin_grants enable row level security;

drop policy if exists "superadmins read grants" on public.superadmin_grants;
create policy "superadmins read grants"
  on public.superadmin_grants for select to authenticated
  using ((select public.is_superadmin()));

insert into public.superadmin_grants (email, note) values
  ('ib2657@columbia.edu',        'Curator.'),
  ('michael.roger@columbia.edu', 'Course staff: reviews all three apps.'),
  ('ni2302@columbia.edu',        'Course staff: reviews all three apps.'),
  ('lc3251@columbia.edu',        'Course staff: reviews all three apps.')
on conflict (email) do update set note = excluded.note;

-- Listed individually as well, so they keep access even if the
-- columbia.edu domain row is ever switched off.
insert into public.whitelisted_emails (email, note, is_active)
select g.email, 'Superadmin (013).', true
  from public.superadmin_grants g
 where not exists (select 1 from public.whitelisted_emails w where w.email = g.email);

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, email, is_superadmin)
  values (
    new.id,
    new.email,
    exists (select 1 from public.superadmin_grants g where g.email = lower(new.email))
  );
  return new;
end;
$$;

-- Accounts that already exist.
update public.profiles p
   set is_superadmin = true
  from public.superadmin_grants g
 where lower(p.email) = g.email
   and not p.is_superadmin;
