import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/provider/provider_cubit.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/provider_models.dart';

/// One customer request, with whatever the provider can do to it next.
class JobCard extends StatelessWidget {
  const JobCard({super.key, required this.job});
  final JobRequest job;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ProviderCubit>();

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  job.service,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                rupees(job.amount),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            job.customer.trim().isEmpty ? 'Customer' : job.customer,
            style: TextStyle(fontSize: 13.5, color: AppColors.muted),
          ),
          const SizedBox(height: 10),
          IconLabel(Icons.schedule_rounded, formatWhen(job.scheduledFor)),
          const SizedBox(height: 6),
          IconLabel(Icons.location_on_outlined, job.address),
          if (job.notes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              '"${job.notes}"',
              style: TextStyle(
                fontSize: 13,
                fontStyle: FontStyle.italic,
                color: AppColors.muted,
              ),
            ),
          ],
          const SizedBox(height: 14),
          switch (job.status) {
            JobStatus.requested => Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      final sure = await confirmAction(
                        context,
                        title: 'Decline this request?',
                        body: 'The customer will see it as declined.',
                        action: 'Decline',
                      );
                      if (!sure || !context.mounted) return;
                      cubit.decline(job.id);
                      showAppSnack(context, 'Request declined.');
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                    ),
                    child: const Text('Decline'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      cubit.accept(job.id);
                      showAppSnack(context, 'Job accepted.');
                    },
                    child: const Text('Accept'),
                  ),
                ),
              ],
            ),
            JobStatus.accepted => SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => cubit.start(job.id),
                child: const Text('Start job'),
              ),
            ),
            JobStatus.inProgress => SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  cubit.complete(job.id);
                  showAppSnack(
                    context,
                    '${rupees(job.amount)} added to earnings.',
                  );
                },
                child: const Text('Mark as completed'),
              ),
            ),
            JobStatus.completed => const Pill(
              'Completed',
              icon: Icons.check_circle_rounded,
              bg: AppColors.successBg,
              fg: AppColors.success,
            ),
            JobStatus.declined => const Pill(
              'Declined',
              icon: Icons.cancel_rounded,
              bg: Color(0xFFFDE2E2),
              fg: AppColors.danger,
            ),
          },
        ],
      ),
    );
  }
}
