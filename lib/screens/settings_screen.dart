import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../models/project.dart';
import '../models/surveyor.dart';
import '../utils/app_theme.dart';
import '../utils/categories.dart';
import '../utils/formatters.dart';
import 'select_surveyor_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          color: Colors.white,
          child: TabBar(
            controller: _tabs,
            labelColor: AppTheme.primaryBlue,
            unselectedLabelColor: AppTheme.textMuted,
            indicatorColor: AppTheme.primaryBlue,
            tabs: const [
              Tab(icon: Icon(Icons.folder_special), text: 'Proyecto'),
              Tab(icon: Icon(Icons.people_outline), text: 'Topógrafos'),
              Tab(icon: Icon(Icons.category_outlined), text: 'Categorías'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: const [
              _ProjectTab(),
              _SurveyorsTab(),
              _CategoriesTab(),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── Project Tab ──────────────────────────────────────────────────────────────

class _ProjectTab extends StatefulWidget {
  const _ProjectTab();

  @override
  State<_ProjectTab> createState() => _ProjectTabState();
}

class _ProjectTabState extends State<_ProjectTab> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _startCtrl = TextEditingController();
  final _endCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_nameCtrl, _descCtrl, _locationCtrl, _startCtrl, _endCtrl]) c.dispose();
    super.dispose();
  }

  Future<void> _addProject(AppProvider provider) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final project = Project(
      id: '',
      name: _nameCtrl.text.trim(),
      description: _descCtrl.text.trim(),
      location: _locationCtrl.text.trim(),
      startProgressive: double.parse(_startCtrl.text.replaceAll(',', '.')),
      endProgressive: double.parse(_endCtrl.text.replaceAll(',', '.')),
      createdAt: DateTime.now(),
    );
    await provider.addProject(project);
    setState(() => _saving = false);
    for (final c in [_nameCtrl, _descCtrl, _locationCtrl, _startCtrl, _endCtrl]) c.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Proyecto creado'), backgroundColor: AppTheme.accentGreen),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, provider, _) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // New project form
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Nuevo proyecto', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(labelText: 'Nombre del proyecto', prefixIcon: Icon(Icons.folder)),
                        validator: (v) => v == null || v.isEmpty ? 'Requerido' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _locationCtrl,
                        decoration: const InputDecoration(labelText: 'Ubicación / Tramo', prefixIcon: Icon(Icons.location_on_outlined)),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _descCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(labelText: 'Descripción', prefixIcon: Icon(Icons.notes)),
                      ),
                      const SizedBox(height: 16),
                      const Text('Progresivas del proyecto',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppTheme.textMuted)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _startCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(labelText: 'Inicio (km)', hintText: '0.000'),
                              validator: (v) => v == null || v.isEmpty ? 'Requerido' : null,
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12),
                            child: Icon(Icons.arrow_forward, color: AppTheme.textMuted),
                          ),
                          Expanded(
                            child: TextFormField(
                              controller: _endCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(labelText: 'Fin (km)', hintText: '12.500'),
                              validator: (v) {
                                if (v == null || v.isEmpty) return 'Requerido';
                                final val = double.tryParse(v.replaceAll(',', '.'));
                                if (val == null) return 'Número inválido';
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _saving ? null : () => _addProject(provider),
                          icon: _saving
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.add),
                          label: const Text('Crear proyecto'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Existing projects
            const Text('Proyectos existentes',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppTheme.textDark)),
            const SizedBox(height: 10),
            ...provider.projects.map((p) {
              final isSelected = provider.selectedProject?.id == p.id;
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isSelected ? AppTheme.primaryBlue : const Color(0xFFE2E8F0),
                    child: Icon(Icons.terrain, color: isSelected ? Colors.white : AppTheme.textMuted, size: 20),
                  ),
                  title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    '${formatProgressive(p.startProgressive)} → ${formatProgressive(p.endProgressive)} · ${p.totalLength.toStringAsFixed(3)} km',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: isSelected
                      ? const Chip(
                          label: Text('Activo', style: TextStyle(fontSize: 10, color: Colors.white)),
                          backgroundColor: AppTheme.primaryBlue,
                          padding: EdgeInsets.zero,
                        )
                      : TextButton(
                          onPressed: () => provider.selectProject(p),
                          child: const Text('Seleccionar', style: TextStyle(fontSize: 12)),
                        ),
                ),
              );
            }),
          ],
        );
      },
    );
  }
}

