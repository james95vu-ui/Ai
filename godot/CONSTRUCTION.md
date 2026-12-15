# Частное строительство: локальная работа и серверный черновик

## Что работает в Godot локально

- Вкладка города открывает частное строительство. Старые уровни города, постройки и вложения остаются в прежних полях сохранения.
- Дом рассчитывается из площади одного этажа и этажности. План из десяти стадий имеет отдельные подэтапы. Первый дом: 1 этаж, 24–60 м². Менеджер выполняет только назначенный подэтап.
- У 40 специалистов единая формула дохода по уровню; профиль влияет на время строительства. Пока специалист занят, доход его ячейки приостановлен. Старый общий пул, его тренировка, доход и покупки сохранены без преобразования в специализации или повторной выдачи.
- Поле `private_construction` в обычном сохранении версионировано; объём работ восстанавливается по размерам, а остальные поля не переносятся в серверные таблицы. Обычная синхронизация сохранения не является подтверждением баланса или уровней для сервера.
- Схема паспорта отрисовывается штатными примитивами Godot, без растровых тайлов и уникальных изображений под каждый объект. Смена слоёв зависит от стадии.

## Проверки

### Local regression commands

Run from the repository root in PowerShell. These tests use an isolated local PostgreSQL cluster and never contact the configured Supabase project.

```powershell
$env:NODE_PATH = "$env:TEMP\vozrozhdenie-construction-db-test\node_modules"
node --check supabase/tests/private_construction.cjs
node supabase/tests/private_construction.cjs
node supabase/tests/private_construction.cjs --native
```

The `--native` test starts PostgreSQL bound to `127.0.0.1`, uses two independent clients with bounded connection, lock, statement, and process timeouts, and verifies contention through `pg_blocking_pids`. It covers idempotent posting, two competing specialists accepting one order, single assignment, partial cancellation, and replay without a second payment. Temporary cluster files are placed under the operating system temp directory.

With Godot 4.7.2 available as `godot` on PATH, run:

```powershell
godot --headless --path godot --script res://tools/construction_rules_test.gd
godot --headless --path godot --check-only --script res://ui/construction_page.gd
godot --headless --path godot --check-only --script res://online/construction_presence.gd
godot --headless --path godot --script res://tools/construction_ui_test.gd -- --visual-preview
```

The UI smoke test runs headless. It does not verify rendered Android layout.

- `godot --headless --path godot --script res://tools/construction_rules_test.gd`
- `godot --headless --path godot --check-only --script res://main.gd`
- Оба сценария проверены в 4.7.2. Проверка производства APK, клиентского онлайна и визуального интерфейса на Android ещё нужна.

## Перед развёртыванием онлайн

`supabase/migrations/20261214000000_private_construction.sql` — черновик для локальной базы с теми же базовыми миграциями, а не для запуска на рабочем проекте. Он изолирует городской кошелёк, серверный каталог владения, дома и заказы; для заказов реализованы резерв, возврат, выплата, ограниченный heartbeat и отчёт владельца. Тестовые кошельки и специалисты должны создаваться только администратором в тестовой базе. Не используйте для наполнения `game_saves.payload` или локальные монеты в качестве доверенных данных.

До выпуска требуются: тест миграции на PostgreSQL, интеграция экрана «Заказы» через имеющийся Google-клиент, серверный источник владения специалистами с исключением одновременной работы и онлайн-дохода, согласованный источник начального городского баланса и настройки дохода дома, налогов и казны. Не считать локальный паспорт и серверный объект одним объектом без определённой процедуры перехода. Курсы, налоги и ставки дохода не заданы по умолчанию. Не применять миграцию, не пушить ветку и не выпускать APK без отдельного запроса.

### Presence regression (Godot 4.7.2)

`godot --headless --path godot --script res://tools/construction_presence_test.gd`

Uses a fake RPC client to verify foreground heartbeats, paused and unfocused states, reconnect with a fresh interval, rejection of stale in-flight replies, and removal of completed jobs. This is not a visual Android test.

### Personal manager income (local only)

`supabase/migrations/20261218000000_personal_manager_income.sql` adds server-settled passive income for the new private-construction specialists. It mirrors `Economy.manager_rate(level)` as coins per hour, settles only free time using server timestamps, carries fractional seconds, and settles at the old level before a level change. Opening an assignment pauses accrual; completion or cancellation starts a fresh free interval. The claim RPC accepts only a UUIDv4 idempotency key, derives the amount and balance on the server, and serializes with tap, purchase, assignment, and bigint cutover locks. It is opt-in per already-imported bigint account; the global rollout remains disabled. Legacy Android `game_claim_manager_income()` and its count-times-120-per-hour/integer contract are unchanged.

Godot caches the account's server-income activation flag. Activated accounts do not receive local manager or specialist passive income, including offline catch-up, and cannot use the old local manager hire/upgrade actions. The city specialist screen reads the server balance/status and claims through `game_personal_manager_income_v1`; an uncertain request keeps its account-scoped nonce for retry. If status becomes unavailable for an activated account, the screen shows a reconnect state and does not fall back to local manager income. Accounts not activated on the server and offline play retain the previous local behavior.

Run the isolated income RPC tests from the repository root in PowerShell:

```powershell
$env:NODE_PATH = "$env:TEMP\vozrozhdenie-construction-db-test\node_modules"
node --check supabase/tests/personal_manager_income.cjs
node supabase/tests/personal_manager_income.cjs
node --check supabase/tests/personal_manager_income_native.cjs
node supabase/tests/personal_manager_income_native.cjs
```

The PGlite test covers the exact rate formula, no accrual before trusted bigint import, free/busy/released intervals, level changes, server status, and idempotent claims. The native test uses two independent clients and bounded timeouts on loopback; it observes the second claim blocked on the first player's advisory lock, verifies a single credit for a repeated nonce, then races a claim against assignment and checks that free time is settled before the assignment boundary and income is paused afterward. Both tests run only against isolated temporary databases; neither changes the configured Supabase project.

The Godot UI test verifies server-only balance display, no local accrual or offline reward for an activated account, a failed claim with unchanged local coins, reuse of the same nonce after an uncertain result, server response balance refresh, and no local fallback when status is offline. `construction_rules_test.gd` and `construction_presence_test.gd` remain separate regressions. All of these are headless checks, not visual Android verification.

This layer does not activate any real account or make the new economy globally authoritative. Before enabling the broader personal wallet, remaining required sources and readers are listed in the bigint bridge section below; city balance and city treasury remain separate and are not funded by this personal manager income.

### Personal wallet bigint bridge (local only)

