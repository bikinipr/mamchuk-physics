begin;

do $$ begin if obj_description(to_regnamespace('mc169_private'),'pg_namespace') is distinct from 'MC169-RC1' then raise exception 'Missing installation'; end if; end $$;

revoke all on public.courses from public,anon,authenticated;

revoke all on public.course_sections from public,anon,authenticated;

revoke all on public.course_modules from public,anon,authenticated;

revoke all on public.course_groups from public,anon,authenticated;

revoke all on public.course_enrollments from public,anon,authenticated;

revoke all on public.course_group_members from public,anon,authenticated;

revoke all on public.course_lessons from public,anon,authenticated;

revoke all on public.course_resources from public,anon,authenticated;

revoke all on public.module_access from public,anon,authenticated;

revoke all on public.module_homework from public,anon,authenticated;

revoke all on public.lesson_progress from public,anon,authenticated;

revoke all on public.lesson_meetings from public,anon,authenticated;

revoke all on public.mc11_topics from public,anon,authenticated;

revoke all on public.mc11_teacher from public,anon,authenticated;

revoke all on public.mc11_links from public,anon,authenticated;

revoke all on public.mc11_progress from public,anon,authenticated;

revoke all on function mc169_private.mine(uuid) from public,anon,authenticated;

revoke all on function mc169_private.enrolled(uuid) from public,anon,authenticated;

revoke all on function mc169_private.allowed(uuid,uuid) from public,anon,authenticated;

revoke all on function public.mc_open_modules() from public,anon,authenticated;

revoke all on function mc169_private.can_progress(uuid,uuid) from public,anon,authenticated;

revoke all on function mc169_private.meeting(uuid) from public,anon,authenticated;

revoke all on function public.mc11_record(uuid,text,integer,text) from public,anon,authenticated;

drop policy if exists mc169_file_select on storage.objects;

drop policy if exists mc169_file_insert on storage.objects;

drop policy if exists mc169_guard_authenticated on storage.objects;

create policy mc169_guard_authenticated on storage.objects as restrictive for all to authenticated using (bucket_id <> 'mc-course-v1') with check (bucket_id <> 'mc-course-v1');

notify pgrst,'reload schema';

commit;
