import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../data/models/loyalty_program_model.dart';
import '../../../data/models/staff_membership_model.dart';
import '../../../data/models/transaction_model.dart';
import '../../../data/repositories/transaction_repository.dart';
import '../../../data/services/firestore_data_service.dart';
import '../../../data/services/staff_access_service.dart';
import '../scan/scan_success_screen.dart';

class StaffScannerScreen extends StatefulWidget {
  const StaffScannerScreen({super.key});

  @override
  State<StaffScannerScreen> createState() => _StaffScannerScreenState();
}

class _StaffScannerScreenState extends State<StaffScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final StaffAccessService _staffAccessService = StaffAccessService.instance;
  final FirestoreDataService _firestoreService = FirestoreDataService();
  final TransactionRepository _transactionRepo = TransactionRepository();
  bool _isProcessing = false;
  late final Future<StaffMembershipModel?> _membershipFuture;

  Future<void> _returnToDashboard() async {
    if (!mounted) {
      return;
    }

    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.staffDashboard,
      (route) => false,
    );
  }

  Future<bool> _handleSystemBack() async {
    await _returnToDashboard();
    return false;
  }

  @override
  void initState() {
    super.initState();
    _membershipFuture = _resolveMembership();
  }

  Future<StaffMembershipModel?> _resolveMembership() async {
    if (!StaffAccessService.isBusinessScopedAuthorizationEnabled) {
      return null;
    }

    final membership =
        await _staffAccessService.getSelectedMembership(refresh: true);
    if (membership == null && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.of(context).pushNamedAndRemoveUntil(
            AppRoutes.staffBusinessSelection,
            (route) => false,
          );
        }
      });
    }

    return membership;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture, StaffMembershipModel? membership) {
    if (_isProcessing || capture.barcodes.isEmpty) return;
    final code = capture.barcodes.first.rawValue;
    if (code == null || code.trim().isEmpty) return;
    setState(() => _isProcessing = true);
    _processQrCode(code.trim(), membership);
  }

  Future<void> _processQrCode(
    String code,
    StaffMembershipModel? membership,
  ) async {
    final parts = code.split('|');
    if (parts.length != 2) {
      _showError('Invalid QR code. Expected format: userId|programId');
      return;
    }

    final customerId = parts[0].trim();
    final programId = parts[1].trim();

    try {
      final program = await _firestoreService.getProgramById(programId);
      if (program == null) {
        _showError('Program not found. The QR code may be outdated.');
        return;
      }

      if (StaffAccessService.isBusinessScopedAuthorizationEnabled &&
          membership != null &&
          program.businessId != membership.businessId) {
        _showError('This QR belongs to a different business.');
        return;
      }

      final userProgram = await _firestoreService
          .getUserProgramByUserAndProgram(customerId, programId);
      if (userProgram == null) {
        _showError('Customer is not enrolled in "${program.name}".');
        return;
      }

      final pointsToAward =
          program.pointsPerVisit > 0 ? program.pointsPerVisit : 1;
      await _firestoreService.updateUserProgramPoints(
        userProgramId: userProgram.id,
        pointsToAdd: pointsToAward,
      );

      final staffUid = FirebaseAuth.instance.currentUser?.uid;
      final businessName = membership?.businessName ??
          membership?.businessId ??
          program.businessId;
      await _transactionRepo.createTransaction(
        TransactionModel(
          id: '',
          userId: customerId,
          businessId: membership?.businessId ?? program.businessId,
          programId: programId,
          type: TransactionType.earn,
          points: pointsToAward,
          description: 'Points earned at $businessName via staff scan',
          timestamp: DateTime.now(),
          staffUserId: staffUid,
        ),
      );

      if (!mounted) return;
      Navigator.of(context)
          .push(
        MaterialPageRoute(
          builder: (_) => ScanSuccessScreen(
            title: 'Points Awarded!',
            message: '+$pointsToAward points added to ${program.name}',
          ),
        ),
      )
          .then((_) {
        if (mounted) setState(() => _isProcessing = false);
      });
    } catch (e) {
      _showError('Failed to process scan: $e');
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    setState(() => _isProcessing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.error),
    );
  }

  Future<void> _navigateToProgramQr(StaffMembershipModel? membership) async {
    try {
      final List<LoyaltyProgramModel> programs;
      if (membership != null) {
        programs =
            await _firestoreService.getBusinessPrograms(membership.businessId);
      } else {
        programs = await _firestoreService.getAllPrograms();
      }

      if (!mounted) return;

      if (programs.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No active programs found.')),
        );
        return;
      }

      LoyaltyProgramModel? selected;
      if (programs.length == 1) {
        selected = programs.first;
      } else {
        selected = await showModalBottomSheet<LoyaltyProgramModel>(
          context: context,
          builder: (_) => _ProgramPickerSheet(programs: programs),
        );
      }

      if (selected != null && mounted) {
        Navigator.of(context).pushNamed(
          AppRoutes.staffProgramQr,
          arguments: {
            'programId': selected.id,
            'programName': selected.name,
            'businessId': membership?.businessId ?? selected.businessId,
            'businessName': membership?.businessName ?? selected.businessId,
            'pointsPerVisit': selected.pointsPerVisit.toString(),
          },
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load programs: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<StaffMembershipModel?>(
      future: _membershipFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final membership = snapshot.data;
        final isAuthorizationEnabled =
            StaffAccessService.isBusinessScopedAuthorizationEnabled;

        if (isAuthorizationEnabled && membership == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        return WillPopScope(
          onWillPop: _handleSystemBack,
          child: Scaffold(
            appBar: AppBar(
              title: Text(membership?.businessName ?? 'Staff Scanner'),
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Back to Staff Home',
                onPressed: _returnToDashboard,
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.history),
                  tooltip: 'Scan History',
                  onPressed: () => Navigator.of(context)
                      .pushNamed(AppRoutes.staffTransactionHistory),
                ),
                IconButton(
                  icon: const Icon(Icons.flash_on),
                  onPressed: _controller.toggleTorch,
                ),
                IconButton(
                  icon: const Icon(Icons.cameraswitch),
                  onPressed: _controller.switchCamera,
                ),
              ],
            ),
            body: Stack(
              children: [
                MobileScanner(
                  controller: _controller,
                  onDetect: (capture) => _onDetect(capture, membership),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppDimensions.spacingL),
                    color: Colors.black.withValues(alpha: 0.55),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          membership != null
                              ? 'Scan customer QR to apply points for ${membership.businessName ?? membership.businessId}'
                              : 'Scan customer QR to apply points',
                          style: const TextStyle(color: Colors.white),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppDimensions.spacingM),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => Navigator.of(context)
                                    .pushNamed(AppRoutes.staffManualLookup),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: const BorderSide(color: Colors.white),
                                ),
                                icon: const Icon(Icons.search),
                                label: const Text('Manual Lookup'),
                              ),
                            ),
                            const SizedBox(width: AppDimensions.spacingS),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () =>
                                    _navigateToProgramQr(membership),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: const BorderSide(color: Colors.white),
                                ),
                                icon: const Icon(Icons.qr_code),
                                label: const Text('Program QR'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (_isProcessing)
                  const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ProgramPickerSheet extends StatelessWidget {
  final List<LoyaltyProgramModel> programs;

  const _ProgramPickerSheet({required this.programs});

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
              leading: const Icon(Icons.loyalty),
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
