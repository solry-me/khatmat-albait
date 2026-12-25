-- ختمة البيت: circles backend (Supabase free tier).
-- Run once in the Supabase SQL editor. Then enable "Anonymous sign-ins" under
-- Authentication → Providers, and put the project URL + anon key in App/Model/AppSettings.swift (Config).
-- The sign-in settings that suit many phones behind one address are in scripts/supabase_new_project.py (AUTH).
--
-- Shared rosters use house-specific IDs and show progress for the viewer’s current day.

create table if not exists public.circles (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 60),
  dedication text check (char_length(dedication) <= 80),        -- e.g. «ختمة لروح الوالد»
  code text not null unique check (code ~ '^[A-HJ-NP-Z2-9]{8,16}$'),
  max_members int not null default 10 check (max_members between 2 and 30),
  khatmahs_completed int not null default 0,
  created_by uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.circle_members (
  circle_id uuid not null references public.circles(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 40),
  avatar text check (avatar in ('baba','mama','son','daughter','jadd','jaddah')),
  day text not null default '',            -- the member's wird day, e.g. 2027-02-19
  today_pages int not null default 0 check (today_pages between 0 and 604),
  today_target int not null default 0 check (today_target between 0 and 604),
  streak int not null default 0,
  joined_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (circle_id, user_id)
);

create table if not exists public.circle_juz (
  circle_id uuid not null references public.circles(id) on delete cascade,
  juz int not null check (juz between 1 and 30),
  user_id uuid references auth.users(id) on delete set null,
  done boolean not null default false,
  primary key (circle_id, juz)
);

alter table public.circles enable row level security;
alter table public.circle_members enable row level security;
alter table public.circle_juz enable row level security;

-- Idempotent upgrade of the original circles backend. Run as the database owner.
begin;
alter table public.circles add column if not exists create_request_id uuid;
create unique index if not exists circles_create_request on public.circles(created_by, create_request_id);
alter table public.circles drop constraint if exists circles_code_check;
-- Private generator: 8 characters, excluding look-alike characters, from random UUID bytes.
create or replace function public.new_circle_code() returns text
language plpgsql set search_path = '' as $$
declare alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'; result text := ''; b int;
begin
  while length(result) < 8 loop
    b := get_byte(uuid_send(gen_random_uuid()), 0);
    -- Rejection sampling avoids modulo bias.
    if b < 256 - (256 % length(alphabet)) then result := result || substr(alphabet, 1 + b % length(alphabet), 1); end if;
  end loop;
  return result;
end $$;
-- Retire short legacy invite codes. Existing members keep their membership.
update public.circles set code = public.new_circle_code() where length(code) < 8;
alter table public.circles add constraint circles_code_check check (code ~ '^[A-HJ-NP-Z2-9]{8,16}$');
create table if not exists public.circle_join_attempts (
  user_id uuid not null references auth.users(id) on delete cascade,
  attempted_at timestamptz not null default now()
);
create index if not exists circle_join_attempts_user_time on public.circle_join_attempts(user_id, attempted_at);
alter table public.circle_join_attempts enable row level security;
revoke all on public.circle_join_attempts from public, anon, authenticated;

-- Nobody may keep managing a house they no longer live in, and deleting an account must never
-- cascade through a house other people still live in (same repair as
-- migrations/20261218_r25_security_fixes.sql; a no-op on a fresh install).
lock table public.circles, public.circle_members in share row exclusive mode;
delete from public.circles c
  where not exists (select 1 from public.circle_members m where m.circle_id = c.id);
with successors as (
  select distinct on (circle_id) circle_id, user_id
  from public.circle_members order by circle_id, joined_at, user_id
)
update public.circles c
   set created_by = s.user_id, create_request_id = null, code = public.new_circle_code()
  from successors s
 where c.id = s.circle_id
   and not exists (select 1 from public.circle_members m where m.circle_id = c.id and m.user_id = c.created_by);
alter table public.circles drop constraint if exists circles_created_by_fkey;
alter table public.circles add constraint circles_created_by_fkey foreign key (created_by)
  references auth.users(id) on delete restrict;
