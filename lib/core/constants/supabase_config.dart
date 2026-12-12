/// Supabase configuration for College Sewa
/// 
/// These credentials are safe to expose in the client app.
/// The anon key is public and has Row Level Security (RLS) restrictions.
class SupabaseConfig {
  SupabaseConfig._();

  /// Supabase project URL
  static const String supabaseUrl = 'https://blnurelnbonubpcrnoiv.supabase.co';

  /// Supabase anon/public key (safe for client-side use)
  /// 
  /// TODO: Replace this with your actual anon key from:
  /// Supabase Dashboard → Settings → API → Project API keys → anon public
  static const String supabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJsbnVyZWxuYm9udWJwY3Jub2l2Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODgyNzY3OTksImV4cCI6MjEwMzg1Mjc5OX0.4n7GKfNlE2XXk-_zgqLQeAL9hDsmIPnI3XurEPMZsb0';

  // AI backend endpoint — set to deployed URL when backend is live.
  // When null, the app falls back to the local mock AI service (demo mode).
  static const String? aiBackendUrl = null;

  // Direct Supabase Edge Function path (used when aiBackendUrl is null
  // but a function URL is configured elsewhere).
  static const String aiFunctionName = 'sewa-ai';
}
