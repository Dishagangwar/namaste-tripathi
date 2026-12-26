import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/config/config_bloc.dart';
import '../../bloc/rides/rides_bloc.dart';
import '../../bloc/route/route_cubit.dart';
import '../../bloc/session/session_bloc.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/backend.dart';
import '../../data/locate.dart';
import '../../data/models.dart';
import '../shell/services_tab.dart';

class BikeTaxiScreen extends StatefulWidget {
  const BikeTaxiScreen({super.key, required this.onBack});
  final VoidCallback onBack;

  @override
  State<BikeTaxiScreen> createState() => _BikeTaxiScreenState();
}

class _BikeTaxiScreenState extends State<BikeTaxiScreen> {
  final _destination = TextEditingController();
  int _selectedRide = 0;
  late final _route = RouteCubit(source: Backend.routes());

  @override
  void dispose() {
    _destination.dispose();
    _route.close();
    super.dispose();
  }

  /// Asked for only when the destination is finished: each one is billed.
  void _estimate() {
    if (!_hasDestination) return;
    FocusScope.of(context).unfocus();
    _route.request(
      _destination.text.trim(),
      () => locateForSearch(context.read<SessionBloc>().state),
    );
  }

  /// Until an address is chosen, rides start from where the phone is.
  static String _pickup(SessionState session) =>
      session.addressChosen ? session.address : 'Your current location';

  bool get _hasDestination => _destination.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: _route,
    child: Builder(builder: _body),
  );

  Widget _body(BuildContext context) {
    final session = context.watch<SessionBloc>().state;
    final config = context.watch<ConfigBloc>().state;
    final rides = context.watch<RidesBloc>().state;

    // Served from the database, so fares and ETAs can change without a
    // release. The index is clamped in case the list shrinks underneath us.
    final options = config.rideOptions;
    if (options.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    final selected = _selectedRide.clamp(0, options.length - 1);
    final route = context.watch<RouteCubit>().state;
    final trip = route.estimate;
    final recent = <String>{for (final ride in rides.items) ride.toAddress}
        .take(3);

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          ModuleHeader(title: 'Bike taxi', onBack: widget.onBack),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 11,
                  height: 11,
                  decoration: const BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    _pickup(session),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.tintSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.person_outline_rounded,
                    size: 18,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
              children: [
                const Text(
                  'Bike taxi',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _destination,
                  inputFormatters: [LengthLimitingTextInputFormatter(120)],
                  textInputAction: TextInputAction.search,
                  onChanged: (_) {
                    _route.reset();
                    setState(() {});
                  },
                  onSubmitted: (_) => _estimate(),
                  decoration: InputDecoration(
                    hintText: 'Enter Destination...',
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: AppColors.faint,
                    ),
                    suffixIcon: _hasDestination
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 19),
                            onPressed: () {
                              _destination.clear();
                              _route.reset();
                              setState(() {});
                            },
                          )
                        : null,
                    fillColor: AppColors.tintSoft,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      borderSide: BorderSide(color: AppColors.border),
                    ),
                  ),
                ),
                if (!_hasDestination) ...[
                  const SizedBox(height: 10),
                  for (final address in recent)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const SoftIconBox(
                        Icons.history_rounded,
                        size: 40,
                        iconSize: 18,
                      ),
                      title: Text(
                        address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      onTap: () {
                        _destination.text = address;
                        setState(() {});
                        _estimate();
                      },
                    ),
                ],
                if (_hasDestination && trip == null)
                  _RouteNotice(status: route.status, onRequest: _estimate),
                if (_hasDestination && trip != null) ...[
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      const Text(
                        'Choose a ride',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${trip.distanceKm} km • about ${trip.minutes} min',
                        style: TextStyle(fontSize: 13, color: AppColors.muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < options.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _RideTile(
                        ride: options[i],
                        fare: options[i].fareFor(trip.distanceKm),
                        selected: selected == i,
                        onTap: () => setState(() => _selectedRide = i),
                      ),
                    ),
                  Text(
                    'Route from Google Maps. Two-wheeler directions are in '
                    'beta.',
                    style: TextStyle(fontSize: 11.5, color: AppColors.muted),
                  ),
                ],
                if (!_hasDestination) ...[
                  const SizedBox(height: 26),
                  const Text(
                    'Other Services',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      for (final ride in options.where(
                        (r) => r.title != 'Bike taxi',
                      ))
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: AppCard(
                              padding: const EdgeInsets.all(12),
                              onTap: () => showAppSnack(
                                context,
                                'Enter a destination first.',
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: ride.color.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      ride.icon,
                                      size: 20,
                                      color: ride.color,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    ride.title,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    ride.subtitle,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.muted,
                                      height: 1.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (rides.items.isNotEmpty) ...[
                    const SizedBox(height: 26),
                    const Text(
                      'Your rides',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final ride in rides.items.take(5))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _RideHistoryTile(ride: ride),
                      ),
                  ],
                ],
              ],
            ),
          ),
          if (_hasDestination && trip != null)
            BottomActionBar(
              caption: options[selected].title,
              value: rupees(options[selected].fareFor(trip.distanceKm)),
              actionLabel: 'Confirm ride',
              onAction: () =>
                  _confirm(context, options[selected], trip.distanceKm),
            ),
        ],
      ),
    );
  }

  /// Books the ride, then opens the search sheet on it. The sheet follows
  /// the ride in [RidesBloc], so the reference number fills in when the
  /// write lands.
  void _confirm(BuildContext context, RideOption option, double distanceKm) {
    final now = DateTime.now();
    final ride = Ride(
      id: 'local-${now.microsecondsSinceEpoch}',
      optionId: option.id,
      rideType: option.title,
      fromAddress: _pickup(context.read<SessionBloc>().state),
      toAddress: _destination.text.trim(),
      distanceKm: distanceKm,
      fare: option.fareFor(distanceKm),
      eta: option.eta,
    );

    context.read<RidesBloc>().add(RideBooked(ride));

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
      builder: (_) => _SearchingSheet(option: option, localId: ride.id),
    );
  }
}

