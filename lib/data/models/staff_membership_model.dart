import 'package:cloud_firestore/cloud_firestore.dart';

class StaffMembershipModel {
  final String id;
  final String userId;
  final String businessId;
  final String? businessName;
  final String staffRole;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  StaffMembershipModel({
    required this.id,
    required this.userId,
    required this.businessId,
    this.businessName,
    this.staffRole = 'staff',
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'businessId': businessId,
      'businessName': businessName,
      'staffRole': staffRole,
      'isActive': isActive,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  factory StaffMembershipModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return StaffMembershipModel(
      id: doc.id,
      userId: data['userId'] ?? '',
      businessId: data['businessId'] ?? '',
      businessName: data['businessName'] as String?,
      staffRole: data['staffRole'] ?? 'staff',
      isActive: data['isActive'] ?? true,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  factory StaffMembershipModel.fromMap(Map<String, dynamic> map) {
    return StaffMembershipModel(
      id: map['id'] ?? '',
      userId: map['userId'] ?? '',
      businessId: map['businessId'] ?? '',
      businessName: map['businessName'] as String?,
      staffRole: map['staffRole'] ?? 'staff',
      isActive: map['isActive'] ?? true,
      createdAt: map['createdAt'] is DateTime
          ? map['createdAt']
          : DateTime.parse(
              map['createdAt'] ?? DateTime.now().toIso8601String()),
      updatedAt: map['updatedAt'] is DateTime
          ? map['updatedAt']
          : DateTime.parse(
              map['updatedAt'] ?? DateTime.now().toIso8601String()),
    );
  }

  StaffMembershipModel copyWith({
    String? id,
    String? userId,
    String? businessId,
    String? businessName,
    String? staffRole,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return StaffMembershipModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      businessId: businessId ?? this.businessId,
      businessName: businessName ?? this.businessName,
      staffRole: staffRole ?? this.staffRole,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
