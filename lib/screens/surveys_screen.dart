import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../models/survey.dart';
import '../utils/app_theme.dart';
import '../utils/categories.dart';
import '../utils/formatters.dart';
import 'survey_detail_screen.dart';

class SurveysScreen extends StatefulWidget {
  const SurveysScreen({super.key});

  @override
  State<SurveysScreen> createState() => _SurveysScreenState();
}

class _SurveysScreenState extends State<SurveysScreen> {
  String? _filterCategory;
  String? _filterStatus;
  String _searchQuery = '';
  bool _showFolderView = true;

  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, provider, _) {
        var surveys = provider.surveys;

        // Apply filters
        if (_filterCategory != null) surveys = surveys.where((s) => s.category == _filterCategory).toList();
        if (_filterStatus != null) surveys = surveys.where((s) => s.status.name == _filterStatus).toList();
        if (_searchQuery.isNotEmpty) {
          final q = _searchQuery.toLowerCase();
          surveys = surveys.where((s) =>
              s.category.toLowerCase().contains(q) ||
              s.subcategory.toLowerCase().contains(q) ||
              s.surveyorName.toLowerCase().contains(q)).toList();
        }

        return Column(
          children: [
            // ── Filter bar ─────────────────────────────────────────────────
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          onChanged: (v) => setState(() => _searchQuery = v),
                          decoration: const InputDecoration(
                            hintText: 'Buscar levantamientos...',
                            prefixIcon: Icon(Icons.search, size: 20),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: Icon(_showFolderView ? Icons.view_list : Icons.folder_open),
                        onPressed: () => setState(() => _showFolderView = !_showFolderView),
                        tooltip: _showFolderView ? 'Vista lista' : 'Vista carpetas',
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _FilterChip(
                          label: 'Todas',
                          selected: _filterCategory == null && _filterStatus == null,
                          onTap: () => setState(() { _filterCategory = null; _filterStatus = null; }),
                        ),
                        const SizedBox(width: 6),
                        ...AppCategories.categories.map((c) => Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: _FilterChip(
                                label: c,
                                selected: _filterCategory == c,
                                color: AppTheme.getCategoryColor(c),
                                onTap: () => setState(() => _filterCategory = _filterCategory == c ? null : c),
                              ),
                            )),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // ── Content ─────────────────────────────────────────────────────
            Expanded(
              child: surveys.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.folder_open, size: 64, color: AppTheme.textMuted),
                          SizedBox(height: 12),
                          Text('No hay levantamientos', style: TextStyle(color: AppTheme.textMuted, fontSize: 16)),
                          SizedBox(height: 4),
                          Text('Usa el botón + para agregar uno', style: TextStyle(color: AppTheme.textMuted, fontSize: 13)),
                        ],
                      ),
                    )
                  : _showFolderView
                      ? _FolderView(surveys: surveys)
                      : _ListView(surveys: surveys),
            ),
          ],
        );
      },
    );
  }
}

// ─── Folder view ──────────────────────────────────────────────────────────────

class _FolderView extends StatelessWidget {
  const _FolderView({required this.surveys});
  final List<Survey> surveys;

  @override
  Widget build(BuildContext context) {
    // Group by category → subcategory
    final tree = <String, Map<String, List<Survey>>>{};
    for (final s in surveys) {
      tree.putIfAbsent(s.category, () => {});
      tree[s.category]!.putIfAbsent(s.subcategory, () => []);
      tree[s.category]![s.subcategory]!.add(s);
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: tree.length,
      itemBuilder: (context, i) {
        final category = tree.keys.elementAt(i);
        final subcats = tree[category]!;
        return _CategoryFolder(category: category, subcategories: subcats);
      },
    );
  }
}

class _CategoryFolder extends StatefulWidget {
  const _CategoryFolder({required this.category, required this.subcategories});
  final String category;
  final Map<String, List<Survey>> subcategories;

