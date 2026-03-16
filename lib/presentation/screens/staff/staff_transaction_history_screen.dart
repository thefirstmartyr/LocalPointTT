import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../data/models/transaction_model.dart';
import '../../../data/repositories/transaction_repository.dart';

class StaffTransactionHistoryScreen extends StatefulWidget {
  const StaffTransactionHistoryScreen({super.key});

  @override
  State<StaffTransactionHistoryScreen> createState() =>
      _StaffTransactionHistoryScreenState();
}

class _StaffTransactionHistoryScreenState
    extends State<StaffTransactionHistoryScreen> {
  final TransactionRepository _transactionRepo = TransactionRepository();
  final _dateFormat = DateFormat('MMM d, yyyy h:mm a');
  late Future<List<TransactionModel>> _historyFuture;

  @override
  void initState() {
    super.initState();
    _historyFuture = _loadHistory();
  }

  Future<List<TransactionModel>> _loadHistory() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return [];
    return _transactionRepo.getStaffTransactions(uid);
  }

  void _refresh() {
    setState(() {
      _historyFuture = _loadHistory();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Scan History'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _refresh,
          ),
        ],
      ),
      body: FutureBuilder<List<TransactionModel>>(
        future: _historyFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppDimensions.spacingL),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 48,
                      color: AppColors.error,
                    ),
                    const SizedBox(height: AppDimensions.spacingM),
                    Text(
                      'Failed to load history',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppDimensions.spacingS),
                    Text(
                      '${snapshot.error}',
                      style: const TextStyle(color: AppColors.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppDimensions.spacingM),
                    ElevatedButton.icon(
                      onPressed: _refresh,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            );
          }

          final transactions = snapshot.data ?? [];

          if (transactions.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.history, size: 64, color: AppColors.textHint),
                  SizedBox(height: AppDimensions.spacingM),
                  Text(
                    'No transactions yet',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 16,
                    ),
                  ),
                  SizedBox(height: AppDimensions.spacingS),
                  Text(
                    'Scans you process will appear here',
                    style: TextStyle(
                      color: AppColors.textHint,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(AppDimensions.spacingM),
            itemCount: transactions.length,
            separatorBuilder: (_, __) =>
                const SizedBox(height: AppDimensions.spacingS),
            itemBuilder: (context, index) {
              final tx = transactions[index];
              return _TransactionTile(
                transaction: tx,
                dateFormat: _dateFormat,
              );
            },
          );
        },
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  final TransactionModel transaction;
  final DateFormat dateFormat;

  const _TransactionTile({
    required this.transaction,
    required this.dateFormat,
  });

  @override
  Widget build(BuildContext context) {
    final dateStr = dateFormat.format(transaction.timestamp);
    final description = transaction.description.isNotEmpty
        ? transaction.description
        : 'Points awarded';

    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppColors.successLight,
          child: const Icon(Icons.add, color: AppColors.success, size: 20),
        ),
        title: Text(
          description,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(dateStr, style: const TextStyle(fontSize: 12)),
            if (transaction.userId.isNotEmpty)
              Text(
                'Customer: ${transaction.userId}',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textHint,
                ),
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
        isThreeLine: true,
        trailing: Text(
          '+${transaction.points} pts',
          style: const TextStyle(
            color: AppColors.success,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ),
    );
  }
}
