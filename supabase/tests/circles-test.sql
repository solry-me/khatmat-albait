\set ON_ERROR_STOP on
grant select, update on circles, circle_members, circle_juz to authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select create_circle('عائلة أبو خالد', 'حمزة', 'K7Q2MX', 'ختمة لروح الوالد', 5) is not null as created;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select join_circle('k7q2mx', 'نورة') is not null as joined;
select string_agg(juz::text || ':' || left(user_id::text,1), ' ' order by juz) as split from circle_juz;
select toggle_juz((select id from circles), 16) as toggled_own;
select toggle_juz((select id from circles), 1) as toggled_other_noop;
select juz, done from circle_juz where done;
-- RLS: user 3 (not a member) sees nothing directly
set role authenticated;
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';
select count(*) as visible_to_outsider from circles;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select count(*) as visible_to_member from circle_members;
update circle_members set today_pages = 12 where user_id = '11111111-1111-1111-1111-111111111111';
select today_pages as other_row_unchanged from circle_members where user_id = '11111111-1111-1111-1111-111111111111';
reset role;
select json_array_length(my_circles()) as my_circles_count;
select my_circles()->0->>'dedication' as dedication, json_array_length(my_circles()->0->'members') as members, json_array_length(my_circles()->0->'juz') as juz;
select leave_circle((select id from circles));
select count(*) as members_after_leave from circle_members;
select count(distinct user_id) as juz_owners_after_leave from circle_juz;
