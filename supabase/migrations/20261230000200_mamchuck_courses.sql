begin;

set local lock_timeout='4s';
select pg_advisory_xact_lock(1690169);
do $$ begin
 if current_setting('server_version_num')::int<150000 then raise exception 'PostgreSQL 15+ required'; end if;
 if to_regnamespace('mc169_private') is null then
 if exists(select from unnest(array['courses','course_sections','course_modules','course_groups','course_enrollments','course_group_members','course_lessons','course_resources','module_access','module_homework','lesson_progress','lesson_meetings','mc11_topics','mc11_teacher','mc11_links','mc11_progress']) n where to_regclass('public.'||n) is not null)
 or exists(select from pg_proc where pronamespace='public'::regnamespace and proname in ('mc_open_modules','mc11_record'))
 or exists(select from storage.buckets where id='mc-course-v1')
 then raise exception 'Name conflict: stop and inspect'; end if;
 create schema mc169_private;
 comment on schema mc169_private is 'MC169-RC1';
 elsif obj_description('mc169_private'::regnamespace,'pg_namespace') is distinct from 'MC169-RC1' then raise exception 'Unknown schema'; end if;
end $$;
revoke all on schema mc169_private from public,anon,authenticated;
grant usage on schema mc169_private to authenticated;

create table if not exists public.courses (id uuid primary key default gen_random_uuid(), title text not null, subject text not null default 'Физика', exam text not null);
alter table public.courses enable row level security;
revoke all on public.courses from public,anon,authenticated;
grant select,insert,update,delete on public.courses to authenticated;
drop policy if exists mc169_tutor on public.courses;
create policy mc169_tutor on public.courses for all to authenticated using ((select public.is_tutor())) with check ((select public.is_tutor()));

create table if not exists public.course_sections (id uuid primary key default gen_random_uuid(), course_id uuid not null references public.courses, title text not null, position integer not null default 1, unique(course_id,id));
alter table public.course_sections enable row level security;
revoke all on public.course_sections from public,anon,authenticated;
grant select,insert,update,delete on public.course_sections to authenticated;
drop policy if exists mc169_tutor on public.course_sections;
create policy mc169_tutor on public.course_sections for all to authenticated using ((select public.is_tutor())) with check ((select public.is_tutor()));

create table if not exists public.course_modules (id uuid primary key default gen_random_uuid(), course_id uuid not null references public.courses, title text not null, position integer not null default 1, section_id uuid not null, auto_next boolean not null default false, unique(course_id,id), foreign key(course_id,section_id) references public.course_sections(course_id,id));
alter table public.course_modules enable row level security;
revoke all on public.course_modules from public,anon,authenticated;
grant select,insert,update,delete on public.course_modules to authenticated;
drop policy if exists mc169_tutor on public.course_modules;
create policy mc169_tutor on public.course_modules for all to authenticated using ((select public.is_tutor())) with check ((select public.is_tutor()));

create table if not exists public.course_groups (id uuid primary key default gen_random_uuid(), course_id uuid not null references public.courses, title text not null, unique(course_id,id));
alter table public.course_groups enable row level security;
revoke all on public.course_groups from public,anon,authenticated;
grant select,insert,update,delete on public.course_groups to authenticated;
drop policy if exists mc169_tutor on public.course_groups;
create policy mc169_tutor on public.course_groups for all to authenticated using ((select public.is_tutor())) with check ((select public.is_tutor()));

create table if not exists public.course_enrollments (id uuid primary key default gen_random_uuid(), course_id uuid not null references public.courses, student_id uuid not null references public.students, unique(course_id,student_id));
alter table public.course_enrollments enable row level security;
revoke all on public.course_enrollments from public,anon,authenticated;
grant select,insert,update,delete on public.course_enrollments to authenticated;
drop policy if exists mc169_tutor on public.course_enrollments;
create policy mc169_tutor on public.course_enrollments for all to authenticated using ((select public.is_tutor())) with check ((select public.is_tutor()));

