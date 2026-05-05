import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../providers/app_provider.dart';
import '../models/survey.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/categories.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, provider, _) {
        final project = provider.selectedProject;
        final surveys = provider.surveys;

        if (project == null) {
          return const Center(child: Text('Selecciona un proyecto en Configuración'));
        }

        final total = project.totalLength;
        final covered = provider.totalProgressiveCovered;
        final completion = provider.projectCompletionPercent;
        final byStatus = provider.surveyCountByStatus;
        final byCategory = provider.surveyCountByCategory;

        return RefreshIndicator(
          onRefresh: () async {},
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ── Project header card ──────────────────────────────────────
              _ProjectCard(project: project, surveys: surveys),
              const SizedBox(height: 16),

              // ── KPI row ────────────────────────────────────────────────
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.5,
                children: [
                  _KpiCard(
                    label: 'Levantamientos',
                    value: '${surveys.length}',
                    icon: Icons.assignment_outlined,
                    color: AppTheme.primaryBlue,
                  ),
                  _KpiCard(
                    label: 'Longitud cubierta',
                    value: '${covered.toStringAsFixed(3)} km',
                    icon: Icons.straighten,
                    color: AppTheme.accentGreen,
                  ),
                  _KpiCard(
                    label: 'Completados',
                    value: '${byStatus[SurveyStatus.completado.name] ?? 0}',
                    icon: Icons.check_circle_outline,
                    color: AppTheme.accentGreen,
                  ),
                  _KpiCard(
                    label: 'Avance total',
                    value: '${(completion * 100).toStringAsFixed(1)}%',
                    icon: Icons.trending_up,
                    color: AppTheme.accentOrange,
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ── Progress bar ────────────────────────────────────────────
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Avance por progresiva',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 4),
                      Text(
                        '${formatProgressive(project.startProgressive)} → ${formatProgressive(project.endProgressive)} · ${total.toStringAsFixed(3)} km total',
                        style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
                      ),
                      const SizedBox(height: 14),
                      _ProgressiveBar(surveys: surveys, project: project),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // ── Category pie + status bar ────────────────────────────────
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Por categoría',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 160,
                              child: byCategory.isEmpty
                                  ? const Center(child: Text('Sin datos', style: TextStyle(color: AppTheme.textMuted)))
                                  : PieChart(
                                      PieChartData(
                                        sections: byCategory.entries
                                            .map((e) => PieChartSectionData(
                                                  value: e.value.toDouble(),
                                                  color: AppTheme.getCategoryColor(e.key),
                                                  title: '${e.value}',
                                                  radius: 55,
                                                  titleStyle: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                                ))
                                            .toList(),
                                        sectionsSpace: 2,
                                        centerSpaceRadius: 30,
                                      ),
                                    ),
                            ),
                            const SizedBox(height: 8),
                            ...byCategory.entries.map((e) => Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 2),
                                  child: Row(
                                    children: [
                                      Container(width: 12, height: 12,
                                          decoration: BoxDecoration(
                                            color: AppTheme.getCategoryColor(e.key),
                                            borderRadius: BorderRadius.circular(3),
                                          )),
                                      const SizedBox(width: 6),
                                      Expanded(child: Text(e.key, style: const TextStyle(fontSize: 12))),
                                      Text('${e.value}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                )),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Por estado',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            const SizedBox(height: 12),
                            ...SurveyStatus.values.map((s) {
                              final count = byStatus[s.name] ?? 0;
                              final pct = surveys.isEmpty ? 0.0 : count / surveys.length;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(kStatusLabels[s.name] ?? s.label,
                                            style: const TextStyle(fontSize: 12)),
                                        Text('$count', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: pct,
                                        minHeight: 8,
                                        backgroundColor: const Color(0xFFE2E8F0),
                                        color: AppTheme.getStatusColor(s.name),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // ── Recent surveys ───────────────────────────────────────────
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Levantamientos recientes',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 8),
                      if (surveys.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(child: Text('No hay levantamientos aún', style: TextStyle(color: AppTheme.textMuted))),
                        )
                      else
                        ...surveys.take(5).map((s) => _RecentSurveyTile(survey: s)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 80),
            ],
          ),
        );
      },
    );
  }
}

// ── Sub-widgets ────────────────────────────────────────────────────────────────

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project, required this.surveys});
  final dynamic project;
  final List<Survey> surveys;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.primaryBlue, Color(0xFF1D4ED8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.terrain, color: Colors.white70, size: 18),
              const SizedBox(width: 6),
              const Text('PROYECTO ACTIVO', style: TextStyle(color: Colors.white70, fontSize: 11, letterSpacing: 1)),
            ],
          ),
          const SizedBox(height: 8),
          Text(project.name,
              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
          if ((project.location as String).isNotEmpty)
            Text(project.location, style: const TextStyle(color: Colors.white70, fontSize: 13)),
          const SizedBox(height: 12),
          Row(
            children: [
              _chip(formatProgressive(project.startProgressive as double), Icons.start),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward, color: Colors.white70, size: 14),
              const SizedBox(width: 8),
              _chip(formatProgressive(project.endProgressive as double), Icons.flag_outlined),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(String text, IconData icon) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.15),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 13),
            const SizedBox(width: 4),
            Text(text, style: const TextStyle(color: Colors.white, fontSize: 12)),
          ],
        ),
      );
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.label, required this.value, required this.icon, required this.color});
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, color: color, size: 20),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
              Text(label, style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProgressiveBar extends StatelessWidget {
  const _ProgressiveBar({required this.surveys, required this.project});
  final List<Survey> surveys;
  final dynamic project;

  @override
  Widget build(BuildContext context) {
    final total = (project.endProgressive as double) - (project.startProgressive as double);
    if (total <= 0) return const SizedBox();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return Column(
          children: [
            Stack(
              children: [
                // Background track
                Container(
                  height: 24,
                  width: width,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                // Survey segments
                ...surveys.map((s) {
                  final start = ((s.startProgressive - (project.startProgressive as double)) / total * width).clamp(0, width);
                  final end = ((s.endProgressive - (project.startProgressive as double)) / total * width).clamp(0, width);
                  return Positioned(
                    left: start.toDouble(),
                    child: Container(
                      height: 24,
                      width: (end - start).toDouble().clamp(4, double.infinity),
                      decoration: BoxDecoration(
                        color: AppTheme.getCategoryColor(s.category).withOpacity(0.8),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  );
                }),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(formatProgressive(project.startProgressive as double),
                    style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                Text(formatProgressive(project.endProgressive as double),
                    style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _RecentSurveyTile extends StatelessWidget {
  const _RecentSurveyTile({required this.survey});
  final Survey survey;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppTheme.getCategoryColor(survey.category).withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.terrain, color: AppTheme.getCategoryColor(survey.category), size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${survey.category} › ${survey.subcategory}',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                Text(
                  '${progressiveRange(survey.startProgressive, survey.endProgressive)} · ${survey.surveyorName}',
                  style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.getStatusColor(survey.status.name).withOpacity(0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              survey.status.label,
              style: TextStyle(
                  fontSize: 10,
                  color: AppTheme.getStatusColor(survey.status.name),
                  fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
