import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../data/services/firestore_data_service.dart';
import '../../../data/services/firestore_test_data.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/models/user_program_model.dart';
import '../../../data/models/business_model.dart';
import '../../../data/models/loyalty_program_model.dart';
import '../../../data/models/transaction_model.dart';
import '../../../data/repositories/transaction_repository.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const HomeTab(),
    const StatsTab(),
    const HistoryTab(),
    const ProfileTab(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.appName),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () {
              Navigator.of(context).pushNamed(AppRoutes.notifications);
            },
          ),
        ],
      ),
      body: _screens[_currentIndex],
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).pushNamed(AppRoutes.scan);
        },
        icon: const Icon(Icons.qr_code_scanner),
        label: const Text('Scan'),
        backgroundColor: AppColors.primary,
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.bar_chart_outlined),
            activeIcon: Icon(Icons.bar_chart),
            label: 'Stats',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.history_outlined),
            activeIcon: Icon(Icons.history),
            label: 'History',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

// Home Tab
class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  final FirestoreDataService _dataService = FirestoreDataService();
  final AuthService _authService = AuthService();
  
  List<UserProgramModel> _userPrograms = [];
  Map<String, BusinessModel> _businesses = {};
  Map<String, LoyaltyProgramModel> _programs = {};
  int _totalPoints = 0;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final userId = _authService.currentUser?.uid;
      if (userId == null) {
        throw Exception('User not logged in');
      }

      // Load user programs
      final userPrograms = await _dataService.getUserPrograms(userId);
      
      // Load total points
      final totalPoints = await _dataService.getTotalUserPoints(userId);
      
      // Load business and program details for each user program
      final businesses = <String, BusinessModel>{};
      final programs = <String, LoyaltyProgramModel>{};
      
      for (var userProgram in userPrograms) {
        // Load business if not already loaded
        if (!businesses.containsKey(userProgram.businessId)) {
          final business = await _dataService.getBusinessById(userProgram.businessId);
          if (business != null) {
            businesses[userProgram.businessId] = business;
          }
        }
        
        // Load program if not already loaded
        if (!programs.containsKey(userProgram.programId)) {
          final program = await _dataService.getProgramById(userProgram.programId);
          if (program != null) {
            programs[userProgram.programId] = program;
          }
        }
      }

      if (mounted) {
        setState(() {
          _userPrograms = userPrograms;
          _businesses = businesses;
          _programs = programs;
          _totalPoints = totalPoints;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.spacingL),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline,
                size: 64,
                color: AppColors.error,
              ),
              const SizedBox(height: AppDimensions.spacingM),
              Text(
                'Error loading data',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: AppDimensions.spacingS),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppDimensions.spacingL),
              ElevatedButton(
                onPressed: _loadData,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.spacingL),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Welcome message
              const Text(
                'Welcome back!',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: AppDimensions.spacingS),
              Text(
                'Your loyalty points at a glance',
                style: TextStyle(
                  fontSize: 16,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppDimensions.spacingXL),
              
              // Total points card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppDimensions.spacingL),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primary, AppColors.primaryVariant],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusL),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total Points',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: AppDimensions.spacingS),
                    Text(
                      _totalPoints.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 48,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppDimensions.spacingS),
                    Text(
                      'Across ${_userPrograms.length} program${_userPrograms.length != 1 ? 's' : ''}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppDimensions.spacingXL),
              
              // My Programs section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    AppStrings.yourPrograms,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  TextButton(
                    onPressed: () {},
                    child: const Text('See All'),
                  ),
                ],
              ),
              const SizedBox(height: AppDimensions.spacingM),
              
              // Program cards
              if (_userPrograms.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppDimensions.spacingXL),
                    child: Column(
                      children: [
                        Icon(
                          Icons.card_membership,
                          size: 64,
                          color: AppColors.textSecondary.withOpacity(0.5),
                        ),
                        const SizedBox(height: AppDimensions.spacingM),
                        const Text(
                          'No Programs Yet',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: AppDimensions.spacingS),
                        const Text(
                          'Start earning points by joining loyalty programs!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ..._userPrograms.map((userProgram) {
                  final business = _businesses[userProgram.businessId];
                  final program = _programs[userProgram.programId];
                  
                  if (business == null || program == null) {
                    return const SizedBox.shrink();
                  }
                  
                  // Calculate next reward milestone (simplified)
                  final nextMilestone = ((userProgram.currentPoints ~/ 100) + 1) * 100;
                  
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppDimensions.spacingM),
                    child: _buildProgramCard(
                      context: context,
                      businessName: business.name,
                      currentPoints: userProgram.currentPoints,
                      nextRewardPoints: nextMilestone,
                      nextRewardName: "Reward at $nextMilestone points",
                      programId: userProgram.programId,
                      businessId: userProgram.businessId,
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProgramCard({
    required BuildContext context,
    required String businessName,
    required int currentPoints,
    required int nextRewardPoints,
    required String nextRewardName,
    required String programId,
    required String businessId,
  }) {
    final progress = currentPoints / nextRewardPoints;
    final pointsNeeded = nextRewardPoints - currentPoints;

    return GestureDetector(
      onTap: () {
        Navigator.of(context).pushNamed(
          AppRoutes.programDetail,
          arguments: {
            'programId': programId,
            'businessId': businessId,
          },
        );
      },
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.spacingM),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(AppDimensions.radiusS),
                    ),
                    child: const Icon(
                      Icons.store,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: AppDimensions.spacingM),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          businessName,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$currentPoints points',
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppDimensions.spacingM),
              
              // Progress bar
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: AppColors.surface,
                  valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                ),
              ),
              const SizedBox(height: AppDimensions.spacingS),
              Text(
                '$pointsNeeded more points to $nextRewardName',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Stats Tab
class StatsTab extends StatefulWidget {
  const StatsTab({super.key});

  @override
  State<StatsTab> createState() => _StatsTabState();
}

class _StatsTabState extends State<StatsTab> {
  final FirestoreDataService _dataService = FirestoreDataService();
  final TransactionRepository _transactionRepository = TransactionRepository();
  final AuthService _authService = AuthService();

  List<UserProgramModel> _userPrograms = [];
  List<TransactionModel> _transactions = [];
  Map<String, BusinessModel> _businesses = {};
  Map<String, LoyaltyProgramModel> _programs = {};
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final userId = _authService.currentUser?.uid;
      if (userId == null) {
        throw Exception('User not logged in');
      }

      final results = await Future.wait([
        _dataService.getUserPrograms(userId),
        _transactionRepository.getUserTransactions(userId),
      ]);

      final userPrograms = results[0] as List<UserProgramModel>;
      final transactions = results[1] as List<TransactionModel>;

      final businesses = <String, BusinessModel>{};
      final programs = <String, LoyaltyProgramModel>{};

      for (final userProgram in userPrograms) {
        if (!businesses.containsKey(userProgram.businessId)) {
          final business =
              await _dataService.getBusinessById(userProgram.businessId);
          if (business != null) {
            businesses[userProgram.businessId] = business;
          }
        }

        if (!programs.containsKey(userProgram.programId)) {
          final program = await _dataService.getProgramById(userProgram.programId);
          if (program != null) {
            programs[userProgram.programId] = program;
          }
        }
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _userPrograms = userPrograms;
        _transactions = transactions;
        _businesses = businesses;
        _programs = programs;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.spacingL),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.error),
              ),
              const SizedBox(height: AppDimensions.spacingM),
              ElevatedButton(
                onPressed: _loadStats,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final totalPoints = _userPrograms.fold<int>(
      0,
      (sum, program) => sum + program.currentPoints,
    );
    final thisMonthStart = DateTime(DateTime.now().year, DateTime.now().month);
    final earnedThisMonth = _transactions
        .where(
          (transaction) =>
              transaction.type == TransactionType.earn &&
              !transaction.timestamp.isBefore(thisMonthStart),
        )
        .fold<int>(0, (sum, transaction) => sum + transaction.points);
    final redeemedPoints = _transactions
        .where((transaction) => transaction.type == TransactionType.redeem)
        .fold<int>(0, (sum, transaction) => sum + transaction.points.abs());
    final monthlyStats = _buildMonthlyStats();
    final topPrograms = _buildTopPrograms();

    return RefreshIndicator(
      onRefresh: _loadStats,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.spacingL),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Your Statistics',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: AppDimensions.spacingL),
              Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      title: 'Total Points',
                      value: '$totalPoints',
                      icon: Icons.stars,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: AppDimensions.spacingM),
                  Expanded(
                    child: _buildStatCard(
                      title: 'Programs',
                      value: '${_userPrograms.length}',
                      icon: Icons.store,
                      color: AppColors.secondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppDimensions.spacingM),
              Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      title: 'This Month',
                      value: '+$earnedThisMonth',
                      icon: Icons.trending_up,
                      color: AppColors.success,
                    ),
                  ),
                  const SizedBox(width: AppDimensions.spacingM),
                  Expanded(
                    child: _buildStatCard(
                      title: 'Redeemed Pts',
                      value: '$redeemedPoints',
                      icon: Icons.redeem,
                      color: AppColors.warning,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppDimensions.spacingXL),
              const Text(
                'Points Earned (Last 6 Months)',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: AppDimensions.spacingM),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppDimensions.spacingL),
                  child: monthlyStats.every((stat) => stat.points == 0)
                      ? const Text('No point activity yet.')
                      : Column(
                          children: monthlyStats
                              .map(
                                (stat) => _buildMonthBar(
                                  stat.label,
                                  stat.points,
                                  monthlyStats,
                                ),
                              )
                              .toList(),
                        ),
                ),
              ),
              const SizedBox(height: AppDimensions.spacingXL),
              const Text(
                'Most Active Programs',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: AppDimensions.spacingM),
              if (topPrograms.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(AppDimensions.spacingL),
                    child: Text('Join a program to see activity here.'),
                  ),
                )
              else
                ...topPrograms.map(
                  (program) => Padding(
                    padding:
                        const EdgeInsets.only(bottom: AppDimensions.spacingS),
                    child: _buildProgramRankCard(program),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.spacingM),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: AppDimensions.spacingS),
            Text(
              value,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<_MonthlyPointsStat> _buildMonthlyStats() {
    final now = DateTime.now();
    return List.generate(6, (index) {
      final month = DateTime(now.year, now.month - (5 - index));
      final earnedPoints = _transactions
          .where(
            (transaction) =>
                transaction.type == TransactionType.earn &&
                transaction.timestamp.year == month.year &&
                transaction.timestamp.month == month.month,
          )
          .fold<int>(0, (sum, transaction) => sum + transaction.points);

      return _MonthlyPointsStat(
        label: _monthLabel(month),
        points: earnedPoints,
      );
    });
  }

  List<_ProgramActivityStat> _buildTopPrograms() {
    final rankedPrograms = List<UserProgramModel>.from(_userPrograms)
      ..sort((a, b) {
        final totalEarnedCompare =
            b.totalPointsEarned.compareTo(a.totalPointsEarned);
        if (totalEarnedCompare != 0) {
          return totalEarnedCompare;
        }
        return b.currentPoints.compareTo(a.currentPoints);
      });

    final topPrograms = rankedPrograms.take(3).toList();
    final highestEarned = topPrograms.isEmpty
        ? 0
        : topPrograms
            .map((program) => program.totalPointsEarned)
            .reduce((a, b) => a > b ? a : b);

    return List.generate(topPrograms.length, (index) {
      final userProgram = topPrograms[index];
      final businessName =
          _businesses[userProgram.businessId]?.name ?? 'Unknown business';
      final programName = _programs[userProgram.programId]?.name ?? 'Program';
      final percentage = highestEarned == 0
          ? 0.0
          : userProgram.totalPointsEarned / highestEarned;

      return _ProgramActivityStat(
        rank: index + 1,
        title: businessName,
        subtitle: programName,
        points: userProgram.totalPointsEarned,
        percentage: percentage,
      );
    });
  }

  String _monthLabel(DateTime month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[month.month - 1];
  }

  Widget _buildMonthBar(
    String month,
    int points,
    List<_MonthlyPointsStat> allStats,
  ) {
    final maxPoints = allStats.fold<int>(
      0,
      (maxValue, stat) => stat.points > maxValue ? stat.points : maxValue,
    );
    final normalizedValue = maxPoints == 0 ? 0.0 : points / maxPoints;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppDimensions.spacingM),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text(
              month,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: AppDimensions.spacingS),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: normalizedValue,
                minHeight: 20,
                backgroundColor: AppColors.surface,
                valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
              ),
            ),
          ),
          const SizedBox(width: AppDimensions.spacingS),
          Text(
            '$points',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgramRankCard(_ProgramActivityStat program) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.spacingM),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: program.rank == 1
                    ? AppColors.warning
                    : AppColors.primaryLight,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  '${program.rank}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: program.rank == 1
                        ? Colors.white
                        : AppColors.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppDimensions.spacingM),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    program.title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    program.subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: program.percentage,
                      minHeight: 6,
                      backgroundColor: AppColors.surface,
                      valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppDimensions.spacingM),
            Text(
              '${program.points} pts',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthlyPointsStat {
  final String label;
  final int points;

  const _MonthlyPointsStat({
    required this.label,
    required this.points,
  });
}

class _ProgramActivityStat {
  final int rank;
  final String title;
  final String subtitle;
  final int points;
  final double percentage;

  const _ProgramActivityStat({
    required this.rank,
    required this.title,
    required this.subtitle,
    required this.points,
    required this.percentage,
  });
}

// History Tab
class HistoryTab extends StatefulWidget {
  const HistoryTab({super.key});

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  final TransactionRepository _transactionRepository = TransactionRepository();
  final AuthService _authService = AuthService();

  _HistoryFilter _selectedFilter = _HistoryFilter.all;
  List<TransactionModel> _allTransactions = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadTransactions();
  }

  Future<void> _loadTransactions() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final userId = _authService.currentUser?.uid;
      if (userId == null) {
        throw Exception('User not logged in');
      }

      final transactions = await _transactionRepository.getUserTransactions(userId);
      if (!mounted) {
        return;
      }

      setState(() {
        _allTransactions = transactions;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredTransactions = _allTransactions.where((transaction) {
      switch (_selectedFilter) {
        case _HistoryFilter.earned:
          return transaction.type == TransactionType.earn;
        case _HistoryFilter.redeemed:
          return transaction.type == TransactionType.redeem;
        case _HistoryFilter.all:
          return true;
      }
    }).toList();

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(AppDimensions.spacingM),
          child: Row(
            children: [
              Expanded(
                child: _buildFilterChip(
                  label: 'All',
                  isSelected: _selectedFilter == _HistoryFilter.all,
                  onTap: () => setState(() => _selectedFilter = _HistoryFilter.all),
                ),
              ),
              const SizedBox(width: AppDimensions.spacingS),
              Expanded(
                child: _buildFilterChip(
                  label: 'Earned',
                  isSelected: _selectedFilter == _HistoryFilter.earned,
                  onTap: () => setState(() => _selectedFilter = _HistoryFilter.earned),
                ),
              ),
              const SizedBox(width: AppDimensions.spacingS),
              Expanded(
                child: _buildFilterChip(
                  label: 'Redeemed',
                  isSelected: _selectedFilter == _HistoryFilter.redeemed,
                  onTap: () => setState(() => _selectedFilter = _HistoryFilter.redeemed),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _buildHistoryBody(filteredTransactions),
        ),
      ],
    );
  }

  Widget _buildHistoryBody(List<TransactionModel> filteredTransactions) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.spacingL),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.error),
              ),
              const SizedBox(height: AppDimensions.spacingM),
              ElevatedButton(
                onPressed: _loadTransactions,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (filteredTransactions.isEmpty) {
      return const Center(
        child: Text('No transactions found for this filter.'),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadTransactions,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: AppDimensions.spacingL),
        itemCount: filteredTransactions.length,
        itemBuilder: (context, index) {
          final transaction = filteredTransactions[index];
          final isEarn = transaction.type == TransactionType.earn;
          final pointsText = isEarn ? '+${transaction.points}' : '-${transaction.points}';
          final iconColor = isEarn ? AppColors.success : AppColors.warning;

          return Card(
            margin: const EdgeInsets.only(bottom: AppDimensions.spacingM),
            child: ListTile(
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isEarn ? Icons.add_circle : Icons.redeem,
                  color: iconColor,
                  size: 20,
                ),
              ),
              title: Text(
                transaction.description,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  Text(
                    'Type: ${transaction.type.name}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatDate(transaction.timestamp),
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
              trailing: Text(
                pointsText,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: isEarn ? AppColors.success : AppColors.error,
                ),
              ),
              isThreeLine: true,
            ),
          );
        },
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppDimensions.radiusM),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppDimensions.spacingS),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(AppDimensions.radiusM),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      return 'Today';
    }
    if (difference.inDays == 1) {
      return 'Yesterday';
    }
    return '${date.day}/${date.month}/${date.year}';
  }
}

