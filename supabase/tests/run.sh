#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
container="circle-tests-$$"
trap 'docker rm -fv "$container" >/dev/null 2>&1 || true' EXIT
docker run --rm -d --name "$container" -e POSTGRES_HOST_AUTH_METHOD=trust -v "$PWD/supabase:/sql:ro" postgres:16-alpine >/dev/null
# Over TCP: the image first starts a temporary server on its socket alone, then restarts it.
for attempt in {1..60}; do
  if docker exec "$container" pg_isready -h 127.0.0.1 -U postgres >/dev/null 2>&1; then break; fi
  sleep 0.5
done
psql() { docker exec -i "$container" psql -X -v ON_ERROR_STOP=1 -U postgres "$@"; }
psql -c 'create database fresh;' >/dev/null
psql -c 'create database upgraded;' >/dev/null
psql -d fresh -f /sql/tests/auth-stub.sql >/dev/null
# The roles are cluster-wide; the second auth stub reuses them.
psql -d upgraded < <(sed 's/create role authenticated; create role anon;//' supabase/tests/auth-stub.sql) >/dev/null
# Both installation paths must preserve grants for unrelated public functions.
unrelated="create function public.unrelated() returns integer language sql as 'select 1';"
psql -d fresh -c "$unrelated" >/dev/null
psql -d fresh -f /sql/schema.sql >/dev/null
psql -d fresh -f /sql/schema.sql >/dev/null
psql -d upgraded -f /sql/tests/fixtures/circles-before-hardening.sql >/dev/null
psql -d upgraded -c "insert into circles(id,name,code,created_by) values('dddddddd-dddd-dddd-dddd-dddddddddddd','legacy','K7Q2MX','11111111-1111-1111-1111-111111111111'); insert into circle_members(circle_id,user_id,name) values('dddddddd-dddd-dddd-dddd-dddddddddddd','11111111-1111-1111-1111-111111111111','a');" >/dev/null
# The old leave_circle let a creator leave without handing the house on: one such house with two
# members left, and one empty house.
psql -d upgraded -c "insert into circles(id,name,code,created_by) values('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee','orphaned','M3R8KQ','11111111-1111-1111-1111-111111111111'),('ffffffff-ffff-ffff-ffff-ffffffffffff','empty','P4T9WZ','11111111-1111-1111-1111-111111111111'); insert into circle_members(circle_id,user_id,name,joined_at) values('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee','33333333-3333-3333-3333-333333333333','c',now()-interval '1 day'),('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee','22222222-2222-2222-2222-222222222222','b',now());" >/dev/null
psql -d upgraded -f /sql/migrations/20261215_harden_circles.sql >/dev/null
# Applying twice is intentional: the live migration must be idempotent.
psql -d upgraded -f /sql/migrations/20261215_harden_circles.sql >/dev/null
psql -d upgraded -c "$unrelated update circle_members set day='legacy' where circle_id='dddddddd-dddd-dddd-dddd-dddddddddddd';" >/dev/null
orphan_code=$(psql -d upgraded -Atc "select code from circles where id='eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee'")
psql -d upgraded -f /sql/migrations/20261218_r25_security_fixes.sql >/dev/null
psql -d upgraded -f /sql/migrations/20261218_r25_security_fixes.sql >/dev/null
psql -d upgraded -f /sql/migrations/20261220_free_house_ten.sql >/dev/null
psql -d upgraded -f /sql/migrations/20261220_free_house_ten.sql >/dev/null
psql -d upgraded -f /sql/migrations/20261220_round_checked_parts.sql >/dev/null
psql -d upgraded -f /sql/migrations/20261220_round_checked_parts.sql >/dev/null
psql -d upgraded -f /sql/migrations/20261221_owner_handover.sql >/dev/null
psql -d upgraded -f /sql/migrations/20261221_owner_handover.sql >/dev/null
# The newest migrations meet a house in use: every row must come out as it went in.
psql -d upgraded -c "update circle_members set day='2026-12-24', today_pages=4, today_target=9, avatar='baba' where name='b'; update circle_juz set done=true where juz in (1,2,30);" >/dev/null
rows() { psql -d upgraded -Atc "select md5(string_agg(r, '|' order by r)) from (select (to_jsonb(c) - 'finished_at' - 'finished_parts')::text r from circles c union all select (to_jsonb(m) - 'day_ends')::text from circle_members m union all select to_jsonb(j)::text from circle_juz j) x"; }
before=$(rows)
psql -d upgraded -f /sql/migrations/20261224_fair_rounds_and_day_ends.sql >/dev/null
psql -d upgraded -f /sql/migrations/20261224_fair_rounds_and_day_ends.sql >/dev/null
psql -d upgraded -f /sql/migrations/20261225_busy_evenings.sql >/dev/null
psql -d upgraded -f /sql/migrations/20261225_busy_evenings.sql >/dev/null
psql -d upgraded -f /sql/migrations/20261226_limits_that_hold.sql >/dev/null
psql -d upgraded -f /sql/migrations/20261226_limits_that_hold.sql >/dev/null
psql -d upgraded -f /sql/migrations/20261227_finish_day.sql >/dev/null
psql -d upgraded -f /sql/migrations/20261227_finish_day.sql >/dev/null
psql -d upgraded -f /sql/migrations/20261228_who_read_what.sql >/dev/null
psql -d upgraded -f /sql/migrations/20261228_who_read_what.sql >/dev/null
[ -n "$before" ] && [ "$before" = "$(rows)" ] || { echo "a migration changed existing rows"; exit 1; }
psql -d upgraded -v orphan_code="$orphan_code" <<'SQL' >/dev/null
do $$ begin
  if not exists(select from circles where id='dddddddd-dddd-dddd-dddd-dddddddddddd' and length(code)=8)
    or not exists(select from circle_members where circle_id='dddddddd-dddd-dddd-dddd-dddddddddddd' and day='') then
    raise exception 'legacy code migration lost membership';
  end if;
