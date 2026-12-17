import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/catalog/catalog_bloc.dart';

/// Pull down to fetch the catalogue again, so listings posted since the app
/// started appear without restarting it.
///
/// The child must scroll, and should use [AlwaysScrollableScrollPhysics] so a
/// short list can still be pulled. Use [CatalogRefresh.empty] for the state
/// with nothing to list, which is when refreshing matters most.
class CatalogRefresh extends StatelessWidget {
  const CatalogRefresh({super.key, required this.child});

  CatalogRefresh.empty({Key? key, required Widget child})
    : this(
        key: key,
        child: LayoutBuilder(
          builder: (_, box) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(height: box.maxHeight, child: child),
          ),
        ),
      );

  final Widget child;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () async {
      final catalog = context.read<CatalogBloc>();
      final done = catalog.stream.firstWhere(
        (s) => s.status != CatalogStatus.loading,
      );
      catalog.add(const CatalogRefreshed());
      await done;
    },
    child: child,
  );
}
