import 'dart:async';

import 'package:namaste_tripathi/data/backend.dart';

import 'support/demo_sources.dart';

/// Every test file starts on the fake sources; none of them touch Supabase.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  Backend.sources = DemoSources();
  await testMain();
}
