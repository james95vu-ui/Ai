# City coin exchange

Entry: Cities > Shift plan > Coin exchange, or Cities > Orders > Coin exchange.

The configured rate is 1,000,000 personal coins for 1,000 city coins (1,000:1).
The initial cap is 1,000 city coins per player per UTC day. Whole city coins can
be exchanged proportionally. This is one-way into the player's construction
account, not city rating, the city treasury, or a peer's wallet.

Only an activated server wallet for a verified signed-in player in a city can
be debited. Nothing is imported from local saves. The server verifies the
displayed rate, handles the debit, city credit and receipt in one transaction,
and uses the original request id after a lost response.

The exchange starts disabled independently of the personal wallet rollout.
Validate existing accounts and old client compatibility before enabling the
wallet and approving a pilot account; enable exchange only after the pilot is
ready. Turning off exchange prevents new mutations while allowing recovery of a
previous receipt. No automatic balance transfer or migration is performed here.

Local checks: full migration chain, native two-session concurrency, Godot
confirmed exchange/retry and city navigation. These do not modify Supabase.
