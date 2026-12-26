import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/config/config_bloc.dart';
import '../../bloc/provider/provider_cubit.dart';
import '../../bloc/session/session_bloc.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../data/provider_models.dart';
import '../auth/onboarding_screen.dart';
import '../profile/help_centre_screen.dart';
import '../profile/legal_screen.dart';
import '../shell/main_shell.dart';
import '../auth/account_bootstrap.dart';

class ProviderProfileScreen extends StatelessWidget {
  const ProviderProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionBloc>().state;
    final p = context.watch<ProviderCubit>().state;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.gradientStart, AppColors.gradientEnd],
              ),
              boxShadow: kLiftShadow,
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: Colors.white,
                  child: Text(
                    p.business.businessName.isEmpty
                        ? '?'
                        : p.business.businessName.characters.first,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.business.businessName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${session.name} • ${p.business.category}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 16,
                            color: AppColors.star,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${p.ratingLabel} '
                            '(${plural(p.reviews.length, 'review')})',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const _Heading('BUSINESS'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    Icons.storefront_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text(
                    'Business details',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(p.business.area),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.faint,
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => BlocProvider.value(
                        value: context.read<ProviderCubit>(),
                        child: const _BusinessDetailsScreen(),
                      ),
                    ),
                  ),
                ),
                const Divider(indent: 56, height: 1),
                ListTile(
                  leading: Icon(
                    Icons.reviews_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text(
                    'Customer reviews',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.faint,
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => BlocProvider.value(
                        value: context.read<ProviderCubit>(),
                        child: const _ReviewsScreen(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const _Heading('SUPPORT'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    Icons.support_agent_rounded,
                    color: AppColors.primary,
                  ),
                  title: const Text(
                    'Help centre',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.faint,
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const HelpCentreScreen(),
                    ),
                  ),
                ),
                const Divider(indent: 56, height: 1),
                ListTile(
                  leading: Icon(
                    Icons.description_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text(
                    'Terms of service',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.faint,
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => LegalScreen.terms),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () {
              context.read<SessionBloc>().add(
                const SessionRoleSelected(JoinRole.user),
              );
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const MainShell()),
                (_) => false,
              );
            },
            icon: const Icon(Icons.swap_horiz_rounded),
            label: const Text('Switch to user mode'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () {
              final navigator = Navigator.of(context);
              clearAccountData(context);
              context.read<SessionBloc>().add(const SessionSignedOut());
              navigator.pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const OnboardingScreen()),
                (_) => false,
              );
            },
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              foregroundColor: AppColors.danger,
              side: BorderSide(color: AppColors.border),
            ),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
        color: AppColors.muted,
      ),
    ),
  );
}

class _BusinessDetailsScreen extends StatefulWidget {
  const _BusinessDetailsScreen();

  @override
  State<_BusinessDetailsScreen> createState() => _BusinessDetailsScreenState();
}

class _BusinessDetailsScreenState extends State<_BusinessDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final BusinessProfile _b = context.read<ProviderCubit>().state.business;
  late final _name = TextEditingController(text: _b.businessName);
  late String _category = _b.category;
  late final _area = TextEditingController(text: _b.area);
  late final _about = TextEditingController(text: _b.about);

  @override
  void dispose() {
    _name.dispose();
    _area.dispose();
    _about.dispose();
    super.dispose();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Required' : null;

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    context.read<ProviderCubit>().updateBusiness(
      BusinessProfile(
        businessName: _name.text.trim(),
        category: _category,
        about: _about.text.trim(),
        area: _area.text.trim(),
      ),
    );
    Navigator.pop(context);
    showAppSnack(context, 'Business details saved.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Business details')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _name,
              inputFormatters: [LengthLimitingTextInputFormatter(80)],
              decoration: const InputDecoration(labelText: 'Business name'),
              validator: _required,
            ),
            const SizedBox(height: 14),
            // The same names customers filter by, so the listing is found.
            DropdownButtonFormField<String>(
              initialValue: _category.isEmpty ? null : _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [
                for (final c in {
                  ...context
                      .read<ConfigBloc>()
                      .state
                      .filtersFor(FilterGroup.provider)
                      .where((c) => c != 'All Services'),
                  if (_category.isNotEmpty) _category,
                })
                  DropdownMenuItem(value: c, child: Text(c)),
              ],
              onChanged: (v) => setState(() => _category = v ?? ''),
              validator: (v) => v == null || v.isEmpty ? 'Required' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _area,
              inputFormatters: [LengthLimitingTextInputFormatter(80)],
              decoration: const InputDecoration(labelText: 'Service area'),
              validator: _required,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _about,
              inputFormatters: [LengthLimitingTextInputFormatter(500)],
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'About'),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        actionLabel: 'Save changes',
        onAction: _save,
      ),
    );
  }
}

class _ReviewsScreen extends StatelessWidget {
  const _ReviewsScreen();

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ProviderCubit>().state;

    return Scaffold(
      appBar: AppBar(title: const Text('Customer reviews')),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: p.reviews.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, i) {
          final r = p.reviews[i];
          return AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        r.customer,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    for (var s = 0; s < 5; s++)
                      Icon(
                        s < r.rating
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 16,
                        color: AppColors.star,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  r.when,
                  style: TextStyle(fontSize: 12, color: AppColors.faint),
                ),
                const SizedBox(height: 8),
                Text(
                  r.comment,
                  style: TextStyle(fontSize: 13.5, color: AppColors.muted),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
