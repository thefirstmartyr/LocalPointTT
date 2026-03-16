import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/business_model.dart';
import '../models/staff_membership_model.dart';
import '../services/firebase_service.dart';

class StaffRepository {
  final FirebaseFirestore _firestore = FirebaseService.firestore;
  final String _collection = 'business_staff';

  Future<List<StaffMembershipModel>> getActiveMembershipsForUser(
      String userId) async {
    try {
      final querySnapshot = await _firestore
          .collection(_collection)
          .where('userId', isEqualTo: userId)
          .where('isActive', isEqualTo: true)
          .get();

      final memberships = querySnapshot.docs
          .map((doc) => StaffMembershipModel.fromFirestore(doc))
          .toList();

      return _attachBusinessDetails(memberships);
    } catch (e) {
      throw Exception('Failed to get staff memberships: $e');
    }
  }

  Future<StaffMembershipModel?> getActiveMembershipForBusiness(
    String userId,
    String businessId,
  ) async {
    try {
      final querySnapshot = await _firestore
          .collection(_collection)
          .where('userId', isEqualTo: userId)
          .where('businessId', isEqualTo: businessId)
          .where('isActive', isEqualTo: true)
          .limit(1)
          .get();

      if (querySnapshot.docs.isEmpty) {
        return null;
      }

      final memberships = await _attachBusinessDetails([
        StaffMembershipModel.fromFirestore(querySnapshot.docs.first),
      ]);

      if (memberships.isEmpty) {
        return null;
      }

      return memberships.first;
    } catch (e) {
      throw Exception('Failed to get staff membership: $e');
    }
  }

  Future<List<StaffMembershipModel>> _attachBusinessDetails(
    List<StaffMembershipModel> memberships,
  ) async {
    final hydratedMemberships = <StaffMembershipModel>[];

    for (final membership in memberships) {
      final business = await _getBusinessById(membership.businessId);
      if (business == null || !business.isActive) {
        continue;
      }

      hydratedMemberships.add(
        membership.copyWith(
          businessName: membership.businessName ?? business.name,
        ),
      );
    }

    hydratedMemberships.sort((a, b) {
      final left = (a.businessName ?? a.businessId).toLowerCase();
      final right = (b.businessName ?? b.businessId).toLowerCase();
      return left.compareTo(right);
    });

    return hydratedMemberships;
  }

  Future<BusinessModel?> _getBusinessById(String businessId) async {
    final doc = await _firestore.collection('businesses').doc(businessId).get();
    if (!doc.exists) {
      return null;
    }

    return BusinessModel.fromFirestore(doc);
  }

  // Get all staff members for a business (owner use)
  Future<List<StaffMembershipModel>> getStaffForBusiness(
      String businessId) async {
    try {
      final querySnapshot = await _firestore
          .collection(_collection)
          .where('businessId', isEqualTo: businessId)
          .get();

      return querySnapshot.docs
          .map((doc) => StaffMembershipModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Failed to get staff for business: $e');
    }
  }

  // Add a staff member to a business
  Future<String> addStaffMember({
    required String userId,
    required String businessId,
    required String businessName,
    String staffRole = 'staff',
  }) async {
    try {
      // Check if already a member
      final existing = await _firestore
          .collection(_collection)
          .where('userId', isEqualTo: userId)
          .where('businessId', isEqualTo: businessId)
          .limit(1)
          .get();

      if (existing.docs.isNotEmpty) {
        // Reactivate if inactive
        final doc = existing.docs.first;
        await doc.reference.update({
          'isActive': true,
          'updatedAt': Timestamp.now(),
        });
        return doc.id;
      }

      final now = Timestamp.now();
      final docRef = await _firestore.collection(_collection).add({
        'userId': userId,
        'businessId': businessId,
        'businessName': businessName,
        'staffRole': staffRole,
        'isActive': true,
        'createdAt': now,
        'updatedAt': now,
      });
      return docRef.id;
    } catch (e) {
      throw Exception('Failed to add staff member: $e');
    }
  }

  // Deactivate a staff member
  Future<void> deactivateStaffMember(String docId) async {
    try {
      await _firestore.collection(_collection).doc(docId).update({
        'isActive': false,
        'updatedAt': Timestamp.now(),
      });
    } catch (e) {
      throw Exception('Failed to deactivate staff member: $e');
    }
  }
}
