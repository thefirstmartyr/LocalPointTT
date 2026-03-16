import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'app_routes.dart';
import '../../data/services/staff_access_service.dart';

/// Enum for user roles
enum UserRole {
  customer,
  staff,
  owner,
  unknown,
}

/// Route guard utilities for authentication and authorization
class RouteGuards {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final StaffAccessService _staffAccessService =
      StaffAccessService.instance;

  /// Check if user is authenticated
  static bool isAuthenticated() {
    return _auth.currentUser != null;
  }

  /// Get current user role from Firestore
  /// Returns UserRole.unknown if role cannot be determined
  static Future<UserRole> getUserRole() async {
    final user = _auth.currentUser;
    if (user == null) return UserRole.unknown;

    try {
      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      if (!userDoc.exists) return UserRole.unknown;

      final role = userDoc.data()?['role'] as String?;

      switch (role) {
        case 'owner':
          return UserRole.owner;
        case 'staff':
          return UserRole.staff;
        case 'customer':
        default:
          return UserRole.customer;
      }
    } catch (e) {
      return UserRole.customer; // Default to customer on error
    }
  }

  /// Navigate to appropriate screen based on auth state
  static Future<String> getInitialRoute() async {
    if (!isAuthenticated()) {
      return AppRoutes.login;
    }

    final staffMemberships =
        await _staffAccessService.getActiveMembershipsForCurrentUser(
      refresh: true,
    );

    if (staffMemberships.isNotEmpty) {
      final selectedMembership =
          await _staffAccessService.getSelectedMembership(
        refresh: true,
      );

      if (selectedMembership != null) {
        return AppRoutes.staffDashboard;
      }

      return AppRoutes.staffBusinessSelection;
    }

    return AppRoutes.home;
  }

  static Future<StaffAccessDecision> getStaffAccessDecision({
    bool refresh = false,
  }) {
    return _staffAccessService.getCurrentAccessDecision(refresh: refresh);
  }

  /// Auth guard middleware - redirects to login if not authenticated
  static Widget authGuard({
    required Widget child,
    required BuildContext context,
  }) {
    if (!isAuthenticated()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          AppRoutes.login,
          (route) => false,
        );
      });
      return const SizedBox.shrink();
    }
    return child;
  }

  /// Role guard - ensures user has required role
  static Future<Widget> roleGuard({
    required Widget child,
    required UserRole requiredRole,
    required BuildContext context,
  }) async {
    if (!isAuthenticated()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          AppRoutes.login,
          (route) => false,
        );
      });
      return const SizedBox.shrink();
    }

    final userRole = await getUserRole();

    if (userRole != requiredRole) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          userRole == UserRole.staff
              ? AppRoutes.staffDashboard
              : AppRoutes.home,
          (route) => false,
        );
      });
      return const SizedBox.shrink();
    }

    return child;
  }

  /// Guest guard - redirect authenticated users away from auth screens
  static void guestGuard(BuildContext context) {
    if (isAuthenticated()) {
      getInitialRoute().then((route) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          route,
          (route) => false,
        );
      });
    }
  }
}

class StaffRouteGuard extends StatefulWidget {
  final Widget child;
  final bool allowBusinessSelection;

  const StaffRouteGuard({
    required this.child,
    this.allowBusinessSelection = false,
    super.key,
  });

  @override
  State<StaffRouteGuard> createState() => _StaffRouteGuardState();
}

class _StaffRouteGuardState extends State<StaffRouteGuard> {
  late final Future<StaffAccessDecision> _decisionFuture;
  bool _redirectScheduled = false;

  @override
  void initState() {
    super.initState();
    _decisionFuture = RouteGuards.getStaffAccessDecision(refresh: true);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<StaffAccessDecision>(
      future: _decisionFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final decision = snapshot.data;
        if (decision == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (decision.status == StaffAccessDecisionStatus.authorized) {
          if (widget.allowBusinessSelection) {
            _scheduleRedirect(context, AppRoutes.staffDashboard);
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }

          return widget.child;
        }

        if (decision.status ==
                StaffAccessDecisionStatus.businessSelectionRequired &&
            widget.allowBusinessSelection) {
          return widget.child;
        }

        final targetRoute = switch (decision.status) {
          StaffAccessDecisionStatus.unauthenticated => AppRoutes.login,
          StaffAccessDecisionStatus.unauthorized => AppRoutes.home,
          StaffAccessDecisionStatus.businessSelectionRequired =>
            AppRoutes.staffBusinessSelection,
          StaffAccessDecisionStatus.authorized => AppRoutes.staffDashboard,
        };

        _scheduleRedirect(context, targetRoute);

        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      },
    );
  }

  void _scheduleRedirect(BuildContext context, String routeName) {
    if (_redirectScheduled) {
      return;
    }

    _redirectScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      Navigator.of(context).pushNamedAndRemoveUntil(
        routeName,
        (route) => false,
      );
    });
  }
}
