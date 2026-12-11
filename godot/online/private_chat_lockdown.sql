-- Private data is exposed only through authenticated SECURITY DEFINER RPCs
-- that verify the caller's account and conversation membership.
revoke select on table public.game_private_conversations from authenticated;
revoke select on table public.game_private_messages from authenticated;

drop policy if exists game_private_conversations_participants_read on public.game_private_conversations;
drop policy if exists game_private_messages_participants_read on public.game_private_messages;
drop policy if exists game_private_conversations_rpc_only on public.game_private_conversations;
drop policy if exists game_private_messages_rpc_only on public.game_private_messages;
drop policy if exists game_private_blocks_rpc_only on public.game_private_blocks;
