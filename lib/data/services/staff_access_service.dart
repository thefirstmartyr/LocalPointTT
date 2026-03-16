import 'package:firebase_auth/firebase_auth.dart';

import '../models/staff_membership_model.dart';
import '../repositories/business_repository.dart';
import '../repositories/staff_repository.dart';

enum StaffAccessDecisionStatus {
  unauthenticated,
  unauthorized,
  businessSelectionRequired,
  authorized,
}

class StaffAccessDecision {
  final StaffAccessDecisionStatus status;
  final StaffMembershipModel? selectedMembership;
  final List<StaffMembershipModel> memberships;

  const StaffAccessDecision({
    required this.status,
    this.selectedMembership,
    this.memberships = const [],
  });
}

class StaffAccessService {
  StaffAccessService._();

  static final StaffAccessService instance = StaffAccessService._();
  static const bool isBusinessScopedAuthorizationEnabled = true;

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final StaffRepository _staffRepository = StaffRepository();
  final BusinessRepository _businessRepository = BusinessRepository();

  StaffMembershipModel? _selectedMembership;
  String? _selectedUserId;
  List<StaffMembershipModel>? _cachedMemberships;
  String? _cachedUserId;

  void clearSelection() {
    _selectedMembership = null;
    _selectedUserId = null;
    _cachedMemberships = null;
    _cachedUserId = null;
  }

  Future<List<StaffMembershipModel>> getActiveMembershipsForCurrentUser({
    bool refresh = false,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      clearSelection();
      return const [];
    }

    if (!isBusinessScopedAuthorizationEnabled) {
      clearSelection();
      return const [];
    }

    if (!refresh && _cachedMemberships != null && _cachedUserId == user.uid) {
      return _cachedMemberships!;
    }

    final explicitMemberships =
        await _staffRepository.getActiveMembershipsForUser(user.uid);
    final ownedBusinesses = await _businessRepository.getBusinessesByOwner(
      user.uid,
    );

    final membershipsByBusinessId = <String, StaffMembershipModel>{
      for (final membership in explicitMemberships)
        membership.businessId: membership,
    };

    final now = DateTime.now();
    for (final business in ownedBusinesses.where((b) => b.isActive)) {
      membershipsByBusinessId.putIfAbsent(
        business.id,
        () => StaffMembershipModel(
          id: 'owner:${business.id}:${user.uid}',
          userId: user.uid,
          businessId: business.id,
          businessName: business.name,
          staffRole: 'owner',
          isActive: true,
          createdAt: business.createdAt,
          updatedAt: now,
        ),
      );
    }

    final memberships = membershipsByBusinessId.values.toList()
      ..sort((a, b) {
        final aName = (a.businessName ?? a.businessId).toLowerCase();
        final bName = (b.businessName ?? b.businessId).toLowerCase();
        return aName.compareTo(bName);
      });

    _cachedMemberships = memberships;
    _cachedUserId = user.uid;

    if (_selectedMembership != null && _selectedUserId == user.uid) {
      final refreshedSelection = memberships.where(
        (membership) =>
            membership.businessId == _selectedMembership!.businessId,
      );

      _selectedMembership =
          refreshedSelection.isNotEmpty ? refreshedSelection.first : null;
      if (_selectedMembership == null) {
        _selectedUserId = null;
      }
    }

    return memberships;
  }

  Future<StaffMembershipModel?> getSelectedMembership({
    bool refresh = false,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      clearSelection();
      return null;
    }

    if (!isBusinessScopedAuthorizationEnabled) {
      clearSelection();
      return null;
    }

    final memberships =
        await getActiveMembershipsForCurrentUser(refresh: refresh);
    if (memberships.isEmpty) {
      return null;
    }

    if (_selectedMembership != null && _selectedUserId == user.uid) {
      final matchingMemberships = memberships.where(
        (membership) =>
            membership.businessId == _selectedMembership!.businessId,
      );

      if (matchingMemberships.isNotEmpty) {
        _selectedMembership = matchingMemberships.first;
        return _selectedMembership;
      }

      _selectedMembership = null;
      _selectedUserId = null;
    }

    if (memberships.length == 1) {
      _selectedMembership = memberships.first;
      _selectedUserId = user.uid;
      return _selectedMembership;
    }

    return null;
  }

  Future<void> selectMembership(StaffMembershipModel membership) async {
    final user = _auth.currentUser;
    if (user == null || user.uid != membership.userId) {
      throw Exception('Cannot select a staff business for a different user.');
    }

    _selectedMembership = membership;
    _selectedUserId = user.uid;
  }

  Future<StaffAccessDecision> getCurrentAccessDecision({
    bool refresh = false,
  }) async {
    if (_auth.currentUser == null) {
      return const StaffAccessDecision(
        status: StaffAccessDecisionStatus.unauthenticated,
      );
    }

    if (!isBusinessScopedAuthorizationEnabled) {
      return const StaffAccessDecision(
        status: StaffAccessDecisionStatus.authorized,
      );
    }

    final memberships =
        await getActiveMembershipsForCurrentUser(refresh: refresh);
    if (memberships.isEmpty) {
      return const StaffAccessDecision(
        status: StaffAccessDecisionStatus.unauthorized,
      );
    }

    final selectedMembership = await getSelectedMembership(refresh: refresh);
    if (selectedMembership != null) {
      return StaffAccessDecision(
        status: StaffAccessDecisionStatus.authorized,
        selectedMembership: selectedMembership,
        memberships: memberships,
      );
    }

    return StaffAccessDecision(
      status: StaffAccessDecisionStatus.businessSelectionRequired,
      memberships: memberships,
    );
  }
}
