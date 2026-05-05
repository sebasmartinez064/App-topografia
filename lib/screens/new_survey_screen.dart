import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import '../providers/app_provider.dart';
import '../models/survey.dart';
import '../models/surveyor.dart';
import '../services/storage_service.dart';
import '../utils/app_theme.dart';
import '../utils/categories.dart';
import '../utils/formatters.dart';

class NewSurveyScreen extends StatefulWidget {
  const NewSurveyScreen({super.key});

  @override
  State<NewSurveyScreen> createState() => _NewSurveyScreenState();
}

class _NewSurveyScreenState extends State<NewSurveyScreen> {
  final _formKey = GlobalKey<FormState>();
  final _startCtrl = TextEditingController();
  final _endCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  String? _category;
  String? _subcategory;
  Surveyor? _surveyor;
  SurveyStatus _status = SurveyStatus.pendiente;
  List<PlatformFile> _pickedFiles = [];
  bool _saving = false;
  double _uploadProgress = 0;

  final _storage = StorageService();
  final _uuid = const Uuid();

  @override
  void initState() {
    super.initState();
    final provider = context.read<AppProvider>();
    _surveyor = provider.currentSurveyor;
  }

  @override
  void dispose() {
    _startCtrl.dispose();
    _endCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickFiles() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.any,
    );
    if (result != null) {
      setState(() => _pickedFiles = result.files);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_category == null || _subcategory == null) {
      _showError('Selecciona categoría y subcategoría');
      return;
    }

    setState(() { _saving = true; _uploadProgress = 0; });

