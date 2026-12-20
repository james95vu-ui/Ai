begin;
-- Retire only the three winter puzzles and their aggregate/history.
-- Leave score records intact and keep the classic and city leaderboards available.
revoke execute on function
  public.game_arcade_start_v1(text),
  public.game_arcade_finish_v1(uuid,integer[]),
  public.game_arcade_ranking_v1(text,integer),
  public.game_arcade_history_v1(integer)
from public, anon, authenticated, service_role;
commit;
