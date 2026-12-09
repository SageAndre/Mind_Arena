import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'services/app_state.dart';
import 'services/backend.dart';
import 'services/mock_backend.dart';
import 'services/supabase_backend.dart';
import 'services/supabase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final state = AppState(backend: await _createBackend(), prefs: prefs);
  runApp(MindArenaApp(state: state));
  // Send anything played offline and pick up the server's XP.
  unawaited(state.syncWithServer());
}

/// Online rankings through Supabase, or on-device preview data when it is
/// switched off (`--dart-define=USE_SUPABASE=false`) or fails to start. The
/// app labels preview data as simulated, so it is never shown as real.
Future<ArenaBackend> _createBackend() async {
  if (!SupabaseConfig.enabled) return MockBackend();
  try {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.publishableKey,
    );
    return SupabaseBackend(Supabase.instance.client);
  } catch (e) {
    debugPrint('Supabase failed to start, using preview data: $e');
    return MockBackend();
  }
}
