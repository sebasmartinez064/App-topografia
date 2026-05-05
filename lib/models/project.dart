import 'package:cloud_firestore/cloud_firestore.dart';

class Project {
  final String id;
  final String name;
  final String description;
  final String location;
  final double startProgressive;
  final double endProgressive;
  final DateTime createdAt;

  const Project({
    required this.id,
    required this.name,
    this.description = '',
    this.location = '',
    required this.startProgressive,
    required this.endProgressive,
    required this.createdAt,
  });

  double get totalLength => endProgressive - startProgressive;

  factory Project.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Project(
      id: doc.id,
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      location: data['location'] ?? '',
      startProgressive: (data['startProgressive'] ?? 0).toDouble(),
      endProgressive: (data['endProgressive'] ?? 0).toDouble(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'name': name,
        'description': description,
        'location': location,
        'startProgressive': startProgressive,
        'endProgressive': endProgressive,
        'createdAt': FieldValue.serverTimestamp(),
      };

  Project copyWith({
    String? name,
    String? description,
    String? location,
    double? startProgressive,
    double? endProgressive,
  }) =>
      Project(
        id: id,
        name: name ?? this.name,
        description: description ?? this.description,
        location: location ?? this.location,
        startProgressive: startProgressive ?? this.startProgressive,
        endProgressive: endProgressive ?? this.endProgressive,
        createdAt: createdAt,
      );
}