`supabase/migrations/20261216000000_personal_wallet_bigint.sql` adds a separate `bigint` wallet and operation journal, but does not bulk-import or switch any accounts. The service-only `migrate_personal_wallet_bigint_v1(player)` requires an operator-only readiness row and snapshots just the exact trusted `tycoon.wallets.coins` value for that player; it leaves that integer row/history untouched and does not replay tap scores. A row trigger serializes each legacy insert/update/delete against the same player's migration event. Before migration the old RPCs keep working; afterward every old wallet write for that player fails atomically, while `apply_personal_wallet_bigint_v1(...)` is the only application write path and records the idempotent operation with the balance change. The global `personal_wallet_bigint_rollout.enabled` remains `false`; its separate `legacy_writers_fenced` check is only an operator attestation for a future all-source rollout, and must not be set until every source/sink and old-client path is migrated or fenced.

Run its isolated PGlite regression from the repository root in PowerShell:

```powershell
$env:NODE_PATH = "$env:TEMP\vozrozhdenie-construction-db-test\node_modules"
node --check supabase/tests/personal_wallet_bigint.cjs
node supabase/tests/personal_wallet_bigint.cjs
node --check supabase/tests/personal_wallet_bigint_native.cjs
node supabase/tests/personal_wallet_bigint_native.cjs
node --check supabase/tests/personal_wallet_taps.cjs
node supabase/tests/personal_wallet_taps.cjs
node --check supabase/tests/personal_wallet_taps_native.cjs
node supabase/tests/personal_wallet_taps_native.cjs
node --check supabase/tests/tap_online_client.cjs
node supabase/tests/tap_online_client.cjs
```

The PGlite test verifies explicit per-account import at the legacy `integer` ceiling, a single opening entry, fencing of direct and legacy-RPC writes, an unaffected old account, idempotent journal writes, opt-in default-off, and the existing highest-rank threshold at 18,000,000,000. The native test starts a temporary PostgreSQL cluster on loopback with two independent clients; it proves both lock orderings between an old credit and the snapshot, then checks no loss/double credit and the post-migration trigger boundary.

Bigint activation is still blocked by the legacy writer cohort in `vozrozhdenie-chr-android/supabase/migrations`: `tycoon_economy(text,jsonb,uuid)` and `tycoon.transfer(uuid,uuid,integer,integer)` in `001_tycoon_social.sql`; `game_owner_action(text,text,text,text)` in `017_owner_control_center.sql`; `game_hire_manager()` and `game_claim_manager_income()` in `029_manager_economy_foundation.sql` (the hire function is replaced in `033_fix_manager_zero_tap_bypass.sql`); `tycoon_record_tap()` in `030_credit_server_wallet_from_taps.sql`; and `game_open_chest()` in `031_server_chests.sql`. These directly read or mutate the integer wallet. `game_my_managers()`, `game_chest_status()`, `game_open_chest()`, the player leaderboard and owner search also publish integer wallet columns/results. Android WebView clients `server-managers.js` and `server-chests.js`, plus `social.js`/`tycoon.js`, consume those older RPCs. They must be migrated or explicitly fenced as a cohort before bigint can become authoritative; the existing opt-in flags remain off.

The old schema has no complete personal-coin transaction history to migrate. Each explicit per-account move preserves its exact current trusted balance in an opening snapshot and leaves legacy tables and their available history intact. It does not claim to reconstruct historical coin movements from tap counters. Once bigint operations have occurred, rollback to the integer row needs a separately audited reconciliation; do not copy the opening snapshot back over the newer ledger.

### Confirmed tap bigint routing (local only)

`supabase/migrations/20261217000000_personal_wallet_taps.sql` keeps the legacy `tycoon_record_tap()` signature and result columns for old clients on accounts that are not migrated. It serializes that writer with per-player cutover; the old endpoint fails closed for a migrated account. Confirmed clients resolve their current server `city_id` through `city_my_progress` and use `city_record_confirmed_tap_v2(p_city_id text,p_request uuid)` with a CSPRNG UUIDv4 stored per account until a confirmed reply. The server takes the existing city lock (`741`), rechecks the player's membership in that city, then takes the bigint cutover lock (`239857`). The database ties each request to one unique server tap sequence; replay returns its accepted score/balance without another award. Score, tap leaderboard, existing membership-derived city contribution, and either the legacy integer or bigint wallet mutation remain in one transaction. The production tap rule is preserved: +1 tap score and +20 personal coins, 200 ms spacing, and no more than 10,000 accepted taps per UTC day; the old integer route also preserves the production ceiling guard `coins <= 2,147,483,627` before adding 20. Anonymous clients continue to call the old no-argument RPC, which production permits; because that API has no event ID, arbitrary retries after an uncertain response cannot be deduplicated. The updated endpoint is opt-in only through the new client and does not activate bigint for any account.

The tap PGlite test loads the existing `003`, `004`, `005`, and canonical `030` migrations plus the local wallet bridge and tap migration. It covers nonce replay, exact +20 legacy and bigint routes, wrong-city rejection, rate/daily limits, membership-based city points, sanctions, legacy RPC compatibility, and the canonical tap ranking. A native two-connection PostgreSQL test races accepted taps with per-account snapshots in both lock orders and verifies one score, one city contribution, and exactly 20 wallet coins. The client test verifies confirmed-city resolution, UUIDv4 reuse after an uncertain response, rotation after confirmation, and anonymous routing to the legacy endpoint. Neither SQL test migrates a production account or enables the global flag.

Remaining personal coin writers/readers, in migration order before enabling the global economy: (1) route remaining server credits/grants (`game_claim_manager_income`, initial account activation, and admin `game_owner_action`); the old `game_open_chest()` path still serves unfenced accounts, while migrated accounts now use the bigint version; (2) route spends/transfers (`game_hire_manager`, `tycoon.transfer`, `public.tycoon_clan`, material/gift/offer branches of `tycoon_economy`, and specialist purchase `game_purchase_specialist_v1`); (3) update readers and clients (`tycoon_wallet`, `tycoon_player_ranking`, owner player lookup, `game_my_managers.wallet_coins integer`, legacy chest result columns, and Android WebView server-manager/chest/social/owner/ranking screens plus the Godot profile wallet). Each source/sink must route to the bigint operation journal for ready accounts and retain a compatible legacy route for the rest before the global flag is considered.

### Personal chest bigint routing (local only)

`supabase/migrations/20261219000000_personal_wallet_chests.sql` leaves the legacy `game_chest_status()` and `game_open_chest()` result types untouched for non-migrated accounts, and adds `game_personal_chest_status_v1()` plus `game_personal_open_chest_v1(p_request uuid)` for imported Google accounts. Both routes use the existing `public.game_player_chests` cooldown row; opening retains the exact four-hour cooldown and existing two-draw reward expression (250/400/800). The bigint path writes a private account-scoped idempotency receipt and the personal wallet journal atomically, and does not touch legacy coins, materials, city points, or treasury. It serializes on the chest row before the wallet cutover lock so an old in-flight chest open can finish and be fenced without a chest/wallet lock inversion. The existing old RPC is not rewritten; a migrated account's legacy write is rejected by the bigint wallet fence and its whole transaction rolls back.

