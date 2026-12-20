-- Run after deploying the release-aware Edge worker and validating its probe.
select cron.schedule('android-release-push-check','*/20 * * * *',$job$
  select net.http_post(
    url := (select decrypted_secret from vault.decrypted_secrets where name='transfer_push_function_url'),
    headers := jsonb_build_object('content-type','application/json','x-game-release-check','1','x-transfer-push-key',
      (select decrypted_secret from vault.decrypted_secrets where name='transfer_push_worker_key')),
    body := '{}'::jsonb, timeout_milliseconds := 55000)
$job$);
