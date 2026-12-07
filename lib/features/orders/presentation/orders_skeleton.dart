import 'package:field_orders/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// Stands in for the order cards while the first page is on its way. It pulses
/// unless the user asked the system for less motion.
class OrdersSkeleton extends StatefulWidget {
  const OrdersSkeleton({super.key});

  @override
  State<OrdersSkeleton> createState() => _OrdersSkeletonState();
}

class _OrdersSkeletonState extends State<OrdersSkeleton>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.loadingOrders,
      child: ExcludeSemantics(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: FadeTransition(
            opacity: Tween<double>(begin: 0.45, end: 1).animate(_pulse),
            child: const Column(
              spacing: 10,
              children: [
                _SkeletonCard(nameWidth: 180),
                _SkeletonCard(nameWidth: 130),
                _SkeletonCard(nameWidth: 210),
                _SkeletonCard(nameWidth: 150),
                _SkeletonCard(nameWidth: 190),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard({required this.nameWidth});

  final double nameWidth;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          spacing: 14,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _Bar(width: nameWidth, height: 16),
                const _Bar(width: 64, height: 16),
              ],
            ),
            const Row(
              spacing: 8,
              children: [
                _Bar(width: 72, height: 24, radius: 12),
                _Bar(width: 44, height: 12),
                Spacer(),
                _Bar(width: 88, height: 24, radius: 12),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.width, required this.height, this.radius = 6});

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: SizedBox(width: width, height: height),
    );
  }
}
