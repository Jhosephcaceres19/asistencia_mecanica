import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_components.dart';
import 'providers.dart';

class CreateRequestScreen extends ConsumerStatefulWidget {
  const CreateRequestScreen({super.key});
  @override
  ConsumerState<CreateRequestScreen> createState() =>
      _CreateRequestScreenState();
}

class _CreateRequestScreenState extends ConsumerState<CreateRequestScreen> {
  final form = GlobalKey<FormState>();
  final title = TextEditingController();
  final description = TextEditingController();
  final vehicleType = TextEditingController();
  final vehicleModel = TextEditingController();
  bool loading = false;
  @override
  void dispose() {
    title.dispose();
    description.dispose();
    vehicleType.dispose();
    vehicleModel.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    setState(() => loading = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Activa el GPS para enviar la ubicación del servicio.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception(
          'Se necesita permiso de ubicación para solicitar asistencia.',
        );
      }
      final pos = await Geolocator.getCurrentPosition();
      await ref
          .read(serviceRequestRepositoryProvider)
          .create(
            title: title.text.trim(),
            description: description.text.trim(),
            vehicleType: vehicleType.text.trim().isEmpty
                ? null
                : vehicleType.text.trim(),
            vehicleModel: vehicleModel.text.trim().isEmpty
                ? null
                : vehicleModel.text.trim(),
            latitude: pos.latitude,
            longitude: pos.longitude,
          );
      ref.invalidate(myRequestsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Solicitud enviada.')));
        context.go('/requests');
      }
    } on PostgrestException catch (e) {
      if (mounted) {
        final message = e.code == '42501'
            ? 'Supabase bloqueó la solicitud por RLS. Ejecuta la política service_requests_insert_client_own que está en README.md.'
            : e.message;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('No se pudo enviar: $message')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('No se pudo enviar: $e')));
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pedir asistencia')),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
        children: [
          const AppPageIntro(
            title: 'Pedir asistencia',
            subtitle: 'Cuéntanos qué ocurre con tu vehículo',
            icon: Icons.car_repair_rounded,
          ),
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.paleSky,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.gps_fixed_rounded,
                    color: AppColors.electricBlue,
                  ),
                ),
                const SizedBox(width: 11),
                const Expanded(
                  child: Text(
                    'Adjuntaremos tu ubicación actual para que el mecánico pueda encontrarte.',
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
          TextFormField(
            controller: title,
            decoration: const InputDecoration(labelText: 'Problema principal'),
            validator: (v) => v == null || v.trim().isEmpty
                ? 'Describe brevemente el problema'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: description,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Detalles'),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Añade más detalles' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: vehicleType,
            decoration: const InputDecoration(
              labelText: 'Tipo de vehículo (opcional)',
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: vehicleModel,
            decoration: const InputDecoration(
              labelText: 'Marca y modelo (opcional)',
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: loading ? null : submit,
            icon: loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send),
            label: const Text('Enviar solicitud'),
          ),
        ],
      ),
    ),
  );
}
