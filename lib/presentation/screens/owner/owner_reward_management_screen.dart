import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../data/models/business_model.dart';
import '../../../data/models/loyalty_program_model.dart';
import '../../../data/models/reward_model.dart';
import '../../../data/repositories/business_repository.dart';
import '../../../data/repositories/loyalty_repository.dart';

class OwnerRewardManagementScreen extends StatefulWidget {
  const OwnerRewardManagementScreen({super.key});

  @override
  State<OwnerRewardManagementScreen> createState() =>
      _OwnerRewardManagementScreenState();
}

class _OwnerRewardManagementScreenState
    extends State<OwnerRewardManagementScreen> {
  final BusinessRepository _businessRepo = BusinessRepository();
  final LoyaltyRepository _loyaltyRepo = LoyaltyRepository();

  List<BusinessModel> _ownedBusinesses = [];
  List<LoyaltyProgramModel> _programs = [];
  List<RewardModel> _rewards = [];
  BusinessModel? _selectedBusiness;
  LoyaltyProgramModel? _selectedProgram;
  bool _isLoading = true;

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
    final programs = business == null
        ? const <LoyaltyProgramModel>[]
        : await _loyaltyRepo.getProgramsByBusiness(business.id);
    final program = programs.isNotEmpty ? programs.first : null;
    final rewards = program == null
        ? const <RewardModel>[]
        : await _loyaltyRepo.getRewardsByProgram(program.id);

    if (!mounted) return;
    setState(() {
      _ownedBusinesses = businesses;
      _selectedBusiness = business;
      _programs = programs;
      _selectedProgram = program;
      _rewards = rewards;
      _isLoading = false;
    });
  }

  Future<void> _loadPrograms(String businessId) async {
    final programs = await _loyaltyRepo.getProgramsByBusiness(businessId);
    final program = programs.isNotEmpty ? programs.first : null;
    final rewards = program == null
        ? const <RewardModel>[]
        : await _loyaltyRepo.getRewardsByProgram(program.id);
    if (!mounted) return;
    setState(() {
      _programs = programs;
      _selectedProgram = program;
      _rewards = rewards;
    });
  }

  Future<void> _loadRewards(String programId) async {
    final rewards = await _loyaltyRepo.getRewardsByProgram(programId);
    if (!mounted) return;
    setState(() => _rewards = rewards);
  }

  Future<void> _upsertReward({RewardModel? existing}) async {
    final program = _selectedProgram;
    if (program == null) return;

    final nameController = TextEditingController(text: existing?.name ?? '');
    final descriptionController =
        TextEditingController(text: existing?.description ?? '');
    final pointsController = TextEditingController(
      text: '${existing?.pointsRequired ?? 10}',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Create Reward' : 'Edit Reward'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Reward Name'),
              ),
              const SizedBox(height: AppDimensions.spacingM),
              TextField(
                controller: descriptionController,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              const SizedBox(height: AppDimensions.spacingM),
              TextField(
                controller: pointsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Points Required'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(existing == null ? 'Create' : 'Save'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final reward = RewardModel(
      id: existing?.id ?? '',
      programId: program.id,
      name: nameController.text.trim(),
      description: descriptionController.text.trim(),
      pointsRequired: int.tryParse(pointsController.text.trim()) ?? 10,
      isActive: existing?.isActive ?? true,
      createdAt: existing?.createdAt ?? DateTime.now(),
    );

    if (existing == null) {
      await _loyaltyRepo.createReward(reward);
    } else {
      await _loyaltyRepo.updateReward(reward);
    }

    await _loadRewards(program.id);
  }

  Future<void> _deactivateReward(String rewardId) async {
    await _loyaltyRepo.deleteReward(rewardId);
    if (_selectedProgram != null) {
      await _loadRewards(_selectedProgram!.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rewards Management')),
      floatingActionButton: _selectedProgram != null
          ? FloatingActionButton.extended(
              onPressed: () => _upsertReward(),
              icon: const Icon(Icons.add),
              label: const Text('New Reward'),
            )
          : null,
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
                        _loadPrograms(business.id);
                      },
                    ),
                    const SizedBox(height: AppDimensions.spacingM),
                    DropdownButtonFormField<LoyaltyProgramModel>(
                      initialValue: _selectedProgram,
                      decoration: const InputDecoration(
                        labelText: 'Program',
                        border: OutlineInputBorder(),
                      ),
                      items: _programs
                          .map((program) => DropdownMenuItem(
                                value: program,
                                child: Text(program.name),
                              ))
                          .toList(),
                      onChanged: (program) {
                        if (program == null) return;
                        setState(() => _selectedProgram = program);
                        _loadRewards(program.id);
                      },
                    ),
                    const SizedBox(height: AppDimensions.spacingL),
                    if (_selectedProgram == null)
                      const Text(
                          'Create a loyalty program before adding rewards.')
                    else if (_rewards.isEmpty)
                      const Text('No active rewards for this program yet.')
                    else
                      ..._rewards.map(
                        (reward) => Card(
                          margin: const EdgeInsets.only(
                            bottom: AppDimensions.spacingS,
                          ),
                          child: ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: AppColors.primaryLight,
                              child: Icon(
                                Icons.redeem,
                                color: AppColors.primary,
                              ),
                            ),
                            title: Text(reward.name),
                            subtitle: Text(
                              '${reward.pointsRequired} pts • ${reward.description}',
                            ),
                            trailing: PopupMenuButton<String>(
                              onSelected: (value) {
                                if (value == 'edit') {
                                  _upsertReward(existing: reward);
                                } else if (value == 'deactivate') {
                                  _deactivateReward(reward.id);
                                }
                              },
                              itemBuilder: (context) => const [
                                PopupMenuItem(
                                    value: 'edit', child: Text('Edit')),
                                PopupMenuItem(
                                  value: 'deactivate',
                                  child: Text('Deactivate'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
    );
  }
}