The Godot project previously had no chest page. A dedicated page is now reachable from the Quests tab without changing the bottom navigation. It uses bigint RPCs for an activated account and keeps a CSPRNG UUIDv4 per account until a confirmed response; network failure never credits local coins and keeps the same nonce for retry. Accounts without server activation keep the old server integer RPC contract. The WebView implementation remains unchanged.

Run isolated chest checks from the repository root in PowerShell:

```powershell
$env:NODE_PATH = "$env:TEMP\vozrozhdenie-construction-db-test\node_modules"
node --check supabase/tests/personal_chests.cjs
node supabase/tests/personal_chests.cjs
node --check supabase/tests/personal_chests_native.cjs
node supabase/tests/personal_chests_native.cjs
```

### Energy upgrade purchase layer (local only)

`supabase/migrations/20261220000000_personal_energy_upgrades.sql` adds private per-player `energy` and `regen` levels plus an idempotent purchase receipt. `game_personal_energy_upgrade_status_v1()` reads only the authenticated Google player's migrated bigint wallet and the server-owned levels. `game_purchase_personal_energy_upgrade_v1(p_request uuid,p_upgrade text)` accepts no client price, balance, time, or level. It uses the existing wallet locks (741 then 239857), the shared bigint debit journal, UUIDv4 request receipts, and atomic updates. The fixed base prices come from `godot/economy.gd` (`energy` 1200, `regen` 900); each next level uses the same `Economy.price` curve and the existing level cap of 30. No local saved upgrade level is imported into the server.

The energy page routes those two buttons to the server for an activated account and applies only the returned levels/balance. It stores a pending per-account/per-action UUID in `user://personal_upgrade_requests.cfg`, retaining it after an uncertain response and removing it only after server confirmation. If wallet or level status is stale/unavailable, buttons are disabled; local coins are never a fallback. For guests and accounts confirmed as not migrated, the prior local purchase behavior remains. The purchased levels are authoritative; the current energy amount and its elapsed regeneration remain local game state and are not part of this purchase layer.

Verified locally, without applying the migration to Supabase:

```powershell
$env:NODE_PATH = "$env:TEMP\vozrozhdenie-construction-db-test\node_modules"
node --check supabase/tests/personal_energy_upgrades.cjs
node supabase/tests/personal_energy_upgrades.cjs
node --check supabase/tests/personal_energy_upgrades_native.cjs
node supabase/tests/personal_energy_upgrades_native.cjs
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --script res://tools/personal_energy_upgrade_test.gd -- --visual-preview
```

Both PGlite and an isolated native PostgreSQL cluster passed. The latter used two independent connections, confirmed a real lock wait with `pg_blocking_pids`, verified one same-nonce debit, then raced two distinct purchases against exactly one affordable purchase. Godot 4.7.2 passed the energy button/no-local-fallback/retry test and the wallet HUD, chest, construction presence, construction rules and construction UI regressions. Only the known missing-background-soundtrack warning appeared in Godot smoke tests.

Still outside the personal-wallet server layer: local income/power/critical upgrades and manager hire/training; paid energy refills and temporary tap boost; coin-priced cosmetics; local passive/offline, daily, weekly, milestone, rank, achievement, task and minigame coin rewards; and other coin-priced development/building purchases. They remain blocked for migrated accounts by existing fail-closed guards. City points/super-coins, city construction balances and treasury were not changed. The current energy quantity, consumption and regeneration timer also remain local; server-authoritative energy gameplay needs a later separate state layer. The working Supabase, GitHub and releases were not touched.

The PGlite test covers old opening then trusted import, shared cooldown, unchanged legacy wallet/materials for bigint opens, receipt replay, old-client fencing, own-account isolation, and preservation of the old route for an unmigrated account. The native test uses two independent Postgres connections and bounded lock/statement/startup/shutdown timeouts; it observes same-nonce contention on the chest row and an old RPC waiting on the bigint fence, then confirms exactly one wallet credit and atomic rollback of the legacy attempt. `godot/tools/chest_page_test.gd` verifies the active and legacy UI paths, local-wallet isolation, offline status, and same-nonce retry. These are local/headless tests; no production migration or Android visual test was run.

### Server-authoritative 60-second tap boost (local only)

`supabase/migrations/20261222000000_personal_tap_boost.sql` adds a server-clocked 60-second boost for migrated Google accounts. It charges 24 personal coins, matching the existing baseline refill/boost price `Economy.tap_value(1) * 24`. The active boost adds one additional +20 personal coins to each accepted confirmed tap. The established base tap remains +20 personal coins and +1 city point; the boost never doubles the city point. Tap, bonus, energy use, receipt and wallet balance are atomic; receipt replay cannot add another bonus. Boost activation shares the existing account lock order and request nonce fence with refills/upgrades, and a second purchase cannot stack while the boost is active. Status and taps use server time for the expiry boundary.

The migrated-account boost page calls `game_personal_tap_boost_v1` and consumes only the server response. It retains its account-scoped nonce after an uncertain request and clears it only after server confirmation or a status refresh that proves the activation is active. A stale status, timeout, or account switch cannot fall back to local coins. Guests and confirmed legacy accounts keep their original local 60-second boost and price formula. No local save or city balance is changed for migrated accounts.

Strength is deliberately not routed to the server in this layer. The current local `Economy.tap_value(power)` and tap reward path include power-dependent reward and combo behavior, while the authoritative confirmed-tap contract fixes the base server award at +20. The current server refill price is therefore based on power level one. Choosing whether server strength changes personal tap reward (and how it interacts with combo/critical rewards), or only changes refill price, would alter gameplay rules; that rule must be settled before a server strength purchase can be enabled.

Verified locally; no production Supabase migration, GitHub update, or APK release was performed:

```powershell
$env:NODE_PATH = "$env:TEMP\vozrozhdenie-construction-db-test\node_modules"
node supabase/tests/personal_wallet_taps.cjs
node supabase/tests/personal_energy_upgrades_native.cjs
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --check-only --script res://main.gd
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --script res://tools/personal_wallet_hud_test.gd -- --visual-preview
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --script res://tools/personal_energy_upgrade_test.gd -- --visual-preview
```