create table if not exists public.course_group_members (id uuid primary key default gen_random_uuid(), course_id uuid not null references public.courses, student_id uuid not null references public.students, group_id uuid not null, unique(group_id,student_id), foreign key(course_id,group_id) references public.course_groups(course_id,id), foreign key(course_id,student_id) references public.course_enrollments(course_id,student_id));
alter table public.course_group_members enable row level security;
revoke all on public.course_group_members from public,anon,authenticated;
grant select,insert,update,delete on public.course_group_members to authenticated;
drop policy if exists mc169_tutor on public.course_group_members;
create policy mc169_tutor on public.course_group_members for all to authenticated using ((select public.is_tutor())) with check ((select public.is_tutor()));

create table if not exists public.course_lessons (id uuid primary key default gen_random_uuid(), module_id uuid not null references public.course_modules, title text not null, position integer not null default 1, video_url text, description text default '');
alter table public.course_lessons enable row level security;
revoke all on public.course_lessons from public,anon,authenticated;
grant select,insert,update,delete on public.course_lessons to authenticated;
drop policy if exists mc169_tutor on public.course_lessons;
create policy mc169_tutor on public.course_lessons for all to authenticated using ((select public.is_tutor())) with check ((select public.is_tutor()));

create table if not exists public.course_resources (id uuid primary key default gen_random_uuid(), module_id uuid not null references public.course_modules, title text not null, position integer not null default 1, kind text not null, object_path text unique not null check(split_part(object_path,'/',1)=module_id::text));
alter table public.course_resources enable row level security;
revoke all on public.course_resources from public,anon,authenticated;
grant select,insert,update,delete on public.course_resources to authenticated;
drop policy if exists mc169_tutor on public.course_resources;
create policy mc169_tutor on public.course_resources for all to authenticated using ((select public.is_tutor())) with check ((select public.is_tutor()));

create table if not exists public.module_access (id uuid primary key default gen_random_uuid(), course_id uuid not null references public.courses, module_id uuid not null, student_id uuid, group_id uuid, allowed boolean not null, automatic boolean not null default false,
 check(num_nonnulls(student_id,group_id)<=1), unique nulls not distinct(module_id,student_id,group_id),
 foreign key(course_id,module_id) references public.course_modules(course_id,id),
 foreign key(course_id,student_id) references public.course_enrollments(course_id,student_id),
 foreign key(course_id,group_id) references public.course_groups(course_id,id));
alter table public.module_access enable row level security;
revoke all on public.module_access from public,anon,authenticated;
grant select,insert,update,delete on public.module_access to authenticated;
drop policy if exists mc169_tutor on public.module_access;
create policy mc169_tutor on public.module_access for all to authenticated using ((select public.is_tutor())) with check ((select public.is_tutor()));

create table if not exists public.module_homework (id uuid primary key default gen_random_uuid(), module_id uuid not null references public.course_modules, homework_id uuid not null unique references public.homework, accepted boolean not null default false);
alter table public.module_homework enable row level security;
revoke all on public.module_homework from public,anon,authenticated;
grant select,insert,update,delete on public.module_homework to authenticated;
drop policy if exists mc169_tutor on public.module_homework;
create policy mc169_tutor on public.module_homework for all to authenticated using ((select public.is_tutor())) with check ((select public.is_tutor()));

create table if not exists public.lesson_progress (student_id uuid not null references public.students, lesson_id uuid not null references public.course_lessons, completed boolean not null default false, primary key(student_id,lesson_id));
alter table public.lesson_progress enable row level security;
revoke all on public.lesson_progress from public,anon,authenticated;
grant select,insert,update,delete on public.lesson_progress to authenticated;
drop policy if exists mc169_tutor on public.lesson_progress;
create policy mc169_tutor on public.lesson_progress for all to authenticated using ((select public.is_tutor())) with check ((select public.is_tutor()));

create table if not exists public.lesson_meetings (lesson_id uuid primary key references public.lessons, url text not null check(url ~ '^https://telemost[.]yandex[.](ru|com)/j/[0-9]+$'));
alter table public.lesson_meetings enable row level security;
revoke all on public.lesson_meetings from public,anon,authenticated;
grant select,insert,update,delete on public.lesson_meetings to authenticated;
drop policy if exists mc169_tutor on public.lesson_meetings;
create policy mc169_tutor on public.lesson_meetings for all to authenticated using ((select public.is_tutor())) with check ((select public.is_tutor()));