enum _HistoryFilter { all, earned, redeemed }

// Profile Tab
class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  final AuthService _authService = AuthService();
  String _userName = 'Loading...';
  String _userEmail = 'Loading...';
  String _userInitials = 'LP';

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final user = _authService.currentUser;
    if (user != null) {
      final userData = await _authService.getUserData(user.uid);
      if (mounted && userData != null) {
        setState(() {
          _userName = userData.fullName;
          _userEmail = userData.email;
          _userInitials = userData.initials;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.spacingL),
        child: Column(
          children: [
            const SizedBox(height: AppDimensions.spacingL),
            // Profile avatar
            Container(
              width: 100,
              height: 100,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  _userInitials,
                  style: const TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppDimensions.spacingM),
            Text(
              _userName,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppDimensions.spacingS),
            Text(
              _userEmail,
              style: const TextStyle(
                fontSize: 16,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppDimensions.spacingXL),
            
            // Profile options
            _buildProfileOption(
              context,
              Icons.person_outline,
              'Edit Profile',
              () {
                Navigator.of(context).pushNamed(AppRoutes.editProfile);
              },
            ),
            _buildProfileOption(
              context,
              Icons.settings_outlined,
              'Settings',
              () {
                Navigator.of(context).pushNamed(AppRoutes.settings);
              },
            ),
            _buildProfileOption(
              context,
              Icons.credit_card_outlined,
              'Payment Methods',
              () {
                // TODO: Navigate to payment methods
              },
            ),
            _buildProfileOption(
              context,
              Icons.notifications_outlined,
              'Notifications',
              () {
                Navigator.of(context).pushNamed(AppRoutes.notifications);
              },
            ),
            _buildProfileOption(
              context,
              Icons.help_outline,
              'Help & Support',
              () {
                // TODO: Navigate to help
              },
            ),
            _buildProfileOption(
              context,
              Icons.info_outline,
              'About',
              () {
                _showAboutDialog(context);
              },
            ),
            
            // Debug: Add Test Data button (for development only)
            if (kDebugMode) ...[
            const SizedBox(height: AppDimensions.spacingL),
            const Divider(),
            const SizedBox(height: AppDimensions.spacingS),
            const Text(
              'Developer Tools',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppDimensions.spacingS),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _addTestData(context),
                icon: const Icon(Icons.data_object),
                label: const Text('Add Test Data'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                ),
              ),
            ),
            ],
            
            const SizedBox(height: AppDimensions.spacingL),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  _showLogoutDialog(context);
                },
                icon: const Icon(Icons.logout),
                label: const Text('Logout'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: const BorderSide(color: AppColors.error),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileOption(
    BuildContext context,
    IconData icon,
    String title,
    VoidCallback onTap,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppDimensions.spacingS),
      child: ListTile(
        leading: Icon(icon, color: AppColors.primary),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }

  Future<void> _addTestData(BuildContext context) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Text('Adding test data...'),
          ],
        ),
      ),
    );

    try {
      final user = _authService.currentUser;
      if (user == null) {
        throw Exception('No user logged in');
      }

      // Add test data to Firestore
      await FirestoreTestData.addAllTestData(user.uid);

      if (mounted) {
        Navigator.of(context).pop(); // Close loading dialog
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Test data added successfully! Pull to refresh on Home tab.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop(); // Close loading dialog
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error adding test data: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  void _showAboutDialog(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: AppStrings.appName,
      applicationVersion: '1.0.0',
      applicationLegalese: '© 2026 Local Point TT',
      children: [
        const SizedBox(height: AppDimensions.spacingM),
        const Text(
          AppStrings.appTagline,
          style: TextStyle(fontStyle: FontStyle.italic),
        ),
        const SizedBox(height: AppDimensions.spacingM),
        const Text(
          'Digital loyalty platform for local businesses in Trinidad and Tobago.',
        ),
      ],
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(context).pop(); // Close dialog
              
              // Sign out from Firebase
              await _authService.signOut();
              
              // Navigate to login screen
              if (mounted) {
                Navigator.of(context).pushNamedAndRemoveUntil(
                  AppRoutes.login,
                  (route) => false,
                );
              }
            },
            style: TextButton.styleFrom(
              foregroundColor: AppColors.error,
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }
}