/// Stands where the ride choices will be until there is a distance to price.
class _RouteNotice extends StatelessWidget {
  const _RouteNotice({required this.status, required this.onRequest});

  final RouteStatus status;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    if (status == RouteStatus.loading) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final message = switch (status) {
      RouteStatus.needsLocation => 'Choose a pickup address or allow location.',
      RouteStatus.notFound => 'No route found. Try a fuller address.',
      RouteStatus.tooFar =>
        'That is over ${RouteCubit.maxKm} km, too far for a ride.',
      RouteStatus.failed => 'Could not get a fare right now.',
      _ => null,
    };
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        children: [
          if (message != null) ...[
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 10),
          ],
          FilledButton(onPressed: onRequest, child: const Text('See fare')),
        ],
      ),
    );
  }
}

/// The "looking for a driver" sheet.
///
/// It reads the ride back out of the bloc rather than holding a copy, so the
/// reference the server assigns appears without the sheet being reopened.
class _SearchingSheet extends StatelessWidget {
  const _SearchingSheet({required this.option, required this.localId});

  final RideOption option;
  final String localId;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RidesBloc, RidesState>(
      builder: (context, state) {
        final ride = state.items.where((r) => r.id == localId).toList();
        final booked = ride.isEmpty ? null : ride.first;
        final failed = state.status == RidesStatus.failed;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: option.color.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(option.icon, size: 30, color: option.color),
                ),
                const SizedBox(height: 18),
                Text(
                  failed
                      ? 'Could not book that ride'
                      : booked?.reference == null
                      ? 'Sending your request…'
                      : 'Ride request saved',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                if (booked != null)
                  Text(
                    '${booked.distanceKm} km • ${rupees(booked.fare)} to '
                    '${booked.toAddress}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppColors.muted,
                      height: 1.5,
                    ),
                  ),
                if (booked?.reference != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.tintSoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'RIDE ${booked!.reference}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.4,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                if (!failed && booked?.reference == null)
                  LinearProgressIndicator(
                    backgroundColor: AppColors.border,
                    color: AppColors.primary,
                  )
                else if (!failed)
                  Text(
                    'Drivers are not connected yet, so nobody will be sent.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                const SizedBox(height: 22),
                OutlinedButton(
                  onPressed: () {
                    if (booked != null) {
                      context.read<RidesBloc>().add(RideCancelled(booked.id));
                    }
                    Navigator.pop(context);
                  },
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    foregroundColor: AppColors.danger,
                    side: BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(failed ? 'Close' : 'Cancel request'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RideHistoryTile extends StatelessWidget {
  const _RideHistoryTile({required this.ride});

  final Ride ride;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          SoftIconBox(Icons.near_me_outlined, size: 40, iconSize: 18),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  ride.toAddress,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${ride.rideType} • ${_statusLabel(ride.status)}',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
          Text(
            rupees(ride.fare),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  static String _statusLabel(RideStatus status) => switch (status) {
    RideStatus.searching => 'Requested',
    RideStatus.assigned => 'Driver on the way',
    RideStatus.completed => 'Completed',
    RideStatus.cancelled => 'Cancelled',
  };
}

class _RideTile extends StatelessWidget {
  const _RideTile({
    required this.ride,
    required this.fare,
    required this.selected,
    required this.onTap,
  });

  final RideOption ride;
  final int fare;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.6 : 1,
          ),
          boxShadow: selected ? kSoftShadow : null,
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: ride.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(ride.icon, size: 24, color: ride.color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    ride.title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    ride.subtitle,
                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            Text(
              rupees(fare),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
