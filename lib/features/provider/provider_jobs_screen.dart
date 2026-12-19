import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/provider/provider_cubit.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../data/provider_models.dart';
import 'job_card.dart';

class ProviderJobsScreen extends StatelessWidget {
  const ProviderJobsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ProviderCubit>().state;
    final declined = p.jobs
        .where((j) => j.status == JobStatus.declined)
        .toList();

    return DefaultTabController(
      length: 3,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Jobs',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            TabBar(
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.faint,
              indicatorColor: AppColors.primary,
              tabs: [
                Tab(text: 'New (${p.requests.length})'),
                Tab(text: 'Active (${p.openJobs.length})'),
                Tab(text: 'History (${p.completed.length + declined.length})'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _JobList(p.requests, 'No new requests right now.'),
                  _JobList(
                    p.openJobs,
                    'No active jobs. Accept a request to '
                    'get started.',
                  ),
                  _JobList([
                    ...p.completed,
                    ...declined,
                  ], 'Finished jobs will appear here.'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JobList extends StatelessWidget {
  const _JobList(this.jobs, this.emptyText);
  final List<JobRequest> jobs;
  final String emptyText;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: context.read<ProviderCubit>().load,
    child: _list(),
  );

  Widget _list() {
    if (jobs.isEmpty) {
      // Still scrollable, so an empty tab can be pulled too.
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(32, 120, 32, 32),
        children: [
          Text(
            emptyText,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
        ],
      );
    }
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      itemCount: jobs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) => FadeSlideIn(
        index: i,
        child: JobCard(job: jobs[i]),
      ),
    );
  }
}