  @override
  State<_CategoryFolder> createState() => _CategoryFolderState();
}

class _CategoryFolderState extends State<_CategoryFolder> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.getCategoryColor(widget.category);
    final total = widget.subcategories.values.fold<int>(0, (s, l) => s + l.length);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(12), topRight: Radius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(_expanded ? Icons.folder_open : Icons.folder, color: color, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(widget.category,
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: color)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                    child: Text('$total', style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(width: 4),
                  Icon(_expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down, color: AppTheme.textMuted),
                ],
              ),
            ),
          ),
          if (_expanded)
            ...widget.subcategories.entries.map((entry) {
              return _SubcategoryFolder(
                  category: widget.category, subcategory: entry.key, surveys: entry.value);
            }),
        ],
      ),
    );
  }
}

class _SubcategoryFolder extends StatefulWidget {
  const _SubcategoryFolder({required this.category, required this.subcategory, required this.surveys});
  final String category;
  final String subcategory;
  final List<Survey> surveys;

  @override
  State<_SubcategoryFolder> createState() => _SubcategoryFolderState();
}

class _SubcategoryFolderState extends State<_SubcategoryFolder> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.getCategoryColor(widget.category);
    return Column(
      children: [
        const Divider(height: 1, indent: 16),
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(44, 10, 14, 10),
            child: Row(
              children: [
                Icon(Icons.subdirectory_arrow_right, size: 16, color: color.withOpacity(0.6)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(widget.subcategory,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                ),
                Text('${widget.surveys.length}', style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(width: 4),
                Icon(_expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                    size: 16, color: AppTheme.textMuted),
              ],
            ),
          ),
        ),
        if (_expanded)
          ...widget.surveys.map((s) => _SurveyTileInFolder(survey: s)),
      ],
    );
  }
}

class _SurveyTileInFolder extends StatelessWidget {
  const _SurveyTileInFolder({required this.survey});
  final Survey survey;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => Navigator.push(context,
          MaterialPageRoute(builder: (_) => SurveyDetailScreen(survey: survey))),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(68, 8, 16, 8),
        child: Row(
          children: [
            const Icon(Icons.description_outlined, size: 16, color: AppTheme.textMuted),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(progressiveRange(survey.startProgressive, survey.endProgressive),
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  Text('${survey.surveyorName} · ${survey.fileCount} archivo(s)',
                      style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppTheme.getStatusColor(survey.status.name).withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                survey.status.label,
                style: TextStyle(fontSize: 10, color: AppTheme.getStatusColor(survey.status.name), fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── List view ────────────────────────────────────────────────────────────────

class _ListView extends StatelessWidget {
  const _ListView({required this.surveys});
  final List<Survey> surveys;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: surveys.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final s = surveys[i];
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: AppTheme.getCategoryColor(s.category).withOpacity(0.12),
              child: Icon(Icons.terrain, color: AppTheme.getCategoryColor(s.category), size: 20),
            ),
            title: Text('${s.category} › ${s.subcategory}',
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            subtitle: Text(
              '${progressiveRange(s.startProgressive, s.endProgressive)} · ${s.surveyorName}',
              style: const TextStyle(fontSize: 11),
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppTheme.getStatusColor(s.status.name).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(s.status.label,
                      style: TextStyle(
                          fontSize: 10,
                          color: AppTheme.getStatusColor(s.status.name),
                          fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 4),
                Text('${s.fileCount} archivos', style: const TextStyle(fontSize: 10, color: AppTheme.textMuted)),
              ],
            ),
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => SurveyDetailScreen(survey: s))),
          ),
        );
      },
    );
  }
}

// ─── Filter chip ──────────────────────────────────────────────────────────────

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap, this.color});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppTheme.primaryBlue;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? c : c.withOpacity(0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? c : Colors.transparent),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 12,
                color: selected ? Colors.white : c,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal)),
      ),
    );
  }
}