    try {
      final provider = context.read<AppProvider>();
      final project = provider.selectedProject!;

      final startKm = double.tryParse(_startCtrl.text.replaceAll(',', '.')) ?? 0;
      final endKm = double.tryParse(_endCtrl.text.replaceAll(',', '.')) ?? 0;

      // Create survey document
      final survey = Survey(
        id: '',
        projectId: project.id,
        surveyorId: _surveyor?.id ?? '',
        surveyorName: _surveyor?.name ?? 'Sin asignar',
        surveyorAccess: _surveyor?.accessLevel ?? 'Topógrafo',
        category: _category!,
        subcategory: _subcategory!,
        startProgressive: startKm,
        endProgressive: endKm,
        notes: _notesCtrl.text.trim(),
        status: _status,
        createdAt: DateTime.now(),
      );

      final surveyId = await provider.addSurvey(survey);

      // Upload files
      final progressive = '${startKm.toStringAsFixed(3)}_${endKm.toStringAsFixed(3)}';
      for (var i = 0; i < _pickedFiles.length; i++) {
        final pf = _pickedFiles[i];
        if (pf.path == null) continue;
        final file = File(pf.path!);
        final result = await _storage.uploadSurveyFile(
          projectId: project.id,
          category: _category!,
          subcategory: _subcategory!,
          progressive: progressive,
          file: file,
          onProgress: (p) => setState(() =>
              _uploadProgress = (i + p) / _pickedFiles.length),
        );
        await provider.firebaseService.addSurveyFile(
          surveyId,
          SurveyFile(
            id: '',
            name: pf.name,
            originalName: pf.name,
            downloadURL: result.downloadURL,
            storagePath: result.storagePath,
            size: pf.size,
            mimeType: pf.extension ?? '',
            uploadedAt: DateTime.now(),
          ),
        );
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Levantamiento guardado'),
            backgroundColor: AppTheme.accentGreen,
          ),
        );
      }
    } catch (e) {
      setState(() => _saving = false);
      _showError('Error al guardar: $e');
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppTheme.accentRed),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final categories = AppCategories.categories;
    final subcategories = _category != null ? AppCategories.getSubcategories(_category!) : <String>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nuevo levantamiento'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _submit,
            child: const Text('Guardar', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: _saving
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(value: _pickedFiles.isEmpty ? null : _uploadProgress),
                  const SizedBox(height: 16),
                  Text(
                    _pickedFiles.isEmpty
                        ? 'Guardando...'
                        : 'Subiendo archivos ${(_uploadProgress * 100).toStringAsFixed(0)}%',
                    style: const TextStyle(color: AppTheme.textMuted),
                  ),
                ],
              ),
            )
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // ── Surveyor ─────────────────────────────────────────────
                  _SectionTitle('Responsable'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: DropdownButtonFormField<Surveyor>(
                        value: _surveyor,
                        decoration: const InputDecoration(
                          labelText: 'Topógrafo',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        items: provider.surveyors
                            .map((s) => DropdownMenuItem(
                                  value: s,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(s.name),
                                      Text(s.accessLevel, style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                                    ],
                                  ),
                                ))
                            .toList(),
                        onChanged: (v) => setState(() => _surveyor = v),
                        validator: (v) => v == null ? 'Requerido' : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Category ──────────────────────────────────────────────
                  _SectionTitle('Actividad'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          DropdownButtonFormField<String>(
                            value: _category,
                            decoration: const InputDecoration(
                              labelText: 'Categoría',
                              prefixIcon: Icon(Icons.category_outlined),
                            ),
                            items: categories
                                .map((c) => DropdownMenuItem(
                                      value: c,
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 12,
                                            height: 12,
                                            decoration: BoxDecoration(
                                              color: AppTheme.getCategoryColor(c),
                                              borderRadius: BorderRadius.circular(3),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(c),
                                        ],
                                      ),
                                    ))
                                .toList(),
                            onChanged: (v) => setState(() { _category = v; _subcategory = null; }),
                            validator: (v) => v == null ? 'Requerido' : null,
                          ),
                          if (subcategories.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              value: _subcategory,
                              decoration: const InputDecoration(
                                labelText: 'Sub-categoría',
                                prefixIcon: Icon(Icons.subdirectory_arrow_right),
                              ),
                              items: subcategories
                                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                                  .toList(),
                              onChanged: (v) => setState(() => _subcategory = v),
                              validator: (v) => v == null ? 'Requerido' : null,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Progressives ───────────────────────────────────────────
                  _SectionTitle('Progresivas (km)'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _startCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Inicio',
                                prefixIcon: Icon(Icons.start),
                                hintText: '0.000',
                              ),
                              validator: (v) {
                                if (v == null || v.isEmpty) return 'Requerido';
                                if (double.tryParse(v.replaceAll(',', '.')) == null) return 'Número inválido';
                                return null;
                              },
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
                              decoration: const InputDecoration(
                                labelText: 'Fin',
                                prefixIcon: Icon(Icons.flag_outlined),
                                hintText: '0.500',
                              ),
                              validator: (v) {
                                if (v == null || v.isEmpty) return 'Requerido';
                                final val = double.tryParse(v.replaceAll(',', '.'));
                                if (val == null) return 'Número inválido';
                                final start = double.tryParse(_startCtrl.text.replaceAll(',', '.')) ?? 0;
                                if (val <= start) return 'Debe ser > inicio';
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Status ────────────────────────────────────────────────
                  _SectionTitle('Estado'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Wrap(
                        spacing: 8,
                        children: SurveyStatus.values.map((s) {
                          final selected = _status == s;
                          final color = AppTheme.getStatusColor(s.name);
                          return ChoiceChip(
                            label: Text(kStatusLabels[s.name] ?? s.label),
                            selected: selected,
                            selectedColor: color,
                            labelStyle: TextStyle(
                                color: selected ? Colors.white : color,
                                fontWeight: selected ? FontWeight.bold : FontWeight.normal),
                            onSelected: (_) => setState(() => _status = s),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Notes ─────────────────────────────────────────────────
                  _SectionTitle('Observaciones'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: TextFormField(
                        controller: _notesCtrl,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          hintText: 'Notas adicionales del levantamiento...',
                          border: InputBorder.none,
                          filled: false,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Files ─────────────────────────────────────────────────
                  _SectionTitle('Archivos'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          OutlinedButton.icon(
                            onPressed: _pickFiles,
                            icon: const Icon(Icons.attach_file),
                            label: Text(_pickedFiles.isEmpty
                                ? 'Adjuntar archivos'
                                : 'Cambiar archivos (${_pickedFiles.length} seleccionados)'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(double.infinity, 48),
                            ),
                          ),
                          if (_pickedFiles.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            ..._pickedFiles.map((f) => ListTile(
                                  dense: true,
                                  leading: _fileIcon(f.extension),
                                  title: Text(f.name, style: const TextStyle(fontSize: 13)),
                                  subtitle: Text(formatFileSize(f.size),
                                      style: const TextStyle(fontSize: 11)),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.close, size: 18),
                                    onPressed: () => setState(
                                        () => _pickedFiles.remove(f)),
                                  ),
                                )),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  ElevatedButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.save),
                    label: const Text('Guardar levantamiento'),
                    style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 52)),
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
    );
  }

  Widget _fileIcon(String? ext) {
    final icon = switch (ext?.toLowerCase()) {
      'pdf' => Icons.picture_as_pdf,
      'dwg' || 'dxf' => Icons.architecture,
      'xlsx' || 'xls' || 'csv' => Icons.table_chart,
      'jpg' || 'jpeg' || 'png' => Icons.image,
      _ => Icons.insert_drive_file,
    };
    return Icon(icon, color: AppTheme.primaryBlue);
  }
}

Widget _SectionTitle(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 2),
      child: Text(text.toUpperCase(),
          style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: AppTheme.textMuted,
              letterSpacing: 0.8)),
    );
