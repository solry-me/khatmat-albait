-- R25 security fixes. Run as the database owner, after 20261215_harden_circles.sql.
-- A new file on purpose: a project that already recorded 20261215 never re-runs it, so fixes
-- added there would never arrive. Idempotent: applying it twice changes nothing.
-- Keep supabase/schema.sql in sync (supabase/tests/run.sh diffs the two).
begin;

-- Nobody may keep managing a house they no longer live in.
-- Before 20261215, leave_circle let the creator leave without handing the house on. Such a
-- former creator could still rotate the code (and read the new one), remove the people left
-- inside, and deleting their account cascaded through the house, wiping everyone's
-- membership and parts. Lock both tables so no join or leave runs while we repair.
lock table public.circles, public.circle_members in share row exclusive mode;

-- A house with nobody in it is invisible to everyone. leave_circle deletes a house when its
-- last member goes, so finish that job for empty houses an older version left behind.
do $$
declare n int;
begin
  delete from public.circles c
    where not exists (select 1 from public.circle_members m where m.circle_id = c.id);
  get diagnostics n = row_count;
  if n > 0 then raise notice 'deleted % empty houses', n; end if;
end $$;

-- Hand each house whose creator is no longer a member to its earliest member (the successor
-- leave_circle picks). The departed creator still knows the old invite code, so the house
-- gets a new one, and the creator's retry token leaves with them.
with successors as (
  select distinct on (circle_id) circle_id, user_id
  from public.circle_members order by circle_id, joined_at, user_id
)
update public.circles c
   set created_by = s.user_id, create_request_id = null, code = public.new_circle_code()
  from successors s
 where c.id = s.circle_id
   and not exists (select 1 from public.circle_members m where m.circle_id = c.id and m.user_id = c.created_by);

-- Deleting an account must never cascade through a house other people still live in. With
-- RESTRICT the database refuses to delete a user who still owns a house. delete_my_account
-- hands every house on first; any manual clean-up of auth.users must do the same.
alter table public.circles drop constraint if exists circles_created_by_fkey;
alter table public.circles add constraint circles_created_by_fkey foreign key (created_by)
  references auth.users(id) on delete restrict;
-- The owner must always be one of the house's members. Checked at commit, because creating a
-- house inserts the house before its first member, and handing a house on deletes the old
-- owner's membership before naming the new owner.
alter table public.circles drop constraint if exists owner_is_member;
alter table public.circles add constraint owner_is_member foreign key (id, created_by)
  references public.circle_members(circle_id, user_id) deferrable initially deferred;

-- Old builds sent real streaks; the app now keeps them on the phone, so clear what was stored.
update public.circle_members set streak = 0 where streak <> 0;

-- Invite codes are generated on the server. The legacy invite_code argument is ignored.
create or replace function public.create_circle(circle_name text, member_name text, invite_code text default null,
  dedication text default null, max_members int default 5, request_id uuid default null)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare c uuid; new_code text;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  -- Shared with join_circle and delete_my_account: a house created during account deletion
  -- waits for it instead of slipping past its loop.
  perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text, 0));
  perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text, 1));
  if request_id is not null then
    select id into c from circles where created_by = auth.uid() and create_request_id = request_id;
    if found then return c; end if;
  end if;
  new_code := new_circle_code();
  -- Plus receipts cannot yet be verified server-side. Never accept a cap above 30.
  insert into circles(name, dedication, code, max_members, created_by, create_request_id)
    values(circle_name, dedication, new_code, least(greatest(max_members, 2), 30), auth.uid(), request_id) returning id into c;
  insert into circle_members(circle_id, user_id, name) values(c, auth.uid(), member_name);
  perform redistribute_juz(c);
  return c;
end $$;

create or replace function public.join_circle(invite_code text, member_name text)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare c uuid; cap int; cnt int;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  -- Shared with create_circle and delete_my_account (see there).
  perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text, 0));
  perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text, 2));
  select count(*) into cnt from circle_join_attempts where user_id = auth.uid() and attempted_at > now() - interval '1 hour';
  if cnt >= 10 then return null; end if;
  -- Nobody's attempts outlive the hour they count for (the privacy policy says so).
  delete from circle_join_attempts where attempted_at <= now() - interval '1 hour';
  insert into circle_join_attempts(user_id) values(auth.uid());
  select id, max_members into c, cap from circles where code = upper(regexp_replace(invite_code, '[[:space:]-]', '', 'g')) for update;
  if c is null then return null; end if;
  if is_member(c) then
    update circle_members set name = member_name where circle_id = c and user_id = auth.uid();
    return c;
  end if;
  select count(*) into cnt from circle_members where circle_id = c;
  if cnt >= cap then return null; end if;
  insert into circle_members(circle_id, user_id, name) values(c, auth.uid(), member_name);
  perform redistribute_juz(c);
  return c;
