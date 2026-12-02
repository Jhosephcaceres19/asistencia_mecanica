import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';

class AppPageIntro extends StatelessWidget {
  const AppPageIntro({
    required this.title,
    required this.subtitle,
    required this.icon,
    super.key,
  });
  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
    child: Row(
      children: [
        Container(
          width: 45,
          height: 45,
          decoration: BoxDecoration(
            color: AppColors.paleSky,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: AppColors.electricBlue, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.mutedText,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class AppStatusPill extends StatelessWidget {
  const AppStatusPill({required this.status, super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final (label, foreground, background) = switch (status) {
      'PENDING' => ('PENDIENTE', AppColors.warning, AppColors.warningWash),
      'ACCEPTED' => ('ACEPTADO', AppColors.electricBlue, AppColors.paleSky),
      'EN_ROUTE' => ('EN CAMINO', AppColors.success, AppColors.successWash),
      'IN_PROGRESS' => (
        'EN SERVICIO',
        AppColors.success,
        AppColors.successWash,
      ),
      'COMPLETED' => ('COMPLETADO', AppColors.success, AppColors.successWash),
      'REJECTED' ||
      'CANCELLED' => ('CANCELADO', AppColors.error, AppColors.errorWash),
      _ => (status, AppColors.mutedText, AppColors.paleSky),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 9,
          letterSpacing: .3,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    super.key,
  });
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: AppColors.paleSky,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, color: AppColors.electricBlue, size: 27),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.mutedText,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 18), action!],
        ],
      ),
    ),
  );
}
