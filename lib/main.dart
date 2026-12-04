import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'bloc/bookings/bookings_bloc.dart';
import 'bloc/cart/cart_bloc.dart';
import 'bloc/catalog/catalog_bloc.dart';
import 'bloc/config/config_bloc.dart';
import 'bloc/favourites/favourites_bloc.dart';
import 'bloc/orders/orders_bloc.dart';
import 'bloc/preferences/preferences_cubit.dart';
import 'bloc/provider/provider_cubit.dart';
import 'bloc/rides/rides_bloc.dart';
import 'bloc/session/session_bloc.dart';
import 'core/supabase_config.dart';
import 'core/theme.dart';
import 'data/backend.dart';
import 'data/remote/supabase_service.dart';
import 'features/auth/onboarding_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ),
  );
  await SupabaseService.initialize();

  // The app has no offline stand-in: without Supabase it says why and stops.
  if (!SupabaseService.isReady) {
    runApp(const _SetupErrorApp());
    return;
  }

  runApp(const NamasteTripathiApp());
}

/// Shown instead of the app when the build cannot reach Supabase at all.
class _SetupErrorApp extends StatelessWidget {
  const _SetupErrorApp();

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            'Namaste Tripathi could not start.\n\n${SupabaseConfig.diagnosis}',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}

class NamasteTripathiApp extends StatelessWidget {
  const NamasteTripathiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => SessionBloc()),
        BlocProvider(create: (_) => CartBloc()),
        BlocProvider(create: (_) => FavouritesBloc()),
        BlocProvider(create: (_) => BookingsBloc()),
        BlocProvider(create: (_) => OrdersBloc()),
        BlocProvider(create: (_) => RidesBloc()),
        BlocProvider(
          create: (_) => ProviderCubit(source: Backend.provider()),
        ),
        BlocProvider(lazy: false, create: (_) => PreferencesCubit()..load()),
        // lazy: false matters here -- a lazy bloc would not be built until
        // the home screen first read it, so the fetch would start after
        // onboarding rather than during it.
        BlocProvider(
          lazy: false,
          create: (_) => CatalogBloc()..add(const CatalogRequested()),
        ),
        // The taxonomy is read by the very first screens and is not
        // user-specific, so it loads alongside the catalogue rather than
        // waiting for sign-in.
        BlocProvider(
          lazy: false,
          create: (_) => ConfigBloc()..add(const ConfigRequested()),
        ),
      ],
      child: const _ThemedApp(),
    );
  }
}

/// The [MaterialApp], themed from what the user chose under Profile >
/// Appearance: colour theme, text size and bold text.
class _ThemedApp extends StatelessWidget {
  const _ThemedApp();

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<PreferencesCubit>().state;

    // The palette is global (see AppPalette), so it is set before the theme
    // is built from it.
    final palette = AppPalette.byId(prefs.colorTheme);
    final changed = !identical(AppPalette.current, palette);
    AppPalette.current = palette;

    return _RepaintOnChange(
      repaint: changed,
      child: MaterialApp(
        title: 'Namaste Tripathi',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        builder: (context, child) {
          final scale = prefs.textSize.scale;
          return MediaQuery.withClampedTextScaling(
            minScaleFactor: scale,
            maxScaleFactor: scale,
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(boldText: prefs.boldText),
              child: child!,
            ),
          );
        },
        home: const OnboardingScreen(),
      ),
    );
  }
}

/// Many widgets read [AppColors] directly in `build` rather than through
/// the theme, and Flutter would not rebuild them when only a global changes.
/// When the palette changes this marks everything below as dirty, so every
/// screen -- including ones already open -- repaints in the new colours
/// without losing its place or state.
class _RepaintOnChange extends StatefulWidget {
  const _RepaintOnChange({required this.repaint, required this.child});
  final bool repaint;
  final Widget child;

  @override
  State<_RepaintOnChange> createState() => _RepaintOnChangeState();
}

class _RepaintOnChangeState extends State<_RepaintOnChange> {
  @override
  void didUpdateWidget(covariant _RepaintOnChange old) {
    super.didUpdateWidget(old);
    if (widget.repaint) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        void mark(Element e) {
          e.markNeedsBuild();
          e.visitChildren(mark);
        }

        (context as Element).visitChildren(mark);
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
