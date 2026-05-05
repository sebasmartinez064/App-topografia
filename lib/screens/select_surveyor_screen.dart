import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/surveyor.dart';
import '../providers/app_provider.dart';
import '../utils/app_theme.dart';
import '../utils/categories.dart';
import 'shell_screen.dart';

class SelectSurveyorScreen extends StatefulWidget {
  const SelectSurveyorScreen({super.key});

  @override
  State<SelectSurveyorScreen> createState() => _SelectSurveyorScreenState();
}

class _SelectSurveyorScreenState extends State<SelectSurveyorScreen> {
  final _nameCtrl = TextEditingController();
  String _accessLevel = 'Topógrafo';
  bool _adding = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _addSurveyor(AppProvider provider) async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    setState(() => _adding = true);
    final id = await provider.addSurveyor(Surveyor(
      id: '',
      name: name,
      accessLevel: _accessLevel,
      createdAt: DateTime.now(),
    ));
    setState(() => _adding = false);
    _nameCtrl.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Topógrafo "$name" creado'), backgroundColor: AppTheme.accentGreen),
    );
  }

  void _select(AppProvider provider, Surveyor s) {
    provider.setCurrentSurveyor(s);
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const ShellScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, provider, _) {
        final surveyors = provider.surveyors;
        return Scaffold(
          backgroundColor: AppTheme.bgGray,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 24),
                  // Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryBlue,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.terrain, color: Colors.white, size: 28),
                      ),
                      const SizedBox(width: 16),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Topografía Vial',
                              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppTheme.textDark)),
                          Text('Selecciona tu perfil para continuar',
                              style: TextStyle(color: AppTheme.textMuted, fontSize: 13)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),

                  // Add new surveyor card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Nuevo topógrafo',
                              style: TextStyle(fontWeight: FontWeight.w600, color: AppTheme.textDark)),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _nameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Nombre completo',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            value: _accessLevel,
                            decoration: const InputDecoration(
                              labelText: 'Nivel de acceso',
                              prefixIcon: Icon(Icons.badge_outlined),
                            ),
                            items: kAccessLevels
                                .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                                .toList(),
                            onChanged: (v) => setState(() => _accessLevel = v!),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _adding ? null : () => _addSurveyor(provider),
                              icon: _adding
                                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : const Icon(Icons.add),
                              label: const Text('Crear y entrar'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (surveyors.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const Text('O elige un perfil existente',
                        style: TextStyle(fontWeight: FontWeight.w600, color: AppTheme.textMuted, fontSize: 13)),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ListView.separated(
                        itemCount: surveyors.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final s = surveyors[i];
                          return Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: AppTheme.primaryBlue,
                                child: Text(
                                  s.name.isNotEmpty ? s.name[0].toUpperCase() : '?',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                ),
                              ),
                              title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text(s.accessLevel, style: const TextStyle(color: AppTheme.textMuted)),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => _select(provider, s),
                            ),
                          );
                        },
                      ),
                    ),
                  ] else
                    const Expanded(child: SizedBox()),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