end $$;

create or replace function public.leave_circle(c uuid) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  perform 1 from circles where id = c for update;
  delete from circle_members where circle_id = c and user_id = auth.uid();
  if not found then return; end if;
  if not exists(select 1 from circle_members where circle_id = c) then
    delete from circles where id = c;
  else
    update circle_juz set user_id = null where circle_id = c and user_id = auth.uid();
    -- The retry token belongs to the original creator. The successor may already use it.
    update circles set create_request_id = null,
      created_by = (select user_id from circle_members where circle_id = c order by joined_at, user_id limit 1)
      where id = c and created_by = auth.uid();
    perform redistribute_juz(c);
  end if;
end $$;

-- Deletes the caller's account: leaves every house (as leave_circle does: parts go back, a
-- surviving house passes to its earliest member, the last member's departure deletes the
-- house), clears their join attempts, then removes the anonymous user.
-- Apple requires in-app account deletion, guest accounts included.
create or replace function public.delete_my_account() returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare c uuid;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  -- The lock create_circle and join_circle take first, so neither can add a house mid-loop.
  perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text, 0));
  -- A fixed order keeps two deletions that share houses from deadlocking.
  for c in select circle_id from circle_members where user_id = auth.uid() order by circle_id loop
    perform leave_circle(c);
  end loop;
  -- Ownership must never carry the user delete into a house: stop instead of cascading.
  if exists(select 1 from circles where created_by = auth.uid()) then
    raise exception 'account still owns a house';
  end if;
  delete from circle_join_attempts where user_id = auth.uid();
  delete from auth.users where id = auth.uid();
end $$;

-- Owner tools also require the owner to still be a member (owner_is_member makes that the
-- rule, this keeps it true even if the constraint were ever dropped).
create or replace function public.remove_member(c uuid, member uuid) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  perform 1 from circles where id = c and created_by = auth.uid() and is_member(c) for update;
  if not found then raise exception 'owner only'; end if;
  if member = auth.uid() then raise exception 'use leave_circle'; end if;
  delete from circle_members where circle_id = c and user_id = member;
  if not found then return; end if;
  -- Expire saved invites under the same row lock, only on an actual removal.
  update circles set code = new_circle_code() where id = c;
  update circle_juz set user_id = null where circle_id = c and user_id = member;
  perform redistribute_juz(c);
end $$;
create or replace function public.rotate_code(c uuid) returns text
language plpgsql security definer set search_path = public, pg_temp as $$
declare new_code text;
begin
  update circles set code = new_circle_code()
    where id = c and created_by = auth.uid() and is_member(c) returning code into new_code;
  if not found then raise exception 'owner only'; end if;
  return new_code;
end $$;
create or replace function public.upgrade_owned_circles() returns void
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  -- Plus receipts cannot yet be verified server-side; this RPC only affects the caller's houses.
  update circles set max_members = 30 where created_by = auth.uid() and is_member(id);
end $$;

-- Creation retry tokens are private to create_circle, including after a transfer.
revoke select on public.circles from public, anon, authenticated;
grant select (id, name, dedication, code, max_members, khatmahs_completed, created_by, created_at)
  on public.circles to authenticated;

-- create or replace keeps existing grants, but a project that never got delete_my_account
-- creates it here with PostgreSQL's default PUBLIC execute, so restate every grant exactly.
revoke execute on function public.create_circle(text,text,text,text,integer,uuid), public.join_circle(text,text),
  public.leave_circle(uuid), public.delete_my_account(), public.remove_member(uuid,uuid), public.rotate_code(uuid),
  public.upgrade_owned_circles() from public, anon;
grant execute on function public.create_circle(text,text,text,text,integer,uuid), public.join_circle(text,text),
  public.leave_circle(uuid), public.delete_my_account(), public.remove_member(uuid,uuid), public.rotate_code(uuid),
  public.upgrade_owned_circles() to authenticated;
commit;
