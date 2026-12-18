/// The Supabase project the app talks to.
///
/// The publishable key is meant to ship inside apps: row-level security in
/// supabase/migrations decides what it can reach. Never put a secret or
/// service_role key here.
abstract final class SupabaseConfig {
  static const url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://pjfhlewmqoceozzqnobl.supabase.co',
  );
  static const publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_yXiab8B43RDA9nd-UJ21FQ_QOUSJGjt',
  );
}