-- The owner is always a member; checked at commit (see the migration for why).
alter table public.circles drop constraint if exists owner_is_member;
alter table public.circles add constraint owner_is_member foreign key (id, created_by)
  references public.circle_members(circle_id, user_id) deferrable initially deferred;
-- An account can't be deleted from under its houses. Supabase's own sample for clearing out anonymous users older than
-- 30 days (and the sign-in server's built-in one, off unless it's switched on) took everyone but the owners out of
-- their houses: families who joined at the launch, in the middle of Ramadan. `delete_my_account` leaves the houses
-- first, and any manual clean-up must do the same.
alter table public.circle_members drop constraint if exists circle_members_user_id_fkey;
alter table public.circle_members add constraint circle_members_user_id_fkey foreign key (user_id)
  references auth.users(id) on delete restrict;
-- Every look at the family starts from «which houses am I in». The primary key begins with the house, so each look
-- read the whole table, and slower with every family that joined.
create index if not exists circle_members_user on public.circle_members(user_id);
update public.circle_members set streak = 0 where streak <> 0;

-- Keep the empty day for an unreported membership. Invalid legacy days cannot
-- match a viewer's date, so clear them before validating the wire format.
alter table public.circle_members drop constraint if exists member_day_format;
alter table public.circle_members add constraint member_day_format
  check (day = '' or day ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$') not valid;
update public.circle_members set day = '' where day <> '' and day !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$';
alter table public.circle_members validate constraint member_day_format;

create or replace function public.stamp_circle_member() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := statement_timestamp();
  return new;
end $$;
drop trigger if exists stamp_circle_member on public.circle_members;
create trigger stamp_circle_member before update on public.circle_members
  for each row execute function public.stamp_circle_member();

-- A different, opaque roster identifier for every membership, including re-joins.
alter table public.circle_members add column if not exists member_id uuid not null default gen_random_uuid();
create unique index if not exists circle_member_id on public.circle_members(member_id);
-- When the reported day ends on the member's phone, to the whole hour (the phone rounds it down).
-- Null from an app that doesn't send it.
alter table public.circle_members add column if not exists day_ends timestamptz;
-- When the house's last khatmah was finished. Whoever joined later has no part in it.
alter table public.circles add column if not exists finished_at timestamptz;
-- And who had read which parts of it, by member_id: "7 8 9 22".
alter table public.circles add column if not exists finished_parts jsonb;

create or replace function public.is_member(c uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists(select 1 from public.circle_members where circle_id = c and user_id = auth.uid());
$$;
-- Members can read shared data in their circles; writes go through the functions below,
-- except updating your own progress row.
drop policy if exists "read own circles" on public.circles;
create policy "read own circles" on public.circles for select using (public.is_member(id));
drop policy if exists "read juz" on public.circle_juz;
create policy "read juz" on public.circle_juz for select using (public.is_member(circle_id));
drop policy if exists "update own progress" on public.circle_members;
create policy "update own progress" on public.circle_members for update
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Splits the 30 juz into contiguous blocks between current members (same rule as the app).
create or replace function public.redistribute_juz(c uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  ids uuid[];
  n int;
  j int;
  idx int;
  base int;
  extra int;
  bound int;
begin
  select array_agg(user_id order by joined_at, user_id) into ids from public.circle_members where circle_id = c;
  n := coalesce(array_length(ids, 1), 0);
  if n = 0 then return; end if;
  base := 30 / n; extra := 30 % n;
  idx := 1; bound := base + (case when extra > 0 then 1 else 0 end);
  for j in 1..30 loop
    if j > bound then
      idx := idx + 1;
      bound := bound + base + (case when idx <= extra then 1 else 0 end);
    end if;
    insert into public.circle_juz as slot (circle_id, juz, user_id, done) values (c, j, ids[idx], false)
      on conflict (circle_id, juz) do update set user_id = excluded.user_id
      where not slot.done and slot.user_id is distinct from excluded.user_id;
  end loop;
end $$;

-- Count completed creations even if the creator immediately leaves the house.
create table if not exists public.circle_creations (
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);
alter table public.circle_creations enable row level security;
revoke all on public.circle_creations from public, anon, authenticated;
create index if not exists circle_creations_user_time on public.circle_creations(user_id, created_at);
create index if not exists circle_creations_time on public.circle_creations(created_at);
create index if not exists circle_join_attempts_time on public.circle_join_attempts(attempted_at);

-- Names and dedications are read on other people's phones: line breaks, control characters and the marks that turn
-- the direction of the text around them are taken out. What makes Arabic, Persian and emoji join stays.
create or replace function public.plain_text(t text) returns text
language sql immutable set search_path = '' as $$
  select regexp_replace(left(t, 200), '[\u0001-\u001F\u007F-\u009F\u2028-\u202E\u2066-\u2069]', '', 'g');
$$;

-- Invite codes are generated on the server. The legacy invite_code argument is ignored.
drop function if exists public.create_circle(text, text, text, text, integer);
create or replace function public.create_circle(circle_name text, member_name text, invite_code text default null,
  dedication text default null, max_members int default 10, request_id uuid default null)
returns uuid language plpgsql security definer set search_path = '' as $$
declare c uuid; new_code text;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  -- Shared with join_circle and delete_my_account: a house created during account deletion
  -- waits for it instead of slipping past its loop.
  perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text, 0));
  if request_id is not null then
    select id into c from public.circles where created_by = auth.uid() and create_request_id = request_id;
    if found then return c; end if;
  end if;
  -- The same account lock protects both checks. A retry above costs nothing.
  -- Inheritance is never blocked, even if it takes an owner over the Plus ceiling.
  if (select count(*) from public.circles where created_by = auth.uid()) >= 10 then
    raise exception 'house limit';
  end if;
  if (select count(*) from public.circle_creations
      where user_id = auth.uid() and created_at > now() - interval '1 hour') >= 10 then
    raise exception 'creation rate limit';
  end if;
  -- Rows someone else is pruning are left to them: nobody waits for another house's request.
  delete from public.circle_creations where ctid = any(array(
    select ctid from public.circle_creations where created_at <= now() - interval '1 hour' for update skip locked));
  insert into public.circle_creations(user_id) values(auth.uid());
  new_code := public.new_circle_code();
  -- Plus receipts cannot yet be verified server-side. Never accept a cap above 30.
  insert into public.circles(name, dedication, code, max_members, created_by, create_request_id)
    values(public.plain_text(circle_name), public.plain_text(dedication), new_code, least(greatest(max_members, 2), 30), auth.uid(), request_id) returning id into c;
  insert into public.circle_members(circle_id, user_id, name) values(c, auth.uid(), public.plain_text(member_name));
  perform public.redistribute_juz(c);
  return c;
end $$;

create or replace function public.join_circle(invite_code text, member_name text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare c uuid; cap int; cnt int;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  -- A code is tried in a request of its own, so that every try is counted.
  if coalesce(current_setting('request.path', true), '') !~ '^$|/join_circle$' then raise exception 'join on its own'; end if;
  -- Shared with create_circle and delete_my_account (see there).
  perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text, 0));
  select count(*) into cnt from public.circle_join_attempts where user_id = auth.uid() and attempted_at > now() - interval '1 hour';
  -- Said as what it is: answered like a wrong code, it told a family with the right one that there is no such house.
  if cnt >= 10 then raise exception 'join rate limit'; end if;
  -- Expired rows are pruned on the next eligible attempt; those someone else is pruning are left to them, or a join
  -- to one busy house held up the joins to every other.
  delete from public.circle_join_attempts where ctid = any(array(
    select ctid from public.circle_join_attempts where attempted_at <= now() - interval '1 hour' for update skip locked));
  insert into public.circle_join_attempts(user_id) values(auth.uid());
  member_name := public.plain_text(member_name);
  -- Count malformed guesses too. A constraint error would roll back the attempt.
  if member_name is null or char_length(member_name) not between 1 and 40
     or member_name !~ '[^[:space:]]' or invite_code is null or octet_length(invite_code) > 64 then
    return null;
  end if;
  select id, max_members into c, cap from public.circles where code = upper(regexp_replace(invite_code, '[[:space:]-]', '', 'g')) for update;
  if c is null then return null; end if;
  if public.is_member(c) then
    update public.circle_members set name = member_name where circle_id = c and user_id = auth.uid();
    -- A right code is no guess. Its answer lost on a slow line, the same code tried again and again used up the hour.
    delete from public.circle_join_attempts where user_id = auth.uid() and attempted_at = now();
    return c;
  end if;
  -- The app goes up to ten houses, and every look at the family reads them all.
  if (select count(*) from public.circle_members where user_id = auth.uid()) >= 30 then raise exception 'house limit'; end if;
  select count(*) into cnt from public.circle_members where circle_id = c;
  if cnt >= cap then return null; end if;
  insert into public.circle_members(circle_id, user_id, name) values(c, auth.uid(), member_name);
  perform public.redistribute_juz(c);
  delete from public.circle_join_attempts where user_id = auth.uid() and attempted_at = now();
  return c;