create table if not exists public.mc11_topics (slug text primary key, content jsonb not null);
alter table public.mc11_topics enable row level security;
revoke all on public.mc11_topics from public,anon,authenticated;
grant select,insert,update,delete on public.mc11_topics to authenticated;
drop policy if exists mc169_tutor on public.mc11_topics;
create policy mc169_tutor on public.mc11_topics for all to authenticated using ((select public.is_tutor())) with check ((select public.is_tutor()));

create table if not exists public.mc11_teacher (slug text primary key references public.mc11_topics, problems jsonb not null);
alter table public.mc11_teacher enable row level security;
revoke all on public.mc11_teacher from public,anon,authenticated;
grant select,insert,update,delete on public.mc11_teacher to authenticated;
drop policy if exists mc169_tutor on public.mc11_teacher;
create policy mc169_tutor on public.mc11_teacher for all to authenticated using ((select public.is_tutor())) with check ((select public.is_tutor()));

create table if not exists public.mc11_links (module_id uuid primary key references public.course_modules, slug text, week integer, published boolean not null default false, check(not published or slug is not null));
alter table public.mc11_links enable row level security;
revoke all on public.mc11_links from public,anon,authenticated;
grant select,insert,update,delete on public.mc11_links to authenticated;
drop policy if exists mc169_tutor on public.mc11_links;
create policy mc169_tutor on public.mc11_links for all to authenticated using ((select public.is_tutor())) with check ((select public.is_tutor()));

create table if not exists public.mc11_progress (student_id uuid not null references public.students, slug text not null references public.mc11_topics, card integer not null default 0, stage integer not null default 0, done_at timestamptz, next_at timestamptz, primary key(student_id,slug));
alter table public.mc11_progress enable row level security;
revoke all on public.mc11_progress from public,anon,authenticated;
grant select,insert,update,delete on public.mc11_progress to authenticated;
drop policy if exists mc169_tutor on public.mc11_progress;
create policy mc169_tutor on public.mc11_progress for all to authenticated using ((select public.is_tutor())) with check ((select public.is_tutor()));

create index if not exists mc169_members_idx on public.course_group_members(student_id,course_id);
create index if not exists mc169_links_idx on public.mc11_links(slug);
create index if not exists mc169_enrolled_idx on public.course_enrollments(student_id,course_id);

create or replace function mc169_private.mine(sid uuid) returns boolean
language sql stable security definer set search_path='' as $fn$
select exists(select from public.student_memberships sm where sm.user_id=auth.uid() and sm.student_id=sid and sm.role='student')
$fn$;
revoke all on function mc169_private.mine(uuid) from public,anon,authenticated;
grant execute on function mc169_private.mine(uuid) to authenticated;

create or replace function mc169_private.enrolled(cid uuid) returns boolean
language sql stable security definer set search_path='' as $fn$
select exists(select from public.course_enrollments e where e.course_id=cid and mc169_private.mine(e.student_id))
$fn$;
revoke all on function mc169_private.enrolled(uuid) from public,anon,authenticated;
grant execute on function mc169_private.enrolled(uuid) to authenticated;

create or replace function mc169_private.allowed(mid uuid,sid uuid) returns boolean
language sql stable security definer set search_path='' as $fn$
select mc169_private.mine(sid) and exists(
 select from public.course_modules m join public.course_enrollments e on e.course_id=m.course_id
 where m.id=mid and e.student_id=sid and (
 select r.allowed from public.module_access r where r.module_id=mid and
 (r.student_id=sid or (r.student_id is null and (r.group_id is null or exists(select from public.course_group_members g where g.group_id=r.group_id and g.student_id=sid))))
 order by case when r.student_id=sid and not r.automatic then 1 when r.group_id is not null then 2 when not r.allowed then 3 when r.student_id=sid then 4 else 5 end,r.allowed limit 1))
$fn$;
revoke all on function mc169_private.allowed(uuid,uuid) from public,anon,authenticated;
grant execute on function mc169_private.allowed(uuid,uuid) to authenticated;

create or replace function public.mc_open_modules() returns setof uuid
language sql stable security definer set search_path='' as $fn$
select distinct m.id from public.student_memberships sm cross join public.course_modules m where sm.user_id=auth.uid() and sm.role='student' and mc169_private.allowed(m.id,sm.student_id)
$fn$;
revoke all on function public.mc_open_modules() from public,anon,authenticated;
grant execute on function public.mc_open_modules() to authenticated;

