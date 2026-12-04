import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';

/// Everything recorded about one booking, opened from My Bookings.
class BookingSummaryScreen extends StatelessWidget {
  const BookingSummaryScreen({super.key, required this.booking});

  final Booking booking;

  static const _statusLabels = {
    BookingStatus.confirmed: 'Confirmed',
    BookingStatus.processing: 'Processing',
    BookingStatus.completed: 'Completed',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Booking Details')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          SizedBox(
            height: 200,
            child: AppImage(booking.image, radius: AppRadius.card),
          ),
          const SizedBox(height: 18),
          Text(
            booking.title,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          if (booking.subtitle.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              booking.subtitle,
              style: TextStyle(fontSize: 14, color: AppColors.muted),
            ),
          ],
          const SizedBox(height: 18),
          AppCard(
            child: Column(
              children: [
                _Row('Type', booking.kind),
                _Row('Status', _statusLabels[booking.status]!),
                _Row('When', booking.when),
                if (booking.location != null)
                  _Row('Location', booking.location!),
                if (booking.reference != null)
                  _Row('Reference', booking.reference!),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 92,
          child: Text(
            label,
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