end $$;
select set_config('test.orphan_code', :'orphan_code', false);
do $$ begin
  if not exists(select from circles where id='eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee'
                and created_by='33333333-3333-3333-3333-333333333333' and create_request_id is null
                and code <> current_setting('test.orphan_code'))
    or (select count(*) from circle_members where circle_id='eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee') <> 2 then
    raise exception 'absent creator not replaced by the earliest member with a new code';
  end if;
  if exists(select from circles where id='ffffffff-ffff-ffff-ffff-ffffffffffff') then
    raise exception 'empty house survived';
  end if;
end $$;
delete from circles where id in ('dddddddd-dddd-dddd-dddd-dddddddddddd','eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee');
SQL
for database in fresh upgraded; do
  psql -d "$database" -f /sql/tests/circles-test.sql > "/tmp/$container-$database.log"
  echo "$database: SQL assertions passed"
done
# Compare fresh-install DDL with original schema + migration (including grants).
for database in fresh upgraded; do
  docker exec "$container" pg_dump -U postgres -d "$database" --schema-only --no-owner --exclude-schema=auth | sed '/^\\restrict /d; /^\\unrestrict /d' > "/tmp/$container-$database-schema.sql"
done
diff -u "/tmp/$container-fresh-schema.sql" "/tmp/$container-upgraded-schema.sql"
# Concurrent joins compete for one remaining place.
psql -d fresh -Atc "set request.jwt.claim.sub='11111111-1111-1111-1111-111111111111'; select create_circle('race','a',null,null,2);" >/dev/null
race_id=$(psql -d fresh -Atc 'select id from circles limit 1')
race_code=$(psql -d fresh -Atc 'select code from circles limit 1')
psql -d fresh -c 'delete from circle_join_attempts;' >/dev/null
psql -d fresh -c "set request.jwt.claim.sub='22222222-2222-2222-2222-222222222222'; begin; select join_circle('$race_code','b'); select pg_sleep(0.5); commit;" >/dev/null &
first=$!
psql -d fresh -c "set request.jwt.claim.sub='33333333-3333-3333-3333-333333333333'; select join_circle('$race_code','c');" >/dev/null &
second=$!
wait "$first"; wait "$second"
psql -d fresh -c "do \$\$ begin if (select count(*) from circle_members where circle_id='$race_id') <> 2 then raise exception 'concurrent cap exceeded'; end if; end \$\$;" >/dev/null
# Ensure user 2 is the second member regardless of which concurrent join won.
psql -d fresh -c "delete from circle_members where circle_id='$race_id' and user_id='33333333-3333-3333-3333-333333333333'; insert into circle_members(circle_id,user_id,name) values('$race_id','22222222-2222-2222-2222-222222222222','b') on conflict do nothing;" >/dev/null
# Two different members finish the final two juz in overlapping transactions.
psql -d fresh -c "update circle_juz set user_id='11111111-1111-1111-1111-111111111111',done=(juz<=28) where circle_id='$race_id'; update circle_juz set user_id='22222222-2222-2222-2222-222222222222' where circle_id='$race_id' and juz=30;" >/dev/null
psql -d fresh -c "set request.jwt.claim.sub='11111111-1111-1111-1111-111111111111'; begin; select set_juz_done('$race_id',29,true,0); select pg_sleep(0.5); commit;" >/dev/null &
first=$!
psql -d fresh -c "set request.jwt.claim.sub='22222222-2222-2222-2222-222222222222'; select set_juz_done('$race_id',30,true,0);" >/dev/null &
second=$!
wait "$first"; wait "$second"
psql -d fresh -c "do \$\$ begin if (select khatmahs_completed from circles where id='$race_id') <> 1 or (select bool_or(done) from circle_juz where circle_id='$race_id') then raise exception 'concurrent completion stuck'; end if; end \$\$;" >/dev/null
# Requests that meet: each case has its own houses and accounts, so they run side by side.
psql -d fresh >/dev/null <<'SQL'
insert into auth.users select ('cdcdcdcd-0000-0000-0000-0000000000' || n)::uuid from generate_series(10,39) n;
create function meet(house text, who int[]) returns void language plpgsql as $$
declare h uuid; k text; begin
  for i in 1..array_length(who, 1) loop
    perform set_config('request.jwt.claim.sub', 'cdcdcdcd-0000-0000-0000-0000000000' || who[i], false);
    if i = 1 then h := create_circle(house, 'o'); select code into k from circles where id = h; else perform join_circle(k, 'm' || i); end if;
  end loop; end $$;
