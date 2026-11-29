import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:namaste_tripathi/bloc/preferences/preferences_cubit.dart';
import 'package:namaste_tripathi/bloc/session/session_bloc.dart';
import 'package:namaste_tripathi/core/theme.dart';
import 'package:namaste_tripathi/features/profile/appearance_screen.dart';
import 'package:namaste_tripathi/main.dart';
import 'package:namaste_tripathi/features/profile/edit_profile_screen.dart';
import 'package:namaste_tripathi/features/profile/profile_photo.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePhotos extends ProfilePhotoPicker {
  _FakePhotos();
  final picked = <ImageSource>[];
  final discarded = <String?>[];

  @override
  Future<String?> pick(ImageSource source) async {
    picked.add(source);
    return '/fake/photo.jpg';
  }

  @override
  Future<void> discard(String? path) async => discarded.add(path);
}

Widget _host(PreferencesCubit prefs, Widget home) => MultiBlocProvider(
  providers: [
    BlocProvider(create: (_) => SessionBloc()),
    BlocProvider.value(value: prefs),
  ],
  child: MaterialApp(theme: buildAppTheme(), home: home),
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppPalette.current = AppPalette.amber;
  });
  tearDown(() => AppPalette.current = AppPalette.amber);

  group('PreferencesCubit', () {
    test('theme, bold text and profile details survive a restart', () async {
      final first = PreferencesCubit();
      await first.load();
      first
        ..setColorTheme('ocean')
        ..setBoldText(true)
        ..setProfile(
          ProfileDetails(
            email: 'me@example.com',
            altPhone: '9876543210',
            gender: 'Female',
            birthDate: DateTime(1999, 4, 12),
          ),
        )
        ..setPhoto('/stored/me.jpg');
      await Future<void>.delayed(Duration.zero);

      final second = PreferencesCubit();
      await second.load();
      expect(second.state.colorTheme, 'ocean');
      expect(second.state.boldText, isTrue);
      expect(second.state.profile.email, 'me@example.com');
      expect(second.state.profile.birthDate, DateTime(1999, 4, 12));
      expect(second.state.profile.gender, 'Female');
      expect(second.state.profile.photoPath, '/stored/me.jpg');
    });

    test('removing the photo keeps the other details', () async {
      final c = PreferencesCubit();
      await c.load();
      c.setProfile(const ProfileDetails(email: 'a@b.co', photoPath: '/p.jpg'));
      c.setPhoto(null);
      expect(c.state.profile.photoPath, isNull);
      expect(c.state.profile.email, 'a@b.co');
    });

    test('reset puts appearance back but leaves everything else', () async {
      final c = PreferencesCubit();
      await c.load();
      c
        ..setColorTheme('rose')
        ..setBoldText(true)
        ..setTextSize(TextSize.large)
        ..addAddress('Home', '12 Park Road');
      c.resetAppearance();
      expect(c.state.colorTheme, 'amber');
      expect(c.state.boldText, isFalse);
      expect(c.state.textSize, TextSize.normal);
      expect(c.state.addresses, hasLength(1));
    });

    test('an unknown saved theme falls back to amber', () {
      expect(AppPalette.byId('nope'), AppPalette.amber);
    });
  });

  group('every palette is legible', () {
    double luminance(Color c) => c.computeLuminance();
    double contrast(Color a, Color b) {
      final l1 = luminance(a), l2 = luminance(b);
      final hi = l1 > l2 ? l1 : l2, lo = l1 > l2 ? l2 : l1;
      return (hi + 0.05) / (lo + 0.05);
    }

    for (final p in AppPalette.all) {
      test('${p.name}: white text on the accent colours', () {
        expect(contrast(Colors.white, p.primary), greaterThanOrEqualTo(4.5));
        expect(
          contrast(Colors.white, p.primaryDark),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          contrast(Colors.white, p.gradientStart),
          greaterThanOrEqualTo(4.5),
        );
      });
      test('${p.name}: body text on its page and card colours', () {
        expect(contrast(p.text, p.scaffold), greaterThanOrEqualTo(7));
        expect(contrast(p.muted, p.scaffold), greaterThanOrEqualTo(4.5));
        expect(contrast(p.muted, Colors.white), greaterThanOrEqualTo(4.5));
      });
    }
  });

  testWidgets('tapping a swatch changes the theme and marks it selected', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final prefs = PreferencesCubit();
    await prefs.load();

    await tester.pumpWidget(_host(prefs, const AppearanceScreen()));
    expect(prefs.state.colorTheme, 'amber');

    await tester.tap(find.text('Ocean'));
    await tester.pump();
    expect(prefs.state.colorTheme, 'ocean');

    await tester.tap(find.text('Bold text'));
    await tester.pump();
    expect(prefs.state.boldText, isTrue);

    await tester.tap(find.text('Reset'));
    await tester.pump();
    expect(prefs.state.colorTheme, 'amber');
    expect(prefs.state.boldText, isFalse);
  });

  testWidgets('the edit profile form validates and saves everything', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final prefs = PreferencesCubit();
    await prefs.load();

    await tester.pumpWidget(
      _host(prefs, EditProfileScreen(photoPicker: _FakePhotos())),
    );

    // Fields: name, email, phone (disabled), alternate phone.
    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'nope');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(prefs.state.profile.email, isEmpty);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'me@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Alternate phone (optional)'),
      '12',
    );
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid phone number'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Alternate phone (optional)'),
      '98765 43210',
    );
    await tester.tap(find.text('Female'));
    await tester.pump();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(prefs.state.profile.email, 'me@example.com');
    expect(prefs.state.profile.altPhone, '98765 43210');
    expect(prefs.state.profile.gender, 'Female');
  });

  testWidgets('a photo can be chosen from the gallery and removed again', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final prefs = PreferencesCubit();
    await prefs.load();
    final photos = _FakePhotos();

    await tester.pumpWidget(
      _host(prefs, EditProfileScreen(photoPicker: photos)),
    );

    await tester.tap(find.text('Change photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from gallery'));
    await tester.pumpAndSettle();
    expect(photos.picked, [ImageSource.gallery]);
    expect(prefs.state.profile.photoPath, '/fake/photo.jpg');

    await tester.tap(find.text('Change photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove photo'));
    await tester.pumpAndSettle();
    expect(prefs.state.profile.photoPath, isNull);
    expect(photos.discarded, contains('/fake/photo.jpg'));
  });

  testWidgets('changing the theme repaints a screen that is already open', (
    tester,
  ) async {
    await tester.pumpWidget(const NamasteTripathiApp());
    await tester.pump();

    Color? buttonColor() {
      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Continue with OTP'),
      );
      return button.style?.backgroundColor?.resolve({}) ??
          Theme.of(tester.element(find.text('Continue with OTP')))
              .filledButtonTheme
              .style
              ?.backgroundColor
              ?.resolve({});
    }

    expect(buttonColor(), AppPalette.amber.primary);

    tester
        .element(find.byType(MaterialApp))
        .read<PreferencesCubit>()
        .setColorTheme('emerald');
    // One frame to apply it, one for the repaint, then let the theme's
    // own 200ms transition finish.
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle();

    expect(AppPalette.current, AppPalette.emerald);
    expect(buttonColor(), AppPalette.emerald.primary);
    expect(
      Theme.of(tester.element(find.text('Continue with OTP')))
          .colorScheme
          .primary,
      AppPalette.emerald.primary,
    );
  });

  testWidgets('a const screen reading AppColors directly repaints too', (
    tester,
  ) async {
    await tester.pumpWidget(const NamasteTripathiApp());
    await tester.pump();

    // Const, so Flutter has no reason to rebuild it on its own.
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(MaterialPageRoute<void>(builder: (_) => const _Probe()));
    await tester.pumpAndSettle();

    Color probe() => tester.widget<ColoredBox>(find.byKey(_Probe.probeKey)).color;
    expect(probe(), AppPalette.amber.primary);

    tester
        .element(find.byKey(_Probe.probeKey))
        .read<PreferencesCubit>()
        .setColorTheme('violet');
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle();

    expect(probe(), AppPalette.violet.primary);
  });
}

class _Probe extends StatelessWidget {
  const _Probe();
  static const probeKey = ValueKey('probe');

  @override
  Widget build(BuildContext context) =>
      ColoredBox(key: probeKey, color: AppColors.primary);
}
