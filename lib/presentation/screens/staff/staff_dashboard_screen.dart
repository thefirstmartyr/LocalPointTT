import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../data/models/staff_membership_model.dart';
import '../../../data/models/loyalty_program_model.dart';
import '../../../data/services/firestore_data_service.dart';
import '../../../data/services/staff_access_service.dart';

class StaffDashboardScreen extends StatefulWidget {
  const StaffDashboardScreen({super.key});

  @override
  State<StaffDashboardScreen> createState() => _StaffDashboardScreenState();
}

class _StaffDashboardScreenState extends State<StaffDashboardScreen> {
  final StaffAccessService _staffAccessService = StaffAccessService.instance;
  final FirestoreDataService _firestoreService = FirestoreDataService();
  late final Future<_StaffDashboardData> _dashboardFuture;

  @override
  void initState() {
    super.initState();
    _dashboardFuture = _loadDashboard();
  }

  Future<_StaffDashboardData> _loadDashboard() async {
    final memberships = await _staffAccessService
        .getActiveMembershipsForCurrentUser(refresh: true);
    final selectedMembership =
        await _staffAccessService.getSelectedMembership(refresh: true);
    return _StaffDashboardData(
      memberships: memberships,
      selectedMembership: selectedMembership,
    );
  }

  Future<void> _returnToSettings() async {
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

    final navigator = Navigator.of(context);
    navigator.pushNamedAndRemoveUntil(AppRoutes.home, (route) => false);
    navigator.pushNamed(AppRoutes.settings);
  }

  Future<void> _navigateToProgramQr(StaffMembershipModel membership) async {
    try {
      final programs =
          await _firestoreService.getBusinessPrograms(membership.businessId);

      if (!mounted) {
        return;
      }

      if (programs.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No active programs found.')),
        );
        return;
      }

      LoyaltyProgramModel? selectedProgram;
      if (programs.length == 1) {
        selectedProgram = programs.first;
      } else {
        selectedProgram = await showModalBottomSheet<LoyaltyProgramModel>(
          context: context,
          builder: (_) => _DashboardProgramPicker(programs: programs),
        );
      }

      if (selectedProgram == null || !mounted) {
        return;
      }

      Navigator.of(context).pushNamed(
        AppRoutes.staffProgramQr,
        arguments: {
          'programId': selectedProgram.id,
          'programName': selectedProgram.name,
          'businessId': membership.businessId,
          'businessName': membership.businessName ?? membership.businessId,
          'pointsPerVisit': selectedProgram.pointsPerVisit.toString(),
        },
      );
    } catch (e) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load programs: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_StaffDashboardData>(
      future: _dashboardFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final data = snapshot.data;
        final membership = data?.selectedMembership;
        final memberships = data?.memberships ?? const <StaffMembershipModel>[];

        if (membership == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) {
              return;
            }
            Navigator.of(context).pushNamedAndRemoveUntil(
              AppRoutes.staffBusinessSelection,
              (route) => false,
            );
          });

          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('Staff Workspace'),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              tooltip: 'Back to Settings',
              onPressed: _returnToSettings,
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(AppDimensions.spacingL),
            children: [
              Container(
                padding: const EdgeInsets.all(AppDimensions.spacingL),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primary, AppColors.primaryVariant],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Current Business',
                      style: TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppDimensions.spacingS),
                    Text(
                      membership.businessName ?? membership.businessId,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: AppDimensions.spacingS),
                    Text(
                      'Role: ${membership.staffRole[0].toUpperCase()}${membership.staffRole.substring(1)}',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppDimensions.spacingL),
              _DashboardActionCard(
                icon: Icons.qr_code_scanner,
                title: 'Scanner',
                subtitle: 'Scan customer QR codes and award points',
                onTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.staffScanner),
              ),
              _DashboardActionCard(
                icon: Icons.person_search,
                title: 'Customer Lookup',
                subtitle: 'Find customers and apply points or rewards',
                onTap: () => Navigator.of(context)
                    .pushNamed(AppRoutes.staffManualLookup),
              ),
              _DashboardActionCard(
                icon: Icons.history,
                title: 'Transaction History',
                subtitle: 'Review your staff transactions',
                onTap: () => Navigator.of(context)
                    .pushNamed(AppRoutes.staffTransactionHistory),
              ),
              _DashboardActionCard(
                icon: Icons.qr_code_2,
                title: 'Business Program QR',
                subtitle: 'Open program QR tools for customer enrollment',
                onTap: () => _navigateToProgramQr(membership),
              ),
              if (memberships.length > 1)
                _DashboardActionCard(
                  icon: Icons.storefront,
                  title: 'Switch Business',
                  subtitle: 'Choose another business workspace',
                  onTap: () => Navigator.of(context).pushNamedAndRemoveUntil(
                    AppRoutes.staffBusinessSelection,
                    (route) => false,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _StaffDashboardData {
  final List<StaffMembershipModel> memberships;
  final StaffMembershipModel? selectedMembership;

  const _StaffDashboardData({
    required this.memberships,
    required this.selectedMembership,
  });
}

class _DashboardActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _DashboardActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppDimensions.spacingM),
      child: ListTile(
        contentPadding: const EdgeInsets.all(AppDimensions.spacingM),
        leading: CircleAvatar(
          backgroundColor: AppColors.primaryLight,
          child: Icon(icon, color: AppColors.primary),
        ),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class _DashboardProgramPicker extends StatelessWidget {
  final List<LoyaltyProgramModel> programs;

  const _DashboardProgramPicker({required this.programs});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.all(AppDimensions.spacingM),
            child: Text(
              'Select Program',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
          const Divider(height: 1),
          ...programs.map(
            (program) => ListTile(
              title: Text(program.name),
              subtitle: Text('${program.pointsPerVisit} pts per visit'),
              onTap: () => Navigator.of(context).pop(program),
            ),
          ),
          const SizedBox(height: AppDimensions.spacingS),
        ],
      ),
    );
  }
}