PGlite passed the purchase, 60-second active effect, +20 personal bonus/+1 city point, and exact expiry boundary assertions. Native PostgreSQL with two connections passed the one-winner concurrent activation race, replay without a second charge, and purchase at expiry. Godot 4.7.2 passed HUD/guest compatibility, actual boost button server routing, timeout and same-nonce retry, and no local or city balance fallback. Godot reported the known missing background soundtrack warning and could not read the Windows certificate store in the headless sandbox; these did not fail the tests. These are headless logic/UI checks, not an Android visual check.

### Personal wallet HUD and confirmed tap (local only)

For an account confirmed as migrated by `game_personal_manager_income_status_v1()`, `godot/main.gd` now renders the main HUD, profile balance, statistics balance, rank progress and coin shop against the fresh server wallet balance. A checking/offline migrated account shows no balance and cannot fall back to its saved local coins. Legacy local saves are left intact and are displayed only for an account the server reports as not migrated, or for offline play with no known activated account. The HUD includes a source/status label.

Activated taps use `city_record_confirmed_tap_v2(p_city_id,p_request)` and retain the account-scoped UUIDv4 until a valid server reply. A lost reply leaves the balance hidden and retries the same nonce. Confirmed taps update only the server personal balance and gameplay counters; they do not credit local coins or local `super_coins`/city points. Status refresh responses are account- and generation-scoped so a late response from the previous account cannot overwrite the current HUD. The remaining local coin-only actions are intentionally blocked for migrated accounts until their server RPCs are ready: `refill_energy`, `activate_boost`, `purchase_construction_specialist`, `purchase_development`, unowned coin-priced `equip_cosmetic`, `train_manager`, and `buy`. Already-owned cosmetics can still be equipped without a charge. The shop marks coin purchases unavailable while those RPCs are pending.

`credit_coins` is fail-closed for migrated accounts, covering passive manager/development income and offline catch-up. Claim handlers also stop before mutating their local claimed markers: `award_level_rewards`, `claim_milestone`, `claim_achievement`, `acknowledge_rank`, `claim_weekly`, `claim_daily`, and `claim`. These reward sources are not yet routed to the bigint journal and therefore remain unavailable for migrated accounts until the next server-operation layer. Existing saved local coin totals, earned history, and claims remain untouched.

Run the new Godot UI test from the repository root in PowerShell:

```powershell
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --check-only --script res://main.gd
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --script res://tools/personal_wallet_hud_test.gd -- --visual-preview
```

The test verifies server balance and source display, tap RPC routing, no local coin or city-point credit, unchanged local balance on network failure, nonce reuse after an uncertain response, stale in-flight status response rejection after account switch, a disabled legacy coin purchase, and preservation of local behavior when the server confirms the account is not migrated. It runs headless with a fake RPC client and is not a visual Android test.

The local native chest race test was also run with two independent PostgreSQL clients: same-nonce opening blocked behind the first transaction and returned one credit; a legacy open blocked at the bigint fence and rolled back without changing its cooldown. Its temporary cluster was stopped and removed. No other PostgreSQL processes were touched. The background soundtrack warning printed by Godot smoke tests is pre-existing.

Re-run that isolated PostgreSQL scenario from the repository root:

```powershell
$env:NODE_PATH = "$env:TEMP\vozrozhdenie-construction-db-test\node_modules"
node --check supabase/tests/personal_chests_native.cjs
node supabase/tests/personal_chests_native.cjs
```

### Server-owned energy and refills (local only)

`supabase/migrations/20261221000000_personal_energy_state.sql` adds server-held energy, a server timestamp and refill count for accounts that already have the trusted bigint wallet. It imports no energy, power, refill count, or currency from local JSON. A new server energy profile starts at the existing base capacity of 400 and base regeneration rate of 1.5 per second, matching Godot's level-one formulas; elapsed regeneration is calculated from `clock_timestamp()` and capped at the existing eight-hour offline recovery limit. Capacity and regeneration use server-owned energy/regen levels. Energy refills use the existing `ceil(missing * tap_value(power) * .4 * (1 + min(refills,25)*.01))` formula with `tap_value(power)=1`: the migrated server economy has no server-owned power upgrade yet, so it uses the clean-start baseline and never trusts local power. The wallet debit, full refill, count increment, and nonce receipt are atomic.

Migrated clients now use `city_record_confirmed_tap_v3`. It calls the existing `v2` implementation inside the same transaction, retaining +20 personal coins, +1 accepted tap, the existing rate/daily limit, membership check, sanctions and city contribution. It then checks and consumes one server energy atomically; an empty-energy rejection rolls back the tap, score and wallet credit. The result returns the current bigint balance and energy state. A trigger rejects new `v2` writes for every bigint-wallet player, even before the first energy status read, so an old RPC cannot bypass the energy check. Replays return the current server state without charging energy again. Guest/unmigrated accounts retain their old path. Godot does not regenerate activated-account energy from local frame or pause timers; it reads the server after resume and periodically, and the refill button uses the server price/balance. A timeout retains the same UUIDv4 refill/tap nonce and never falls back to local money or energy. City points remain separate.

At the time the energy layer was added, paid temporary boost remained unavailable to migrated profiles. Migration `20261222000000_personal_tap_boost.sql` now resolves its personal-coin effect while preserving the fixed +20 base server tap and separate +1 city point; see "Server-authoritative 60-second tap boost" above. Strength and power-dependent server pricing remain unresolved because the local power-dependent reward behavior does not map to the fixed server tap contract. The other documented local-only coin earn/spend actions remain blocked for migrated profiles. No production database, GitHub branch, or APK was changed.

The PGlite regression `supabase/tests/personal_wallet_taps.cjs` now verifies server initialization, server-clock regeneration, active v2 fencing, v3 energy charge/replay, transaction rollback at zero energy, refill price/debit/replay, cross-action nonce reuse rejection, insufficient funds, existing tap limits, city points, legacy accounts and the fixed +20 rule. `supabase/tests/personal_energy_upgrades.cjs` preserves the existing upgrade tests. Its native companion also races two refill requests on independent PostgreSQL connections with exactly enough balance for one; one succeeds, one sees full energy, the balance reaches zero once, and retrying the winning nonce does not refill or debit again. `godot/tools/personal_wallet_hud_test.gd` verifies server-energy tap routing, local-energy independence, background-resume behavior, nonce replay, account isolation, no local/city credit and legacy mode. `godot/tools/personal_energy_upgrade_test.gd` exercises the real refill button, timeout, same-nonce retry and server-only balance/energy updates.

Re-run the database checks from the repository root in PowerShell:

```powershell
$env:NODE_PATH = "$env:TEMP\vozrozhdenie-construction-db-test\node_modules"
node supabase/tests/personal_wallet_taps.cjs
node supabase/tests/personal_energy_upgrades.cjs
node supabase/tests/personal_energy_upgrades_native.cjs
```

