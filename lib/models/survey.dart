import 'package:cloud_firestore/cloud_firestore.dart';

enum SurveyStatus { pendiente, en_progreso, completado, revisado }

extension SurveyStatusX on SurveyStatus {
  String get label {
    switch (this) {
      case SurveyStatus.pendiente: return 'Pendiente';
      case SurveyStatus.en_progreso: return 'En progreso';
      case SurveyStatus.completado: return 'Completado';
      case SurveyStatus.revisado: return 'Revisado';
    }
  }
}

class Survey {
  final String id;
  final String projectId;
  final String surveyorId;
  final String surveyorName;
  final String surveyorAccess;
  final String category;
  final String subcategory;
  final double startProgressive;
  final double endProgressive;
  final String notes;
  final SurveyStatus status;
  final int fileCount;
  final DateTime createdAt;

  const Survey({
    required this.id,
    required this.projectId,
    required this.surveyorId,
    required this.surveyorName,
    this.surveyorAccess = 'Topógrafo',
    required this.category,
    required this.subcategory,
    required this.startProgressive,
    required this.endProgressive,
    this.notes = '',
    this.status = SurveyStatus.pendiente,
    this.fileCount = 0,
    required this.createdAt,
  });

  double get length => endProgressive - startProgressive;

  factory Survey.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final statusStr = data['status'] ?? 'pendiente';
    final status = SurveyStatus.values.firstWhere(
      (s) => s.name == statusStr,
      orElse: () => SurveyStatus.pendiente,
    );
    return Survey(
      id: doc.id,
      projectId: data['projectId'] ?? '',
      surveyorId: data['surveyorId'] ?? '',
      surveyorName: data['surveyorName'] ?? '',
      surveyorAccess: data['surveyorAccess'] ?? 'Topógrafo',
      category: data['category'] ?? '',
      subcategory: data['subcategory'] ?? '',
      startProgressive: (data['startProgressive'] ?? 0).toDouble(),
      endProgressive: (data['endProgressive'] ?? 0).toDouble(),
      notes: data['notes'] ?? '',
      status: status,
      fileCount: data['fileCount'] ?? 0,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'projectId': projectId,
        'surveyorId': surveyorId,
        'surveyorName': surveyorName,
        'surveyorAccess': surveyorAccess,
        'category': category,
        'subcategory': subcategory,
        'startProgressive': startProgressive,
        'endProgressive': endProgressive,
        'notes': notes,
        'status': status.name,
        'fileCount': fileCount,
        'createdAt': FieldValue.serverTimestamp(),
      };

  Survey copyWith({
    SurveyStatus? status,
    int? fileCount,
    String? notes,
  }) =>
      Survey(
        id: id,
        projectId: projectId,
        surveyorId: surveyorId,
        surveyorName: surveyorName,
        surveyorAccess: surveyorAccess,
        category: category,
        subcategory: subcategory,
        startProgressive: startProgressive,
        endProgressive: endProgressive,
        notes: notes ?? this.notes,
        status: status ?? this.status,
        fileCount: fileCount ?? this.fileCount,
        createdAt: createdAt,
      );
}

class SurveyFile {
  final String id;
  final String name;
  final String originalName;
  final String downloadURL;
  final String storagePath;
  final int size;
  final String mimeType;
  final DateTime uploadedAt;

  const SurveyFile({
    required this.id,
    required this.name,
    required this.originalName,
    required this.downloadURL,
    required this.storagePath,
    required this.size,
    required this.mimeType,
    required this.uploadedAt,
  });

  factory SurveyFile.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return SurveyFile(
      id: doc.id,
      name: data['name'] ?? '',
      originalName: data['originalName'] ?? '',
      downloadURL: data['downloadURL'] ?? '',
      storagePath: data['storagePath'] ?? '',
      size: data['size'] ?? 0,
      mimeType: data['mimeType'] ?? '',
      uploadedAt: (data['uploadedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'name': name,
        'originalName': originalName,
        'downloadURL': downloadURL,
        'storagePath': storagePath,
        'size': size,
        'mimeType': mimeType,
        'uploadedAt': FieldValue.serverTimestamp(),
      };
}
