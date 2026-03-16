import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../data/models/business_model.dart';
import '../../../data/repositories/business_repository.dart';

class OwnerBusinessProfileScreen extends StatefulWidget {
  const OwnerBusinessProfileScreen({super.key});

  @override
  State<OwnerBusinessProfileScreen> createState() =>
      _OwnerBusinessProfileScreenState();
}

class _OwnerBusinessProfileScreenState
    extends State<OwnerBusinessProfileScreen> {
  final BusinessRepository _businessRepo = BusinessRepository();
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _categoryController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();

  List<BusinessModel> _ownedBusinesses = [];
  BusinessModel? _selectedBusiness;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadBusinesses();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _categoryController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _loadBusinesses() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      setState(() => _isLoading = false);
      return;
    }

    final businesses = await _businessRepo.getBusinessesByOwner(uid);
    if (!mounted) return;
    setState(() {
      _ownedBusinesses = businesses;
      _selectedBusiness = businesses.isNotEmpty ? businesses.first : null;
      _isLoading = false;
    });
    _hydrateFields(_selectedBusiness);
  }

  void _hydrateFields(BusinessModel? business) {
    _nameController.text = business?.name ?? '';
    _descriptionController.text = business?.description ?? '';
    _categoryController.text = business?.category ?? '';
    _addressController.text = business?.address ?? '';
    _phoneController.text = business?.phone ?? '';
  }

  Future<void> _save() async {
    final business = _selectedBusiness;
    if (business == null || !_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      await _businessRepo.updateBusiness(
        business.copyWith(
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim(),
          category: _categoryController.text.trim(),
          address: _addressController.text.trim(),
          phone: _phoneController.text.trim(),
        ),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Business profile updated.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update business: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Business Profile')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _ownedBusinesses.isEmpty
              ? const Center(child: Text('No owned business found.'))
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(AppDimensions.spacingL),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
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
                            setState(() => _selectedBusiness = business);
                            _hydrateFields(business);
                          },
                        ),
                        const SizedBox(height: AppDimensions.spacingL),
                        TextFormField(
                          controller: _nameController,
                          decoration:
                              const InputDecoration(labelText: 'Business Name'),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                                  ? 'Required'
                                  : null,
                        ),
                        const SizedBox(height: AppDimensions.spacingM),
                        TextFormField(
                          controller: _descriptionController,
                          maxLines: 3,
                          decoration:
                              const InputDecoration(labelText: 'Description'),
                        ),
                        const SizedBox(height: AppDimensions.spacingM),
                        TextFormField(
                          controller: _categoryController,
                          decoration:
                              const InputDecoration(labelText: 'Category'),
                        ),
                        const SizedBox(height: AppDimensions.spacingM),
                        TextFormField(
                          controller: _addressController,
                          decoration:
                              const InputDecoration(labelText: 'Address'),
                        ),
                        const SizedBox(height: AppDimensions.spacingM),
                        TextFormField(
                          controller: _phoneController,
                          decoration: const InputDecoration(labelText: 'Phone'),
                        ),
                        const SizedBox(height: AppDimensions.spacingL),
                        FilledButton.icon(
                          onPressed: _isSaving ? null : _save,
                          icon: const Icon(Icons.save),
                          label: Text(_isSaving ? 'Saving...' : 'Save Changes'),
                        ),
                      ],
                    ),
                  ),
                ),
    );
  }
}
