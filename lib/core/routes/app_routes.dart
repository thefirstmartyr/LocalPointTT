/// Route name constants for the application
class AppRoutes {
  // Auth routes
  static const String splash = '/';
  static const String onboarding = '/onboarding';
  static const String login = '/login';
  static const String registration = '/registration';
  static const String forgotPassword = '/forgot-password';

  // Main app routes (customer)
  static const String home = '/home';
  static const String programDetail = '/program-detail';
  static const String scan = '/scan';
  static const String scanSuccess = '/scan-success';
  static const String notifications = '/notifications';
  static const String profile = '/profile';
  static const String editProfile = '/edit-profile';
  static const String settings = '/settings';
  static const String changePassword = '/change-password';
  static const String legalInfo = '/legal-info';

  // Staff routes
  static const String staffLogin = '/staff/login';
  static const String staffDashboard = '/staff/dashboard';
  static const String staffBusinessSelection = '/staff/select-business';
  static const String staffScanner = '/staff/scanner';
  static const String staffManualLookup = '/staff/manual-lookup';
  static const String staffTransactionHistory = '/staff/history';
  static const String staffProgramQr = '/staff/program-qr';

  // Owner routes
  static const String ownerOnboarding = '/owner/onboarding';
  static const String ownerPrograms = '/owner/programs';
  static const String ownerRewards = '/owner/rewards';
  static const String ownerBusinessInsights = '/owner/insights';
  static const String ownerBusinessProfile = '/owner/business-profile';
  static const String ownerStaffManagement = '/owner/staff';

  // Prevent instantiation
  AppRoutes._();
}
