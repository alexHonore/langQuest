-- Tester passcode (POST /v1/tester/unlock): wrong passcodes, per client, so three of them lock that client out for eight
-- hours. Only the API Worker (service role) reads and writes it: RLS is on and no policy grants anon or learners
-- anything. `client_key` is the Worker's hashed client IP, never the address itself. A right passcode clears the
-- client's rows; rows older than the window are dead weight and are pruned by the Worker as it goes.
create table public.tester_passcode_failures (
  id bigint generated always as identity primary key,
  client_key text not null check (length(client_key) between 8 and 128),
  failed_at timestamptz not null default now()
);

create index tester_passcode_failures_client_idx on public.tester_passcode_failures (client_key, failed_at desc);

alter table public.tester_passcode_failures enable row level security;
revoke all on public.tester_passcode_failures from anon, authenticated;
-- Explicit: no client role may read or write it (the service role bypasses RLS).
create policy tester_passcode_failures_no_client_access on public.tester_passcode_failures
  as restrictive for all to anon, authenticated using (false) with check (false);

comment on table public.tester_passcode_failures is 'Wrong tester passcodes per hashed client IP (3 per 8 hours, then locked). Service role only.';
