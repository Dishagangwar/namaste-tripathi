import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/bloc/catalog/catalog_bloc.dart';
import 'package:namaste_tripathi/data/repositories.dart';
import 'package:namaste_tripathi/features/shell/catalog_refresh.dart';

class _Counting implements CatalogSource {
  int fetches = 0;

  @override
  Future<CatalogData> fetch() async {
    fetches++;
    return const CatalogData.empty();
  }
}

void main() {
  testWidgets('pulling an empty screen fetches the catalogue again', (
    tester,
  ) async {
    final source = _Counting();
    final catalog = CatalogBloc(repository: source);

    await tester.pumpWidget(
      BlocProvider.value(
        value: catalog,
        child: MaterialApp(
          home: Scaffold(
            body: CatalogRefresh.empty(
              child: const Center(child: Text('Nothing yet')),
            ),
          ),
        ),
      ),
    );

    await tester.fling(find.text('Nothing yet'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(source.fetches, 1);
  });
}
