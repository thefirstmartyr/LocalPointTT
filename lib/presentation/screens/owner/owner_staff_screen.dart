import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../data/models/business_model.dart';
import '../../../data/models/staff_membership_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/repositories/business_repository.dart';
import '../../../data/repositories/staff_repository.dart';
import '../../../data/repositories/user_repository.dart';

/// Screen for business owners to manage which users have staff access.
/// Owners can add staff by email and deactivate existing staff members.
class OwnerStaffScreen extends StatefulWidget {
  const OwnerStaffScreen({super.key});

  @override
  State<OwnerStaffScreen> createState() => _OwnerStaffScreenState();
}

class _OwnerStaffScreenState extends State<OwnerStaffScreen> {
  final BusinessRepository _businessRepo = BusinessRepository();
  final StaffRepository _staffRepo = StaffRepository();
  final UserRepository _userRepo = UserRepository();

  BusinessModel? _selectedBusiness;
  List<BusinessModel> _ownedBusinesses = [];
  List<StaffMembershipModel> _staffMembers = [];
  Map<String, UserModel> _staffUsersById = {};

  bool _loadingBusinesses = true;
  bool _loadingStaff = false;
  String? _error;

  Future<void> _exitScreen() async {
    if (!mounted) {
      return;
    }

    final popped = await Navigator.of(context).maybePop();
    if (popped) {
      return;
    }

    if (!mounted) {
      return;
    }

    Navigator.of(context).pushReplacementNamed(AppRoutes.home);
  }

  @override
  void initState() {
    super.initState();
    _loadOwnedBusinesses();
  }

