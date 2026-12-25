-- On the live project since 25 Dec 2026.
--
-- Limits that hold, and requests that don't wait for each other. No row is changed or deleted, and every app already
-- installed keeps working: the calls keep their names, arguments and kinds of answer.
--  1. `join_circle`: a code is tried in a request of its own, so every try is counted; and an account is in thirty
--     houses at most (the app stops at ten).
--  2. A join or a new house no longer waits for a stranger's, and deleting an account no longer collides with someone
--     joining one of its houses.
--  3. Handing a house on from an owner gone 30 days can't fail a member's report or collide with a removal.
--  4. Names and dedications lose control characters and direction marks.
--  5. The details a sign-up may carry are limited (the app sends none).
--
-- Run as the database owner, after 20261225_busy_evenings.sql. Idempotent. Undo: put back the four functions from the
-- migrations before this one, and `drop trigger small_account on auth.users`.
-- Keep supabase/schema.sql in sync (supabase/tests/run.sh diffs the two).
begin;
-- Give up rather than hold the family's phones behind a busy table; run it again then.
set local lock_timeout = '5s';

-- Names and dedications are read on other people's phones: line breaks, control characters and the marks that turn
-- the direction of the text around them are taken out. What makes Arabic, Persian and emoji join stays.
create or replace function public.plain_text(t text) returns text
language sql immutable set search_path = '' as $$
  select regexp_replace(left(t, 200), '[\u0001-\u001F\u007F-\u009F\u2028-\u202E\u2066-\u2069]', '', 'g');
$$;
revoke execute on function public.plain_text(text) from public, anon, authenticated;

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
commit;

-- By itself, last: should the project not allow a trigger on the sign-in server's table, the rest is in place.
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
