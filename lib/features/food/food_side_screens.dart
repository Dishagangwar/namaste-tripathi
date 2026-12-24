import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/catalog/catalog_bloc.dart';
import '../../bloc/favourites/favourites_bloc.dart';
import '../../bloc/orders/orders_bloc.dart';
import '../../bloc/session/session_bloc.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../offers/offers_screen.dart';
import '../profile/help_centre_screen.dart';
import '../profile/payment_methods_screen.dart';
import '../profile/saved_addresses_screen.dart';
import '../profile/user_avatar.dart';
import 'food_list_screen.dart';

class FoodOrdersScreen extends StatelessWidget {
  const FoodOrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // The signed-in user's own orders, newest first.
    final orders = context.watch<OrdersBloc>().state.items;

    return Scaffold(
      appBar: AppBar(title: const Text('Your Orders')),
      body: RefreshIndicator(
        onRefresh: () async {
          final bloc = context.read<OrdersBloc>();
          final done = bloc.stream.firstWhere(
            (s) => s.status != OrdersStatus.loading,
          );
          bloc.add(const OrdersRequested());
          await done;
        },
        child: orders.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(top: 120),
                children: [
                  Text(
                    'No orders yet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted),
                  ),
                ],
              )
            : ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                itemCount: orders.length,
                separatorBuilder: (_, _) => const SizedBox(height: 14),
                itemBuilder: (_, i) => _OrderCard(order: orders[i]),
              ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order});

  final FoodOrder order;

  static const _statusLabels = {
    OrderStatus.placed: 'Placed',
    OrderStatus.preparing: 'Preparing',
    OrderStatus.onTheWay: 'On the way',
    OrderStatus.delivered: 'Delivered',
    OrderStatus.cancelled: 'Cancelled',
  };

  @override
  Widget build(BuildContext context) {
    final delivered = order.status == OrderStatus.delivered;
    final items = order.itemCount;

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          SizedBox(
            width: 56,
            height: 56,
            child: AppImage(order.image, radius: 12),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  order.restaurantName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$items ${items == 1 ? 'item' : 'items'} • '
                  '${rupees(order.total)}',
                  style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                ),
              ],
            ),
          ),
          Pill(
            _statusLabels[order.status]!,
            bg: delivered ? AppColors.successBg : AppColors.tintSurface,
            fg: delivered ? AppColors.success : AppColors.primary,
          ),
        ],
      ),
    );
  }
}

class FoodSavedScreen extends StatelessWidget {
  const FoodSavedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final favs = context.watch<FavouritesBloc>().state;
    final saved = context
        .watch<CatalogState>()
        .restaurants
        .where((r) => favs.isRestaurantSaved(r.id))
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Saved')),
      body: saved.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.bookmark_border_rounded,
                    size: 48,
                    color: AppColors.faint,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Nothing saved yet.',
                    style: TextStyle(color: AppColors.muted),
                  ),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: saved.length,
              separatorBuilder: (_, _) => const SizedBox(height: 16),
              itemBuilder: (_, i) => RestaurantCard(restaurant: saved[i]),
            ),
    );
  }
}

class FoodProfileScreen extends StatelessWidget {
  const FoodProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionBloc>().state;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          AppCard(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                UserAvatar(radius: 28, background: AppColors.tintSurface),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        session.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        session.phone.isEmpty
                            ? 'Signed in with Google'
                            : '${session.countryCode} ${session.phone}',
                        style: TextStyle(fontSize: 13, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          for (final row in <(IconData, String, WidgetBuilder)>[
            (
              Icons.location_on_outlined,
              'Saved addresses',
              (_) => const SavedAddressesScreen(),
            ),
            (
              Icons.payment_rounded,
              'Payment methods',
              (_) => const PaymentMethodsScreen(),
            ),
            (
              Icons.local_offer_outlined,
              'Your coupons',
              (_) => const Scaffold(body: OffersScreen()),
            ),
            (
              Icons.support_agent_rounded,
              'Help & support',
              (_) => const HelpCentreScreen(),
            ),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppCard(
                onTap: () =>
                    Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: row.$3)),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Icon(row.$1, size: 21, color: AppColors.primary),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        row.$2,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: AppColors.faint),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