create or replace function mc169_private.can_progress(sid uuid,lid uuid) returns boolean
language sql stable security definer set search_path='' as $fn$
select exists(select from public.course_lessons l where l.id=lid and mc169_private.allowed(l.module_id,sid))
$fn$;
revoke all on function mc169_private.can_progress(uuid,uuid) from public,anon,authenticated;
grant execute on function mc169_private.can_progress(uuid,uuid) to authenticated;

create or replace function mc169_private.meeting(lid uuid) returns boolean
language sql stable security definer set search_path='' as $fn$
select exists(select from public.lessons l where l.id=lid and mc169_private.mine(l.student_id))
$fn$;
revoke all on function mc169_private.meeting(uuid) from public,anon,authenticated;
grant execute on function mc169_private.meeting(uuid) to authenticated;

create or replace function public.mc11_record(sid uuid,topic text,idx integer,action text) returns jsonb
language plpgsql security definer set search_path='' as $fn$
declare p public.mc11_progress;
begin
 if action is null or action not in ('read','card','again','ok') or idx is null or idx not between 0 and 10000 or not exists(
 select from public.mc11_links l where l.slug=topic and l.published and mc169_private.allowed(l.module_id,sid))
 then raise exception 'Access denied' using errcode='42501'; end if;
 insert into public.mc11_progress(student_id,slug) values(sid,topic) on conflict do nothing;
 select * into strict p from public.mc11_progress where student_id=sid and slug=topic for update;
 if action='card' then p.card:=idx;
 elsif action='again' then p.stage:=0; p.done_at:=null; p.next_at:=now()+interval '1 day';
 elsif action='ok' then
 if p.next_at is null or p.next_at<=now() then p.stage:=least(5,p.stage+1); end if;
 p.done_at:=now(); p.next_at:=now()+make_interval(days=>(array[1,1,3,7,14,30])[p.stage+1]);
 end if;
 update public.mc11_progress set card=p.card,stage=p.stage,done_at=p.done_at,next_at=p.next_at where student_id=sid and slug=topic;
 return to_jsonb(p);
end
$fn$;
revoke all on function public.mc11_record(uuid,text,integer,text) from public,anon,authenticated;
grant execute on function public.mc11_record(uuid,text,integer,text) to authenticated;

drop policy if exists mc169_read on public.courses;
create policy mc169_read on public.courses for select to authenticated using (mc169_private.enrolled(id));

drop policy if exists mc169_read on public.course_sections;
create policy mc169_read on public.course_sections for select to authenticated using (mc169_private.enrolled(course_id));

drop policy if exists mc169_read on public.course_modules;
create policy mc169_read on public.course_modules for select to authenticated using (mc169_private.enrolled(course_id));

drop policy if exists mc169_read on public.course_lessons;
create policy mc169_read on public.course_lessons for select to authenticated using (module_id in (select public.mc_open_modules()));

drop policy if exists mc169_read on public.course_resources;
create policy mc169_read on public.course_resources for select to authenticated using (module_id in (select public.mc_open_modules()));

drop policy if exists mc169_read on public.lesson_meetings;
create policy mc169_read on public.lesson_meetings for select to authenticated using (mc169_private.meeting(lesson_id));

drop policy if exists mc169_read on public.lesson_progress;
create policy mc169_read on public.lesson_progress for select to authenticated using (mc169_private.mine(student_id));

drop policy if exists mc169_read on public.mc11_links;
create policy mc169_read on public.mc11_links for select to authenticated using (published and module_id in (select public.mc_open_modules()));

drop policy if exists mc169_read on public.mc11_topics;
create policy mc169_read on public.mc11_topics for select to authenticated using (exists(select from public.mc11_links l where l.slug=mc11_topics.slug and l.published));

drop policy if exists mc169_read on public.mc11_progress;
create policy mc169_read on public.mc11_progress for select to authenticated using (mc169_private.mine(student_id));

drop policy if exists mc169_insert on public.lesson_progress;
create policy mc169_insert on public.lesson_progress for insert to authenticated  with check (mc169_private.can_progress(student_id,lesson_id));