  Future<void> _loadOwnedBusinesses() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      setState(() {
        _loadingBusinesses = false;
        _error = 'Not signed in';
      });
      return;
    }

    try {
      final businesses = await _businessRepo.getBusinessesByOwner(uid);
      setState(() {
        _ownedBusinesses = businesses;
        _loadingBusinesses = false;
        if (businesses.isNotEmpty) {
          _selectedBusiness = businesses.first;
        }
      });

      if (_selectedBusiness != null) {
        await _loadStaff(_selectedBusiness!.id);
      }
    } catch (e) {
      setState(() {
        _loadingBusinesses = false;
        _error = 'Failed to load businesses: $e';
      });
    }
  }

  Future<void> _loadStaff(String businessId) async {
    setState(() => _loadingStaff = true);
    try {
      final staff = await _staffRepo.getStaffForBusiness(businessId);
      final usersById = <String, UserModel>{};
      for (final member in staff) {
        final user = await _userRepo.getUserById(member.userId);
        if (user != null) {
          usersById[member.userId] = user;
        }
      }

      setState(() {
        _staffMembers = staff;
        _staffUsersById = usersById;
        _loadingStaff = false;
      });
    } catch (e) {
      setState(() {
        _loadingStaff = false;
        _error = 'Failed to load staff: $e';
      });
    }
  }

  Future<void> _addStaffByEmail() async {
    final business = _selectedBusiness;
    if (business == null) return;

    String emailInput = '';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Staff Member'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('For: ${business.name}'),
            const SizedBox(height: AppDimensions.spacingM),
            TextFormField(
              keyboardType: TextInputType.emailAddress,
              autofocus: true,
              onChanged: (value) => emailInput = value,
              decoration: const InputDecoration(
                labelText: 'Staff Email',
                prefixIcon: Icon(Icons.email_outlined),
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Add'),
          ),
        ],
      ),
    );

    final email = emailInput.trim();
    if (confirmed != true) return;

    if (email.isEmpty) return;

    try {
      final user = await _userRepo.getUserByEmail(email);
      if (user == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No user found with email "$email"'),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }

      await _staffRepo.addStaffMember(
        userId: user.id,
        businessId: business.id,
        businessName: business.name,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${user.firstName} ${user.lastName} added as staff',
          ),
          backgroundColor: AppColors.success,
        ),
      );
      await _loadStaff(business.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to add staff: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _toggleStaff(StaffMembershipModel member) async {
    final business = _selectedBusiness;
    if (business == null) return;

    final action = member.isActive ? 'Deactivate' : 'Reactivate';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$action Staff Member'),
        content: Text(
          '$action staff access for user ${member.userId}?\n\n'
          '${member.isActive ? 'They will no longer be able to sign in as staff.' : 'They will regain staff access.'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: member.isActive
                ? FilledButton.styleFrom(backgroundColor: AppColors.error)
                : null,
            child: Text(action),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      if (member.isActive) {
        await _staffRepo.deactivateStaffMember(member.id);
      } else {
        // Re-add (reactivates via addStaffMember)
        await _staffRepo.addStaffMember(
          userId: member.userId,
          businessId: business.id,
          businessName: business.name,
        );
      }
      await _loadStaff(business.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update staff: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Staff'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: _exitScreen,
        ),
        actions: [
          if (_selectedBusiness != null)
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () => _loadStaff(_selectedBusiness!.id),
            ),
        ],
      ),
      floatingActionButton: _selectedBusiness != null
          ? FloatingActionButton.extended(
              onPressed: _addStaffByEmail,
              icon: const Icon(Icons.person_add),
              label: const Text('Add Staff'),
            )
          : null,
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loadingBusinesses) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null && _ownedBusinesses.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.spacingL),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: AppColors.error),
              const SizedBox(height: AppDimensions.spacingM),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: AppDimensions.spacingM),
              OutlinedButton.icon(
                onPressed: _exitScreen,
                icon: const Icon(Icons.arrow_back),
                label: const Text('Back to App'),
              ),
            ],
          ),
        ),
      );
    }

    if (_ownedBusinesses.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(AppDimensions.spacingL),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.store_mall_directory,
                  size: 64, color: AppColors.textHint),
              SizedBox(height: AppDimensions.spacingM),
              Text(
                'No businesses found',
                style: TextStyle(
                  fontSize: 16,
                  color: AppColors.textSecondary,
                ),
              ),
              SizedBox(height: AppDimensions.spacingS),
              Text(
                'You need to own a business to manage staff.',
                style: TextStyle(color: AppColors.textHint, fontSize: 13),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: AppDimensions.spacingM),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).pushNamed(AppRoutes.ownerOnboarding);
                },
                icon: const Icon(Icons.storefront_outlined),
                label: const Text('Create Business'),
              ),
              SizedBox(height: AppDimensions.spacingS),
              TextButton(
                onPressed: _exitScreen,
                child: const Text('Exit'),
              ),
            ],
          ),
        ),
      );
    }

    final selectedBusiness = _selectedBusiness;
    final activeStaffMembers =
        _staffMembers.where((member) => member.isActive).toList();
    final inactiveStaffMembers =
        _staffMembers.where((member) => !member.isActive).toList();
    final hasAnyStaff = _staffMembers.isNotEmpty;
    final activeStaffCount =
        _staffMembers.where((member) => member.isActive).length;

    return Column(
      children: [
        if (selectedBusiness != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimensions.spacingM,
              AppDimensions.spacingM,
              AppDimensions.spacingM,
              0,
            ),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppDimensions.spacingL),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryVariant],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Owner Workspace',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppDimensions.spacingS),
                  Text(
                    selectedBusiness.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: AppDimensions.spacingS),
                  const Text(
                    'Add staff members, review who still has access, and remove access when needed.',
                    style: TextStyle(color: Colors.white, height: 1.4),
                  ),
                  const SizedBox(height: AppDimensions.spacingM),
                  Wrap(
                    spacing: AppDimensions.spacingS,
                    runSpacing: AppDimensions.spacingS,
                    children: [
                      _InfoPill(
                        icon: Icons.people_alt_outlined,
                        label: '${_staffMembers.length} total staff',
                      ),
                      _InfoPill(
                        icon: Icons.verified_user_outlined,
                        label: '$activeStaffCount active',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

        // Business selector (when owner has multiple businesses)
        if (_ownedBusinesses.length > 1)
          Padding(
            padding: const EdgeInsets.all(AppDimensions.spacingM),
            child: DropdownButtonFormField<BusinessModel>(
              initialValue: _selectedBusiness,
              decoration: const InputDecoration(
                labelText: 'Select Business',
                border: OutlineInputBorder(),
              ),
              items: _ownedBusinesses
                  .map(
                    (b) => DropdownMenuItem(
                      value: b,
                      child: Text(b.name),
                    ),
                  )
                  .toList(),
              onChanged: (business) {
                if (business != null) {
                  setState(() => _selectedBusiness = business);
                  _loadStaff(business.id);
                }
              },
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.all(AppDimensions.spacingM),
            child: Card(
              color: AppColors.primaryLight,
              child: ListTile(
                leading: const Icon(Icons.store, color: AppColors.primary),
                title: Text(
                  _selectedBusiness?.name ?? '',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
          ),

        // Staff list
        Expanded(
          child: _loadingStaff
              ? const Center(child: CircularProgressIndicator())
              : !hasAnyStaff
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.group_off,
                            size: 48,
                            color: AppColors.textHint,
                          ),
                          const SizedBox(height: AppDimensions.spacingM),
                          const Text(
                            'No active staff with access',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: AppDimensions.spacingS),
                          const Text(
                            'Tap "Add Staff" to grant staff access',
                            style: TextStyle(
                              color: AppColors.textHint,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: AppDimensions.spacingM),
                          FilledButton.icon(
                            onPressed: _addStaffByEmail,
                            icon: const Icon(Icons.person_add),
                            label: const Text('Invite First Staff Member'),
                          ),
                        ],
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(AppDimensions.spacingM),
                      children: [
                        const Text(
                          'Active Staff',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: AppDimensions.spacingS),
                        if (activeStaffMembers.isEmpty)
                          const Card(
                            child: Padding(
                              padding: EdgeInsets.all(AppDimensions.spacingM),
                              child: Text(
                                'No active staff right now.',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ...activeStaffMembers.map(
                          (member) => Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppDimensions.spacingS,
                            ),
                            child: _StaffMemberTile(
                              member: member,
                              user: _staffUsersById[member.userId],
                              onToggle: () => _toggleStaff(member),
                            ),
                          ),
                        ),
                        if (inactiveStaffMembers.isNotEmpty) ...[
                          const SizedBox(height: AppDimensions.spacingM),
                          const Text(
                            'Inactive Staff',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: AppDimensions.spacingS),
                          ...inactiveStaffMembers.map(
                            (member) => Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppDimensions.spacingS,
                              ),
                              child: _StaffMemberTile(
                                member: member,
                                user: _staffUsersById[member.userId],
                                onToggle: () => _toggleStaff(member),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
        ),
      ],
    );
  }
}

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoPill({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.spacingM,
        vertical: AppDimensions.spacingS,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _StaffMemberTile extends StatelessWidget {
  final StaffMembershipModel member;
  final UserModel? user;
  final VoidCallback onToggle;

  const _StaffMemberTile({
    required this.member,
    this.user,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final displayName = user != null
        ? '${user!.firstName} ${user!.lastName}'.trim()
        : member.userId;
    final hasEmail = (user?.email ?? '').isNotEmpty;

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.spacingM,
          vertical: AppDimensions.spacingS,
        ),
        isThreeLine: hasEmail,
        leading: CircleAvatar(
          backgroundColor:
              member.isActive ? AppColors.primaryLight : AppColors.surface,
          child: Icon(
            Icons.person,
            color: member.isActive ? AppColors.primary : AppColors.textHint,
          ),
        ),
        title: Text(
          displayName.isEmpty ? member.userId : displayName,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasEmail)
              Text(
                user!.email,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: member.isActive
                        ? AppColors.successLight
                        : AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    member.isActive ? 'Active' : 'Inactive',
                    style: TextStyle(
                      fontSize: 11,
                      color: member.isActive
                          ? AppColors.success
                          : AppColors.textHint,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  member.staffRole,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
        trailing: IconButton(
          onPressed: onToggle,
          tooltip: member.isActive ? 'Remove access' : 'Restore access',
          icon: Icon(
            member.isActive ? Icons.person_remove_outlined : Icons.restore,
            color: member.isActive ? AppColors.error : AppColors.primary,
          ),
        ),
      ),
    );
  }
}