end $$;

-- The expected round makes retrying a timed-out final completion safe after the reset.
create or replace function public.set_juz_done(c uuid, j int, d boolean, expected_khatmah int default null) returns boolean
language plpgsql security definer set search_path = '' as $$
declare round_number int;
begin
  if j is null or j not between 1 and 30 or d is null then return false; end if;
  select khatmahs_completed into round_number from public.circles where id = c and public.is_member(c) for update;
  if not found or (expected_khatmah is not null and expected_khatmah <> round_number) then return false; end if;
  if not public.is_member(c) then return false; end if;
  update public.circle_juz set done = d where circle_id = c and juz = j and user_id = auth.uid();
  if not found then return false; end if;
  if (select count(*) = 30 and bool_and(done) from public.circle_juz where circle_id = c) then
    update public.circles set khatmahs_completed = khatmahs_completed + 1, finished_at = now(), finished_parts =
        (select jsonb_object_agg(r.member_id, r.parts) from (select m.member_id, string_agg(j.juz::text, ' ' order by j.juz) as parts
           from public.circle_juz j join public.circle_members m on m.circle_id = j.circle_id and m.user_id = j.user_id
           where j.circle_id = c group by m.member_id) r)
      where id = c;
    update public.circle_juz set done = false where circle_id = c;
    -- A new round shares all thirty out again. The parts used to stay as the last round left them:
    -- a leaver's finished parts belonged to nobody, and someone who joined late never got any.
    perform public.redistribute_juz(c);
  end if;
  return true;
