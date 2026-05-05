import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:open_filex/open_filex.dart';
import '../providers/app_provider.dart';
import '../models/survey.dart';
import '../services/storage_service.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/categories.dart';

class SurveyDetailScreen extends StatefulWidget {
  const SurveyDetailScreen({super.key, required this.survey});
  final Survey survey;

  @override
  State<SurveyDetailScreen> createState() => _SurveyDetailScreenState();
}

class _SurveyDetailScreenState extends State<SurveyDetailScreen> {
  bool _uploading = false;
  double _uploadProgress = 0;
  final _storage = StorageService();

  Future<void> _addFiles() async {
    final result = await FilePicker.platform.pickFiles(allowMultiple: true);
    if (result == null) return;

    setState(() { _uploading = true; _uploadProgress = 0; });

    try {
      final provider = context.read<AppProvider>();
      final project = provider.selectedProject!;
      final progressive =
          '${widget.survey.startProgressive.toStringAsFixed(3)}_${widget.survey.endProgressive.toStringAsFixed(3)}';

      for (var i = 0; i < result.files.length; i++) {
        final pf = result.files[i];
        if (pf.path == null) continue;
        final up = await _storage.uploadSurveyFile(
          projectId: project.id,
          category: widget.survey.category,
          subcategory: widget.survey.subcategory,
          progressive: progressive,
          file: File(pf.path!),
          onProgress: (p) => setState(() => _uploadProgress = (i + p) / result.files.length),
        );
        await provider.firebaseService.addSurveyFile(
          widget.survey.id,
          SurveyFile(
            id: '',
            name: pf.name,
            originalName: pf.name,
            downloadURL: up.downloadURL,
            storagePath: up.storagePath,
            size: pf.size,
            mimeType: pf.extension ?? '',
            uploadedAt: DateTime.now(),
          ),
        );
      }
      setState(() => _uploading = false);
    } catch (e) {
      setState(() => _uploading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.accentRed),
        );
      }
    }
  }

  Future<void> _updateStatus(SurveyStatus status) async {
    final provider = context.read<AppProvider>();
    await provider.updateSurvey(widget.survey.id, {'status': status.name});
    if (mounted) Navigator.pop(context);
  }

  Future<void> _deleteSurvey() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar levantamiento'),
        content: const Text('¿Estás seguro? Esta acción no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar', style: TextStyle(color: AppTheme.accentRed)),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      await context.read<AppProvider>().deleteSurvey(widget.survey.id);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.getCategoryColor(widget.survey.category);
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.survey.category} › ${widget.survey.subcategory}',
            style: const TextStyle(fontSize: 15)),
        actions: [
          PopupMenuButton(
            itemBuilder: (_) => [
              ...SurveyStatus.values.map((s) => PopupMenuItem(
                    value: s,
                    child: Row(
                      children: [
                        Icon(Icons.circle, size: 12, color: AppTheme.getStatusColor(s.name)),
                        const SizedBox(width: 8),
                        Text('Marcar como ${kStatusLabels[s.name] ?? s.label}'),
                      ],
                    ),
                  )),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'delete', child: Row(
                children: [
                  Icon(Icons.delete_outline, color: AppTheme.accentRed, size: 18),
                  SizedBox(width: 8),
                  Text('Eliminar', style: TextStyle(color: AppTheme.accentRed)),
                ],
              )),
            ],
            onSelected: (v) {
              if (v == 'delete') {
                _deleteSurvey();
              } else {
                _updateStatus(v as SurveyStatus);
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Header card ──────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: color.withOpacity(0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: color.withOpacity(0.2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
                      child: Icon(Icons.terrain, color: color, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.survey.category,
                              style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 16)),
                          Text(widget.survey.subcategory, style: const TextStyle(fontSize: 13, color: AppTheme.textMuted)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppTheme.getStatusColor(widget.survey.status.name).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        widget.survey.status.label,
                        style: TextStyle(
                          color: AppTheme.getStatusColor(widget.survey.status.name),
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 12),
                _infoRow(Icons.straighten, 'Progresivas',
                    progressiveRange(widget.survey.startProgressive, widget.survey.endProgressive)),
                _infoRow(Icons.person_outline, 'Topógrafo',
                    '${widget.survey.surveyorName} · ${widget.survey.surveyorAccess}'),
                _infoRow(Icons.calendar_today, 'Fecha',
                    formatDate(widget.survey.createdAt)),
                if (widget.survey.notes.isNotEmpty)
                  _infoRow(Icons.notes, 'Notas', widget.survey.notes),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ── Files section ────────────────────────────────────────────────
          Row(
            children: [
              const Text('Archivos', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const Spacer(),
              TextButton.icon(
                onPressed: _uploading ? null : _addFiles,
                icon: _uploading
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(value: _uploadProgress, strokeWidth: 2))
                    : const Icon(Icons.upload_file, size: 18),
                label: Text(_uploading
                    ? '${(_uploadProgress * 100).toStringAsFixed(0)}%'
                    : 'Subir archivos'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          StreamBuilder<List<SurveyFile>>(
            stream: context.read<AppProvider>().firebaseService.surveyFilesStream(widget.survey.id),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final files = snapshot.data ?? [];
              if (files.isEmpty) {
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(Icons.folder_open, size: 48, color: Colors.grey.shade300),
                        const SizedBox(height: 8),
                        const Text('Sin archivos adjuntos', style: TextStyle(color: AppTheme.textMuted)),
                      ],
                    ),
                  ),
                );
              }
              return Column(
                children: files.map((f) => _FileCard(file: f, surveyId: widget.survey.id)).toList(),
              );
            },
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: AppTheme.textMuted),
            const SizedBox(width: 8),
            Text('$label: ', style: const TextStyle(fontSize: 13, color: AppTheme.textMuted)),
            Expanded(child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500))),
          ],
        ),
      );
}

class _FileCard extends StatelessWidget {
  const _FileCard({required this.file, required this.surveyId});
  final SurveyFile file;
  final String surveyId;

  IconData get _icon {
    return switch (file.mimeType.toLowerCase()) {
      'pdf' => Icons.picture_as_pdf,
      'dwg' || 'dxf' => Icons.architecture,
      'xlsx' || 'xls' || 'csv' => Icons.table_chart,
      'jpg' || 'jpeg' || 'png' => Icons.image,
      _ => Icons.insert_drive_file,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(_icon, color: AppTheme.primaryBlue, size: 28),
        title: Text(file.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
        subtitle: Text(
          '${formatFileSize(file.size)} · ${file.uploadedAt != null ? formatDate(file.uploadedAt!) : ''}',
          style: const TextStyle(fontSize: 11),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.open_in_new, size: 18),
              onPressed: () async {
                await OpenFilex.open(file.downloadURL);
              },
              tooltip: 'Abrir',
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 18, color: AppTheme.accentRed),
              onPressed: () async {
                final provider = context.read<AppProvider>();
                await provider.firebaseService.deleteSurveyFile(surveyId, file.id);
                try {
                  await StorageService().deleteFile(file.storagePath);
                } catch (_) {}
              },
              tooltip: 'Eliminar',
            ),
          ],
        ),
      ),
    );
  }
}
