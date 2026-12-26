import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/provider/provider_cubit.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/provider_models.dart';

class ProviderServicesScreen extends StatelessWidget {
  const ProviderServicesScreen({super.key});

  Future<void> _edit(BuildContext context, [OfferedService? existing]) async {
    final cubit = context.read<ProviderCubit>();
    final result = await showModalBottomSheet<(String, double, int)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
      builder: (_) => _ServiceSheet(existing: existing),
    );
    if (result == null) return;
    if (existing == null) {
      cubit.addService(result.$1, result.$2, result.$3);
    } else {
      cubit.updateService(
        existing.copyWith(
          name: result.$1.trim(),
          price: result.$2,
          minutes: result.$3,
        ),
      );
    }
  }

  Future<void> _confirmRemove(
    BuildContext context,
    OfferedService service,
  ) async {
    final cubit = context.read<ProviderCubit>();
    final sure = await confirmAction(
      context,
      title: 'Delete "${service.name}"?',
      body: 'Customers will no longer be able to request it.',
      action: 'Delete',
    );
    if (sure) cubit.removeService(service.id);
  }

  @override
  Widget build(BuildContext context) {
    final services = context.watch<ProviderCubit>().state.services;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            const Text(
              'My services',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Customers can book the services that are switched on.',
              style: TextStyle(fontSize: 13.5, color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            if (services.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: Text(
                    'Add your first service to start getting booked.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted),
                  ),
                ),
              ),
            for (final s in services) ...[
              AppCard(
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.name,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: s.active
                                  ? AppColors.text
                                  : AppColors.faint,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${rupees(s.price)} • ${s.minutes} min',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: s.active,
                      onChanged: (v) => context
                          .read<ProviderCubit>()
                          .updateService(s.copyWith(active: v)),
                    ),
                    PopupMenuButton<String>(
                      onSelected: (v) {
                        if (v == 'edit') _edit(context, s);
                        if (v == 'delete') _confirmRemove(context, s);
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add service'),
      ),
    );
  }
}

/// Owns its controllers so they are disposed with the sheet, after it has
/// finished closing.
class _ServiceSheet extends StatefulWidget {
  const _ServiceSheet({this.existing});
  final OfferedService? existing;

  @override
  State<_ServiceSheet> createState() => _ServiceSheetState();
}

class _ServiceSheetState extends State<_ServiceSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _price = TextEditingController(
    text: widget.existing?.price.round().toString(),
  );
  late final _minutes = TextEditingController(
    text: widget.existing?.minutes.toString(),
  );

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _minutes.dispose();
    super.dispose();
  }

  String? _positive(String? v, String message, {num? max, bool whole = false}) {
    final n = whole
        ? int.tryParse((v ?? '').trim())
        : double.tryParse((v ?? '').trim());
    if (n == null || n <= 0) return message;
    return max != null && n > max ? 'That is too large' : null;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.existing == null ? 'Add service' : 'Edit service',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Service name'),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Enter a name'
                      : v.trim().length > 80
                      ? 'Keep it under 80 characters'
                      : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _price,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Price (₹)',
                        ),
                        validator: (v) =>
                            _positive(v, 'Enter a price', max: 1000000),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _minutes,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Minutes'),
                        validator: (v) => _positive(
                          v,
                          'Enter minutes',
                          max: 1440,
                          whole: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      if (_formKey.currentState!.validate()) {
                        Navigator.pop(context, (
                          _name.text,
                          double.parse(_price.text.trim()),
                          int.parse(_minutes.text.trim()),
                        ));
                      }
                    },
                    child: const Text('Save'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
