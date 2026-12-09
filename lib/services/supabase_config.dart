/// Connection settings for the Mind Arena Supabase project.
///
/// The publishable key is meant to ship inside the app: what it can do is
/// limited by the row level security rules in `supabase/schema.sql`. Never
/// put the secret / service_role key in the app.
///
/// Override at build time if needed, e.g.
///   flutter run --dart-define=USE_SUPABASE=false   (offline preview data)
abstract final class SupabaseConfig {
  static const enabled = bool.fromEnvironment(
    'USE_SUPABASE',
    defaultValue: true,
  );

  static const url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://fmekxtiiulwfmawbvrur.supabase.co',
  );

  static const publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_dt6V8ztOuJrLAL_ElRqxQQ_zIyXzDWY',
  );
}
