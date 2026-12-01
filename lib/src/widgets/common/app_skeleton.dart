import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

/// Highly customizable and reusable skeleton (shimmer) loading widgets.
class AppSkeleton extends StatelessWidget {
  const AppSkeleton({
    this.width,
    this.height,
    this.borderRadius = 8,
    this.shape = BoxShape.rectangle,
    super.key,
  });

  final double? width;
  final double? height;
  final double borderRadius;
  final BoxShape shape;

  @override
  Widget build(BuildContext context) => Shimmer.fromColors(
    baseColor: const Color(0xFFE7E5E4),
    highlightColor: const Color(0xFFFAFAFA),
    child: Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: shape,
        borderRadius: shape == BoxShape.rectangle
            ? BorderRadius.circular(borderRadius)
            : null,
      ),
    ),
  );

  static Widget box({
    double? width,
    double? height,
    double borderRadius = 12,
  }) => AppSkeleton(width: width, height: height, borderRadius: borderRadius);

  static Widget text({double? width, double height = 14}) =>
      AppSkeleton(width: width, height: height, borderRadius: 4);

  static Widget circle({required double size}) =>
      AppSkeleton(width: size, height: size, shape: BoxShape.circle);

  // ─────────────────────────────────────────────────────────────
  // 1. Leaves Screen Skeleton
  // ─────────────────────────────────────────────────────────────
  static Widget leaves() => ListView(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    children: [
      // Top header
      AppSkeleton.box(width: double.infinity, height: 48, borderRadius: 16),
      const SizedBox(height: 16),

      // 2x2 stat cards
      Row(
        children: [
          Expanded(child: AppSkeleton.box(height: 124, borderRadius: 16)),
          const SizedBox(width: 12),
          Expanded(child: AppSkeleton.box(height: 124, borderRadius: 16)),
        ],
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(child: AppSkeleton.box(height: 124, borderRadius: 16)),
          const SizedBox(width: 12),
          Expanded(child: AppSkeleton.box(height: 124, borderRadius: 16)),
        ],
      ),
      const SizedBox(height: 20),

      // Form Card
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE7E5E4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSkeleton.box(width: 90, height: 14, borderRadius: 4),
            const SizedBox(height: 10),
            AppSkeleton.box(width: 140, height: 22, borderRadius: 6),
            const SizedBox(height: 8),
            AppSkeleton.box(
              width: double.infinity,
              height: 14,
              borderRadius: 4,
            ),
            const SizedBox(height: 6),
            AppSkeleton.box(width: 220, height: 14, borderRadius: 4),
            const SizedBox(height: 20),

            // Dropdown placeholder
            AppSkeleton.box(width: 80, height: 12, borderRadius: 4),
            const SizedBox(height: 6),
            AppSkeleton.box(
              width: double.infinity,
              height: 48,
              borderRadius: 12,
            ),
            const SizedBox(height: 14),

            // Date placeholders
            AppSkeleton.box(width: 70, height: 12, borderRadius: 4),
            const SizedBox(height: 6),
            AppSkeleton.box(
              width: double.infinity,
              height: 48,
              borderRadius: 12,
            ),
            const SizedBox(height: 14),

            // Textarea placeholder
            AppSkeleton.box(width: 60, height: 12, borderRadius: 4),
            const SizedBox(height: 6),
            AppSkeleton.box(
              width: double.infinity,
              height: 80,
              borderRadius: 12,
            ),
            const SizedBox(height: 18),

            // Button placeholder
            AppSkeleton.box(width: 130, height: 42, borderRadius: 12),
          ],
        ),
      ),
      const SizedBox(height: 20),

      // History Card
      AppSkeleton.box(width: double.infinity, height: 160, borderRadius: 18),
    ],
  );

  // ─────────────────────────────────────────────────────────────
  // 2. Attendance Screen Skeleton
  // ─────────────────────────────────────────────────────────────
  static Widget attendance() => ListView(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    children: [
      // 4 top stat tiles
      Row(
        children: [
          Expanded(child: AppSkeleton.box(height: 42, borderRadius: 14)),
          const SizedBox(width: 8),
          Expanded(child: AppSkeleton.box(height: 42, borderRadius: 14)),
          const SizedBox(width: 8),
          Expanded(child: AppSkeleton.box(height: 42, borderRadius: 14)),
          const SizedBox(width: 8),
          Expanded(child: AppSkeleton.box(height: 42, borderRadius: 14)),
        ],
      ),
      const SizedBox(height: 16),

      // Main Hero Card
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF111111),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                AppSkeleton.box(width: 100, height: 26, borderRadius: 6),
                AppSkeleton.box(width: 120, height: 30, borderRadius: 6),
              ],
            ),
            const SizedBox(height: 16),
            AppSkeleton.box(width: 110, height: 28, borderRadius: 14),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(child: AppSkeleton.box(height: 70, borderRadius: 14)),
                const SizedBox(width: 12),
                Expanded(child: AppSkeleton.box(height: 70, borderRadius: 14)),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(child: AppSkeleton.box(height: 60, borderRadius: 12)),
                const SizedBox(width: 8),
                Expanded(child: AppSkeleton.box(height: 60, borderRadius: 12)),
                const SizedBox(width: 8),
                Expanded(child: AppSkeleton.box(height: 60, borderRadius: 12)),
              ],
            ),
            const SizedBox(height: 20),
            AppSkeleton.box(
              width: double.infinity,
              height: 48,
              borderRadius: 14,
            ),
            const SizedBox(height: 12),
            AppSkeleton.box(
              width: double.infinity,
              height: 48,
              borderRadius: 14,
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),

      // Team Roster Section
      AppSkeleton.box(width: 150, height: 20, borderRadius: 6),
      const SizedBox(height: 12),
      AppSkeleton.box(width: double.infinity, height: 72, borderRadius: 14),
      const SizedBox(height: 10),
      AppSkeleton.box(width: double.infinity, height: 72, borderRadius: 14),
      const SizedBox(height: 10),
      AppSkeleton.box(width: double.infinity, height: 72, borderRadius: 14),
    ],
  );

  // ─────────────────────────────────────────────────────────────
  // 3. Dashboard Screen Skeleton
  // ─────────────────────────────────────────────────────────────
  static Widget dashboard() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      // Top Welcome Banner
      AppSkeleton.box(width: double.infinity, height: 110, borderRadius: 18),
      const SizedBox(height: 16),

      // 4 Metrics Grid
      Row(
        children: [
          Expanded(child: AppSkeleton.box(height: 110, borderRadius: 14)),
          const SizedBox(width: 10),
          Expanded(child: AppSkeleton.box(height: 110, borderRadius: 14)),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(child: AppSkeleton.box(height: 110, borderRadius: 14)),
          const SizedBox(width: 10),
          Expanded(child: AppSkeleton.box(height: 110, borderRadius: 14)),
        ],
      ),
      const SizedBox(height: 24),

      // Tasks header
      AppSkeleton.box(width: 160, height: 22, borderRadius: 6),
      const SizedBox(height: 12),
      AppSkeleton.box(width: double.infinity, height: 72, borderRadius: 12),
      const SizedBox(height: 10),
      AppSkeleton.box(width: double.infinity, height: 72, borderRadius: 12),
      const SizedBox(height: 10),
      AppSkeleton.box(width: double.infinity, height: 72, borderRadius: 12),
      const SizedBox(height: 16),

      // Quick action buttons
      Row(
        children: [
          Expanded(child: AppSkeleton.box(height: 44, borderRadius: 12)),
          const SizedBox(width: 10),
          Expanded(child: AppSkeleton.box(height: 44, borderRadius: 12)),
        ],
      ),
    ],
  );

  // ─────────────────────────────────────────────────────────────
  // 4. Notifications Screen Skeleton
  // ─────────────────────────────────────────────────────────────
  static Widget notifications() => ListView(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    children: List.generate(
      6,
      (index) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppSkeleton.box(
          width: double.infinity,
          height: 84,
          borderRadius: 16,
        ),
      ),
    ),
  );

  // ─────────────────────────────────────────────────────────────
  // 5. Tasks List Skeleton
  // ─────────────────────────────────────────────────────────────
  static Widget list() => ListView(
    padding: const EdgeInsets.all(16),
    children: List.generate(
      5,
      (index) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: AppSkeleton.box(
          width: double.infinity,
          height: 96,
          borderRadius: 16,
        ),
      ),
    ),
  );
}
