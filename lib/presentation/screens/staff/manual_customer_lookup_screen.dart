import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../data/models/loyalty_program_model.dart';
import '../../../data/models/reward_model.dart';
import '../../../data/models/staff_membership_model.dart';
import '../../../data/models/transaction_model.dart';
import '../../../data/repositories/loyalty_repository.dart';
import '../../../data/models/user_model.dart';
import '../../../data/models/user_program_model.dart';
import '../../../data/repositories/transaction_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../../../data/services/firestore_data_service.dart';
import '../../../data/services/staff_access_service.dart';

class ManualCustomerLookupScreen extends StatefulWidget {
  const ManualCustomerLookupScreen({super.key});

  @override
  State<ManualCustomerLookupScreen> createState() =>
      _ManualCustomerLookupScreenState();
}

class _ManualCustomerLookupScreenState
    extends State<ManualCustomerLookupScreen> {
  final TextEditingController _lookupController = TextEditingController();
  final StaffAccessService _staffAccessService = StaffAccessService.instance;
  final UserRepository _userRepo = UserRepository();
  final LoyaltyRepository _loyaltyRepo = LoyaltyRepository();
  final FirestoreDataService _firestoreService = FirestoreDataService();
  final TransactionRepository _transactionRepo = TransactionRepository();

  bool _isSearching = false;
  UserModel? _foundUser;
  List<UserProgramModel> _enrolledPrograms = [];
  Map<String, LoyaltyProgramModel> _programDetails = {};
  Map<String, List<RewardModel>> _programRewards = {};
  String? _awardingProgramId;
  String? _redeemingProgramId;
  String? _errorMessage;

  late final Future<StaffMembershipModel?> _membershipFuture;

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
    _lookupController.dispose();
    super.dispose();
  }

  List<UserProgramModel> _dedupeProgramsForDisplay(
    List<UserProgramModel> programs,
    Map<String, LoyaltyProgramModel> details,
  ) {
    final sortedPrograms = List<UserProgramModel>.from(programs)
      ..sort((a, b) {
        final activityCompare = b.lastActivity.compareTo(a.lastActivity);
        if (activityCompare != 0) {
          return activityCompare;
        }

        final pointsCompare = b.currentPoints.compareTo(a.currentPoints);
        if (pointsCompare != 0) {
          return pointsCompare;
        }

        return b.totalPointsEarned.compareTo(a.totalPointsEarned);
      });

    final deduped = <String, UserProgramModel>{};
    for (final userProgram in sortedPrograms) {
      final programName = details[userProgram.programId]?.name.trim();
      final dedupeKey = programName != null && programName.isNotEmpty
          ? '${userProgram.businessId}|${programName.toLowerCase()}'
          : '${userProgram.businessId}|${userProgram.programId}';

      deduped.putIfAbsent(dedupeKey, () => userProgram);
    }

    return deduped.values.toList()
      ..sort((a, b) => b.lastActivity.compareTo(a.lastActivity));
  }

  Future<void> _lookupCustomer(StaffMembershipModel? membership) async {
    final query = _lookupController.text.trim();
    if (query.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a customer email address')),
      );
      return;
    }

    setState(() {
      _isSearching = true;
      _foundUser = null;
      _enrolledPrograms = [];
      _programDetails = {};
      _programRewards = {};
      _errorMessage = null;
    });

    try {
      final user = await _userRepo.getUserByEmail(query);
      if (user == null) {
        setState(() {
          _isSearching = false;
          _errorMessage = 'No customer found with email "$query"';
        });
        return;
      }

      final allPrograms = await _firestoreService.getUserPrograms(user.id);
      final List<UserProgramModel> relevantPrograms;
      if (membership != null) {
        relevantPrograms = allPrograms
            .where((p) => p.businessId == membership.businessId)
            .toList();
      } else {
        relevantPrograms = allPrograms;
      }

      final Map<String, LoyaltyProgramModel> details = {};
      final Map<String, List<RewardModel>> rewardsByProgram = {};
      for (final up in relevantPrograms) {
        final prog = await _firestoreService.getProgramById(up.programId);
        if (prog != null) {
          details[up.programId] = prog;
          rewardsByProgram[up.programId] =
              await _loyaltyRepo.getRewardsByProgram(up.programId);
        }
      }

      final dedupedPrograms = _dedupeProgramsForDisplay(
        relevantPrograms,
        details,
      );

      setState(() {
        _isSearching = false;
        _foundUser = user;
        _enrolledPrograms = dedupedPrograms;
        _programDetails = details;
        _programRewards = rewardsByProgram;
      });
    } catch (e) {
      setState(() {
        _isSearching = false;
        _errorMessage = 'Search failed: $e';
      });
    }
  }

  Future<void> _redeemReward(
    UserProgramModel userProgram,
    LoyaltyProgramModel program,
    RewardModel reward,
    StaffMembershipModel? membership,
  ) async {
    if (userProgram.currentPoints < reward.pointsRequired) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Customer does not have enough points for this reward.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apply Reward'),
        content: Text(
          'Apply "${reward.name}" for ${reward.pointsRequired} points?\n\n'
          'Remaining balance: ${userProgram.currentPoints - reward.pointsRequired} points.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Apply Reward'),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      return;
    }

    setState(() => _redeemingProgramId = userProgram.programId);
    try {
      await _firestoreService.updateUserProgramPoints(
        userProgramId: userProgram.id,
        pointsToAdd: -reward.pointsRequired,
      );

      final staffUid = FirebaseAuth.instance.currentUser?.uid;
      final businessName = membership?.businessName ??
          membership?.businessId ??
          program.businessId;

      await _transactionRepo.createTransaction(
        TransactionModel(
          id: '',
          userId: userProgram.userId,
          businessId: membership?.businessId ?? program.businessId,
          programId: userProgram.programId,
          type: TransactionType.redeem,
          points: -reward.pointsRequired,
          description:
              'Reward applied by staff at $businessName: ${reward.name}',
          timestamp: DateTime.now(),
          staffUserId: staffUid,
        ),
      );

      final refreshed = await _firestoreService.getUserProgramByUserAndProgram(
        userProgram.userId,
        userProgram.programId,
      );

      if (!mounted) return;

      if (refreshed != null) {
        setState(() {
          final idx =
              _enrolledPrograms.indexWhere((p) => p.id == userProgram.id);
          if (idx >= 0) {
            _enrolledPrograms = List.from(_enrolledPrograms)..[idx] = refreshed;
          }
        });
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Applied reward: ${reward.name}'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to apply reward: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _redeemingProgramId = null);
      }
    }
  }

  Future<void> _awardPoints(
    UserProgramModel userProgram,
    LoyaltyProgramModel program,
    StaffMembershipModel? membership,
  ) async {
    setState(() => _awardingProgramId = userProgram.programId);
    try {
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
          userId: userProgram.userId,
          businessId: membership?.businessId ?? program.businessId,
          programId: userProgram.programId,
          type: TransactionType.earn,
          points: pointsToAward,
          description:
              'Points awarded by staff at $businessName (manual lookup)',
          timestamp: DateTime.now(),
          staffUserId: staffUid,
        ),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('+$pointsToAward points awarded for ${program.name}'),
          backgroundColor: AppColors.success,
        ),
      );

      final refreshed = await _firestoreService.getUserProgramByUserAndProgram(
        userProgram.userId,
        userProgram.programId,
      );
      if (refreshed != null && mounted) {
        setState(() {
          final idx =
              _enrolledPrograms.indexWhere((p) => p.id == userProgram.id);
          if (idx >= 0) {
            _enrolledPrograms = List.from(_enrolledPrograms)..[idx] = refreshed;
          }
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to award points: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _awardingProgramId = null);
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

        return Scaffold(
          appBar: AppBar(title: const Text('Customer Lookup')),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(AppDimensions.spacingL),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (membership != null) ...[
                  Text(
                    'Business: ${membership.businessName ?? membership.businessId}',
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: AppDimensions.spacingM),
                ],
                TextFormField(
                  controller: _lookupController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Customer Email',
                    prefixIcon: Icon(Icons.email_outlined),
                    border: OutlineInputBorder(),
                  ),
                  onFieldSubmitted: (_) => _lookupCustomer(membership),
                ),
                const SizedBox(height: AppDimensions.spacingM),
                ElevatedButton.icon(
                  onPressed:
                      _isSearching ? null : () => _lookupCustomer(membership),
                  icon: const Icon(Icons.person_search),
                  label: Text(_isSearching ? 'Searching...' : 'Find Customer'),
                ),
                const SizedBox(height: AppDimensions.spacingL),
                if (_isSearching)
                  const Center(child: CircularProgressIndicator()),
                if (_errorMessage != null)
                  Card(
                    color: AppColors.error.withValues(alpha: 0.08),
                    child: ListTile(
                      leading: const Icon(
                        Icons.error_outline,
                        color: AppColors.error,
                      ),
                      title: Text(_errorMessage!),
                    ),
                  ),
                if (_foundUser != null) ...[
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.primaryLight,
                        child: Text(
                          _foundUser!.firstName.isNotEmpty
                              ? _foundUser!.firstName[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      title: Text(
                        '${_foundUser!.firstName} ${_foundUser!.lastName}',
                      ),
                      subtitle: Text(_foundUser!.email),
                    ),
                  ),
                  const SizedBox(height: AppDimensions.spacingM),
                  if (_enrolledPrograms.isEmpty)
                    const Card(
                      child: ListTile(
                        leading: Icon(Icons.info_outline),
                        title: Text('No enrolled programs found'),
                        subtitle: Text(
                          'Customer has no active enrollments for this business',
                        ),
                      ),
                    )
                  else ...[
                    const Text(
                      'Enrolled Programs',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: AppDimensions.spacingS),
                    ..._enrolledPrograms.map((up) {
                      final program = _programDetails[up.programId];
                      final isAwarding = _awardingProgramId == up.programId;
                      final isRedeeming = _redeemingProgramId == up.programId;
                      final rewards = _programRewards[up.programId] ?? const [];
                      final availableRewards = rewards
                          .where((reward) =>
                              up.currentPoints >= reward.pointsRequired)
                          .toList();
                      return Card(
                        margin: const EdgeInsets.only(
                          bottom: AppDimensions.spacingS,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(AppDimensions.spacingM),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(top: 2),
                                    child: Icon(
                                      Icons.loyalty,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  const SizedBox(width: AppDimensions.spacingM),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          program?.name ?? up.programId,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${up.currentPoints} pts current  •  ${up.totalPointsEarned} pts earned total',
                                          style: const TextStyle(
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppDimensions.spacingM),
                              Row(
                                children: [
                                  Expanded(
                                    child: isAwarding
                                        ? const Center(
                                            child: SizedBox(
                                              width: 24,
                                              height: 24,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            ),
                                          )
                                        : FilledButton(
                                            onPressed: program != null
                                                ? () => _awardPoints(
                                                      up,
                                                      program,
                                                      membership,
                                                    )
                                                : null,
                                            style: FilledButton.styleFrom(
                                              backgroundColor:
                                                  AppColors.success,
                                            ),
                                            child: Text(
                                              '+${program?.pointsPerVisit ?? 1} pts',
                                            ),
                                          ),
                                  ),
                                  const SizedBox(width: AppDimensions.spacingS),
                                  Expanded(
                                    child: isRedeeming
                                        ? const Center(
                                            child: SizedBox(
                                              width: 24,
                                              height: 24,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            ),
                                          )
                                        : OutlinedButton.icon(
                                          onPressed: program != null &&
                                              rewards.isNotEmpty
                                                ? () async {
                                                    final selectedReward =
                                                        await showModalBottomSheet<
                                                            RewardModel>(
                                                      context: context,
                                                      builder: (ctx) =>
                                                          _RewardPickerSheet(
                                                        rewards: rewards,
                                                        currentPoints:
                                                            up.currentPoints,
                                                      ),
                                                    );
                                                    if (selectedReward !=
                                                            null &&
                                                        mounted) {
                                                      await _redeemReward(
                                                        up,
                                                        program,
                                                        selectedReward,
                                                        membership,
                                                      );
                                                    }
                                                  }
                                                : null,
                                            icon: const Icon(Icons.redeem),
                                            label: Text(
                                              availableRewards.isEmpty
                                                  ? 'Rewards'
                                                  : 'Apply Reward',
                                            ),
                                          ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppDimensions.spacingS),
                              Text(
                                rewards.isEmpty
                                    ? 'No active rewards configured for this program.'
                                    : availableRewards.isEmpty
                                        ? 'No rewards available at this point balance yet.'
                                        : '${availableRewards.length} reward${availableRewards.length == 1 ? '' : 's'} available now.',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RewardPickerSheet extends StatelessWidget {
  final List<RewardModel> rewards;
  final int currentPoints;

  const _RewardPickerSheet({
    required this.rewards,
    required this.currentPoints,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.all(AppDimensions.spacingM),
            child: Text(
              'Select Reward',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
          const Divider(height: 1),
          ...rewards.map(
            (reward) {
              final canRedeem = currentPoints >= reward.pointsRequired;
              return ListTile(
                enabled: canRedeem,
                leading: Icon(
                  Icons.redeem,
                  color: canRedeem ? AppColors.primary : AppColors.textHint,
                ),
                title: Text(reward.name),
                subtitle: Text(
                  '${reward.pointsRequired} pts${reward.description.isNotEmpty ? ' • ${reward.description}' : ''}',
                ),
                trailing: canRedeem
                    ? const Icon(Icons.chevron_right)
                    : const Text(
                        'Not enough points',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textHint,
                        ),
                      ),
                onTap:
                    canRedeem ? () => Navigator.of(context).pop(reward) : null,
              );
            },
          ),
          const SizedBox(height: AppDimensions.spacingS),
        ],
      ),
    );
  }
}
