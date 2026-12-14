-- Each enforcement check needs three totals and counts, even for a large ledger.
-- The existing indexes cover (created_at) and (user_id, created_at).
create index if not exists ai_requests_installation_created_idx
  on public.ai_requests ((redacted_log ->> 'installation'), created_at desc)
  include (estimated_cost_usd)
  where user_id is not null and (redacted_log ->> 'installation') is not null;

create or replace function public.ai_usage_totals(
  p_start timestamptz, p_end timestamptz, p_global boolean,
  p_user_id uuid default null, p_installation text default null
)
returns table (global_usd numeric, account_usd numeric, device_usd numeric,
               global_requests bigint, account_requests bigint, device_requests bigint)
language sql stable security invoker set search_path = ''
as $$
  select g.usd, a.usd, d.usd, g.requests, a.requests, d.requests
  from (
    select coalesce(sum(estimated_cost_usd),0) as usd, count(*) as requests from public.ai_requests
    where p_global and created_at >= p_start and created_at < p_end
  ) g cross join (
    select coalesce(sum(estimated_cost_usd),0) as usd, count(*) as requests from public.ai_requests
    where user_id = p_user_id and created_at >= p_start and created_at < p_end
  ) a cross join (
    select coalesce(sum(estimated_cost_usd),0) as usd, count(*) as requests from public.ai_requests
    where user_id is not null and redacted_log ->> 'installation' = p_installation
      and created_at >= p_start and created_at < p_end
  ) d;
$$;
revoke all on function public.ai_usage_totals(timestamptz,timestamptz,boolean,uuid,text) from public, anon, authenticated;
grant execute on function public.ai_usage_totals(timestamptz,timestamptz,boolean,uuid,text) to service_role;
comment on function public.ai_usage_totals(timestamptz,timestamptz,boolean,uuid,text) is
  'Service-only request counts and cost estimates for enforcing Studio monthly AI spending limits. Includes jobs and staff in the global total.';