Then run both Godot tests with the Godot 4.7.2 binary and `-- --visual-preview`, as in the earlier wallet HUD instructions. These are headless logic/UI tests, not an Android visual check. The migration remains unapplied outside local test databases.

### Server-backed lifetime tap achievement claims (local only)

The Godot rules contain five all-time tap achievements at 100, 1,000, 10,000, 50,000 and 100,000 taps. The personal-coin reward is exactly twice the threshold. Migration `20261223000000_personal_tap_achievements.sql` adds an RLS-enabled private claim ledger and status/claim RPCs. The server reads `tycoon.tap_scores.taps`, which is updated only by existing confirmed server tap RPCs; it accepts the selected threshold but no client progress, reward, or balance. Claims use the shared wallet locks and bigint journal, with one unique receipt per account/threshold. The same threshold can be retried after an uncertain response and cannot credit twice. Google authentication, gameplay sanctions, and an already migrated bigint wallet are required. Anonymous/unmigrated accounts receive a predictable non-enabled status or auth rejection.

The existing achievement's secondary local city-token reward is intentionally not changed or included in this personal-wallet claim. The active-account achievement page says that it pays the personal-coin component only; it reads server progress and claim state, and updates the HUD from the claim RPC. It does not import or modify the local `achievements` array, local coins, city tokens, city contribution, or city score. The old local claim path remains unchanged for guests and accounts not migrated to the bigint wallet.

The wider rules inventory remains: daily login gives 500 personal coins and 1 local city token; the daily 1,000-tap task pays its existing 3,000-coin base adjusted by the local power formula and 10 tokens; contribution, invite and boost tasks have their existing local-counter thresholds/rewards; weekly 15,000 taps pays its 12,000-coin base adjusted by local power and 50 tokens. Those periods/counters are local (weekly taps are not represented by a trusted server period counter), so these tasks were not transferred. City restoration milestones at stages 5/10/15/20 use local stage state and award `stage × 1,000` personal coins; they remain blocked for migrated accounts. Level-up awards depend on local earned-coins history and remain blocked as well. No local claim state or past local payout was imported.

Run the isolated regression suite from the repository root in PowerShell:

```powershell
$env:NODE_PATH = "$env:TEMP\vozrozhdenie-construction-db-test\node_modules"
node supabase/tests/personal_wallet_taps.cjs
node supabase/tests/personal_wallet_taps_native.cjs
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --check-only --script res://main.gd
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --script res://tools/personal_tap_achievements_test.gd -- --visual-preview
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --script res://tools/chest_page_test.gd -- --visual-preview
```

Verified locally: PGlite reaches threshold and refuses the claim at 99, rejects qualification from another account, replays without a second credit, refuses direct table access, and rejects anonymous status. Native PostgreSQL uses two independent connections and observes the second claimant blocked behind the first; the second receives the existing receipt and only one 200-coin ledger entry exists. Godot 4.7.2 verifies server progress gating, the actual achievement button, timeout/retry, no local/city-token mutation, and unchanged local guest payout. Daily/weekly tasks, local stage milestones, level-up awards, and the secondary local token portion are not migrated. The working Supabase and GitHub remain untouched; no Android visual test or APK build was run.

### Server-backed daily login task (local only)

Migration `20261224000000_personal_daily_login_task.sql` moves only the existing daily login personal-coin reward to the bigint wallet. A Google-authenticated migrated account can claim exactly 500 personal coins once per server UTC date. The RPC accepts no player, period, timestamp, reward or balance from the client; the server's current time selects the day. A private receipt row and deterministic wallet-operation nonce make the credit atomic and idempotent. Status returns the current server UTC day and its end time. A migrated account without the bigint wallet receives a disabled response. The old guest/unmigrated flow keeps its local 500 coins and one city token; the server claim does not alter city tokens, contribution or any local save.

The active online task page exposes the login claim only after a fresh server status. It updates the displayed personal balance from the RPC response. On a timeout, the UI pays nothing locally and reloads status so the same day's claim can be retried safely. Daily tap, contribution, invite and boost tasks are explicitly unavailable online because their current progress is stored in client-local counters (and daily tap reward also depends on local power). Weekly 15,000 taps is explicitly unavailable because both the period counter and power-adjusted reward input are not server-authoritative. Other local task behavior is unchanged for guests and unmigrated accounts.

Run the isolated database checks from the repository root in PowerShell:

```powershell
$env:NODE_PATH = "$env:TEMP\vozrozhdenie-construction-db-test\node_modules"
node supabase/tests/personal_wallet_taps.cjs
node --check supabase/tests/personal_wallet_taps_native.cjs
node supabase/tests/personal_wallet_taps_native.cjs
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --check-only --script res://main.gd
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --script res://tools/personal_daily_tasks_test.gd -- --visual-preview
```

The PGlite suite verifies UTC day rollover, previous-day receipt isolation, exact reward and balance, replay without a second credit, no status/claim for an unmigrated wallet, no direct receipt access, and unchanged city contribution. The native test races two independent connections: the second blocks behind the first and then replays the one daily receipt, with one 500-coin ledger credit and no claim visible to another account. Godot 4.7.2 checks the real daily claim button, server UTC status, timeout/no-local-fallback, server balance update, no local coin or city-token mutation, online weekly lockout and unchanged local legacy reward. These are headless logic/UI checks, not visual Android checks. The migration was applied only to local ephemeral PGlite/PostgreSQL test databases; production Supabase, GitHub, APKs and existing saves were not changed.

### Server-backed confirmed-tap and boost tasks (local only; supersedes the prior task lockout note)

Migration `20261225000000_personal_confirmed_tap_tasks.sql` adds an activation timestamp and a Monday-based UTC week helper. Period progress is derived from server receipts created after that cutover: `personal_tap_request_receipts` counts one successfully accepted tap per UUIDv4 request, and `personal_tap_boost_requests` counts completed server boost purchases. Replaying either request reuses its receipt and cannot increment progress. Old local counters and receipts from before task activation do not count. Status and claim RPCs use the existing Google authentication, gameplay sanction check, wallet locks, and bigint journal. Claims use a unique account/task/period receipt plus a deterministic operation key; all are personal-coin credits.

The migrated daily 1,000-tap task counts 1,000 confirmed server taps and pays its existing 3,000-coin reward at the server baseline power level 1. The weekly task counts 15,000 confirmed server taps from Monday 00:00 UTC and pays the existing 12,000-coin baseline reward. This preserves the existing counter unit, which increments once per tap; it is not multiplied by power and does not represent effective damage. The separate daily boost task counts a successful server boost purchase and pays its existing 750-coin personal reward. Existing local power is never read. These values match the current `tap_task_reward` formula at level 1; the server economy has no authoritative strength/power level yet. The old secondary city-token portions (10/50/3) remain outside this personal-wallet layer and are not granted online. Daily city contribution and invite tasks stay unavailable until their progress has trusted server events. Guest/unmigrated local behavior remains unchanged.

