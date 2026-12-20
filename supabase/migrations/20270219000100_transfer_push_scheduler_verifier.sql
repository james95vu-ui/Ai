-- Only the trusted worker can read the verifier; the scheduler key never leaves Vault except as its request header.
create function public.game_transfer_push_scheduler_verifier_v1()
returns text
language sql stable security definer
set search_path = ''
as $$
  select pg_catalog.encode(extensions.digest(decrypted_secret, 'sha256'), 'hex')
  from vault.decrypted_secrets
  where name = 'transfer_push_worker_key' and decrypted_secret ~ '^[0-9a-f]{64}$'
$$;
revoke all on function public.game_transfer_push_scheduler_verifier_v1() from public, anon, authenticated;
grant execute on function public.game_transfer_push_scheduler_verifier_v1() to service_role;
