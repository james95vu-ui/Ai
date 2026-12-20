# Google sign-in in Godot on Windows

Run the Windows Godot project in normal mode. The `--visual-preview` argument
deliberately disables all server calls and uses fixture data. Do not copy
Android session or save files, or use a server key in the client.

The Windows client keeps the existing Supabase Google authorization-code +
PKCE exchange. It opens the system browser and listens temporarily on
`127.0.0.1:38765` for exactly one return. The listener stops on return or
timeout. Android still uses the application's original deep link.

## Supabase setup

In **Authentication → URL Configuration → Redirect URLs**, add exactly:

```text
http://127.0.0.1:38765/vozrozhdenie/auth/callback
```

Keep the Site URL, Android redirect and Google OAuth provider settings intact.
This is the application's return from Supabase, not a Google Console redirect.
See [Supabase redirect URLs](https://supabase.com/docs/guides/auth/redirect-urls)
and [RFC 8252](https://www.rfc-editor.org/rfc/rfc8252.html#section-7.3).

To verify, launch Windows Godot without `--visual-preview`, select **Войти
через Google**, and complete sign-in in the opened browser. Start with a
dedicated QA account or an isolated desktop data directory; don't choose a
device or cloud save for a real player automatically.

## Local checks

```text
godot --headless --path godot --script res://tools/windows_oauth_callback_test.gd
```

The test makes a local HTTP request with a fictional code; it does not sign in,
contact Google, or modify any Supabase account. Use `-- --parse-only` if local
listener sockets are unavailable.
