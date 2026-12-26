import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/session/session_bloc.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/backend.dart';
import '../../data/models.dart';

/// Asks a listed provider to do one of their services at a time and place.
/// The price is the provider's own listed price, set again by the database.
class RequestServiceScreen extends StatefulWidget {
  const RequestServiceScreen({super.key, required this.pro});

  final ServicePro pro;

  @override
  State<RequestServiceScreen> createState() => _RequestServiceScreenState();
}

class _RequestServiceScreenState extends State<RequestServiceScreen> {
  late final _services = widget.pro.services.where((s) => s.active).toList();
  late final _address = TextEditingController(
    text: () {
      final session = context.read<SessionBloc>().state;
      return session.addressChosen ? session.address : '';
    }(),
  );
  final _notes = TextEditingController();
  int _chosen = 0;
  DateTime? _day;
  TimeOfDay? _time;
  bool _sending = false;

  @override
  void dispose() {
    _address.dispose();
    _notes.dispose();
    super.dispose();
  }

  DateTime? get _when => _day == null || _time == null
      ? null
      : DateTime(
          _day!.year,
          _day!.month,
          _day!.day,
          _time!.hour,
          _time!.minute,
        );

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _day ?? now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
    );
    if (picked != null && mounted) setState(() => _day = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? TimeOfDay.now(),
    );
    if (picked != null && mounted) setState(() => _time = picked);
  }

  Future<void> _send() async {
    final when = _when;
    if (when == null) {
      showAppSnack(context, 'Pick a day and a time.');
      return;
    }
    if (when.isBefore(DateTime.now())) {
      showAppSnack(context, 'Pick a time that has not passed.');
      return;
    }
    if (_address.text.trim().length < 3) {
      showAppSnack(context, 'Where should they come?');
      return;
    }
    setState(() => _sending = true);
    final error = await Backend.serviceRequests().create(
      providerId: widget.pro.ownerId,
      service: _services[_chosen].name,
      when: when,
      address: _address.text.trim(),
      notes: _notes.text.trim(),
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (error != null) {
      showAppSnack(context, error);
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Request ${widget.pro.name}')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        const Text(
          'Service',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        RadioGroup<int>(
          groupValue: _chosen,
          onChanged: (v) => setState(() => _chosen = v ?? 0),
          child: Column(
            children: [
              for (final (i, s) in _services.indexed)
                RadioListTile<int>(
                  value: i,
                  contentPadding: EdgeInsets.zero,
                  title: Text(s.name),
                  subtitle: Text('About ${s.minutes} min'),
                  secondary: Text(
                    rupees(s.price.round()),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickDay,
                icon: const Icon(Icons.event_rounded),
                label: Text(
                  _day == null
                      ? 'Pick a day'
                      : MaterialLocalizations.of(context)
                            .formatMediumDate(_day!),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickTime,
                icon: const Icon(Icons.schedule_rounded),
                label: Text(
                  _time == null ? 'Pick a time' : _time!.format(context),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _address,
          inputFormatters: [LengthLimitingTextInputFormatter(200)],
          decoration: const InputDecoration(labelText: 'Address'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _notes,
          maxLines: 3,
          maxLength: 500,
          decoration: const InputDecoration(labelText: 'Notes (optional)'),
        ),
        const SizedBox(height: 6),
        Text(
          'You pay the provider directly. The price shown is theirs.',
          style: TextStyle(fontSize: 12, color: AppColors.muted),
        ),
      ],
    ),
    bottomNavigationBar: BottomActionBar(
      actionLabel: _sending ? 'Sending…' : 'Send request',
      onAction: () {
        if (!_sending) _send();
      },
    ),
  );
}
