# Server super-coin exchange

The server draws one shared integer rate every 20 minutes: 30–120 super
coins for one gross city coin. Exchange is one way, starting at 1 gross
city coin, capped at 1,000 gross city coins per player over the preceding five
hours. Allowance returns as posted exchanges age out of that window. Only
server super coins are accepted. Ordinary and local-save coins are untouched.

The super-coin debit is gross units × quoted rate. The 5% fee is deducted
from the purchased city coins and deposited in the member city's construction
budget to two decimal places. For example, 1 gross city coin yields 0.95 for
the player and 0.05 for the budget. Spending rules remain in whole city coins:
the wallet preserves remainders until they add up to a spendable whole coin. The exchange and profile display the remainder.

One panel displays balances, quote, time to the next quote, purchase amount,
debit, credit and fee. Refresh only reads the current rate. Pressing
“Обменять” submits the visible quote directly. Stale prices are rejected
without spending; after a lost reply the retry uses the original request.
Old receipts lack exact posting times; migration retains them for replay, but
only transactions posted under the new rule count toward the rolling window.
The legacy RPC can replay an old receipt and cannot open a new purchase.

A private legacy super-coin retirement record is created only for an owner who
approved resetting their old saved super coins. It retains a cloud snapshot
before the reset; the guard then preserves zero for the old field.
