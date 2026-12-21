import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/bloc/bookings/bookings_bloc.dart';
import 'package:namaste_tripathi/core/theme.dart';
import 'package:namaste_tripathi/features/realestate/schedule_visit_screen.dart';

import 'support/mock_data.dart';

void main() {
  testWidgets('the calendar starts this month and refuses past days', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      BlocProvider(
        create: (_) => BookingsBloc(),
        child: MaterialApp(
          theme: buildAppTheme(),
          home: ScheduleVisitScreen(
            property: kProperties.first,
            clock: () => DateTime(2030, 3, 15, 15),
          ),
        ),
      ),
    );

    expect(find.text('March 2030'), findsOneWidget);
    FilledButton confirm() =>
        tester.widget(find.widgetWithText(FilledButton, 'Confirm Visit'));

    // Yesterday cannot be picked, and 2 PM today is already over.
    await tester.tap(find.text('14'));
    await tester.tap(find.text('05:00 PM'));
    await tester.pump();
    expect(confirm().onPressed, isNull);

    await tester.tap(find.text('15'));
    await tester.tap(find.text('02:00 PM'));
    await tester.pump();
    expect(confirm().onPressed, isNotNull);
  });
}
