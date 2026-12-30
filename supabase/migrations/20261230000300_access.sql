begin;
create table if not exists mc_core.tutor_invite(email text primary key,claimed_by uuid,claimed_at timestamptz);
alter table mc_core.tutor_invite enable row level security;
revoke all on mc_core.tutor_invite from public,anon,authenticated;
create or replace function mc_core.confirm_tutor() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.email_confirmed_at is not null and new.email is not null then
 update mc_core.tutor_invite set claimed_by=new.id,claimed_at=now() where email=lower(new.email) and claimed_by is null;
 if found then
 insert into public.profiles(id,role,full_name) values(new.id,'tutor',left(coalesce(new.raw_user_meta_data->>'full_name',''),120))
 on conflict(id) do update set role='tutor' where public.profiles.role='pending';
 if not found then raise exception 'Profile requires review'; end if;
 end if;
 end if;
 return new;
end $$;
revoke all on function mc_core.confirm_tutor() from public,anon,authenticated;
create or replace trigger mc_verified_tutor after insert or update of email_confirmed_at on auth.users for each row execute function mc_core.confirm_tutor();
create table if not exists public.invitations(id uuid primary key default gen_random_uuid(),student_id uuid not null references public.students,role text not null check(role in ('student','parent')),code_hash text not null unique,expires_at timestamptz not null,used_at timestamptz,used_by uuid references public.profiles,created_at timestamptz default now());
create table if not exists public.private_notes(id uuid primary key default gen_random_uuid(),student_id uuid not null references public.students,lesson_id uuid references public.lessons,body text not null,created_at timestamptz default now(),updated_at timestamptz default now());
create table if not exists public.library_items(id uuid primary key default gen_random_uuid(),subject text,topic text,title text,file_path text,url text,size_bytes bigint,created_at timestamptz default now(),updated_at timestamptz default now());
create table if not exists public.materials(id uuid primary key default gen_random_uuid(),student_id uuid not null references public.students,homework_id uuid references public.homework,lesson_id uuid references public.lessons,library_item_id uuid references public.library_items,subject text,topic text,title text,file_path text,url text,created_at timestamptz default now());
create table if not exists public.topic_progress(id uuid primary key default gen_random_uuid(),student_id uuid not null references public.students,subject text,topic text,level smallint,checked_at date default current_date,created_at timestamptz default now(),updated_at timestamptz default now());
do $$declare t text;begin
foreach t in array array['invitations','private_notes','library_items','materials','topic_progress'] loop
execute format('alter table public.%I enable row level security',t);
execute format('revoke all on public.%I from public,anon,authenticated',t);
execute format('grant select,insert,update,delete on public.%I to authenticated',t);
if not exists(select from pg_policies where schemaname='public' and tablename=t and policyname='staff') then
execute format('create policy staff on public.%I for all to authenticated using ((select public.is_tutor())) with check ((select public.is_tutor()))',t);
if t in ('materials','topic_progress') then execute format('create policy family on public.%I for select to authenticated using (public.has_access(student_id))',t); end if;
end if;
end loop;end$$;
create or replace function public.create_invitation(p_student_id uuid,p_role text,p_days integer default 3) returns text language plpgsql security definer set search_path='' as $$
declare code text:=upper(replace(gen_random_uuid()::text,'-',''));
begin
if not public.is_tutor() or p_days not between 1 and 7 then raise exception 'Denied'; end if;
insert into public.invitations(student_id,role,code_hash,expires_at) values(p_student_id,p_role,encode(sha256(convert_to(code,'UTF8')),'hex'),now()+make_interval(days=>p_days));
return code;
end$$;
create or replace function public.redeem_invitation(p_code text) returns boolean language plpgsql security definer set search_path='' as $$
declare inv public.invitations; who uuid:=auth.uid(); current_role_name text;
begin
select role into current_role_name from public.profiles where id=who for update;
if not found or current_role_name='tutor' then return false; end if;
select * into inv from public.invitations where code_hash=encode(sha256(convert_to(upper(trim(p_code)),'UTF8')),'hex') and used_at is null and expires_at>now() for update;
if not found or current_role_name not in ('pending',inv.role) then return false; end if;
if inv.role='student' and exists(select from public.student_memberships where user_id=who and student_id<>inv.student_id) then return false; end if;
insert into public.student_memberships(user_id,student_id,role) values(who,inv.student_id,inv.role) on conflict do nothing;
update public.profiles set role=inv.role where id=who;
update public.invitations set used_by=who,used_at=now() where id=inv.id;
return true;
end $$;
revoke all on function public.create_invitation(uuid,text,integer),public.redeem_invitation(text) from public,anon;
grant execute on function public.create_invitation(uuid,text,integer),public.redeem_invitation(text) to authenticated;
alter table public.submissions alter column author_id set default auth.uid();
create or replace function mc_core.protect_submission() returns trigger language plpgsql security definer set search_path='' as $$
begin
if public.is_tutor() then return new; end if;
if tg_op='UPDATE' and (old.reviewed_at is not null or (old.id,old.homework_id,old.student_id,old.author_id) is distinct from (new.id,new.homework_id,new.student_id,new.author_id)) then raise exception 'Locked'; end if;
if new.author_id is distinct from auth.uid() or new.grade is not null or new.feedback is not null or new.reviewed_at is not null or (new.file_path is not null and new.file_path not like new.student_id::text||'/submissions/%') then raise exception 'Invalid submission'; end if;
new.submitted_at:=now();return new;
end$$;
revoke all on function mc_core.protect_submission() from public,anon,authenticated;
create or replace trigger mc_submission before insert or update on public.submissions for each row execute function mc_core.protect_submission();
do $$begin
if not exists(select from pg_policies where schemaname='public' and tablename='submissions' and policyname='send_hw') then
create policy send_hw on public.submissions for insert to authenticated with check(mc169_private.mine(student_id));
create policy edit_hw on public.submissions for update to authenticated using(author_id=auth.uid() and mc169_private.mine(student_id)) with check(author_id=auth.uid() and mc169_private.mine(student_id));
end if;
end$$;
insert into storage.buckets(id,name,public,file_size_limit) values('files','files',false,10485760) on conflict do nothing;
do $$begin
if not exists(select from pg_policies where schemaname='storage' and tablename='objects' and policyname='mc_files_staff') then
create policy mc_files_staff on storage.objects for all to authenticated using(bucket_id='files' and public.is_tutor()) with check(bucket_id='files' and public.is_tutor());
create policy mc_files_read on storage.objects for select to authenticated using(bucket_id='files' and (exists(select from public.materials m where m.file_path=objects.name) or exists(select from public.submissions s where s.file_path=objects.name)));
create policy mc_files_submit on storage.objects for insert to authenticated with check(bucket_id='files' and exists(select from public.student_memberships m where m.user_id=auth.uid() and m.role='student' and objects.name like m.student_id::text||'/submissions/%'));
end if;
end$$;
commit;
