# Hangs Trading Journal

A responsive Flutter trading journal for mobile, desktop, and web. It stores
trades in Supabase, calculates position size and risk, projects compounding,
and shows account performance.

## Run

Create `env.json`:

```json
{
  "SUPABASE_URL": "https://YOUR_PROJECT.supabase.co",
  "SUPABASE_PUBLISHABLE_KEY": "YOUR_PUBLISHABLE_KEY"
}
```

Run with:

```bash
flutter run --dart-define-from-file=env.json
```

For web:

```bash
flutter run -d chrome --dart-define-from-file=env.json
flutter build web --dart-define-from-file=env.json
```

## Supabase setup

The application expects the `accounts`, `trades`, and `cash_flows` tables, RLS
policies, and grants from the supplied schema. The `trades` table must also be
added to the Supabase Realtime publication:

```sql
do $$
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'trades'
  ) then
    alter publication supabase_realtime add table public.trades;
  end;
end $$;
```

The app uses the `user_id` default from `auth.uid()` for inserts. The supplied
RLS policies protect accounts and trades, and the `account_id` check prevents a
user from assigning a trade to another user's account.

## Google sign-in

1. In the Supabase dashboard, enable **Authentication > Providers > Google**.
2. Add the Google OAuth Client ID and secret.
3. In Google Cloud Console, add this authorized redirect URI:
   `https://YOUR_PROJECT.supabase.co/auth/v1/callback`
4. In Supabase **Authentication > URL Configuration**, set:
   - Site URL to the production web origin, such as
     `https://your-domain.example`
   - Redirect URLs to the production origin and
     `tradejournal://login-callback/`
5. For a local web test, add its exact origin, such as
   `http://localhost:12345`, to the Redirect URLs.

The app sends the current web origin as the OAuth redirect and uses
`tradejournal://login-callback/` for Android. Android already declares that
custom scheme in `AndroidManifest.xml`.
