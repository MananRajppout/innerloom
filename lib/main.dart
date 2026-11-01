import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/persistence/local_memory.dart';
import 'features/evening/evening_source.dart';
import 'features/evening/supabase_evening_source.dart';
import 'features/chat/chat_source.dart';
import 'features/chat/supabase_chat_source.dart';
import 'features/day/day_log.dart';
import 'features/day/product_analytics.dart';
import 'features/day/reply_source.dart';
import 'features/day/supabase_day_remote.dart';
import 'features/day/supabase_reply_source.dart';
import 'features/join/account_store.dart';
import 'features/letters/letter_source.dart';
import 'features/letters/supabase_letter_source.dart';
import 'features/vision/supabase_vision_source.dart';
import 'features/vision/vision_source.dart';
import 'features/join/supabase_account_gateway.dart';
import 'theme/app_colors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: AppColors.background,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  const String supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  final bool cloud = supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
  if (cloud) {
    await SupabaseAccountGateway.start(
      url: supabaseUrl,
      anonKey: supabaseAnonKey,
    );
  }
  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        if (cloud)
          accountGatewayProvider.overrideWith(
            (ref) => SupabaseAccountGateway(
              Supabase.instance.client,
              AccountStore(prefs),
            ),
          ),
        if (cloud)
          dayRemoteProvider.overrideWithValue(
            SupabaseDayRemote(Supabase.instance.client),
          ),
        if (cloud)
          analyticsClientProvider.overrideWithValue(Supabase.instance.client),
        if (cloud)
          replySourceProvider.overrideWithValue(
            SupabaseReplySource(Supabase.instance.client),
          ),
        if (cloud)
          chatSourceProvider.overrideWithValue(
            SupabaseChatSource(Supabase.instance.client),
          ),
        if (cloud)
          eveningSourceProvider.overrideWithValue(
            SupabaseEveningSource(Supabase.instance.client),
          ),
        if (cloud)
          visionSourceProvider.overrideWithValue(
            SupabaseVisionSource(Supabase.instance.client),
          ),
        if (cloud)
          letterSourceProvider.overrideWithValue(
            SupabaseLetterSource(Supabase.instance.client),
          ),
      ],
      child: const InnerloomApp(),
    ),
  );
}