end $$;

create or replace function public.toggle_juz(c uuid, j int) returns void
language plpgsql security definer set search_path = '' as $$
declare d boolean;
begin
  if j is null or j not between 1 and 30 then return; end if;
  perform 1 from public.circles where id = c and public.is_member(c) for update;
  if not found or not public.is_member(c) then return; end if;
  select not done into d from public.circle_juz where circle_id = c and juz = j and user_id = auth.uid();
  if found then perform public.set_juz_done(c, j, d); end if;
end $$;

-- A transfer or release holds only for the round it was confirmed in: a request queued offline
-- must never move a part in the next round. Under the house's lock, both the round and the holder
-- the reader saw must still match.
drop function if exists public.take_juz(uuid, integer, uuid);
drop function if exists public.release_juz(uuid, integer);
create or replace function public.take_juz(c uuid, j int, expected uuid, expected_khatmah int) returns boolean
language plpgsql security definer set search_path = '' as $$
declare round_number int;
begin
  if j is null or j not between 1 and 30 then return false; end if;
  select khatmahs_completed into round_number from public.circles where id = c and public.is_member(c) for update;
  if not found or not public.is_member(c) or expected_khatmah is distinct from round_number then return false; end if;
  update public.circle_juz set user_id = auth.uid() where circle_id = c and juz = j and not done and (
    (user_id is null and expected is null) or
    user_id = (select m.user_id from public.circle_members m where m.circle_id = c and m.member_id = expected)
  );
  return found;
end $$;
-- The old two-argument RPC takes whatever is there now, in the round it finds.
create or replace function public.take_juz(c uuid, j int) returns void
language plpgsql security definer set search_path = '' as $$
declare owner_id uuid; round_number int;
begin
  if j is null or j not between 1 and 30 then return; end if;
  select khatmahs_completed into round_number from public.circles where id = c and public.is_member(c) for update;
  if not found or not public.is_member(c) then return; end if;
  select m.member_id into owner_id from public.circle_juz z
    left join public.circle_members m on m.circle_id = z.circle_id and m.user_id = z.user_id
    where z.circle_id = c and z.juz = j;
  if found then perform public.take_juz(c, j, owner_id, round_number); end if;
