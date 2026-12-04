import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/catalog/catalog_bloc.dart';
import '../../bloc/config/config_bloc.dart';
import '../../core/theme.dart';

/// Holds back [child] until the catalogue and config have arrived from the
/// server, so no screen has to cope with a half-loaded app.
class LoadGate extends StatelessWidget {
  const LoadGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogBloc>().state;
    final config = context.watch<ConfigBloc>().state;

    if (catalog.isLive && config.fromRemote) return child;

    final failed =
        catalog.status == CatalogStatus.failed ||
        config.status == ConfigStatus.failed;
    if (!failed) return const Center(child: CircularProgressIndicator());

    return LoadError(
      onRetry: () {
        context.read<CatalogBloc>().add(const CatalogRefreshed());
        context.read<ConfigBloc>().add(const ConfigRequested());
      },
    );
  }
}

/// "Could not load", with a way to try again.
class LoadError extends StatelessWidget {
  const LoadError({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 44, color: AppColors.faint),
            const SizedBox(height: 14),
            const Text(
              'Could not reach the server.\nCheck your connection and try again.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            TextButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}
