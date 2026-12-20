-- r37 #2: a transfer or release holds only for the round it was confirmed in. A request queued
-- offline must never move a part in the next round, so take_juz and release_juz now carry the
-- round, and the server checks it together with the holder under the house's lock.
-- Idempotent; safe to apply more than once. No server is live yet, so the old signatures go.
begin;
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
revoke execute on function public.take_juz(uuid,integer,uuid,integer), public.release_juz(uuid,integer,integer) from public, anon;
grant execute on function public.take_juz(uuid,integer,uuid,integer), public.release_juz(uuid,integer,integer) to authenticated;
commit;