drop policy if exists mc169_update on public.lesson_progress;
create policy mc169_update on public.lesson_progress for update to authenticated using (mc169_private.can_progress(student_id,lesson_id)) with check (mc169_private.can_progress(student_id,lesson_id));

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('mc-course-v1','mc-course-v1',false,10485760,array['image/png','image/jpeg','image/webp','application/pdf']) on conflict(id) do nothing;
do $$ begin if exists(select from storage.buckets where id='mc-course-v1' and public is distinct from false) then raise exception 'Bucket must be private'; end if; end $$;

drop policy if exists mc169_file_select on storage.objects;
create policy mc169_file_select on storage.objects for select to authenticated using (bucket_id='mc-course-v1' and (public.is_tutor() or exists(select from public.course_resources r where r.object_path=objects.name)));

drop policy if exists mc169_file_insert on storage.objects;
create policy mc169_file_insert on storage.objects for insert to authenticated  with check (bucket_id='mc-course-v1' and public.is_tutor());

drop policy if exists mc169_guard_anon on storage.objects;
create policy mc169_guard_anon on storage.objects as restrictive for all to anon
using (bucket_id <> 'mc-course-v1' or (false)) with check (bucket_id <> 'mc-course-v1' or (false));

drop policy if exists mc169_guard_authenticated on storage.objects;
create policy mc169_guard_authenticated on storage.objects as restrictive for all to authenticated
using (bucket_id <> 'mc-course-v1' or ((public.is_tutor() or exists(select from public.course_resources r where r.object_path=objects.name)))) with check (bucket_id <> 'mc-course-v1' or (public.is_tutor()));

drop policy if exists mc169_lock on storage.objects;
create policy mc169_lock on storage.objects as restrictive for delete to authenticated using (bucket_id <> 'mc-course-v1');
drop policy if exists mc169_noedit on storage.objects;
create policy mc169_noedit on storage.objects as restrictive for update to authenticated using (bucket_id <> 'mc-course-v1') with check (bucket_id <> 'mc-course-v1');

create or replace function mc169_private.advance() returns trigger
language plpgsql security definer set search_path='' as $$
declare sid uuid; cid uuid; nxt uuid; enabled boolean; accessible boolean;
begin
 if not new.accepted then return new; end if;
 select h.student_id,m.course_id,m.auto_next into strict sid,cid,enabled
 from public.homework h join public.course_modules m on m.id=new.module_id
 join public.course_enrollments e on e.course_id=m.course_id and e.student_id=h.student_id where h.id=new.homework_id;
 if not exists(select from public.submissions s where s.homework_id=new.homework_id and s.student_id=sid and s.reviewed_at is not null)
 then raise exception 'Reviewed submission required'; end if;
 if not enabled then return new; end if;
 perform pg_advisory_xact_lock(hashtext(sid::text),hashtext(new.module_id::text));
 if exists(select from public.module_homework b join public.homework h on h.id=b.homework_id where b.module_id=new.module_id and h.student_id=sid and not b.accepted) then return new; end if;
 select r.allowed into accessible from public.module_access r where r.module_id=new.module_id and
 (r.student_id=sid or (r.student_id is null and (r.group_id is null or exists(select from public.course_group_members g where g.group_id=r.group_id and g.student_id=sid))))
 order by case when r.student_id=sid and not r.automatic then 1 when r.group_id is not null then 2 when not r.allowed then 3 when r.student_id=sid then 4 else 5 end,r.allowed limit 1;
 if accessible is not true then return new; end if;
 select q.next_id into nxt from (select m.id,lead(m.id) over(order by s.position,s.id,m.position,m.id) next_id
 from public.course_modules m join public.course_sections s on s.id=m.section_id where m.course_id=cid) q where q.id=new.module_id;
 if nxt is not null then
 insert into public.module_access(course_id,module_id,student_id,allowed,automatic) values(cid,nxt,sid,true,true) on conflict do nothing;
 end if;
 return new;
end $$;
revoke all on function mc169_private.advance() from public,anon,authenticated;
drop trigger if exists mc169_advance on public.module_homework;
create trigger mc169_advance after insert or update of accepted on public.module_homework for each row execute function mc169_private.advance();


notify pgrst,'reload schema';
commit;
