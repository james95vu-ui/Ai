# Server super-coin exchange
The previous personal-coin exchange is disabled for new transactions. Its
receipts remain available for idempotent retries.

Each unique tap confirmed through the server personal wallet earns one server
super coin. Exchange is one way into the player's city construction balance:
100 super coins for 10 city coins, in multiples of this amount, with a limit of
1,000 city coins per UTC day. Local-save coins are neither imported nor spendable
here. The server verifies the amounts and commits both sides with one receipt.

A separate private retirement record is created only for an owner who approved
resetting their old saved super coins. It retains a cloud snapshot before the
reset; the guard then preserves zero for that field even on old clients. The
new Windows client can preserve its device backup before clearing the old
value and shows the separate live server balance.
