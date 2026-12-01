import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_sizes.dart';
import '../core/utils/formatters.dart';

enum BadgeType { order, payment, store }

class StatusBadge extends StatelessWidget {
  final String status;
  final BadgeType type;

  const StatusBadge({
    super.key,
    required this.status,
    this.type = BadgeType.order,
  });

  Color get _color {
    switch (status) {
      case 'DELIVERED':
        return AppColors.info;
      case 'COMPLETED':
        return AppColors.success;
      case 'CANCELLED':
        return AppColors.danger;
      case 'PAID':
      case 'VERIFIED':
        return AppColors.success;
      case 'UNPAID':
        return AppColors.warning;
      case 'ACTIVE':
        return AppColors.success;
      case 'INACTIVE':
        return AppColors.danger;
      default:
        return AppColors.textSecondary;
    }
  }

  String get _label {
    switch (type) {
      case BadgeType.order:
        return Formatters.orderStatus(status);
      case BadgeType.payment:
        return Formatters.paymentStatus(status);
      case BadgeType.store:
        return Formatters.storeStatus(status);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _color;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.sm + 2,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppSizes.radiusRound),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            _label,
            style: TextStyle(
              fontSize: AppSizes.fontXs,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}
