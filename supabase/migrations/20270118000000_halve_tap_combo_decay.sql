-- Preserve the installed RPC, including permissions and receipt handling.
do $migration$
declare
  body text := pg_get_functiondef('public.city_record_confirmed_taps_v4(text,uuid[])'::regprocedure);
  old_term constant text := 'bank.combo_count-24*greatest(0,extract(epoch from (at_time-score.last_tap))-0.15)';
  new_term constant text := 'bank.combo_count-12*greatest(0,extract(epoch from (at_time-score.last_tap))-0.15)';
begin
  if array_length(string_to_array(body, old_term), 1) is distinct from 2 then
    raise exception 'Unexpected confirmed tap decay expression';
  end if;
  execute replace(body, old_term, new_term);
end
$migration$;
