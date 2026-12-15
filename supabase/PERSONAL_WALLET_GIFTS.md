# Bigint personal wallet gifts

Migration `20261231000000_personal_wallet_gifts.sql` adds an opt-in-only RPC. It does not alter the legacy `tycoon_economy` gift flow or touch old balances. `game_personal_wallet_gift_v1(recipient UUID, amount integer, request UUID)` only proceeds when both sender and recipient have a bigint wallet and an operator-approved readiness record; mixed legacy/bigint transfers are rejected before any wallet is changed.

The RPC keeps the existing gift contract: gross gifts of 20–500 coins, at most 2,000 sent and 3,000 received per UTC day. The gross amount counts toward both limits. Fee is the difference between the rounded-up `tycoon.tax_basis` totals before and after the sender's current-day outgoing amount. The fee is written to a private personal-transfer fee ledger, not a city reserve or a ranked reward. The receiver gets gross minus fee. The response includes only the caller's current balance and the gift's gross, fee, and net values.

The RPC checks the authenticated Google caller and `game_assert_gameplay_allowed()`. It locks both players' shared bigint-wallet advisory keys in ascending UUID order before locking their balance rows in the same order. Gift receipts bind a request UUID to its recipient and amount. Retrying the same request replays the receipt without changing balances or daily totals; reusing that UUID with a different payload fails. Direct client reads and writes to wallet/gift ledgers remain revoked.

The Godot profile exposes a separate personal-coin gift screen for accounts with a fresh server wallet. It accepts the recipient's account UUID because there is no supported secure player lookup in this client. A separate local ConfigFile stores retry tokens by account, recipient, and amount; it stores no wallet data and is never read as authority. Network uncertainty leaves the request token available so the exact gift can be retried. Offline, old-contour, and disabled accounts cannot fall back to local transfers through this screen. The old disconnected Android social client was not modified.

Reproduce the isolated checks from the repository root on Windows:

```powershell
$env:NODE_PATH = Join-Path $env:TEMP 'vozrozhdenie-construction-db-test\node_modules'
node --check supabase/tests/personal_wallet_gifts.cjs
node supabase/tests/personal_wallet_gifts.cjs
node --check supabase/tests/personal_wallet_gifts_native.cjs
node supabase/tests/personal_wallet_gifts_native.cjs
```

The PGlite test covers disabled rollout, sender sanction rejection, private ledger access, fee rounding, self/mixed-contour rejection, balance and nonce isolation, insufficient balance, previous-day separation, and gross daily caps. The native PostgreSQL test uses two independent connections and `pg_blocking_pids()` to confirm the second, opposite-direction gift is genuinely waiting on the first transaction's sorted account locks. Both calls then commit once and reconcile their balances and fees.

These are local-only migration and test changes. The migration has not been applied to a Supabase project. The current screen deliberately requires recipient UUID entry; a privacy-safe nickname lookup can be added later if a trusted directory RPC is approved. Material trading, offers, city points, and legacy-only transfers are outside this slice.
