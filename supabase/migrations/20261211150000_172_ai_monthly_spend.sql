-- Per-learner monthly AI spend (owner's rule of 2026-12-11: a learner on the app two hours a day for a month should
-- cost about $10 in AI calls at most). Before an optional AI call the API Worker reads the learner's spend since the
-- start of the month (UTC) from the `ai_requests` ledger: past a soft limit the cheaper models answer, past the cap
-- the optional AI features rest until the next month. Only the service role may call it: a learner never reads
-- anyone's spend, their own included (no usage meters, CONVENTIONS §6).
create index if not exists ai_requests_user_created_idx on public.ai_requests (user_id, created_at desc) where user_id is not null;

create or replace function public.ai_spend_this_month(p_user_id uuid)
returns numeric
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce(sum(r.estimated_cost_usd), 0)
  from public.ai_requests r
  where r.user_id = p_user_id
    and r.created_at >= (date_trunc('month', now() at time zone 'utc') at time zone 'utc');
$$;

revoke all on function public.ai_spend_this_month(uuid) from public, anon, authenticated;
grant execute on function public.ai_spend_this_month(uuid) to service_role;

comment on function public.ai_spend_this_month(uuid) is 'Estimated AI spend (USD) of a learner since the start of the month (UTC). Service role only.';
