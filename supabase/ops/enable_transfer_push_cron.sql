-- Run explicitly only after the Edge Function and both Vault values exist.
-- Vault names: transfer_push_function_url, transfer_push_worker_key.
do $$
begin
  if (select count(*) from vault.decrypted_secrets
    where name in ('transfer_push_function_url','transfer_push_worker_key')
      and decrypted_secret <> '') <> 2 then
    raise exception 'Missing push scheduler secrets in Vault';
  end if;
end $$;

select cron.schedule('transfer-push-dispatch','* * * * *',$job$
  select net.http_post(
    url := (select decrypted_secret from vault.decrypted_secrets where name='transfer_push_function_url'),
    headers := jsonb_build_object('content-type','application/json','x-transfer-push-key',
      (select decrypted_secret from vault.decrypted_secrets where name='transfer_push_worker_key')),
    body := '{}'::jsonb,
    timeout_milliseconds := 55000
  )
  where exists (select 1 from game_economy.transfer_push_outbox where ready_at <= now())
$job$);
