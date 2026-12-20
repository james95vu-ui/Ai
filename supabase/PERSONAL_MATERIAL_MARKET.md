# Server personal-material market

This local, additive slice adds a private personal-material balance and a player-to-player offer flow to the bigint personal-wallet contour. It does not read or migrate local saves, city materials, city points, or legacy trading records.

## Rules implemented

- A direct server purchase buys 1–20 personal materials for exactly 12 personal-wallet coins each. Direct purchase has no added fee and does not count toward the coin or material limits for transfers between players.
- A buyer can create up to five open offers for 1–20 materials and 20–500 gross coins. Offers expire after 24 hours. Creation does not reserve coins.
- Only the named seller can accept. Acceptance rechecks the buyer's current server balance, seller stock, both accounts' bigint-wallet eligibility, shared daily limits, and the offer expiry before transferring anything. Either buyer or seller can cancel an open offer.
- On acceptance, the buyer pays the gross amount; the seller receives gross minus the progressive fee. The fee uses the existing `tycoon.tax_basis` schedule and the buyer's accumulated gross sends for that UTC day. It is recorded separately from city balances and rank rewards.
- The existing gift daily table is extended with material sent/received counters. Gifts, direct material purchases, and accepted trades serialize on the same sorted per-account advisory locks. Gifts and accepted trades update the shared gross coin limits; only trades update the 100-material sent/received limits.
- Status and action RPCs require Google-authenticated, unsanctioned players in the enabled bigint-wallet cohort. The offer list only returns offers involving the caller. Direct table access is revoked and RLS is enabled.
- The Godot profile's "Personal materials market" page reads and updates only the server wallet and personal inventory. UUID, quantity, gross price, offer state, balance, fee, and inventory are server-validated. Pending actions persist the same nonce for retry. Local coins, city points, and old local inventory are untouched; network errors fail closed.

## Local verification

From the repository root on Windows:

```powershell
$env:NODE_PATH = Join-Path $env:TEMP 'vozrozhdenie-construction-db-test\node_modules'
node supabase\tests\personal_material_market.cjs
node supabase\tests\personal_material_market_native.cjs
node supabase\tests\personal_wallet_gifts.cjs
node supabase\tests\personal_wallet_gifts_native.cjs
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --script res://tools/personal_material_market_test.gd -- --visual-preview
```

PGlite coverage checks opt-in, privacy, exact purchase cost, nonce replay/collision, unreserved offers, seller-only acceptance, either-side cancellation, expiry, max-five-open offers, commission, balance/material checks, shared daily caps, and legacy-account rejection. The native test uses two PostgreSQL sessions and verifies that cancellation waits behind acceptance, observes the terminal offer, and cannot duplicate the wallet or material settlement. The Godot test uses a stub RPC; it is not a production server or Android visual test.

The migration is local only. Production Supabase, GitHub, existing saves, and release artifacts were not modified.
