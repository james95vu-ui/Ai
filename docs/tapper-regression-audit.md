# Tapper regression audit

The server confirmed that tap receipts, personal coins, and super coins
reconciled. The current Windows-client problem was a background energy
refresh temporarily marking usable state unavailable. The client now keeps
the last confirmed state while waiting, prioritizes energy at login, and
discards energy replies older than accepted taps or other energy operations.

Godot regression coverage: mouse and native touch, simulated mouse suppression,
fast-tap queue, retries with the original nonce, outstanding energy refresh,
energy/refill/boost, cloud-save dialog, exchange, ordinary managers, passive
income, and tap achievements. No player wallet writes, rule changes, or
Android APK build are part of this audit. Installed Android apps do not
receive a local Windows-client patch.
