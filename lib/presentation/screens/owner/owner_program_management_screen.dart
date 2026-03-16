import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../data/models/business_model.dart';
import '../../../data/models/loyalty_program_model.dart';
import '../../../data/repositories/business_repository.dart';
import '../../../data/repositories/loyalty_repository.dart';

class OwnerProgramManagementScreen extends StatefulWidget {
  const OwnerProgramManagementScreen({super.key});

  @override
  State<OwnerProgramManagementScreen> createState() =>
      _OwnerProgramManagementScreenState();
}

class _OwnerProgramManagementScreenState
    extends State<OwnerProgramManagementScreen> {
  final BusinessRepository _businessRepo = BusinessRepository();
  final LoyaltyRepository _loyaltyRepo = LoyaltyRepository();

  BusinessModel? _selectedBusiness;
  List<BusinessModel> _ownedBusinesses = [];
  List<LoyaltyProgramModel> _programs = [];
  bool _loadingBusinesses = true;
  bool _loadingPrograms = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadOwnedBusinesses();
  }

  Future<void> _loadOwnedBusinesses() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      setState(() {
        _loadingBusinesses = false;
        _error = 'Not signed in';
      });
      return;
    }

    try {
      final businesses = await _businessRepo.getBusinessesByOwner(uid);
      setState(() {
        _ownedBusinesses = businesses;
        _selectedBusiness = businesses.isNotEmpty ? businesses.first : null;
        _loadingBusinesses = false;
      });

      if (_selectedBusiness != null) {
        await _loadPrograms(_selectedBusiness!.id);
      }
    } catch (e) {
      setState(() {
        _loadingBusinesses = false;
        _error = 'Failed to load businesses: $e';
      });
    }
  }

  Future<void> _loadPrograms(String businessId) async {
    setState(() => _loadingPrograms = true);
    try {
      final programs = await _loyaltyRepo.getProgramsByBusiness(businessId);
      setState(() {
        _programs = programs;
        _loadingPrograms = false;
      });
    } catch (e) {
      setState(() {
        _loadingPrograms = false;
        _error = 'Failed to load programs: $e';
      });
    }
  }

  Future<void> _upsertProgram({LoyaltyProgramModel? existing}) async {
    final business = _selectedBusiness;
    if (business == null) {
      return;
    }

    final nameController = TextEditingController(text: existing?.name ?? '');
    final descriptionController =
        TextEditingController(text: existing?.description ?? '');
    final visitPointsController =
        TextEditingController(text: '${existing?.pointsPerVisit ?? 1}');
    final dollarPointsController =
        TextEditingController(text: '${existing?.pointsPerDollar ?? 0}');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        String? errorText;
        return StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: Text(existing == null ? 'Create Program' : 'Edit Program'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration:
                        const InputDecoration(labelText: 'Program Name'),
                  ),
                  const SizedBox(height: AppDimensions.spacingM),
                  TextField(
                    controller: descriptionController,
                    maxLines: 3,
                    decoration:
                        const InputDecoration(labelText: 'Description'),
                  ),
                  const SizedBox(height: AppDimensions.spacingM),
                  TextField(
                    controller: visitPointsController,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'Points Per Visit'),
                  ),
                  const SizedBox(height: AppDimensions.spacingM),
                  TextField(
                    controller: dollarPointsController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration:
                        const InputDecoration(labelText: 'Points Per Dollar'),
                  ),
                  if (errorText != null) ...[
                    const SizedBox(height: AppDimensions.spacingS),
                    Text(
                      errorText!,
                      style: const TextStyle(color: AppColors.error),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  final name = nameController.text.trim();
                  final visitPts =
                      int.tryParse(visitPointsController.text.trim()) ?? 0;
                  final dollarPts =
                      double.tryParse(dollarPointsController.text.trim()) ?? 0;
                  if (name.isEmpty) {
                    setDialogState(
                        () => errorText = 'Program name is required.');
                    return;
                  }
                  if (visitPts == 0 && dollarPts == 0) {
                    setDialogState(() => errorText =
                        'Set at least one earning rate above 0.');
                    return;
                  }
                  Navigator.of(ctx).pop(true);
                },
                child: Text(existing == null ? 'Create' : 'Save'),
              ),
            ],
          ),
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    final program = LoyaltyProgramModel(
      id: existing?.id ?? '',
      businessId: business.id,
      name: nameController.text.trim(),
      description: descriptionController.text.trim(),
      pointsPerVisit: int.tryParse(visitPointsController.text.trim()) ?? 1,
      pointsPerDollar: double.tryParse(dollarPointsController.text.trim()) ?? 0,
      isActive: existing?.isActive ?? true,
      createdAt: existing?.createdAt ?? DateTime.now(),
    );

    try {
      if (existing == null) {
        await _loyaltyRepo.createProgram(program);
      } else {
        await _loyaltyRepo.updateProgram(program);
      }
      if (!mounted) return;
      await _loadPrograms(business.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save program: $e')),
      );
    }
  }

  Future<void> _deleteProgram(LoyaltyProgramModel program) async {
    try {
      await _loyaltyRepo.updateProgram(program.copyWith(isActive: false));
      if (!mounted || _selectedBusiness == null) return;
      await _loadPrograms(_selectedBusiness!.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete program: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Business Programs')),
      floatingActionButton: _selectedBusiness != null
          ? FloatingActionButton.extended(
              onPressed: () => _upsertProgram(),
              icon: const Icon(Icons.add),
              label: const Text('New Program'),
            )
          : null,
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loadingBusinesses) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_ownedBusinesses.isEmpty) {
      return const Center(child: Text('Create a business to manage programs.'));
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(AppDimensions.spacingM),
          child: Column(
            children: [
              DropdownButtonFormField<BusinessModel>(
                initialValue: _selectedBusiness,
                decoration: const InputDecoration(
                  labelText: 'Business',
                  border: OutlineInputBorder(),
                ),
                items: _ownedBusinesses
                    .map(
                      (business) => DropdownMenuItem(
                        value: business,
                        child: Text(business.name),
                      ),
                    )
                    .toList(),
                onChanged: (business) {
                  if (business == null) return;
                  setState(() => _selectedBusiness = business);
                  _loadPrograms(business.id);
                },
              ),
              const SizedBox(height: AppDimensions.spacingM),
              Wrap(
                spacing: AppDimensions.spacingS,
                runSpacing: AppDimensions.spacingS,
                children: [
                  OutlinedButton.icon(
                    onPressed: () =>
                        Navigator.of(context).pushNamed(AppRoutes.ownerRewards),
                    icon: const Icon(Icons.card_giftcard),
                    label: const Text('Rewards'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context)
                        .pushNamed(AppRoutes.ownerBusinessInsights),
                    icon: const Icon(Icons.bar_chart),
                    label: const Text('Insights'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context)
                        .pushNamed(AppRoutes.ownerBusinessProfile),
                    icon: const Icon(Icons.store),
                    label: const Text('Profile'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context)
                        .pushNamed(AppRoutes.ownerStaffManagement),
                    icon: const Icon(Icons.people),
                    label: const Text('Staff'),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: _loadingPrograms
              ? const Center(child: CircularProgressIndicator())
              : _programs.isEmpty
                  ? const Center(child: Text('No loyalty programs yet.'))
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppDimensions.spacingM,
                      ),
                      itemCount: _programs.length,
                      itemBuilder: (context, index) {
                        final program = _programs[index];
                        return Card(
                          margin: const EdgeInsets.only(
                            bottom: AppDimensions.spacingS,
                          ),
                          child: ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: AppColors.primaryLight,
                              child: Icon(
                                Icons.loyalty,
                                color: AppColors.primary,
                              ),
                            ),
                            title: Text(program.name),
                            subtitle: Text(
                              '${program.pointsPerVisit} pts/visit • ${program.pointsPerDollar.toStringAsFixed(2)} pts/dollar',
                            ),
                            trailing: PopupMenuButton<String>(
                              onSelected: (value) {
                                if (value == 'edit') {
                                  _upsertProgram(existing: program);
                                } else if (value == 'delete') {
                                  _deleteProgram(program);
                                }
                              },
                              itemBuilder: (context) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Edit'),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Delete'),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.all(AppDimensions.spacingM),
            child: Text(
              _error!,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
      ],
    );
  }
}