// ─── Surveyors Tab ────────────────────────────────────────────────────────────

class _SurveyorsTab extends StatefulWidget {
  const _SurveyorsTab();

  @override
  State<_SurveyorsTab> createState() => _SurveyorsTabState();
}

class _SurveyorsTabState extends State<_SurveyorsTab> {
  final _nameCtrl = TextEditingController();
  String _accessLevel = 'Topógrafo';

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, provider, _) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Agregar topógrafo', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(labelText: 'Nombre completo', prefixIcon: Icon(Icons.person_outline)),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _accessLevel,
                      decoration: const InputDecoration(labelText: 'Nivel de acceso', prefixIcon: Icon(Icons.badge_outlined)),
                      items: kAccessLevels.map((l) => DropdownMenuItem(value: l, child: Text(l))).toList(),
                      onChanged: (v) => setState(() => _accessLevel = v!),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final name = _nameCtrl.text.trim();
                          if (name.isEmpty) return;
                          await provider.addSurveyor(Surveyor(
                              id: '', name: name, accessLevel: _accessLevel, createdAt: DateTime.now()));
                          _nameCtrl.clear();
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('Agregar'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text('Topógrafos registrados',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 10),
            ...provider.surveyors.map((s) {
              final isCurrent = provider.currentSurveyor?.id == s.id;
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isCurrent ? AppTheme.primaryBlue : const Color(0xFFE2E8F0),
                    child: Text(s.name[0].toUpperCase(),
                        style: TextStyle(color: isCurrent ? Colors.white : AppTheme.textMuted, fontWeight: FontWeight.bold)),
                  ),
                  title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(s.accessLevel, style: const TextStyle(fontSize: 12)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isCurrent)
                        const Chip(
                          label: Text('Tú', style: TextStyle(fontSize: 10, color: Colors.white)),
                          backgroundColor: AppTheme.primaryBlue,
                        )
                      else
                        TextButton(
                          onPressed: () {
                            provider.setCurrentSurveyor(s);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Sesión cambiada a ${s.name}')),
                            );
                          },
                          child: const Text('Usar', style: TextStyle(fontSize: 12)),
                        ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: AppTheme.accentRed, size: 18),
                        onPressed: () async {
                          await provider.deleteSurveyor(s.id);
                        },
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SelectSurveyorScreen())),
              icon: const Icon(Icons.swap_horiz),
              label: const Text('Cambiar topógrafo activo'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 48)),
            ),
          ],
        );
      },
    );
  }
}

// ─── Categories Tab ───────────────────────────────────────────────────────────

class _CategoriesTab extends StatelessWidget {
  const _CategoriesTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Árbol de categorías configurado',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        const SizedBox(height: 4),
        const Text(
          'Las categorías y subcategorías determinan la estructura de carpetas en Firebase Storage.',
          style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
        ),
        const SizedBox(height: 16),
        ...AppCategories.tree.entries.map((entry) {
          final color = AppTheme.getCategoryColor(entry.key);
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ExpansionTile(
              leading: Icon(Icons.folder, color: color),
              title: Text(entry.key, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
              children: entry.value.map((sub) => ListTile(
                    dense: true,
                    leading: Icon(Icons.subdirectory_arrow_right, size: 16, color: color.withOpacity(0.6)),
                    title: Text(sub, style: const TextStyle(fontSize: 13)),
                  )).toList(),
            ),
          );
        }),
      ],
    );
  }
}
