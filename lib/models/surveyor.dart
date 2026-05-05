import 'package:cloud_firestore/cloud_firestore.dart';

class Surveyor {
  final String id;
  final String name;
  final String accessLevel;
  final DateTime createdAt;

  const Surveyor({
    required this.id,
    required this.name,
    this.accessLevel = 'Topógrafo',
    required this.createdAt,
  });

  factory Surveyor.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Surveyor(
      id: doc.id,
      name: data['name'] ?? '',
      accessLevel: data['accessLevel'] ?? 'Topógrafo',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'name': name,
        'accessLevel': accessLevel,
        'createdAt': FieldValue.serverTimestamp(),
      };
}
