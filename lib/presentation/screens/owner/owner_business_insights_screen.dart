import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../data/models/business_model.dart';
import '../../../data/models/transaction_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/repositories/business_repository.dart';
import '../../../data/repositories/staff_repository.dart';
import '../../../data/repositories/transaction_repository.dart';
import '../../../data/repositories/user_repository.dart';

class OwnerBusinessInsightsScreen extends StatefulWidget {
  const OwnerBusinessInsightsScreen({super.key});

  @override
  State<OwnerBusinessInsightsScreen> createState() =>
      _OwnerBusinessInsightsScreenState();
}

enum _InsightsFilter { all, earned, redeemed }

class _OwnerBusinessInsightsScreenState
    extends State<OwnerBusinessInsightsScreen> {
  final BusinessRepository _businessRepo = BusinessRepository();
  final TransactionRepository _transactionRepo = TransactionRepository();
  final StaffRepository _staffRepo = StaffRepository();
  final UserRepository _userRepo = UserRepository();
  final DateFormat _dateFormat = DateFormat('MMM d, h:mm a');

  List<BusinessModel> _ownedBusinesses = [];
  BusinessModel? _selectedBusiness;
  List<TransactionModel> _transactions = [];
  Map<String, UserModel> _staffUsers = {};
  bool _isLoading = true;
  _InsightsFilter _filter = _InsightsFilter.all;

  @override
  void initState() {
    super.initState();
    _loadBusinesses();
  }

  Future<void> _loadBusinesses() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      setState(() => _isLoading = false);
      return;
    }

    final businesses = await _businessRepo.getBusinessesByOwner(uid);
    final business = businesses.isNotEmpty ? businesses.first : null;
    if (!mounted) return;
    setState(() {
      _ownedBusinesses = businesses;
      _selectedBusiness = business;
    });
    if (business != null) {
      await _loadInsights(business.id);
    } else if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadInsights(String businessId) async {
    setState(() => _isLoading = true);
    final transactions =
        await _transactionRepo.getBusinessTransactions(businessId);
    final memberships = await _staffRepo.getStaffForBusiness(businessId);
    final staffUsers = <String, UserModel>{};
    for (final membership in memberships) {
      final user = await _userRepo.getUserById(membership.userId);
      if (user != null) {
        staffUsers[membership.userId] = user;
      }
    }
    if (!mounted) return;
    setState(() {
      _transactions = transactions;
      _staffUsers = staffUsers;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final filteredTransactions = _transactions.where((transaction) {
      switch (_filter) {
        case _InsightsFilter.earned:
          return transaction.type == TransactionType.earn;
        case _InsightsFilter.redeemed:
          return transaction.type == TransactionType.redeem;
        case _InsightsFilter.all:
          return true;
      }
    }).toList();

    final totalEarned = _transactions
        .where((transaction) => transaction.type == TransactionType.earn)
        .fold<int>(0, (sum, transaction) => sum + transaction.points);
    final totalRedeemed = _transactions
        .where((transaction) => transaction.type == TransactionType.redeem)
        .fold<int>(0, (sum, transaction) => sum + transaction.points.abs());

    final byStaff = <String, int>{};
    for (final transaction in _transactions) {
      final staffUserId = transaction.staffUserId;
      if (staffUserId == null || staffUserId.isEmpty) continue;
      byStaff[staffUserId] = (byStaff[staffUserId] ?? 0) + 1;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Business Insights')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _ownedBusinesses.isEmpty
              ? const Center(child: Text('No owned business found.'))
              : ListView(
                  padding: const EdgeInsets.all(AppDimensions.spacingM),
                  children: [
                    DropdownButtonFormField<BusinessModel>(
                      initialValue: _selectedBusiness,
                      decoration: const InputDecoration(
                        labelText: 'Business',
                        border: OutlineInputBorder(),
                      ),
                      items: _ownedBusinesses
                          .map((business) => DropdownMenuItem(
                                value: business,
                                child: Text(business.name),
                              ))
                          .toList(),
                      onChanged: (business) {
                        if (business == null) return;
                        setState(() => _selectedBusiness = business);
                        _loadInsights(business.id);
                      },
                    ),
                    const SizedBox(height: AppDimensions.spacingM),
                    Row(
                      children: [
                        Expanded(
                          child: _SummaryCard(
                            title: 'Transactions',
                            value: '${_transactions.length}',
                          ),
                        ),
                        const SizedBox(width: AppDimensions.spacingS),
                        Expanded(
                          child: _SummaryCard(
                            title: 'Points Earned',
                            value: '$totalEarned',
                          ),
                        ),
                        const SizedBox(width: AppDimensions.spacingS),
                        Expanded(
                          child: _SummaryCard(
                            title: 'Rewards Applied',
                            value: '$totalRedeemed',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppDimensions.spacingM),
                    Wrap(
                      spacing: AppDimensions.spacingS,
                      children: [
                        ChoiceChip(
                          label: const Text('All'),
                          selected: _filter == _InsightsFilter.all,
                          onSelected: (_) =>
                              setState(() => _filter = _InsightsFilter.all),
                        ),
                        ChoiceChip(
                          label: const Text('Earned'),
                          selected: _filter == _InsightsFilter.earned,
                          onSelected: (_) =>
                              setState(() => _filter = _InsightsFilter.earned),
                        ),
                        ChoiceChip(
                          label: const Text('Redeemed'),
                          selected: _filter == _InsightsFilter.redeemed,
                          onSelected: (_) => setState(
                            () => _filter = _InsightsFilter.redeemed,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppDimensions.spacingL),
                    const Text(
                      'Staff Activity',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: AppDimensions.spacingS),
                    if (byStaff.isEmpty)
                      const Text('No tracked staff activity yet.')
                    else
                      ...byStaff.entries.map((entry) {
                        final user = _staffUsers[entry.key];
                        final name = user == null
                            ? entry.key
                            : '${user.firstName} ${user.lastName}'.trim();
                        return Card(
                          margin: const EdgeInsets.only(
                            bottom: AppDimensions.spacingS,
                          ),
                          child: ListTile(
                            title: Text(name),
                            subtitle: Text(user?.email ?? entry.key),
                            trailing: Text('${entry.value} actions'),
                          ),
                        );
                      }),
                    const SizedBox(height: AppDimensions.spacingL),
                    const Text(
                      'Recent Transactions',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: AppDimensions.spacingS),
                    if (filteredTransactions.isEmpty)
                      const Text('No transactions for this filter.')
                    else
                      ...filteredTransactions.map(
                        (transaction) => Card(
                          margin: const EdgeInsets.only(
                            bottom: AppDimensions.spacingS,
                          ),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor:
                                  transaction.type == TransactionType.earn
                                      ? AppColors.successLight
                                      : AppColors.primaryLight,
                              child: Icon(
                                transaction.type == TransactionType.earn
                                    ? Icons.add
                                    : Icons.redeem,
                                color: transaction.type == TransactionType.earn
                                    ? AppColors.success
                                    : AppColors.primary,
                              ),
                            ),
                            title: Text(transaction.description),
                            subtitle:
                                Text(_dateFormat.format(transaction.timestamp)),
                            trailing: Text(
                              '${transaction.type == TransactionType.earn ? '+' : '-'}${transaction.points.abs()} pts',
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;

  const _SummaryCard({required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppDimensions.spacingM),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
