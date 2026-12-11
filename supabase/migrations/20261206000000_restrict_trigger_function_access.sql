begin;

-- These functions are used by existing triggers, not by the Data API.
revoke execute on function
  public.game_guard_member_changes(),
  public.game_guard_governance_changes(),
  public.game_guard_project_contributions()
from public, anon, authenticated;

-- Chat reads already go through membership-checked RPCs. Remove the obsolete
-- table policy so a later table grant cannot restore direct message access.
revoke select on public.game_public_messages from public, anon, authenticated;
drop policy if exists "read visible messages" on public.game_public_messages;

-- The mayor overview reads scores through its RPC. Remove the raw listing
-- of every player's account identifier and contribution history.
revoke select on public.city_weekly_contributions from public, anon, authenticated;
drop policy if exists "read city weekly scores" on public.city_weekly_contributions;

commit;
