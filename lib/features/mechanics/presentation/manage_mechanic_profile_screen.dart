import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_components.dart';
import 'providers.dart';

class ManageMechanicProfileScreen extends ConsumerStatefulWidget {
  const ManageMechanicProfileScreen({super.key});
  @override
  ConsumerState<ManageMechanicProfileScreen> createState() =>
      _ManageMechanicProfileScreenState();
}

class _ManageMechanicProfileScreenState
    extends ConsumerState<ManageMechanicProfileScreen> {
  final description = TextEditingController(),
      years = TextEditingController(text: '0'),
      workshop = TextEditingController();
  final selected = <int>{};
  bool loading = true, saving = false;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    description.dispose();
    years.dispose();
    workshop.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final own = await ref.read(mechanicsRepositoryProvider).getMine();
      final p0 = own?['mechanic_profiles'];
      final p = p0 is List ? (p0.isEmpty ? null : p0.first) : p0;
      final raw = p is Map ? p['mechanic_specialties'] : null;
      if (mounted) {
        setState(() {
          if (p is Map) {
            description.text = p['description']?.toString() ?? '';
            years.text = p['years_experience']?.toString() ?? '0';
            workshop.text = p['workshop_name']?.toString() ?? '';
          }
          if (raw is List) {
            for (final row in raw) {
              final sid = row['specialty_id'];
              if (sid is int) {
                selected.add(sid);
              } else if (row['specialties'] is Map &&
                  row['specialties']['id'] is int) {
                selected.add(row['specialties']['id'] as int);
              }
            }
          }
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = '$e';
          loading = false;
        });
      }
    }
  }

  Future<void> save() async {
    final exp = int.tryParse(years.text);
    if (exp == null || exp < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'La experiencia debe ser un número igual o mayor que cero.',
          ),
        ),
      );
      return;
    }
    setState(() => saving = true);
    try {
      final repo = ref.read(mechanicsRepositoryProvider);
      await repo.save(
        description: description.text.trim().isEmpty
            ? null
            : description.text.trim(),
        yearsExperience: exp,
        workshopName: workshop.text.trim().isEmpty
            ? null
            : workshop.text.trim(),
      );
      await repo.setSpecialties(selected.toList());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Perfil profesional guardado.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('No se pudo guardar: $e')));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Perfil profesional')),
    body: loading
        ? const Center(child: CircularProgressIndicator())
        : error != null
        ? Center(child: Text('No se pudo cargar: $error'))
        : ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const AppPageIntro(
                title: 'Perfil profesional',
                subtitle: 'Presenta tu taller y tus servicios',
                icon: Icons.storefront_outlined,
              ),
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.paleSky,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Text(
                  'Completa estos datos para que los clientes conozcan tu experiencia.',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ),
              TextField(
                controller: description,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Descripción profesional',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: years,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Años de experiencia',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: workshop,
                decoration: const InputDecoration(
                  labelText: 'Nombre del taller',
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Mis especialidades',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              ref
                  .watch(specialtiesProvider)
                  .when(
                    loading: () => const LinearProgressIndicator(),
                    error: (e, _) =>
                        Text('No se pudieron cargar especialidades: $e'),
                    data: (items) => Column(
                      children: [
                        for (final item in items)
                          CheckboxListTile(
                            title: Text(item['name'].toString()),
                            subtitle: item['description'] == null
                                ? null
                                : Text(item['description'].toString()),
                            value: selected.contains(
                              (item['id'] as num).toInt(),
                            ),
                            onChanged: (value) => setState(
                              () => value == true
                                  ? selected.add((item['id'] as num).toInt())
                                  : selected.remove(
                                      (item['id'] as num).toInt(),
                                    ),
                            ),
                          ),
                      ],
                    ),
                  ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: saving ? null : save,
                child: saving
                    ? const CircularProgressIndicator()
                    : const Text('Guardar perfil'),
              ),
            ],
          ),
  );
}
