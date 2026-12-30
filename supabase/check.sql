select n as object_name, coalesce(c.relrowsecurity,false) as rls_enabled,
 has_table_privilege('authenticated',c.oid,'select') as api_grant,
 (select count(*) from pg_policy where polrelid=c.oid) as policies,
 exists(select from storage.buckets where id='mc-course-v1' and not public) as private_bucket,
 to_regprocedure('public.mc11_record(uuid,text,integer,text)') is not null and to_regprocedure('public.mc_open_modules()') is not null as rpc_present
from unnest(array['courses','course_sections','course_modules','course_groups','course_enrollments','course_group_members','course_lessons','course_resources','module_access','module_homework','lesson_progress','lesson_meetings','mc11_topics','mc11_teacher','mc11_links','mc11_progress']) n left join pg_class c on c.oid=to_regclass('public.'||n) order by n;
