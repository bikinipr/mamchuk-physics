begin;
create schema if not exists mc_core;
revoke all on schema mc_core from public,anon,authenticated;
create table if not exists public.profiles(id uuid primary key references auth.users,role text default 'pending' not null check(role in ('pending','student','parent','tutor')),full_name text not null default '',created_at timestamptz default now(),updated_at timestamptz default now());
create table if not exists public.students(id uuid primary key default gen_random_uuid(),name text not null,grade smallint check(grade between 1 and 11),subjects text[] default '{}',goals text default '',status text default 'active',created_at timestamptz default now(),updated_at timestamptz default now());
create table if not exists public.student_memberships(student_id uuid references public.students,user_id uuid references public.profiles,role text not null check(role in ('student','parent')),created_at timestamptz default now(),primary key(student_id,user_id));
create table if not exists public.lessons(id uuid primary key default gen_random_uuid(),student_id uuid not null references public.students,starts_at timestamptz not null,duration_min smallint default 60 check(duration_min>0),subject text,topic text default '',plan text default '',status text default 'planned',report text default '',report_published boolean default false,series_id uuid,created_at timestamptz default now(),updated_at timestamptz default now());
create table if not exists public.homework(id uuid primary key default gen_random_uuid(),student_id uuid not null references public.students,lesson_id uuid references public.lessons,subject text,title text not null,description text default '',due_at timestamptz,created_at timestamptz default now(),updated_at timestamptz default now(),unique(id,student_id));
create table if not exists public.submissions(id uuid primary key default gen_random_uuid(),student_id uuid not null references public.students,homework_id uuid not null unique,author_id uuid references public.profiles,answer text default '',file_path text,submitted_at timestamptz default now(),grade text,feedback text,reviewed_at timestamptz,created_at timestamptz default now(),updated_at timestamptz default now(),foreign key(homework_id,student_id) references public.homework(id,student_id));
create table if not exists public.lesson_responses(lesson_id uuid references public.lessons,user_id uuid references public.profiles,student_id uuid not null references public.students,role text not null,response text not null check(response in ('yes','move')),created_at timestamptz default now(),primary key(lesson_id,user_id));
create or replace function public.is_tutor() returns boolean language sql stable security definer set search_path='' as $$select exists(select from public.profiles where id=auth.uid() and role='tutor')$$;
create or replace function public.has_access(sid uuid) returns boolean language sql stable security definer set search_path='' as $$select public.is_tutor() or exists(select from public.student_memberships where user_id=auth.uid() and student_id=sid)$$;
create or replace function mc_core.signup() returns trigger language plpgsql security definer set search_path='' as $$begin insert into public.profiles(id,full_name) values(new.id,left(coalesce(new.raw_user_meta_data->>'full_name',''),120)) on conflict do nothing;return new;end$$;
revoke all on function mc_core.signup(),public.is_tutor(),public.has_access(uuid) from public,anon,authenticated;
grant execute on function public.is_tutor(),public.has_access(uuid) to authenticated;
do $$declare t text;begin
if not exists(select from pg_trigger where tgname='mc_profile' and tgrelid='auth.users'::regclass) then create trigger mc_profile after insert on auth.users for each row execute function mc_core.signup();end if;
foreach t in array array['profiles','students','student_memberships','lessons','homework','submissions','lesson_responses'] loop
execute format('alter table public.%I enable row level security',t);
execute format('revoke all on public.%I from public,anon,authenticated',t);
execute format('grant select,insert,update,delete on public.%I to authenticated',t);
if not exists(select from pg_policies where schemaname='public' and tablename=t and policyname='staff') then
execute format('create policy staff on public.%I for all to authenticated using ((select public.is_tutor())) with check ((select public.is_tutor()))',t);
if t<>'lessons' then execute format('create policy own on public.%I for select to authenticated using (%s)',t,case t when 'profiles' then 'id=auth.uid()' when 'student_memberships' then 'user_id=auth.uid()' when 'students' then 'public.has_access(id)' else 'public.has_access(student_id)' end);end if;
end if;
end loop;end$$;
create or replace view public.lessons_public with(security_barrier=true) as select id,student_id,starts_at,duration_min,subject,topic,status,report_published,case when report_published then report end as report from public.lessons where public.has_access(student_id);
revoke all on public.lessons_public from public,anon,authenticated;
grant select on public.lessons_public to authenticated;
commit;
