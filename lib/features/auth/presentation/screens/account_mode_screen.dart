import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/app_components.dart';
import '../../../mechanics/presentation/providers.dart';
import '../../../profile/data/profile_provider.dart';
import '../../domain/app_mode.dart';
import '../providers.dart';

class AccountModeScreen extends ConsumerStatefulWidget {
  const AccountModeScreen({this.allowModeChange = false, super.key});
  final bool allowModeChange;

  @override
  ConsumerState<AccountModeScreen> createState() => _AccountModeScreenState();
}

class _AccountModeScreenState extends ConsumerState<AccountModeScreen> {
  AppMode selected = AppMode.client;
  bool initialized = false;
  bool saving = false;
  String? error;
  final descriptionController = TextEditingController();
  final yearsController = TextEditingController(text: '0');
  final workshopController = TextEditingController();
  final selectedSpecialtyIds = <int>{};
  bool existingMechanic = false;

  String? optionalText(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  @override
  void dispose() {
    descriptionController.dispose();
    yearsController.dispose();
    workshopController.dispose();
    super.dispose();
  }

  Future<void> continueWithMode() async {
    final years = int.tryParse(yearsController.text.trim());
    if (selected == AppMode.mechanic &&
        !existingMechanic &&
        (years == null || years < 0)) {
      setState(
        () => error =
            'Ingresa años de experiencia como número igual o mayor que cero.',
      );
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await ref
          .read(accountSetupRepositoryProvider)
          .chooseInitialMode(
            selected,
            description: existingMechanic
                ? null
                : optionalText(descriptionController.text),
            yearsExperience: existingMechanic ? 0 : (years ?? 0),
            workshopName: existingMechanic
                ? null
                : optionalText(workshopController.text),
            specialtyIds: existingMechanic
                ? const []
                : selectedSpecialtyIds.toList(),
          );
      ref.invalidate(currentProfileProvider);
      ref.invalidate(activeModeProvider);
      if (mounted) context.go('/home');
    } on PostgrestException catch (e) {
      if (mounted) {
        setState(() {
          if (e.code == '42501' && selected == AppMode.mechanic) {
            error = 'Supabase bloqueó el registro mecánico. Revisa los permisos GRANT y las políticas RLS de profiles, mechanic_profiles y mechanic_specialties en README.md.';
          } else if (e.code == 'PGRST116') {
            error = 'Supabase no encontró una fila de perfil para esta cuenta. Verifica que exista en public.profiles.';
          } else {
            error = e.message;
          }
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.allowModeChange ? 'Cambiar modo' : 'Configurar cuenta',
      ),
      leading: widget.allowModeChange ? const BackButton() : null,
    ),
    body: ref
        .watch(currentProfileProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => AppEmptyState(
            icon: Icons.cloud_off_rounded,
            title: 'No se pudo cargar el perfil',
            message: '$e',
          ),
          data: (profile) {
            if (!initialized) {
              final current = ref.read(activeModeProvider);
              selected = current;
              initialized = true;
            }
            final role = profile?['role']?.toString() ?? 'CLIENT';
            final isMechanic = role == 'MECHANIC';
            existingMechanic = isMechanic;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                AppPageIntro(
                  title: widget.allowModeChange
                      ? '¿Cómo usarás la app?'
                      : 'Elige cómo empezar',
                  subtitle: isMechanic
                      ? 'Puedes cambiar entre modo cliente y modo mecánico cuando quieras.'
                      : 'Esta elección configura tu cuenta para pedir ayuda u ofrecer servicios.',
                  icon: Icons.swap_horiz_rounded,
                ),
                const SizedBox(height: 8),
                _ModeCard(
                  selected: selected == AppMode.client,
                  icon: Icons.support_agent_rounded,
                  title: 'Quiero asistencia',
                  subtitle:
                      'Buscar mecánicos y solicitar ayuda para mi vehículo.',
                  tag: 'CLIENTE',
                  onTap: () => setState(() => selected = AppMode.client),
                ),
                const SizedBox(height: 10),
                _ModeCard(
                  selected: selected == AppMode.mechanic,
                  icon: Icons.handyman_rounded,
                  title: 'Quiero ofrecer servicios',
                  subtitle:
                      'Completar mi perfil profesional y atender solicitudes.',
                  tag: 'MECÁNICO',
                  onTap: () => setState(() => selected = AppMode.mechanic),
                ),
                if (isMechanic) ...[
                  const SizedBox(height: 11),
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: AppColors.paleSky,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          color: AppColors.electricBlue,
                          size: 18,
                        ),
                        SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            'Cambiar a modo cliente no elimina tu perfil mecánico ni tus servicios.',
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (selected == AppMode.mechanic && !isMechanic) ...[
                  const SizedBox(height: 16),
                  const AppPageIntro(
                    title: 'Datos profesionales',
                    subtitle: 'Completa tu perfil para que los clientes conozcan tus servicios.',
                    icon: Icons.build_circle_outlined,
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: workshopController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nombre del taller (opcional)',
                      prefixIcon: Icon(Icons.storefront_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: yearsController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Años de experiencia',
                      prefixIcon: Icon(Icons.workspace_premium_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descriptionController,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Descripción profesional (opcional)',
                      alignLabelWithHint: true,
                      prefixIcon: Icon(Icons.description_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Especialidades',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  ref
                      .watch(specialtiesProvider)
                      .when(
                        loading: () => const Padding(
                          padding: EdgeInsets.all(12),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                        error: (e, _) => Text(
                          'No se pudieron cargar las especialidades: $e',
                        ),
                        data: (items) => items.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.symmetric(vertical: 10),
                                child: Text(
                                  'No hay especialidades configuradas todavía.',
                                ),
                              )
                            : Column(
                                children: [
                                  for (final item in items)
                                    CheckboxListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(item['name'].toString()),
                                      subtitle: item['description'] == null
                                          ? null
                                          : Text(
                                              item['description'].toString(),
                                            ),
                                      value: selectedSpecialtyIds.contains(
                                        (item['id'] as num).toInt(),
                                      ),
                                      onChanged: (value) => setState(() {
                                        final id = (item['id'] as num).toInt();
                                        if (value == true) {
                                          selectedSpecialtyIds.add(id);
                                        } else {
                                          selectedSpecialtyIds.remove(id);
                                        }
                                      }),
                                    ),
                                ],
                              ),
                      ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.errorWash,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Text(
                      error!,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: saving ? null : continueWithMode,
                  child: saving
                      ? const SizedBox(
                          width: 19,
                          height: 19,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          selected == AppMode.mechanic
                              ? 'Continuar como mecánico'
                              : 'Continuar como cliente',
                        ),
                ),
              ],
            );
          },
        ),
  );
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.onTap,
  });
  final bool selected;
  final IconData icon;
  final String title, subtitle, tag;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(17),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(17),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(17),
          border: Border.all(
            color: selected ? AppColors.electricBlue : AppColors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: selected ? AppColors.paleSky : AppColors.ivory,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                icon,
                color: selected ? AppColors.electricBlue : AppColors.mutedText,
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tag,
                    style: TextStyle(
                      color: selected
                          ? AppColors.electricBlue
                          : AppColors.mutedText,
                      fontSize: 9,
                      letterSpacing: .65,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.mutedText,
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? AppColors.electricBlue : AppColors.mutedText,
              size: 21,
            ),
          ],
        ),
      ),
    ),
  );
}
