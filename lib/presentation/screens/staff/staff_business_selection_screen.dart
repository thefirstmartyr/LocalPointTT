import 'package:flutter/material.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../data/models/staff_membership_model.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/staff_access_service.dart';

class StaffBusinessSelectionScreen extends StatefulWidget {
  const StaffBusinessSelectionScreen({super.key});

  @override
  State<StaffBusinessSelectionScreen> createState() =>
      _StaffBusinessSelectionScreenState();
}

class _StaffBusinessSelectionScreenState
    extends State<StaffBusinessSelectionScreen> {
  final StaffAccessService _staffAccessService = StaffAccessService.instance;
  final AuthService _authService = AuthService();
  late final Future<List<StaffMembershipModel>> _membershipsFuture;
  bool _isSelecting = false;

  @override
  void initState() {
    super.initState();
    _membershipsFuture = _staffAccessService.getActiveMembershipsForCurrentUser(
      refresh: true,
    );
  }

  Future<void> _selectMembership(StaffMembershipModel membership) async {
    if (_isSelecting) {
      return;
    }

    setState(() {
      _isSelecting = true;
    });

    try {
      await _staffAccessService.selectMembership(membership);

      if (!mounted) {
        return;
      }

      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.staffDashboard,
        (route) => false,
      );
    } catch (e) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
      setState(() {
        _isSelecting = false;
      });
    }
  }

  Future<void> _signOut() async {
    await _authService.signOut();

    if (!mounted) {
      return;
    }

    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.login,
      (route) => false,
    );
  }

  String _formatStaffRole(String staffRole) {
    if (staffRole.isEmpty) {
      return 'Staff';
    }

    return staffRole[0].toUpperCase() + staffRole.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Select Business'),
        actions: [
          TextButton(
            onPressed: _isSelecting ? null : _signOut,
            child: const Text('Sign Out'),
          ),
        ],
      ),
      body: FutureBuilder<List<StaffMembershipModel>>(
        future: _membershipsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppDimensions.spacingL),
                child: Text(
                  'Failed to load staff businesses. ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final memberships = snapshot.data ?? const <StaffMembershipModel>[];
          if (memberships.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppDimensions.spacingL),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'This account does not have access to any active business staff tools.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppDimensions.spacingM),
                    ElevatedButton(
                      onPressed: _signOut,
                      child: const Text('Back to Login'),
                    ),
                  ],
                ),
              ),
            );
          }

          if (memberships.length == 1) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                _selectMembership(memberships.first);
              }
            });

            return const Center(child: CircularProgressIndicator());
          }

          return ListView.separated(
            padding: const EdgeInsets.all(AppDimensions.spacingL),
            itemCount: memberships.length,
            separatorBuilder: (_, __) =>
                const SizedBox(height: AppDimensions.spacingM),
            itemBuilder: (context, index) {
              final membership = memberships[index];
              return Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.storefront)),
                  title: Text(membership.businessName ?? membership.businessId),
                  subtitle:
                      Text('Role: ${_formatStaffRole(membership.staffRole)}'),
                  trailing: _isSelecting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chevron_right),
                  onTap:
                      _isSelecting ? null : () => _selectMembership(membership),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
