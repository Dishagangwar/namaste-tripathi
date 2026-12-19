import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/catalog/catalog_bloc.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/backend.dart';
import '../../data/provider_models.dart';
import '../../data/service_requests.dart';

/// The requests this customer has sent, and where each one stands.
class MyRequestsScreen extends StatefulWidget {
  const MyRequestsScreen({super.key});

  @override
  State<MyRequestsScreen> createState() => _MyRequestsScreenState();
}

class _MyRequestsScreenState extends State<MyRequestsScreen> {
  late Future<List<ServiceRequest>?> _requests = Backend.serviceRequests()
      .mine();

  static String _status(JobStatus s) => switch (s) {
    JobStatus.requested => 'Waiting for the provider',
    JobStatus.accepted => 'Accepted',
    JobStatus.inProgress => 'On the job',
    JobStatus.completed => 'Completed',
    JobStatus.declined => 'Declined',
  };

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogBloc>().state;
    return Scaffold(
      appBar: AppBar(title: const Text('My service requests')),
      body: FutureBuilder(
        future: _requests,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snapshot.data;
          if (items == null) {
            return Center(
              child: TextButton(
                onPressed: () => setState(
                  () => _requests = Backend.serviceRequests().mine(),
                ),
                child: const Text('Could not load. Try again'),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              final fresh = Backend.serviceRequests().mine();
              setState(() => _requests = fresh);
              await fresh;
            },
            child: items.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(top: 120),
                    children: [
                      Text(
                        'No requests yet.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.muted),
                      ),
                    ],
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) {
                      final r = items[i];
                      final provider = catalog.providerById(r.providerId)?.name;
                      return AppCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              r.service,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${provider ?? 'A provider'} • ${rupees(r.amount.round())}',
                              style: TextStyle(color: AppColors.muted),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              MaterialLocalizations.of(context)
                                  .formatFullDate(r.scheduledFor),
                              style: TextStyle(color: AppColors.muted),
                            ),
                            const SizedBox(height: 8),
                            Pill(_status(r.status)),
                          ],
                        ),
                      );
                    },
                  ),
          );
        },
      ),
    );
  }
}
