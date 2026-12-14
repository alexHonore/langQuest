-- One-time operator command for a confirmed owner. This is deliberately
-- outside migrations, auth hooks and browser code. psql quotes both inputs.
\set ON_ERROR_STOP on
begin;
set local lock_timeout = '5s';
select set_config('studio.owner_id', :'owner_id', true) is not null as owner_id_supplied,
       set_config('studio.owner_email', :'owner_email', true) is not null as email_supplied;
lock table public.user_roles in share row exclusive mode;
do $$
declare
  recipient uuid;
  grant_id uuid;
begin
  if exists (select from public.user_roles where role = 'super_admin') then
    raise exception 'A super admin has already been provisioned. Use the Studio role editor.';
  end if;
  select id into recipient from auth.users
  where id = current_setting('studio.owner_id')::uuid
    and lower(email) = lower(btrim(current_setting('studio.owner_email')))
    and email_confirmed_at is not null and coalesce(email_change, '') = ''
    and deleted_at is null and not coalesce(is_anonymous, false)
    and (banned_until is null or banned_until <= now())
  for update;
  if recipient is null then
    raise exception 'No active verified account matches both identifiers.';
  end if;
  insert into public.user_roles (user_id, role)
    values (recipient, 'super_admin') returning id into grant_id;
  insert into public.audit_logs (action, entity_table, entity_id, after)
    values ('users.role_grant', 'user_roles', grant_id::text,
            jsonb_build_object('userId', recipient, 'role', 'super_admin', 'source', 'owner_bootstrap'));
end $$;
commit;