The online daily page now shows the server-UTC login, confirmed-tap and boost tasks with progress from fresh RPC status. The weekly page shows confirmed taps and its UTC week start. A timeout does not pay locally; the client refreshes status and the unique server period claim can safely be retried. Account changes clear the server task state. The local status and claim endpoints remain separately scoped to the authenticated caller.

Repeat the isolated checks from PowerShell at the repo root:

```powershell
$env:NODE_PATH = "$env:TEMP\vozrozhdenie-construction-db-test\node_modules"
node --check supabase/tests/personal_wallet_taps.cjs
node supabase/tests/personal_wallet_taps.cjs
node --check supabase/tests/personal_wallet_taps_native.cjs
node supabase/tests/personal_wallet_taps_native.cjs
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --check-only --script res://main.gd
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --script res://tools/personal_daily_tasks_test.gd -- --visual-preview
```

Verified locally: PGlite passed the 999/1,000 daily and 14,999/15,000 weekly boundaries, boost eligibility, UTC day/week boundaries, replay without double progress or payout, unknown/null task rejection, no direct receipt-table access, and disabled status for an unmigrated account. Native PostgreSQL with two independent clients passed a blocking claim race for the 750-coin boost task; exactly one receipt and wallet credit remained, and a separate migrated account saw zero post-cutover task progress. Godot 4.7.2 passed daily/weekly progress display, actual login/tap/boost/weekly buttons, timeout without local fallback, server balance updates, unchanged local personal and city-token balances, and unchanged guest daily login. These were headless logic/UI checks, not Android visual tests. The new migration remains unapplied to the working Supabase; no GitHub, APK or user save was changed.

### Rank-based personal reward rule and mini-game evidence inventory

#### Implemented server rank multiplier (local migration; not deployed)

Migration `20261226000000_personal_rank_rewards.sql` adds a trusted monotonic maximum rank table. It is seeded only from the existing server bigint balance, never from local saves. The exact existing thresholds map to zero-based ranks: Новичок 0, Рабочий 1, Строитель 2, Мастер 3, Инженер 4, Архитектор 5, Предприниматель 6, Меценат 7, Почётный гражданин 8, Герой Возрождения 9, Легенда Республики 10. Event reward multiplier is `rank_index + 1`; therefore Почётный гражданин receives 9× (for example, 500 → 4,500). The current/public rank is still calculated from the live balance. The highest attained server rank survives spending and updates from wallet balance writes under the existing per-player wallet lock. Rank at the instant before payout, base amount, multiplier, actual amount and reward category are saved with the operation/claim receipt. A repeated claim returns that stored amount and does not top up old receipts.

The same personal-wallet apply boundary now scales server `gameplay` credits used by daily login, daily confirmed-tap, daily boost, weekly confirmed-tap, tap achievements and random chest rewards. Claim RPC signatures stay compatible and responses include actual `reward_coins`, `base_reward_coins`, `reward_rank_index`, `reward_multiplier` and category. Receipt triggers persist those values. Old receipt rows are backfilled as their already-paid actual amount at 1×. Confirmed taps remain fixed at +20, including the boost tap bonus; manager passive income uses its separate source; debits/purchases and specialist contract wages are not multiplied. The private `game_economy.credit_personal_reward_v1` is the shared server entry point/category contract for future verified minigame rewards.

The online task and achievement cards compute display amounts from server status fields and identify the trusted earned-rank source. The UI keeps the live/current rank distinct from the earned reward rank. It never uses a local fallback if server status or claim fails. Guests and accounts outside the opt-in server-wallet cohort retain the old local flow.

Repeat the isolated checks at the repository root:

```powershell
$env:NODE_PATH = "$env:TEMP\vozrozhdenie-construction-db-test\node_modules"
node --check supabase/tests/personal_wallet_taps.cjs
node supabase/tests/personal_wallet_taps.cjs
node --check supabase/tests/personal_wallet_taps_native.cjs
node supabase/tests/personal_wallet_taps_native.cjs
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --check-only --script res://main.gd
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --script res://tools/personal_daily_tasks_test.gd -- --visual-preview
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --script res://tools/personal_tap_achievements_test.gd -- --visual-preview
```

Verified in local PGlite: all 11 rank indices and balance boundaries; payout just before/after a rank threshold; index 8 9× payout; server-only rank ownership; earned rank persists after spending while current rank falls; daily login/tap/boost, weekly tap, achievement and chest actual receipt amounts; old receipt replay stays 1× with no top-up; same nonce cannot change base reward; direct client access is denied; +20 tap and debit remain unchanged. Native PostgreSQL with two independent connections verified a concurrent index-8 reward replay returns the original 4,500 amount and creates one ledger operation. Godot 4.7.2 headless scripts verified task/achievement UI parsing, the displayed 4,500 login reward, no local fallback, and unchanged guest rewards. These are local database and headless Godot checks, not production or Android visual tests. The migration is unapplied to the working Supabase.

Remaining: Coin Hunter and Tower Guard still submit client-provided scores; neither has a server-verified run receipt or personal-coin reward. The shared category helper is ready for a future verified `minigame` claim, but no mini-game award is enabled. The old secondary city-token portions of local rewards remain separate and unchanged. Production deployment, server-wallet opt-in, client rollout coordination and a real Android visual run are not part of these local checks.

The notes immediately below are the historical pre-migration inventory; where they conflict with the implemented status above, the implementation above is current.

`godot/ui/player_ranks.gd` is the local title catalogue. It has eleven titles in this order and exact balance thresholds: Новичок (0), Рабочий (5,000), Строитель (25,000), Мастер (100,000), Инженер (1,000,000), Архитектор (2,000,000), Предприниматель (10,000,000), Меценат (50,000,000), Почётный гражданин (100,000,000), Герой Возрождения (1,000,000,000), Легенда Республики (18,000,000,000). The same numeric thresholds are currently copied into the server bigint wallet status and specialist rank-cap RPCs.

The public/current rank remains `index_for(current balance)`. It can go down after spending. The game separately stores `earned_rank` as the highest title reached and `announced_rank` as the highest title promotion already acknowledged; `credit_coins` advances the earned title, while loading preserves the saved maximum and reconciles it with current balance. Server bigint wallet RPC currently returns only the current balance-derived `rank_index` and `rank_cap`; it does not keep a trusted highest-earned title. Local JSON's `earned_rank` cannot be used to set server rewards. The next server slice must add the trusted monotonic title record, initialize it from the server wallet opening balance, advance it only when a server credit reaches a new threshold, and return it separately from current rank.

