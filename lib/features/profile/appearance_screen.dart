import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/preferences/preferences_cubit.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Colour theme, text size and bold text, with a live preview.
class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PreferencesCubit>();
    final prefs = context.watch<PreferencesCubit>().state;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Appearance'),
        actions: [
          TextButton(
            onPressed: () {
              cubit.resetAppearance();
              showAppSnack(context, 'Appearance reset.');
            },
            child: const Text('Reset'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Preview(),
          const SizedBox(height: 22),
          _Heading('COLOUR THEME'),
          AppCard(
            child: Wrap(
              spacing: 14,
              runSpacing: 16,
              children: [
                for (final p in AppPalette.all)
                  _Swatch(
                    palette: p,
                    selected: prefs.colorTheme == p.id,
                    onTap: () => cubit.setColorTheme(p.id),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          _Heading('TEXT SIZE'),
          AppCard(
            padding: EdgeInsets.zero,
            child: RadioGroup<TextSize>(
              groupValue: prefs.textSize,
              onChanged: (v) => v == null ? null : cubit.setTextSize(v),
              child: Column(
                children: [
                  for (final size in TextSize.values)
                    RadioListTile<TextSize>(
                      value: size,
                      title: Text(size.label),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          _Heading('ACCESSIBILITY'),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: SwitchListTile(
              title: const Text('Bold text'),
              subtitle: const Text('Makes all text heavier and easier to read'),
              value: prefs.boldText,
              onChanged: cubit.setBoldText,
            ),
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
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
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

/// A sample of what the chosen colours and text size look like.
class _Preview extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SoftIconBox(
                Icons.restaurant_rounded,
                size: 44,
                iconSize: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Spice Garden',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'North Indian • 25 min',
                      style: TextStyle(fontSize: 13, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              const Pill('Preview'),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton(onPressed: () {}, child: const Text('Order now')),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.palette,
    required this.selected,
    required this.onTap,
  });
  final AppPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${palette.name} theme',
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 64,
          child: Column(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [palette.gradientStart, palette.gradientEnd],
                  ),
                  border: Border.all(
                    color: selected ? palette.primary : Colors.transparent,
                    width: 3,
                  ),
                  boxShadow: selected ? kSoftShadow : null,
                ),
                child: selected
                    ? const Icon(Icons.check_rounded, color: Colors.white)
                    : null,
              ),
              const SizedBox(height: 6),
              Text(
                palette.name,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: AppColors.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
