# Clean start

The game data was archived to a restricted server-only snapshot before the
confirmed reset. Authentication users, identity bindings, sessions, cloud
saves, player economies, player-generated city and chat progress were cleared.
The city catalogue, project definitions, and game settings were retained.
The verified owner role can be reclaimed through a fresh Google sign-in.
Previously issued access tokens cannot pass the protected gameplay guard.
The client uses a new local data directory so old saves cannot be offered
to a new account during normal launch.

First cleanup pass: remove unreachable closed-screen and superseded task
implementations; remove duplicate Services/Events entry points and the empty
support card; show administration only after a verified role check; skip
old local passive-income calculations on each frame in server mode.
The base tapper, construction, exchange and ordinary tasks remain.

The refreshed owner-only pilot may create a fresh zero wallet after login;
the bootstrap does not enroll anyone else or change a wallet on replay.
Godot regression and live server rollback fixtures passed. This is a separate
Windows checkout, not a released Android build.