Unified personal reward rule to use in that next slice: each stated reward is the base amount for rank index 0 (Новичок); the coin payout uses `base_amount × (1 + highest_earned_rank_index)`. Evaluate the stored title before the credit, so a reward cannot multiply itself by crossing the next threshold. Thus Почётный гражданин (index 8) gets 9× the base for the same reward, while the public rank display still follows current balance. This is a proposed deterministic rule, not yet wired into RPCs: daily login/tap/boost/weekly values shown in the current testable task slice are explicitly base values until the common server helper lands. Apply the helper once to eligible personal coin rewards; do not multiply debits/purchases, refunds, player transfers, contractual construction wages, or city points. Keep confirmed base tap +20 and the boost tap bonus +20 fixed for now under their tested contract; include them as a separate product decision before changing those contracts. Server-owned passive manager income and chest/achievement rewards are reward sources to audit when the helper is added.

The only playable mini-game scripts found under `godot/ui` are `coin_hunter_game.gd` (Coin Hunter) and `tower_guard_game.gd` (Tower Guard). Both end-run methods send a client-provided `p_score` to their respective submit RPC. `godot/online/coin_hunter_leaderboard.sql` checks Google identity, caller ownership, and score range 1–100,000, then stores the best score; it does not replay or verify a run. No personal-coin reward RPC is currently attached to either mini-game. Those leaderboard scores cannot safely qualify for rewards because a modified client can submit an arbitrary valid score. A reward slice needs server-verified run receipts (for example, a server-issued run seed and validated action/result sequence or server simulation), then an idempotent result claim that validates the receipt and credits the scaled personal reward atomically. Do not award for local high scores or leaderboard writes.

### Coin Hunter server-observed daily task (local implementation, disabled by default)

Migration `20261227000000_personal_coin_hunter_runs.sql` adds a private RLS-enabled run/action journal and server RPCs to start, append, finish, read task status, and claim one daily reward. It requires a Google account in the opted-in bigint-wallet cohort. Guests, anonymous accounts, local-only profiles, and accounts without the server wallet cannot earn this task. The existing runner, local physics, coin collection, and leaderboard remain separate; client-provided leaderboard `p_score` is not read by these RPCs.

Proposed version-1 rules are stored with `enabled=false`: one active run per account, 180-second expiry, at least 15 seconds by server time, at least three accepted `jump` events, 100 ms minimum server-recorded spacing, and at most 600 events. A qualified run counts once for its server UTC date. The proposed base daily reward is 200 personal coins, taken from the existing 100-tap achievement's base reward; the shared helper applies the approved `1 + highest server-attained rank index` multiplier (index 8 therefore pays 1,800). These new thresholds and the 200-coin base are proposed settings and remain disabled by default; none is applied to production. Rules cannot change in-place within version 1; a future rule change requires a new version/migration.

The server checks account ownership, its issued run ID and rules version, start/expiry/action timestamps, sequential action numbers, allowed action names, spacing, minimum elapsed time, event count, and a unique daily reward receipt. A start retry reuses its nonce; event retries reuse the same sequence; finish sends only the server run ID. The client does not send score, reward, balance, period, or completion timestamp. This does **not** simulate random platforms, collisions, collected coins, or physics on the server and does not prove a human played: a modified client or bot can send plausible `jump` events with the required spacing. It only proves the narrow server-observed activity rule above, not a bot-proof score contest. Leaderboard records remain unverified.

Repeat the isolated tests from the repository root in PowerShell:

```powershell
$env:NODE_PATH = "$env:TEMP\vozrozhdenie-construction-db-test\node_modules"
node --check supabase/tests/personal_wallet_taps.cjs
node supabase/tests/personal_wallet_taps.cjs
node --check supabase/tests/personal_wallet_taps_native.cjs
node supabase/tests/personal_wallet_taps_native.cjs
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --check-only --script res://main.gd
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --script res://tools/coin_hunter_verified_test.gd
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --script res://tools/personal_daily_tasks_test.gd -- --visual-preview
```

PGlite verifies the default-off flag, immutable rule parameters, player isolation, malformed event rejection, start/action/finish replay, short and expired runs, and the rank-scaled receipt. Native PostgreSQL uses two independent connections and observes a concurrent minigame claim block behind the first transaction before reusing its one receipt and one bigint credit. Godot 4.7.2 headless tests cover ordered events, same-nonce retry after an uncertain start, no score in the finish call, account-switch race, offline/disabled behavior, the actual task card and no local/city-token fallback. These tests cover server-observed activity, not bot resistance. Migration changes exist only in isolated local test databases; the working Supabase, GitHub, APKs and saved games were not changed. This historical section describes the state before the deterministic validator documented below.

### Tower Guard deterministic wave validator (local only; no award)

Migration `20261228000000_personal_tower_guard_wave_validator.sql` adds a default-off deterministic wave fixture and server RPCs to issue a wave, receive tap coordinates, resolve impacts, and report the server-calculated outcome. It uses the current game’s essential mechanics: incoming shards follow a quadratic Bézier path toward the shield, taps destroy a shard only when they fall within the shard radius plus the existing six-pixel hit margin, the player starts with three lives, and a damaging impact activates the 850 ms shield cooldown. The server records each action time, replays the same sequence idempotently, calculates impacts from server time, requires the full wave to elapse before reporting an outcome, and rejects a finish after expiry. The test fixture contains four shards at 0/2,000/4,000/6,000 ms with 2,800/3,000/2,700/2,500 ms flight times. Its proposed expiry is 45 seconds and event cap is 100; the rules record is immutable within version 1.

This is a deterministic validator harness, not yet the existing random endless game: its fixed flight schedule is returned by the server but `tower_guard_game.gd` does not render or play that schedule. The fixed four-shard schedule uses the same initial spawn coordinates and shield-edge targets as the game, controls shaped from the game's midpoint/side-offset Bézier rule, and flight times approximated from its current 82 px/s base shard speed. The authenticated online daily-task page therefore shows Tower Guard as unavailable and has no claim button. The migration contains no reward amount, task claim, or wallet credit; the setting defaults off, and even test-mode validation returns `reward_enabled=false` and `reward=0`. Do not enable this validator when the personal economy is launched. Server checks are owner, issued challenge, fixed wave geometry, server receipt time, tap coordinates, hit radius, event sequence, impact/life/shield state, and finish/expiry. It cannot prove a human touched the screen; an automated client that knows the deterministic wave can send accurate taps.

Next Coin Hunter slice: distinguish participation from a game result. The current server run proves only that an opted-in account held a run open for at least 15 server seconds and sent three correctly spaced `jump` events. It does not prove a jump hit an obstacle or that a coin was caught. Keep `personal_coin_hunter_rules_v1.enabled=false` during economy rollout. The smallest result-verification step is a server-issued deterministic segment with one moving coin and one bounded runner trajectory; record server-timed jump inputs, simulate overlap on the server, and count the run only after a validated coin-collection event. Add the UI for that segment only after a one-coin positive test and a near-miss negative test pass.