end $$;
create or replace function public.release_juz(c uuid, j int, expected_khatmah int) returns boolean
language plpgsql security definer set search_path = '' as $$
declare round_number int;
begin
  if j is null or j not between 1 and 30 then return false; end if;
  select khatmahs_completed into round_number from public.circles where id = c and public.is_member(c) for update;
  if not found or not public.is_member(c) or expected_khatmah is distinct from round_number then return false; end if;
  update public.circle_juz set user_id = null where circle_id = c and juz = j and user_id = auth.uid() and not done;
  return found;
end $$;

create or replace function public.leave_circle(c uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform 1 from public.circles where id = c and public.is_member(c) for update;
  if not found then return; end if;
  delete from public.circle_members where circle_id = c and user_id = auth.uid();
  if not found then return; end if;
  if not exists(select 1 from public.circle_members where circle_id = c) then
    delete from public.circles where id = c;
  else
    update public.circle_juz set user_id = null where circle_id = c and user_id = auth.uid();
    -- The retry token belongs to the original creator. The successor may already use it.
    update public.circles set create_request_id = null,
      created_by = (select user_id from public.circle_members where circle_id = c order by joined_at, user_id limit 1)
      where id = c and created_by = auth.uid();
    perform public.redistribute_juz(c);
  end if;
end $$;
-- Deletes the caller's account: leaves every house (as leave_circle does: parts go back, a
-- surviving house passes to its earliest member, the last member's departure deletes the
-- house), clears their join attempts, then removes the anonymous user.
-- Apple requires in-app account deletion, guest accounts included.
create or replace function public.delete_my_account() returns void
language plpgsql security definer set search_path = '' as $$
declare c uuid;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  -- The lock create_circle and join_circle take first, so neither can add a house mid-loop.
  perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text, 0));
  -- Before any house is locked: someone joining one of them may be pruning these rows, and would wait for the house.
  delete from public.circle_join_attempts where user_id = auth.uid();
  -- A fixed order keeps two deletions that share houses from deadlocking.
  for c in select circle_id from public.circle_members where user_id = auth.uid() order by circle_id loop
    perform public.leave_circle(c);
  end loop;
  -- Ownership must never carry the user delete into a house: stop instead of cascading.
  if exists(select 1 from public.circles where created_by = auth.uid()) then
    raise exception 'account still owns a house';
  end if;
  delete from auth.users where id = auth.uid();