select meet('busy','{10}'), meet('quiet','{11}'), meet('closing','{12}'), meet('closing','{12}'), meet('passing','{20,21,22}'), meet('removing','{30,31,32}');
insert into circle_join_attempts select ('cdcdcdcd-0000-0000-0000-0000000000' || n)::uuid, now() - interval '2 hours' from generate_series(10,12) n;
set session_replication_role = replica;
update circle_members m set updated_at = now() - interval '31 days' from circles c
  where c.id = m.circle_id and c.created_by = m.user_id and c.name in ('passing','removing');
SQL
as() { psql -d fresh -Atq -v ON_ERROR_STOP=1 -c "set request.jwt.claim.sub='cdcdcdcd-0000-0000-0000-0000000000$1'; set statement_timeout='5s';" "${@:2}"; }
code_of() { psql -d fresh -Atc "select code from circles where name='$1'"; }
busy=$(code_of busy) quiet=$(code_of quiet)
# Deleting an account leaves its houses in the order of their ids.
closing=$(psql -d fresh -Atc "select code from circles where name='closing' order by id limit 1")
id_of="(select id from circles where name="
# Someone waiting for a busy house holds up nobody else's join.
as 10 -c "begin; select 1 from circles where name='busy' for update; select pg_sleep(1.6); commit;" >/dev/null & cases=($!)
{ sleep 0.4; as 13 -c "select join_circle('$busy','x');"; } >/dev/null & cases+=($!)
{ sleep 0.7; as 14 -c "set statement_timeout='600ms'" -c "select join_circle('$quiet','x');"; } >/dev/null & cases+=($!)
# An account being deleted, held up at its second house, and someone joining the first.
as 11 -c "begin; select 1 from circles where name='closing' order by id desc limit 1 for update; select pg_sleep(1); commit;" >/dev/null & cases+=($!)
{ sleep 0.1; as 12 -c "select delete_my_account();"; } >/dev/null & cases+=($!)
{ sleep 0.25; as 15 -c "select join_circle('$closing','x');"; } >/dev/null & cases+=($!)
# A report that would hand the house on, while the next owner leaves, and while the reporter is removed.
as 21 -c "begin; select leave_circle(${id_of}'passing')); select pg_sleep(0.8); commit;" >/dev/null & cases+=($!)
{ sleep 0.3; as 22 -c "update circle_members set today_pages=5 where user_id=auth.uid();"; } >/dev/null & cases+=($!)
as 30 -c "begin; select take_juz(${id_of}'removing'),1); select pg_sleep(0.8); select remove_member(${id_of}'removing'), (select member_id from circle_members where user_id::text like 'cdcd%32')); commit;" >/dev/null & cases+=($!)
{ sleep 0.3; as 32 -c "update circle_members set today_pages=5 where user_id=auth.uid();"; } >/dev/null & cases+=($!)
met=0; for case in "${cases[@]}"; do wait "$case" || met=1; done
[ "$met" = 0 ] || { echo "requests that met got in each other's way"; exit 1; }
as 22 -c "update circle_members set today_pages=6 where user_id=auth.uid();"
psql -d fresh -c "do \$\$ begin if (select created_by::text not like '%22' from circles where name='passing') then raise exception 'the next report did not hand the house on'; end if; end \$\$;" >/dev/null
echo 'Fresh/upgrade DDL equivalent; concurrent cap, completion and meeting requests passed'
