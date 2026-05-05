import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/project.dart';
import '../models/survey.dart';
import '../models/surveyor.dart';

class FirebaseService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ─── Projects ───────────────────────────────────────────────────────────────
  Stream<List<Project>> projectsStream() => _db
      .collection('projects')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(Project.fromFirestore).toList());

  Future<String> addProject(Project project) async {
    final ref = await _db.collection('projects').add(project.toFirestore());
    return ref.id;
  }

  Future<void> updateProject(String id, Map<String, dynamic> data) =>
      _db.collection('projects').doc(id).update(data);

  Future<void> deleteProject(String id) =>
      _db.collection('projects').doc(id).delete();

  // ─── Surveyors ───────────────────────────────────────────────────────────────
  Stream<List<Surveyor>> surveyorsStream() => _db
      .collection('surveyors')
      .orderBy('name')
      .snapshots()
      .map((s) => s.docs.map(Surveyor.fromFirestore).toList());

  Future<String> addSurveyor(Surveyor surveyor) async {
    final ref = await _db.collection('surveyors').add(surveyor.toFirestore());
    return ref.id;
  }

  Future<void> deleteSurveyor(String id) =>
      _db.collection('surveyors').doc(id).delete();

  // ─── Surveys ─────────────────────────────────────────────────────────────────
  Stream<List<Survey>> surveysStream(String projectId) => _db
      .collection('surveys')
      .where('projectId', isEqualTo: projectId)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(Survey.fromFirestore).toList());

  Future<String> addSurvey(Survey survey) async {
    final ref = await _db.collection('surveys').add(survey.toFirestore());
    return ref.id;
  }

  Future<void> updateSurvey(String id, Map<String, dynamic> data) =>
      _db.collection('surveys').doc(id).update(data);

  Future<void> deleteSurvey(String id) =>
      _db.collection('surveys').doc(id).delete();

  // ─── Survey Files (sub-collection) ───────────────────────────────────────────
  Stream<List<SurveyFile>> surveyFilesStream(String surveyId) => _db
      .collection('surveys')
      .doc(surveyId)
      .collection('files')
      .orderBy('uploadedAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(SurveyFile.fromFirestore).toList());

  Future<String> addSurveyFile(String surveyId, SurveyFile file) async {
    final ref = await _db
        .collection('surveys')
        .doc(surveyId)
        .collection('files')
        .add(file.toFirestore());
    // Increment file count
    await _db.collection('surveys').doc(surveyId).update({
      'fileCount': FieldValue.increment(1),
    });
    return ref.id;
  }

  Future<void> deleteSurveyFile(String surveyId, String fileId) async {
    await _db
        .collection('surveys')
        .doc(surveyId)
        .collection('files')
        .doc(fileId)
        .delete();
    await _db.collection('surveys').doc(surveyId).update({
      'fileCount': FieldValue.increment(-1),
    });
  }
}
