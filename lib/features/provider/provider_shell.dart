import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/provider/provider_cubit.dart';
import '../../core/widgets.dart';
import '../shell/load_gate.dart';
import '../shell/main_shell.dart';
import 'provider_dashboard_screen.dart';
import 'provider_earnings_screen.dart';
import 'provider_jobs_screen.dart';
import 'provider_profile_screen.dart';
import 'provider_services_screen.dart';

const kProviderNav = <NavSpec>[
  NavSpec(
    'Dashboard',
    Icons.space_dashboard_outlined,
    Icons.space_dashboard_rounded,
  ),
  NavSpec('Jobs', Icons.assignment_outlined, Icons.assignment_rounded),
  NavSpec(
    'Earnings',
    Icons.account_balance_wallet_outlined,
    Icons.account_balance_wallet_rounded,
  ),
  NavSpec('Services', Icons.handyman_outlined, Icons.handyman_rounded),
  NavSpec('Profile', Icons.person_outline_rounded, Icons.person_rounded),
];

/// The service provider's app: what they see after choosing "I am a Service
/// Provider". It shares nothing with the customer's [MainShell] but the
/// look and the bottom bar widget.
class ProviderShell extends StatefulWidget {
  const ProviderShell({super.key});

  @override
  State<ProviderShell> createState() => ProviderShellState();
}

class ProviderShellState extends State<ProviderShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // Pull the signed-in provider's own workspace; a no-op without Supabase.
    context.read<ProviderCubit>().load();
  }

  static ProviderShellState of(BuildContext context) =>
      context.findAncestorStateOfType<ProviderShellState>()!;

  void goTo(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    return BlocListener<ProviderCubit, ProviderState>(
      listenWhen: (a, b) => b.notice != null && a.notice != b.notice,
      listener: (context, state) {
        showAppSnack(context, state.notice!);
        context.read<ProviderCubit>().clearNotice();
      },
      child: _scaffold(context),
    );
  }

  Widget _scaffold(BuildContext context) {
    return Scaffold(
      body: context.select((ProviderCubit c) => c.state.loadFailed)
          ? LoadError(onRetry: context.read<ProviderCubit>().load)
          : IndexedStack(
              index: _index,
              children: const [
                ProviderDashboardScreen(),
                ProviderJobsScreen(),
                ProviderEarningsScreen(),
                ProviderServicesScreen(),
                ProviderProfileScreen(),
              ],
            ),
      bottomNavigationBar: AppBottomNav(
        index: _index,
        onTap: goTo,
        items: kProviderNav,
      ),
    );
  }
}
