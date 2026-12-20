import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/provider/provider_cubit.dart';
import '../../bloc/session/session_bloc.dart';
import '../../core/flip_card.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'job_card.dart';
import 'provider_shell.dart';

class ProviderDashboardScreen extends StatelessWidget {
  const ProviderDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final name = context.watch<SessionBloc>().state.name;
    final p = context.watch<ProviderCubit>().state;
    final today = DateTime.now();
    final requests = p.requests;
    final upcoming = p.openJobs;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        // New requests arrive while the app is open.
        onRefresh: context.read<ProviderCubit>().load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Text(
              'Namaste, $name',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              p.business.businessName,
              style: TextStyle(fontSize: 14, color: AppColors.muted),
            ),
            const SizedBox(height: 18),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  p.available ? 'You are online' : 'You are offline',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  p.available
                      ? 'Customers can send you new requests.'
                      : 'You will not get new requests.',
                ),
                value: p.available,
                onChanged: context.read<ProviderCubit>().setAvailable,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FadeSlideIn(
                    child: _Stat(
                      label: "Today's earnings",
                      value: rupees(p.earnedOn(today)),
                      icon: Icons.currency_rupee_rounded,
                      backTitle: 'All time',
                      backValue: rupees(p.totalEarned),
                      backNote: '${plural(p.completed.length, 'job')} done',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FadeSlideIn(
                    index: 1,
                    child: _Stat(
                      label: 'New requests',
                      value: '${requests.length}',
                      icon: Icons.notifications_active_outlined,
                      backTitle: 'Upcoming',
                      backValue: '${upcoming.length}',
                      backNote: 'accepted jobs',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FadeSlideIn(
                    index: 2,
                    child: _Stat(
                      label: 'Rating',
                      value: p.ratingLabel,
                      icon: Icons.star_rounded,
                      backTitle: 'Reviews',
                      backValue: '${p.reviews.length}',
                      backNote: 'from customers',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            SectionHeader(
              'New requests',
              actionLabel: requests.isEmpty ? null : 'See all',
              onAction: () => ProviderShellState.of(context).goTo(1),
            ),
            const SizedBox(height: 12),
            if (requests.isEmpty)
              const _Empty('No new requests right now.')
            else
              for (final (i, job) in requests.take(2).indexed) ...[
                FadeSlideIn(
                  index: i,
                  child: JobCard(job: job),
                ),
                const SizedBox(height: 12),
              ],
            const SizedBox(height: 12),
            const SectionHeader('Upcoming jobs'),
            const SizedBox(height: 12),
            if (upcoming.isEmpty)
              const _Empty('Accepted jobs will show up here.')
            else
              for (final (i, job) in upcoming.indexed) ...[
                FadeSlideIn(
                  index: i,
                  child: JobCard(job: job),
                ),
                const SizedBox(height: 12),
              ],
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.icon,
    required this.backTitle,
    required this.backValue,
    required this.backNote,
  });
  final String label;
  final String value;
  final IconData icon;
  final String backTitle;
  final String backValue;
  final String backNote;

  @override
  Widget build(BuildContext context) {
    return FlipCard(
      front: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: AppColors.primary),
            const SizedBox(height: 10),
            Text(
              value,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(fontSize: 11.5, color: AppColors.muted),
            ),
          ],
        ),
      ),
      back: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              backTitle,
              style: const TextStyle(
                fontSize: 11.5,
                color: Colors.white70,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                backValue,
                style: const TextStyle(
                  fontSize: 20,
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              backNote,
              style: const TextStyle(fontSize: 11.5, color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Center(
      child: Text(text, style: TextStyle(color: AppColors.muted)),
    ),
  );
}
