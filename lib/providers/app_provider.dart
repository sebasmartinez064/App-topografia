import 'dart:async';
import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../models/project.dart';
import '../models/survey.dart';
import '../models/surveyor.dart';
import '../services/firebase_service.dart';

class AppProvider extends ChangeNotifier {
  final FirebaseService _svc = FirebaseService();

  // ─── Connectivity ─────────────────────────────────────────────────────────
  bool _isOnline = true;
  bool get isOnline => _isOnline;

  StreamSubscription? _connectivitySub;

  // ─── Selected project ──────────────────────────────────────────────────────
  Project? _selectedProject;
  Project? get selectedProject => _selectedProject;

  void selectProject(Project p) {
    _selectedProject = p;
    _subscribeSurveys();
    notifyListeners();
  }

  // ─── Projects ──────────────────────────────────────────────────────────────
  List<Project> _projects = [];
  List<Project> get projects => _projects;
  StreamSubscription? _projectsSub;

  // ─── Surveyors ──────────────────────────────────────────────────────────────
  List<Surveyor> _surveyors = [];
  List<Surveyor> get surveyors => _surveyors;
  StreamSubscription? _surveyorsSub;

  // ─── Surveys ───────────────────────────────────────────────────────────────
  List<Survey> _surveys = [];
  List<Survey> get surveys => _surveys;
  StreamSubscription? _surveysSub;

  // ─── Selected surveyor ────────────────────────────────────────────────────
  Surveyor? _currentSurveyor;
  Surveyor? get currentSurveyor => _currentSurveyor;

  void setCurrentSurveyor(Surveyor s) {
    _currentSurveyor = s;
    notifyListeners();
  }

  // ─── Init ─────────────────────────────────────────────────────────────────
  void init() {
    _connectivitySub = Connectivity().onConnectivityChanged.listen((result) {
      _isOnline = result.any((r) => r != ConnectivityResult.none);
      notifyListeners();
    });

    _projectsSub = _svc.projectsStream().listen((data) {
      _projects = data;
      if (_selectedProject == null && data.isNotEmpty) {
        _selectedProject = data.first;
        _subscribeSurveys();
      }
      notifyListeners();
    });

    _surveyorsSub = _svc.surveyorsStream().listen((data) {
      _surveyors = data;
      notifyListeners();
    });
  }

  void _subscribeSurveys() {
    _surveysSub?.cancel();
    final pid = _selectedProject?.id;
    if (pid == null) return;
    _surveysSub = _svc.surveysStream(pid).listen((data) {
      _surveys = data;
      notifyListeners();
    });
  }

  // ─── Dashboard stats ───────────────────────────────────────────────────────
  Map<String, int> get surveyCountByCategory {
    final map = <String, int>{};
    for (final s in _surveys) {
      map[s.category] = (map[s.category] ?? 0) + 1;
    }
    return map;
  }

  Map<String, int> get surveyCountByStatus {
    final map = <String, int>{};
    for (final s in _surveys) {
      map[s.status.name] = (map[s.status.name] ?? 0) + 1;
    }
    return map;
  }

  double get totalProgressiveCovered {
    return _surveys.fold(0.0, (sum, s) => sum + s.length);
  }

  double get projectCompletionPercent {
    if (_selectedProject == null) return 0;
    final total = _selectedProject!.totalLength;
    if (total <= 0) return 0;
    final completed = _surveys
        .where((s) => s.status == SurveyStatus.completado || s.status == SurveyStatus.revisado)
        .fold(0.0, (sum, s) => sum + s.length);
    return (completed / total).clamp(0.0, 1.0);
  }

  // ─── CRUD wrappers ─────────────────────────────────────────────────────────
  Future<String> addProject(Project project) => _svc.addProject(project);
  Future<void> updateProject(String id, Map<String, dynamic> data) =>
      _svc.updateProject(id, data);

  Future<String> addSurveyor(Surveyor surveyor) => _svc.addSurveyor(surveyor);
  Future<void> deleteSurveyor(String id) => _svc.deleteSurveyor(id);

  Future<String> addSurvey(Survey survey) => _svc.addSurvey(survey);
  Future<void> updateSurvey(String id, Map<String, dynamic> data) =>
      _svc.updateSurvey(id, data);
  Future<void> deleteSurvey(String id) => _svc.deleteSurvey(id);

  FirebaseService get firebaseService => _svc;

  @override
  void dispose() {
    _connectivitySub?.cancel();
    _projectsSub?.cancel();
    _surveyorsSub?.cancel();
    _surveysSub?.cancel();
    super.dispose();
  }
}