end $$;
create or replace function public.remove_member(c uuid, member uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare removed uuid;
begin
  perform 1 from public.circles where id = c and created_by = auth.uid() and public.is_member(c) for update;
  if not found then raise exception 'owner only'; end if;
  delete from public.circle_members where circle_id = c and member_id = member returning user_id into removed;
  if not found then return; end if;
  if removed = auth.uid() then raise exception 'use leave_circle'; end if;
  -- Expire saved invites under the same row lock, only on an actual removal.
  update public.circles set code = public.new_circle_code() where id = c;
  update public.circle_juz set user_id = null where circle_id = c and user_id = removed;
  perform public.redistribute_juz(c);
end $$;
create or replace function public.rotate_code(c uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare new_code text;
begin
  update public.circles set code = public.new_circle_code()
    where id = c and created_by = auth.uid() and public.is_member(c) returning code into new_code;
  if not found then raise exception 'owner only'; end if;
  return new_code;
end $$;
create or replace function public.upgrade_owned_circles() returns void
language plpgsql security definer set search_path = '' as $$
begin
  -- Plus receipts cannot yet be verified server-side; this RPC only affects the caller's houses.
  update public.circles set max_members = 30 where created_by = auth.uid() and max_members <> 30 and public.is_member(id);
end $$;
-- Only a day currently possible somewhere on Earth can be a viewer's wird day.
-- The reset can fall after midnight, so the previous local date is possible too.
-- A report shows while its day has the viewer's date, or while that day still runs where the
-- member lives: relatives in other countries looked as if they had not read. Never more than 26
-- hours after the report, so a phone with a wrong clock can't keep an old one on show.
drop function if exists public.my_circles();
-- In plpgsql, which keeps its plan between calls: planning it anew each time cost more than answering.
create or replace function public.my_circles(viewer_day date default null) returns json
language plpgsql stable security definer set search_path = '' as $$
begin return (
  with visible_day as (
    select to_char(viewer_day, 'YYYY-MM-DD') as day
    where viewer_day between (now() at time zone 'UTC' - interval '12 hours')::date - 1
                         and (now() at time zone 'UTC' + interval '14 hours')::date
  )
  select coalesce(json_agg(json_build_object(
    'created_by', owner.member_id, 'my_member_id', me.member_id,
    'id', c.id, 'name', c.name, 'dedication', c.dedication, 'code', c.code,
    'khatmahs_completed', c.khatmahs_completed, 'finished_at', extract(epoch from c.finished_at)::bigint,
    'members', (select json_agg(json_strip_nulls(json_build_object('id', m.member_id, 'name', m.name, 'avatar', m.avatar,
                  'joined_since', case when m.joined_at > c.finished_at then true end,
                  -- Until the next khatmah has its first part: that is how long the last one is shown.
                  'finished_parts', case when next.unread then c.finished_parts->>(m.member_id::text) end,
                  'today_pages', case when r.shown and m.today_target > 0 then m.today_pages else 0 end,
                  'today_target', case when r.shown then m.today_target else 0 end))
                  order by m.joined_at, m.member_id)
                from public.circle_members m left join visible_day v on v.day = m.day
                  cross join lateral (select v.day is not null
                    or coalesce(m.day_ends > now() and m.day_ends <= m.updated_at + interval '26 hours', false) as shown) r
                where m.circle_id = c.id),
    'juz', (select json_agg(json_build_object('juz', j.juz, 'user_id', a.member_id, 'done', j.done) order by j.juz)
            from public.circle_juz j left join public.circle_members a
              on a.circle_id = j.circle_id and a.user_id = j.user_id where j.circle_id = c.id)
  ) order by c.created_at), '[]'::json)
  from public.circle_members me join public.circles c on c.id = me.circle_id
    join public.circle_members owner on owner.circle_id = c.id and owner.user_id = c.created_by
    cross join lateral (select not exists(select 1 from public.circle_juz d where d.circle_id = c.id and d.done) as unread) next
  where me.user_id = auth.uid()
); end $$;

-- What the app asks: the same houses, or only that nothing changed since the answer it already has (`known` is that
-- answer's stamp). The whole list again at every look would have used up the free plan's traffic first (25 Dec 2026).
-- A house's parts are one line, in order: the holder's place in `members` from 0, «-» for no one, «+» once read.
create or replace function public.my_circles_since(viewer_day date, known text) returns json
language plpgsql stable security definer set search_path = '' as $$
declare houses jsonb; stamp text;
begin
  select coalesce(jsonb_agg((h - 'juz') || jsonb_build_object('parts',
      (select string_agg(coalesce((m.place - 1)::text, '-') || case when (j->>'done')::boolean then '+' else '' end, ' '
                         order by (j->>'juz')::int)
       from jsonb_array_elements(h->'juz') j
         left join jsonb_array_elements(h->'members') with ordinality m(who, place) on m.who->>'id' = j->>'user_id'))
    order by x.place), '[]'::jsonb) into houses
  from jsonb_array_elements(public.my_circles(viewer_day)::jsonb) with ordinality x(h, place);
  stamp := md5(houses::text);
  if stamp = known then return json_build_object('stamp', stamp); end if;
  return json_build_object('stamp', stamp, 'houses', houses);
end $$;

-- A hosted project grants every new table to the API roles. Row security already refused the
-- writes; now the grants are gone too, except what the app uses on its own row.
revoke all on public.circles, public.circle_members, public.circle_juz from public, anon, authenticated;
-- PATCH filters need these two columns, and only on the caller's own rows.
grant select (circle_id, user_id) on public.circle_members to authenticated;
drop policy if exists "read members" on public.circle_members;
create policy "read members" on public.circle_members for select using (user_id = auth.uid());

grant update(avatar, day, today_pages, today_target, day_ends) on public.circle_members to authenticated;

-- Leave unrelated functions in the shared schema alone.
revoke execute on function public.redistribute_juz(uuid), public.new_circle_code(), public.stamp_circle_member(), public.plain_text(text)
  from public, anon, authenticated;
revoke execute on function public.is_member(uuid), public.create_circle(text,text,text,text,integer,uuid), public.join_circle(text,text),
  public.set_juz_done(uuid,integer,boolean,integer), public.toggle_juz(uuid,integer), public.take_juz(uuid,integer),
  public.take_juz(uuid,integer,uuid,integer), public.release_juz(uuid,integer,integer), public.leave_circle(uuid), public.my_circles(date), public.my_circles_since(date,text),
  public.remove_member(uuid,uuid), public.rotate_code(uuid), public.upgrade_owned_circles(),
  public.delete_my_account() from public, anon;
grant execute on function public.is_member(uuid), public.create_circle(text,text,text,text,integer,uuid), public.join_circle(text,text),
  public.set_juz_done(uuid,integer,boolean,integer), public.toggle_juz(uuid,integer), public.take_juz(uuid,integer),
  public.take_juz(uuid,integer,uuid,integer), public.release_juz(uuid,integer,integer), public.leave_circle(uuid), public.my_circles(date), public.my_circles_since(date,text),
  public.remove_member(uuid,uuid), public.rotate_code(uuid), public.upgrade_owned_circles(),
  public.delete_my_account() to authenticated;
commit;
-- r43 #8: a house is tied to the phone each member joined on. An owner who moved phones (or
-- stopped using the app) kept the house for good, and nobody could remove a member or change the
-- code. Now an owner gone 30 days hands it on, the next time any member reports: to the
-- earliest-joined member active in those 30 days. Server-only; idempotent.
-- "Active" means the member's row moved (a progress report, an avatar, a rejoin): an owner who
-- uses the app without sharing progress counts as away (r44 #6, accepted: sharing is the norm).
create or replace function public.hand_on_inactive_owner() returns trigger
language plpgsql security definer set search_path = '' as $$
declare successor uuid;
begin
  if not exists(select 1 from public.circles c
                join public.circle_members o on o.circle_id = c.id and o.user_id = c.created_by
                where c.id = new.circle_id and o.updated_at < statement_timestamp() - interval '30 days') then
    return null;
  end if;
  -- Under the house's lock, so the successor can't be leaving meanwhile; but never waiting for it, because whoever holds
  -- it may be waiting for this member's row. Then the next report hands the house on.
  perform 1 from public.circles where id = new.circle_id for update skip locked;
  if not found then return null; end if;
  select user_id into successor from public.circle_members
    where circle_id = new.circle_id and updated_at >= statement_timestamp() - interval '30 days'
    order by joined_at, user_id limit 1;
  if successor is not null then
    -- The retry token belongs to the original creator, as in leave_circle.
    update public.circles c set created_by = successor, create_request_id = null where c.id = new.circle_id
      and exists(select 1 from public.circle_members o where o.circle_id = c.id and o.user_id = c.created_by
                 and o.updated_at < statement_timestamp() - interval '30 days');
  end if;
  return null;
end $$;
drop trigger if exists hand_on_inactive_owner on public.circle_members;
create trigger hand_on_inactive_owner after update on public.circle_members
  for each row execute function public.hand_on_inactive_owner();
revoke execute on function public.hand_on_inactive_owner() from public, anon, authenticated;
-- An account here is an id and nothing else: the app sends no details of its own with a sign-up.
create or replace function public.small_account() returns trigger
language plpgsql set search_path = '' as $$
begin
  if octet_length(new.raw_user_meta_data::text) > 2000 then raise exception 'account details too long'; end if;
  return new;
end $$;
revoke execute on function public.small_account() from public, anon, authenticated;
-- «or replace», not drop and create: the table is the sign-in server's, and only its owner may drop.
create or replace trigger small_account before insert or update of raw_user_meta_data on auth.users
  for each row execute function public.small_account();
