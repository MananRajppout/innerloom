import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../join/account_store.dart';
import '../join/join_controller.dart';
import '../../routing/app_router.dart';
import 'product_analytics.dart';

/// Records allowlisted events from routes that already exist.
class ProductSignals extends ConsumerStatefulWidget {
  const ProductSignals({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ProductSignals> createState() => _ProductSignalsState();
}

class _ProductSignalsState extends ConsumerState<ProductSignals> {
  bool _resetSeen = false;

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(joinProvider.select((JoinState join) => join.joined), (
      bool? previous,
      bool next,
    ) {
      if (previous == false && next) {
        ref
            .read(productAnalyticsProvider)
            .record(AnalyticsEvents.completedOnboarding);
      }
    });
    final GoRouter router = ref.watch(routerProvider);
    final RouteMatchList matches = router.routerDelegate.currentConfiguration;
    if (matches.isNotEmpty && matches.uri.path == '/reset') {
      if (!_resetSeen) {
        _resetSeen = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            ref
                .read(productAnalyticsProvider)
                .record(AnalyticsEvents.resetOpened);
          }
        });
      }
    } else {
      _resetSeen = false;
    }
    return widget.child;
  }
}