The Tower Guard validator assertions are included in the isolated `personal_wallet_taps.cjs` PGlite test. The native companion test submits the same valid tap concurrently from two independent PostgreSQL sessions; the second waits on the run lock and replays the first recorded hit, leaving one event and one destroyed shard. `personal_daily_tasks_test.gd` checks the real online task page keeps Tower Guard visible but unavailable and cannot expose a reward claim. These are server/test-UI checks only; no Android rendering was tested.

### Tower Guard server task and payout (local-only test configuration)

Migration `20261229000000_personal_tower_guard_daily_reward.sql` extends the validator with rank-reward receipts and versioned status/start/action/finish RPCs. Both `personal_tower_guard_rules_v1.enabled` and `reward_enabled` default to `false`; no production switch has been enabled. The proposed local payout is one completed wave per UTC day at a 200-coin base, matching the existing Coin Hunter base, multiplied by the highest rank reached in the trusted server wallet before credit. The base and period are proposal settings and remain confined to the isolated test configuration.

The server-task card starts this separate fixed wave. The existing random endless Tower Guard remains the offline mini-game and still uses its old local score/leaderboard path; it never grants the personal-wallet reward. Online play uses the server-issued four-shard schedule in the same Tower Guard renderer and shows each start/control/target coordinate and duration. The client submits only actual tap coordinates and an ordered sequence; the server calculates each hit, impact, remaining lives, expiry and outcome. Client elapsed time is only a display estimate anchored to server elapsed milliseconds and observed request RTT; it is not submitted as evidence. High latency can make a tap miss visually, because the server evaluates coordinates at receipt time.

The finish RPC awards immediately only when the server marks the full wave qualified. It locks the player and run, applies the shared server rank-reward helper, writes the bigint wallet ledger and a private unique `(player, UTC day)` receipt in one transaction. Repeating the finish returns the stored amount and balance; a second same-day wave cannot get a second award. A loss or expiry receives zero. The UI keeps the same UUIDv4 across an uncertain start retry, repeats an uncertain action with the same sequence and coordinates, repeats finish against the same challenge, and ignores delayed responses after account changes. It never falls back to local coins or city tokens.

Verification: `personal_wallet_taps.cjs` PGlite covers both default-off switches, a valid two-hit wave, rank-8 9× payout (200 → 1,800), repeated start/action/finish, a second same-day start, owner isolation, a zero-life loss, expiry, ledger count and private receipts. `personal_wallet_taps_native.cjs` runs the same award replay on two independent PostgreSQL sessions and observes the second finish blocked until the first commits; one receipt and one balance change remain. `tower_guard_server_ui_test.gd` uses a stub RPC to cover start timeout/retry nonce, returned coordinates, action timeout/replay, finish timeout/retry, server-only balance update, account switch and the unchanged random offline game. These are local tests only. Godot was run headless with visual-preview mode; Android rendering and real network latency have not been tested. The migration was not applied to the working Supabase, and no GitHub or APK was changed.

Coin Hunter remains a separate limitation: its current server evidence proves only participation (15 server seconds and three spaced jump events), not that a coin was caught. The next smallest result test is one server-issued moving coin with server-side jump/trajectory overlap, including a positive catch and near-miss before awarding that task.

### Current Tower Guard and Coin Hunter verification slices

The Tower Guard notes immediately above are now implemented beyond the validator-only state. On reconnect, the start RPC returns the current action count, lives, shield cooldown and per-shard flying/destroyed/impacted states; the renderer restores those server-confirmed values. `tower_guard_server_ui_test.gd` checks this resume path, including that the cooldown naturally ticks down over rendered frames. Godot 4.7.2 `--check-only`, the Tower Guard UI smoke, and the daily task UI regression passed. The headless smoke logged the pre-existing missing-background-music warning. PostgreSQL with two sessions passed the Tower Guard finish/replay race; PGlite passed win, loss, timeout, account isolation, replay and one-per-day payout checks.

Migration `20261230000000_coin_hunter_verified_coin.sql` adds a second, default-off Coin Hunter task protocol. Proposed v2 fixture values are a single server-issued coin at 4,000 ms, world position `(674, 356)`, 30 px pickup radius, and the existing game's short-jump values (initial velocity 345 px/s and gravity 1,050 px/s²). The server simulates the player center at the fixed coin time using the run's server-recorded jump event, the game's 155 px/s run speed and the fixed starting position. It marks a catch only when the computed position falls within the pickup radius. The client sends only the ordered `jump` action; it cannot send a score, coin count, position, catch result or timestamp. The daily task status counts only runs that meet the existing server duration/action requirements and have this catch receipt. A database trigger also prevents the old claim RPC from paying while catch-v2 is enabled unless such a run exists; the shared UTC-day claim and rank-scaled wallet receipt stay in use.

The Coin Hunter screen now requests the versioned start/action/finish RPCs, renders the server-issued target marker, and removes it only after a server-confirmed catch. The existing random world and local leaderboard remain as before, and neither client-side score nor the old offline result can unlock the personal-wallet task. Server receipt time governs the pickup, so latency can affect a borderline jump. The server verifies a deterministic trajectory overlap, not that a human played; the fixed timing can be automated. The 200-coin base and fixture are proposals for isolated testing only. Both Coin Hunter rule flags and both Tower Guard flags remain off by default; none of these migrations was applied to the working Supabase.

Repeat the local check from the repository root in PowerShell:

```powershell
$env:NODE_PATH = "$env:TEMP\vozrozhdenie-construction-db-test\node_modules"
node --check supabase/tests/personal_wallet_taps.cjs
node supabase/tests/personal_wallet_taps.cjs
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --script res://main.gd --check-only
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --script res://tools/tower_guard_server_ui_test.gd -- --visual-preview
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --script res://tools/coin_hunter_verified_test.gd -- --visual-preview
& 'C:\Users\Sulim\Documents\Codex\2026-12-01\new-chat\outputs\vozrozhdenie-playable\Godot_v4.7.2-stable_win64.exe' --headless --path godot --script res://tools/personal_daily_tasks_test.gd -- --visual-preview
```

PGlite now verifies a default-off catch switch, a real server-computed one-coin hit, a near miss, replay of the same action, a run without a catch being ineligible, and a single rank-scaled reward with no second balance credit on replay. The Godot client test checks that it submits only sequenced jumps and the server-issued challenge, then displays only server-confirmed catch state. This is a narrow one-coin proof; the rest of the generated Coin Hunter world, hazards and leaderboard score are not simulated by this validator. No Android visual run or production-network test was performed.
