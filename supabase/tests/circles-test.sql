\set ON_ERROR_STOP on
create function pg_temp.assert(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is distinct from true then raise exception 'ASSERT: %', msg; end if; end $$;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select create_circle('ختمة العائلة','أ','CLIENTCODE',null,100,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa') as cid \gset
select pg_temp.assert(create_circle('ختمة العائلة','أ','OTHER',null,5,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa') = :'cid', 'idempotent create');
select pg_temp.assert(max_members = 30 and length(code) = 8 and code !~ '[01ILO]', 'server code and cap') from circles where id = :'cid';
select member_id as owner_member from circle_members where circle_id=:'cid' and user_id=auth.uid() \gset
select code as code from circles where id = :'cid' \gset
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.assert(join_circle(lower(:'code'),'ب') = :'cid', 'join');
select pg_temp.assert((select count(*) = 15 from circle_juz where circle_id = :'cid' and user_id = auth.uid()), 'split');
select pg_temp.assert(not set_juz_done(:'cid',16,null,0), 'null completion refused');
select pg_temp.assert(not set_juz_done(:'cid',31,true,0) and not take_juz(:'cid',null,null,0), 'invalid parts refused');
select pg_temp.assert(set_juz_done(:'cid',16,true,0), 'set own');
select pg_temp.assert(set_juz_done(:'cid',16,true,0), 'retry idempotent');
select pg_temp.assert(not set_juz_done(:'cid',1,true,0), 'cannot set others');
select pg_temp.assert(not take_juz(:'cid',1,:'owner_member',1), 'take for another round refused');
select pg_temp.assert(not take_juz(:'cid',1,:'owner_member',null), 'take without a round refused');
select pg_temp.assert(take_juz(:'cid',1,:'owner_member',0), 'compare and take');
select pg_temp.assert(not take_juz(:'cid',1,:'owner_member',0), 'stale take refused');
select join_circle(:'code','ب');
select pg_temp.assert(user_id = auth.uid(),'rejoin preserves allocation') from circle_juz where circle_id = :'cid' and juz = 1;
select pg_temp.assert(not release_juz(:'cid',17,1),'release for another round refused');
select pg_temp.assert(user_id = auth.uid(),'refused release keeps the part') from circle_juz where circle_id = :'cid' and juz = 17;
select pg_temp.assert(release_juz(:'cid',17,0),'release in its round');
select pg_temp.assert(not release_juz(:'cid',17,0),'release of a part no longer held');
select pg_temp.assert(user_id is null,'release') from circle_juz where circle_id = :'cid' and juz = 17;
-- Real role permissions, not merely RLS tested as a superuser.
set role authenticated;
select pg_temp.assert((select count(*)=1 and bool_and(user_id=auth.uid()) from circle_members where circle_id=:'cid'),'only own PATCH filters visible');
select pg_temp.assert(not has_any_column_privilege('authenticated','public.circles','select')
  and not has_any_column_privilege('authenticated','public.circle_juz','select'),'no raw house or part reads');
select pg_temp.assert(not bool_or(has_table_privilege(r, 'public.' || t, p)), 'no unused table permissions')
  from unnest(array['anon','authenticated']) r, unnest(array['circles','circle_members','circle_juz']) t,
       unnest(array['insert','delete','truncate','references','trigger','update','select']) p;
select pg_temp.assert(not bool_or(has_any_column_privilege('anon', 'public.' || t, p)), 'nothing at all for anon')
  from unnest(array['circles','circle_members','circle_juz']) t, unnest(array['select','insert','update','references']) p;
do $$ begin
  perform day, streak, joined_at from circle_members; raise exception 'raw roster readable';
exception when insufficient_privilege then null; end $$;
do $$ begin
  perform create_request_id from circles; raise exception 'creation token readable';
exception when insufficient_privilege then null; end $$;
update circle_members set day=to_char(current_date,'YYYY-MM-DD'), today_pages=12, today_target=20, avatar='mama' where circle_id=:'cid' and user_id=auth.uid();
select pg_temp.assert(my_circles(current_date)::text !~ '(11111111-1111|22222222-2222|streak|"day"|day_ends|max_members|joined_at|updated_at|create_request_id)', 'no account ids or extra fields');
select pg_temp.assert(exists(select from json_array_elements(my_circles(current_date)->0->'members') m
  where m->>'id'=my_circles()->0->>'my_member_id' and m->>'today_pages'='12' and m->>'today_target'='20'), 'own report visible');
select pg_temp.assert(not exists(select from json_array_elements(my_circles(current_date - 1)->0->'members') m
  where m->>'today_pages'<>'0' or m->>'today_target'<>'0'), 'wrong day hides both totals');
update circle_members set today_target=0 where circle_id=:'cid' and user_id=auth.uid();
select pg_temp.assert(my_circles(current_date)::text not like '%"today_pages" : 12%', 'pause hides pages');
update circle_members set day='2001-01-01',today_target=20 where circle_id=:'cid' and user_id=auth.uid();
select pg_temp.assert(not exists(select from json_array_elements(my_circles('2001-01-01')->0->'members') m
  where m->>'today_pages'<>'0' or m->>'today_target'<>'0'), 'cannot request historical reports');
do $$ begin
  update circle_members set day=repeat('1',1000); raise exception 'unbounded day';
exception when check_violation then null; end $$;
do $$ begin
  update circle_members set updated_at=now(); raise exception 'unrestricted updated_at';
exception when insufficient_privilege then null; end $$;
do $$ begin
  update circle_members set joined_at=now(); raise exception 'unrestricted joined_at';
exception when insufficient_privilege then null; end $$;
do $$ begin
  update circle_members set circle_id=gen_random_uuid(); raise exception 'unrestricted circle_id';
exception when insufficient_privilege then null; end $$;
do $$ begin
  update circle_members set streak=10; raise exception 'unrestricted streak';
exception when insufficient_privilege then null; end $$;
update circle_members set today_pages=99 where user_id='11111111-1111-1111-1111-111111111111';
reset role;
select pg_temp.assert(today_pages=0,'RLS protects other member') from circle_members where user_id='11111111-1111-1111-1111-111111111111' and circle_id=:'cid';
update circle_members set updated_at='2000-01-01' where circle_id=:'cid' and user_id=auth.uid();
select pg_temp.assert(updated_at > '2000-01-02', 'server timestamp') from circle_members where circle_id=:'cid' and user_id=auth.uid();
-- Non-owner controls are refused.
select set_config('test.circle', :'cid', false);
do $$ begin perform rotate_code(current_setting('test.circle')::uuid); raise exception 'non-owner rotation'; exception when others then if sqlerrm = 'non-owner rotation' then raise; end if; end $$;
do $$ begin perform remove_member(current_setting('test.circle')::uuid,'11111111-1111-1111-1111-111111111111'); raise exception 'non-owner removal'; exception when others then if sqlerrm = 'non-owner removal' then raise; end if; end $$;
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';
-- Row locks assign a transaction ID, even when the caller makes no changes.
begin;
select leave_circle(:'cid');
select pg_temp.assert(user_id = '22222222-2222-2222-2222-222222222222','outsider leave does not redistribute') from circle_juz where circle_id=:'cid' and juz=1;
set role authenticated;
select pg_temp.assert(json_array_length(my_circles())=0,'outsider cannot read');
select pg_temp.assert(not take_juz(:'cid',1,:'owner_member',0) and not set_juz_done(:'cid',1,true,0), 'outsider cannot act');
select pg_temp.assert(not release_juz(:'cid',1,0), 'outsider cannot release');
select toggle_juz(:'cid',1);
select take_juz(:'cid',1);
reset role;
select pg_temp.assert(pg_current_xact_id_if_assigned() is null, 'outsider took a row lock');
commit;
select pg_temp.assert(join_circle(:'code',repeat('a',41)) is null,'long name counted as miss');
select pg_temp.assert(join_circle(:'code',null) is null,'null name counted as miss');
do $$ declare i int; begin for i in 1..8 loop perform pg_temp.assert(join_circle('MISSING','ج') is null,'miss null'); end loop; end $$;
select set_config('test.code', :'code', false);
do $$ begin
  perform join_circle(current_setting('test.code'),'ج'); raise exception 'an eleventh try went through';
exception when raise_exception then
  if sqlerrm <> 'join rate limit' then raise; end if;      -- 10 per hour even for a correct code, and said as that
end $$;
select pg_temp.assert(count(*)=10,'miss attempts survive') from circle_join_attempts where user_id=auth.uid();
update circle_join_attempts set attempted_at=now()-interval '2 hours' where user_id=auth.uid();
select pg_temp.assert(join_circle(:'code','ج') = :'cid','rate window expires');
do $$ begin for i in 1..12 loop
  perform pg_temp.assert(join_circle(current_setting('test.code'),'ج') is not null,'a right code is never a used-up try');
end loop; end $$;
select pg_temp.assert(count(*)=0,'a right code leaves no attempt') from circle_join_attempts where user_id=auth.uid();
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select pg_temp.assert(rotate_code(:'cid') <> :'code','owner rotation');
select pg_temp.assert(my_circles()->0->>'created_by'=:'owner_member','owner in payload');
select member_id as third from circle_members where circle_id=:'cid' and user_id='33333333-3333-3333-3333-333333333333' \gset
select code as before_removal from circles where id=:'cid' \gset
set role authenticated;
select remove_member(:'cid',:'third');
reset role;
select pg_temp.assert(not exists(select from circle_members where circle_id=:'cid' and user_id='33333333-3333-3333-3333-333333333333'),'owner removes');
select code as after_removal from circles where id=:'cid' \gset
select pg_temp.assert(:'before_removal' <> :'after_removal', 'removal expires invites');
select remove_member(:'cid',:'third');
select pg_temp.assert(code=:'after_removal','retry does not rotate again') from circles where id=:'cid';
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';
select pg_temp.assert(join_circle(:'before_removal','ج') is null,'old invite cannot readmit removed member');
select pg_temp.assert(join_circle(:'after_removal','ج') = :'cid','new invite permits readmission');
select leave_circle(:'cid');
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
update circles set max_members=10 where id=:'cid';
select upgrade_owned_circles();
select pg_temp.assert(max_members=30,'Plus raises existing cap') from circles where id=:'cid';
-- Complete and reset; retry from the previous round must not mark the new round.
update circle_juz set done=true, user_id=auth.uid() where circle_id=:'cid';
update circle_juz set done=false where circle_id=:'cid' and juz=30;
select pg_temp.assert(set_juz_done(:'cid',30,true,0),'final set');
select pg_temp.assert(khatmahs_completed=1,'count completed') from circles where id=:'cid';
select pg_temp.assert(not set_juz_done(:'cid',30,true,0),'old-round retry refused');
select pg_temp.assert(not bool_or(done),'reset stays reset') from circle_juz where circle_id=:'cid';
-- The new round shares the thirty out again (all were the owner's when the last one finished).
select pg_temp.assert(array_agg(juz order by juz) filter (where user_id = '11111111-1111-1111-1111-111111111111')
  = array(select generate_series(1,15)) and count(user_id) = 30, 'a new round is shared between everyone')
  from circle_juz where circle_id=:'cid';
-- A transfer confirmed in the finished round must not take the part in the next one.
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.assert(not take_juz(:'cid',14,:'owner_member',0),'transfer from the finished round refused');
select pg_temp.assert(user_id = '11111111-1111-1111-1111-111111111111','holder keeps the part in the new round') from circle_juz where circle_id=:'cid' and juz=14;
select pg_temp.assert(take_juz(:'cid',14,:'owner_member',1),'transfer in the current round');
select pg_temp.assert(not release_juz(:'cid',14,0),'release from the finished round refused');
select pg_temp.assert(release_juz(:'cid',14,1),'release in the current round');
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select toggle_juz(:'cid',1);
select pg_temp.assert(done,'legacy toggle works') from circle_juz where circle_id=:'cid' and juz=1;
select pg_temp.assert(has_function_privilege('anon','public.unrelated()','execute'), 'unrelated grants preserved');
select pg_temp.assert(not has_function_privilege('anon','public.join_circle(text,text)','execute'),'anon denied');
select pg_temp.assert(not has_function_privilege('authenticated','public.redistribute_juz(uuid)','execute'),'internal denied');
select pg_temp.assert(bool_and(coalesce('search_path=""'=any(proconfig), false)), 'definer search paths') from pg_proc where pronamespace='public'::regnamespace and prosecdef;
-- Independent creators can use the same retry token. Inheriting a house must not collide.
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select create_circle('ثان','ب',null,null,5,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa') as own_house \gset
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
set role authenticated;
select leave_circle(:'cid');
reset role;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.assert((select created_by=auth.uid() and create_request_id is null from circles where id=:'cid'),'owner transfers without token');
select pg_temp.assert(create_circle('ثان','ب',null,null,5,'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa') = :'own_house','successor retry still finds original house');
select pg_temp.assert(count(distinct member_id)=2,'membership IDs differ by house') from circle_members where user_id=auth.uid();
select leave_circle(:'own_house');
select leave_circle(:'cid');
select pg_temp.assert(not exists(select from circles where id=:'cid'),'last member deletes house');
-- Deleting an account: every house left, join attempts cleared, the anonymous user removed.
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';
select create_circle('بيت','ج',null,null,5,'cccccccc-cccc-cccc-cccc-cccccccccccc') as c3 \gset
set role authenticated;
select join_circle('NOPE2345','ج');
select delete_my_account();
reset role;
select pg_temp.assert(not exists(select from circle_members where user_id='33333333-3333-3333-3333-333333333333'),'membership deleted');
select pg_temp.assert(not exists(select from circles where id=:'c3'),'own last house deleted');
select pg_temp.assert(not exists(select from circle_join_attempts where user_id='33333333-3333-3333-3333-333333333333'),'attempts deleted');
select pg_temp.assert(not exists(select from auth.users where id='33333333-3333-3333-3333-333333333333'),'account deleted');
insert into auth.users values ('33333333-3333-3333-3333-333333333333');
-- Deleting the owner's account hands a surviving house on instead of destroying it.
select create_circle('بيت','ج',null,null,5,'dddddddd-dddd-dddd-dddd-dddddddddddd') as c4 \gset
select code as c4code from circles where id = :'c4' \gset
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select pg_temp.assert(join_circle(:'c4code','ب') = :'c4', 'second member joins');
select create_circle('ثان','ب',null,null,5,'dddddddd-dddd-dddd-dddd-dddddddddddd') as other_house \gset
-- The database refuses to cascade an owner's deletion through the house.
do $$ begin
  delete from auth.users where id = '33333333-3333-3333-3333-333333333333'; raise exception 'owner delete cascaded';
exception when foreign_key_violation then null; end $$;
-- The owner must be a member of the house.
select set_config('test.c4', :'c4', false);
do $$ begin
  set constraints owner_is_member immediate;
  update circles set created_by = '11111111-1111-1111-1111-111111111111' where id = current_setting('test.c4')::uuid;
  raise exception 'non-member owner accepted';
exception when foreign_key_violation then null; end $$;
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';
set role authenticated;
select delete_my_account();
reset role;
select pg_temp.assert((select created_by = '22222222-2222-2222-2222-222222222222' and create_request_id is null from circles where id = :'c4'), 'surviving house passes on without token');
select pg_temp.assert((select count(*) = 30 from circle_juz where circle_id = :'c4' and user_id = '22222222-2222-2222-2222-222222222222'), 'parts return to the survivor');
select pg_temp.assert(not exists(select from auth.users where id='33333333-3333-3333-3333-333333333333'), 'owner account deleted');
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select leave_circle(:'other_house');
select leave_circle(:'c4');
select pg_temp.assert(not exists(select from circles where id = :'c4'), 'last member deletes house');
select pg_temp.assert(not exists(select from circle_creations where user_id='33333333-3333-3333-3333-333333333333'),'deletion clears creation budget');
-- The race tests in run.sh reuse this user.
insert into auth.users values ('33333333-3333-3333-3333-333333333333');
begin;
set request.jwt.claim.sub='33333333-3333-3333-3333-333333333333';
set local role authenticated;
select pg_temp.assert(not has_table_privilege('authenticated','public.circle_creations','select,insert,update,delete'),'private creation budget');
select create_circle('first','c',null,null,5,'cccccccc-cccc-cccc-cccc-cccccccccccc') as first_house \gset
select create_circle('more','c') from generate_series(1,9);
select pg_temp.assert(create_circle('first','c',null,null,5,'cccccccc-cccc-cccc-cccc-cccccccccccc')=:'first_house','retry works at quota');
do $$ begin
  perform create_circle('excess','c'); raise exception 'ownership quota bypass';
exception when others then if sqlerrm <> 'house limit' then raise; end if; end $$;
select leave_circle(:'first_house');
do $$ begin
  perform create_circle('excess','c'); raise exception 'creation quota bypass';
exception when others then if sqlerrm <> 'creation rate limit' then raise; end if; end $$;
reset role;
select pg_temp.assert(count(*)=10,'retries are free') from circle_creations where user_id=auth.uid();
update circle_creations set created_at=now()-interval '2 hours' where user_id=auth.uid();
select pg_temp.assert(create_circle('next','c') is not null,'creation budget resets');
rollback;
-- r43 #8: an owner gone 30 days hands the house on at the next member's report.
insert into auth.users values ('44444444-4444-4444-4444-444444444444'), ('55555555-5555-5555-5555-555555555555'),
  ('66666666-6666-6666-6666-666666666666');
set request.jwt.claim.sub='44444444-4444-4444-4444-444444444444';
select create_circle('handover','d') as ho \gset
select code as ho_code from circles where id = :'ho' \gset
set request.jwt.claim.sub='55555555-5555-5555-5555-555555555555';
select join_circle(:'ho_code','e');
set request.jwt.claim.sub='66666666-6666-6666-6666-666666666666';
select join_circle(:'ho_code','f');
-- Backdate the owner's last report past the stamp trigger.
set session_replication_role = replica;
update circle_members set updated_at = now() - interval '29 days' where circle_id = :'ho' and user_id = '44444444-4444-4444-4444-444444444444';
set session_replication_role = origin;
update circle_members set today_pages = 1 where circle_id = :'ho' and user_id = auth.uid();
select pg_temp.assert((select created_by = '44444444-4444-4444-4444-444444444444' from circles where id = :'ho'), 'an owner away 29 days keeps the house');
set session_replication_role = replica;
update circle_members set updated_at = now() - interval '31 days' where circle_id = :'ho' and user_id = '44444444-4444-4444-4444-444444444444';
set session_replication_role = origin;
update circle_members set today_pages = 2 where circle_id = :'ho' and user_id = auth.uid();
select pg_temp.assert((select created_by = '55555555-5555-5555-5555-555555555555' and create_request_id is null from circles where id = :'ho'),
  'an owner away 31 days hands on to the earliest active member, not the reporter');
set request.jwt.claim.sub='55555555-5555-5555-5555-555555555555';
select pg_temp.assert(rotate_code(:'ho') is not null, 'the new owner can change the code');
set request.jwt.claim.sub='44444444-4444-4444-4444-444444444444';
update circle_members set today_pages = 3 where circle_id = :'ho' and user_id = auth.uid();
select pg_temp.assert((select created_by = '55555555-5555-5555-5555-555555555555' from circles where id = :'ho'), 'the old owner coming back does not take it back');
delete from circles where id = :'ho';
delete from auth.users where id in ('44444444-4444-4444-4444-444444444444','55555555-5555-5555-5555-555555555555','66666666-6666-6666-6666-666666666666');
-- A round after someone left with parts read, and after someone joined with little left to share:
-- nobody's parts and a member with none used to last for good.
insert into auth.users values ('77777777-7777-7777-7777-777777777777'), ('88888888-8888-8888-8888-888888888888'),
  ('99999999-9999-9999-9999-999999999999');
create function pg_temp.finish(h uuid) returns void language plpgsql as $$
declare who uuid; n int := (select khatmahs_completed from public.circles where id = h);
begin
  for who in select user_id from public.circle_members where circle_id = h order by joined_at loop
    perform set_config('request.jwt.claim.sub', who::text, false);
    perform public.set_juz_done(h, juz, true, n) from public.circle_juz where circle_id = h and user_id = who and not done;
  end loop;
end $$;
set request.jwt.claim.sub='77777777-7777-7777-7777-777777777777';
select create_circle('rounds','g') as rh \gset
select code as rh_code from circles where id = :'rh' \gset
set request.jwt.claim.sub='88888888-8888-8888-8888-888888888888';
select join_circle(:'rh_code','h');
set request.jwt.claim.sub='99999999-9999-9999-9999-999999999999';
select join_circle(:'rh_code','i');
select pg_temp.assert(bool_and(set_juz_done(:'rh',j,true,0)),'the leaver reads theirs') from generate_series(21,30) j;
select leave_circle(:'rh');
select pg_temp.finish(:'rh');
select pg_temp.assert(khatmahs_completed = 1, 'finished without the leaver') from circles where id = :'rh';
select pg_temp.assert(count(*) filter (where user_id is null) = 0 and count(distinct user_id) = 2
  and count(*) filter (where user_id = '77777777-7777-7777-7777-777777777777') = 15, 'a leaver''s read parts go back to the house')
  from circle_juz where circle_id = :'rh';
set request.jwt.claim.sub='88888888-8888-8888-8888-888888888888';
select pg_temp.assert(bool_and(set_juz_done(:'rh',j,true,1)),'half the round is read') from generate_series(16,30) j;
set request.jwt.claim.sub='99999999-9999-9999-9999-999999999999';
select join_circle(:'rh_code','i');
select pg_temp.assert(count(*) = 0, 'nothing was left for the late joiner') from circle_juz where circle_id = :'rh' and user_id = auth.uid();
select pg_temp.finish(:'rh');
select pg_temp.assert(khatmahs_completed = 2, 'second round finished') from circles where id = :'rh';
select pg_temp.assert(count(*) = 10 and not bool_or(done), 'the late joiner has a share of the next round')
  from circle_juz where circle_id = :'rh' and user_id = '99999999-9999-9999-9999-999999999999';

-- Relatives in different countries: a report shows until its own day ends, whatever the viewer's date.
create function pg_temp.sees(viewer date, who text) returns text language sql as $$
  select (m->>'today_pages') || '/' || (m->>'today_target')
  from json_array_elements(public.my_circles(viewer)->0->'members') m where m->>'name' = who $$;
set request.jwt.claim.sub='88888888-8888-8888-8888-888888888888';
set role authenticated;
-- An app that doesn't send the day's end: only the same date shows, as before.
update circle_members set day=(current_date-1)::text, today_pages=20, today_target=20 where user_id=auth.uid() and circle_id=:'rh';
reset role;
set request.jwt.claim.sub='77777777-7777-7777-7777-777777777777';
select pg_temp.assert(pg_temp.sees(current_date,'h') = '0/0' and pg_temp.sees(current_date-1,'h') = '20/20', 'no day end: by date, as before');
set request.jwt.claim.sub='88888888-8888-8888-8888-888888888888';
set role authenticated;
update circle_members set day=(current_date-1)::text, today_pages=20, today_target=20, day_ends=now()+interval '3 hours' where user_id=auth.uid() and circle_id=:'rh';
reset role;
set request.jwt.claim.sub='77777777-7777-7777-7777-777777777777';
select pg_temp.assert(pg_temp.sees(current_date,'h') = '20/20', 'shows while their day still runs');
select pg_temp.assert(pg_temp.sees(current_date-1,'h') = '20/20', 'and to a viewer on the same date');
update circle_members set day_ends=now()-interval '1 minute' where user_id='88888888-8888-8888-8888-888888888888' and circle_id=:'rh';
select pg_temp.assert(pg_temp.sees(current_date,'h') = '0/0', 'gone once their day has ended');
select pg_temp.assert(pg_temp.sees(current_date-1,'h') = '20/20', 'the same date still shows, as before');
update circle_members set day_ends=now()+interval '40 days' where user_id='88888888-8888-8888-8888-888888888888' and circle_id=:'rh';
select pg_temp.assert(pg_temp.sees(current_date,'h') = '0/0', 'a wrong clock cannot keep a report on show');
-- `my_circles_since`: the same houses in fewer bytes, and nothing but the stamp when it is the one already known.
create function pg_temp.whole(viewer date) returns jsonb language sql as $$
  select jsonb_agg((h - 'parts') || jsonb_build_object('juz', (
      select jsonb_agg(jsonb_build_object('juz', n, 'done', p like '%+',
        'user_id', case when p like '-%' then null else h->'members'->(rtrim(p,'+')::int)->'id' end) order by n)
      from unnest(string_to_array(h->>'parts',' ')) with ordinality u(p, n))) order by k)
  from json_array_elements(public.my_circles_since(viewer, null)->'houses') with ordinality x(j, k), lateral (select j::jsonb as h) y $$;
update circle_juz set user_id=null, done=false where circle_id=:'rh' and juz in (3,30);
update circle_juz set done=true where circle_id=:'rh' and juz in (1,29);
set role authenticated;
select create_circle('second','g') as second \gset
select pg_temp.assert(json_array_length(my_circles(current_date)) = 2 and pg_temp.whole(current_date) = my_circles(current_date)::jsonb, 'the short answer says the same');
select pg_temp.assert(length(my_circles_since(current_date, null)::text) < length(my_circles(current_date)::text) / 2, 'in less than half the bytes');
select my_circles_since(current_date, null)->>'stamp' as stamp \gset
select pg_temp.assert(my_circles_since(current_date, :'stamp')::jsonb = jsonb_build_object('stamp', :'stamp'), 'unchanged: the stamp alone');
select pg_temp.assert(my_circles_since(current_date, 'another')->'houses' is not null, 'another stamp: the houses');
select leave_circle(:'second');
select pg_temp.assert(my_circles_since(current_date, :'stamp')->'houses' is not null, 'changed: the houses');
reset role;
select my_circles_since(current_date, null)->>'stamp' as stamp \gset
update circle_members set today_pages=21 where user_id='88888888-8888-8888-8888-888888888888' and circle_id=:'rh';
select pg_temp.assert(my_circles_since(current_date, :'stamp')->'houses' is null, 'a report no longer shown changes nothing');
update circle_members set day_ends=now()+interval '3 hours' where user_id='88888888-8888-8888-8888-888888888888' and circle_id=:'rh';
select pg_temp.assert(my_circles_since(current_date, :'stamp')->'houses' is not null, 'a relative''s page is news');
set request.jwt.claim.sub='66666666-0000-0000-0000-000000000000';
select pg_temp.assert(my_circles_since(current_date, null)::jsonb->'houses' = '[]', 'an outsider has no houses');
select pg_temp.assert(not has_function_privilege('anon','public.my_circles_since(date,text)','execute'),'anon denied the short answer');
set request.jwt.claim.sub='77777777-7777-7777-7777-777777777777';
-- A clean-up of old anonymous users can't take a member out of their house.
do $$ begin
  delete from auth.users where id = '88888888-8888-8888-8888-888888888888'; raise exception 'a member was deleted from under the house';
exception when foreign_key_violation then null; end $$;
update circle_members set day_ends=now()+interval '3 hours', today_target=0 where user_id='88888888-8888-8888-8888-888888888888' and circle_id=:'rh';
select pg_temp.assert(pg_temp.sees(current_date,'h') = '0/0', 'a paused day hides its pages across dates too');
-- A finished khatmah has its day, and whoever joins afterwards is told apart; older answers are as they were.
set request.jwt.claim.sub='77777777-7777-7777-7777-777777777777';
update circle_juz set done=(juz<>5), user_id='77777777-7777-7777-7777-777777777777' where circle_id=:'rh';
select khatmahs_completed as round from circles where id=:'rh' \gset
update circle_members set joined_at=now()-interval '1 day' where circle_id=:'rh';
update circle_juz set user_id='88888888-8888-8888-8888-888888888888' where circle_id=:'rh' and juz in (3,30);
select pg_temp.assert(set_juz_done(:'rh',5,true,:round), 'the last part');
select pg_temp.assert((select finished_at > now() - interval '1 minute' from circles where id=:'rh'), 'finished now');
update circle_members set joined_at=now()+interval '1 minute' where circle_id=:'rh' and user_id='88888888-8888-8888-8888-888888888888';
select pg_temp.assert((select extract(epoch from now())::bigint - (h->>'finished_at')::bigint between 0 and 60
    and (select count(*) = 1 from jsonb_array_elements(h->'members') m where m->'joined_since' = 'true')
    and (select bool_and(m ? 'today_pages') from jsonb_array_elements(h->'members') m)
  from jsonb_array_elements(my_circles_since(current_date, null)::jsonb->'houses') h where h->>'id' = :'rh'), 'its day, and who came after');
select pg_temp.assert((select jsonb_agg(m->>'finished_parts' order by length(m->>'finished_parts')) = '["3 30", "1 2 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29"]'
  from jsonb_array_elements(my_circles(current_date)::jsonb) h, jsonb_array_elements(h->'members') m where h->>'id' = :'rh' and m ? 'finished_parts'), 'who read which');
update circle_juz set done=true where circle_id=:'rh' and juz=1;
select pg_temp.assert(not exists(select from jsonb_array_elements(my_circles(current_date)::jsonb) h, jsonb_array_elements(h->'members') m
  where h->>'id' = :'rh' and m ? 'finished_parts'), 'gone from the answer once the next has a part read');
delete from circles where id = :'rh';
delete from auth.users where id in ('77777777-7777-7777-7777-777777777777','88888888-8888-8888-8888-888888888888','99999999-9999-9999-9999-999999999999');
-- A code is tried in a request of its own, so that every try is counted.
insert into auth.users select ('abababab-0000-0000-0000-00000000000' || n)::uuid from generate_series(1,5) n;
set request.jwt.claim.sub='abababab-0000-0000-0000-000000000001';
select create_circle(E'بيت\u202E\nجدي', E'\u2067أم\u0007 علي\u2069', null, E'لروح\u2028 الوالد') as th \gset
select code as th_code from circles where id = :'th' \gset
select set_config('test.code', :'th_code', false);
set request.jwt.claim.sub='abababab-0000-0000-0000-000000000005';
set role authenticated;
set request.path = '/rpc/another';
do $$ begin
  perform join_circle(current_setting('test.code'),'x'); raise exception 'joined inside another request';
exception when raise_exception then if sqlerrm <> 'join on its own' then raise exception 'ASSERT: %', sqlerrm; end if; end $$;
set request.path = '/rpc/join_circle';
select pg_temp.assert(join_circle('MISSING2','x') is null, 'a wrong code asked for directly');
set request.path = '/rest/v1/rpc/join_circle';
select pg_temp.assert(join_circle(:'th_code', E'\u202E \n') is null, 'a name of marks alone is no name');
select pg_temp.assert(join_circle(:'th_code', E'نور\u200Cا 👨‍👩‍👧\u202E\r') = :'th', 'a right code asked for directly');
reset request.path;
reset role;
select pg_temp.assert(count(*) = 2, 'both wrong tries counted, the right one not') from circle_join_attempts where user_id = auth.uid();
-- Text that others read has no line breaks or direction marks; joiners and emoji stay whole.
select pg_temp.assert(name = 'بيتجدي' and dedication = 'لروح الوالد', 'plain house name and dedication') from circles where id = :'th';
select pg_temp.assert(array_agg(name order by joined_at) = array['أم علي', E'نور\u200Cا 👨‍👩‍👧'], 'plain member names') from circle_members where circle_id = :'th';
-- An account is in thirty houses at most; a house it is already in still answers.
do $$ declare k text; begin
  for o in 1..4 loop
    perform set_config('request.jwt.claim.sub', 'abababab-0000-0000-0000-00000000000' || o, false);
    for i in 1..(case o when 1 then 9 else 7 end) loop perform create_circle('many','o'); end loop;
  end loop;
  perform set_config('request.jwt.claim.sub', 'abababab-0000-0000-0000-000000000005', false);
  for k in select code from circles where name = 'many' limit 29 loop perform join_circle(k,'x'); end loop;
end $$;
select pg_temp.assert(count(*) = 30, 'thirty houses') from circle_members where user_id = auth.uid();
select set_config('test.code', (select code from circles c where name = 'many'
  and not exists(select from circle_members m where m.circle_id = c.id and m.user_id = auth.uid()) limit 1), false);
do $$ begin
  perform join_circle(current_setting('test.code'),'x'); raise exception 'a thirty-first house';
exception when raise_exception then if sqlerrm <> 'house limit' then raise exception 'ASSERT: %', sqlerrm; end if; end $$;
select pg_temp.assert(join_circle(:'th_code','x') = :'th', 'at the limit, a house one is in still answers');
delete from circles where name = 'many' or id = :'th';
-- A sign-up carries next to nothing.
do $$ begin
  insert into auth.users values (gen_random_uuid(), jsonb_build_object('x', repeat('a', 3000))); raise exception 'ASSERT: a long sign-up';
exception when raise_exception then if sqlerrm <> 'account details too long' then raise; end if; end $$;
do $$ begin
  update auth.users set raw_user_meta_data = jsonb_build_object('x', repeat('a', 3000)) where id = auth.uid(); raise exception 'ASSERT: details grown later';
exception when raise_exception then if sqlerrm <> 'account details too long' then raise; end if; end $$;
update auth.users set raw_user_meta_data = '{}' where id = auth.uid();
delete from auth.users where id::text like 'abababab-%';
select pg_temp.assert(not bool_or(has_function_privilege(r, f, 'execute')), 'the new helpers are not for the API')
  from unnest(array['anon','authenticated']) r, unnest(array['public.plain_text(text)','public.small_account()']) f;
select 'circles assertions passed' as result;
