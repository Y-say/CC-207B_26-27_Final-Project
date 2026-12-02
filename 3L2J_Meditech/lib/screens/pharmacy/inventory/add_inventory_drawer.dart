import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../models/inventory_item.dart';
import '../../../providers/inventory_providers.dart';
import '../../../providers/stock_alerts_providers.dart';
import '../../../widgets/common/app_text_field.dart';
import '../../../widgets/common/status_badge.dart';
import '../../../widgets/dialogs/confirm_dialog.dart';
import '../../../widgets/dialogs/success_modal.dart';
import '../../../widgets/tablet/tablet_controls.dart';
import '../../../widgets/theme/app_colors.dart';
import '../../../widgets/theme/app_spacing.dart';
import '../requests/medicine_request_dialog.dart';

// Slide-in drawer to add a new medicine from the active catalogue to branch inventory
class AddInventoryDrawer extends ConsumerStatefulWidget {
  const AddInventoryDrawer({super.key});

  @override
  ConsumerState<AddInventoryDrawer> createState() => _AddInventoryDrawerState();
}

class _AddInventoryDrawerState extends ConsumerState<AddInventoryDrawer> {
  final _formKey = GlobalKey<FormState>();
  final _searchController = TextEditingController();
  final _stockController = TextEditingController();
  final _priceController = TextEditingController();
  final _thresholdController = TextEditingController(text: '10');

  CatalogueMedicine? _selectedMedicine;
  DateTime? _expiryDate;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      ref.invalidate(catalogueProvider);
      final pickId = ref.read(pendingInventoryCataloguePickProvider);
      if (pickId == null || !mounted) return;
      try {
        final list = await ref.read(catalogueProvider.future);
        final med = list.where((m) => m.id == pickId).firstOrNull;
        if (med != null && mounted) {
          setState(() {
            _selectedMedicine = med;
            _searchController.text = med.brandName;
          });
        }
      } finally {
        ref.read(pendingInventoryCataloguePickProvider.notifier).clear();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _stockController.dispose();
    _priceController.dispose();
    _thresholdController.dispose();
    super.dispose();
  }

  Future<void> _pickExpiryDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiryDate ?? DateTime.now().add(const Duration(days: 365)),
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _expiryDate = picked);
    }
  }

  String _formatDate(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$m/$d/${dt.year}';
  }

  Future<void> _save() async {
    if (_selectedMedicine == null) {
      setState(() => _error = 'Please select a medicine from the catalogue.');
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final stock = int.tryParse(_stockController.text.trim());
    final price = double.tryParse(_priceController.text.trim());
    final threshold = int.tryParse(_thresholdController.text.trim()) ?? 10;

    if (stock == null || price == null) return;

    final med = _selectedMedicine!;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Add to inventory?',
      subject: med.label,
      message: 'This will add ${med.label} to your branch inventory.',
      actionLabel: 'Add to inventory',
    );
    if (!confirmed || !mounted) return;

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      await ref.read(inventoryServiceProvider).addItem(
            medicineId: med.id,
            stockQuantity: stock,
            price: price,
            lowStockThreshold: threshold,
            nearestExpiry: _expiryDate,
          );

      ref.invalidate(inventoryProvider);
      ref.invalidate(stockAlertsProvider);

      if (!mounted) return;
      Navigator.of(context).pop();
      await showSuccessModal(
        context,
        title: 'Added to inventory',
        message: '${med.label} is now on your branch inventory.',
      );
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalogueAsync = ref.watch(catalogueProvider);
    final existingInventory =
        ref.watch(inventoryProvider).asData?.value ?? <InventoryItem>[];
    final existingIds = {for (final i in existingInventory) i.medicineId};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Drawer Header
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.sm, AppSpacing.md),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Add inventory entry',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    SizedBox(height: AppSpacing.xs),
                    Text(
                      'Pick a medicine from the active MediTech catalogue.',
                      style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        const Divider(height: 1),

        // Body
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Medicine (catalogue picker)',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  if (_selectedMedicine != null)
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: AppColors.primary),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        _selectedMedicine!.label,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    if (_selectedMedicine!.isRx) ...[
                                      const SizedBox(width: AppSpacing.sm),
                                      const StatusBadge.rx(),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${_selectedMedicine!.genericName} · ${_selectedMedicine!.dosageForm} · per ${_selectedMedicine!.unit}',
                                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() => _selectedMedicine = null),
                            child: const Text('Change'),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    SizedBox(
                      height: TabletControls.toolbarHeight,
                      child: TextField(
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        decoration: TabletControls.searchDecoration(
                          hint: 'Search brand or generic name',
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    catalogueAsync.when(
                      loading: () => const Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      error: (e, _) => Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          'Could not load catalogue: $e',
                          style: const TextStyle(
                            color: AppColors.danger,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      data: (catalogue) {
                        final q = _searchController.text.trim().toLowerCase();
                        final available = catalogue.where((m) {
                          if (existingIds.contains(m.id)) return false;
                          if (q.isEmpty) return true;
                          return m.brandName.toLowerCase().contains(q) ||
                              m.genericName.toLowerCase().contains(q) ||
                              m.strength.toLowerCase().contains(q);
                        }).toList();

                        if (available.isEmpty) {
                          final canRequest = q.isNotEmpty;
                          return Container(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  q.isEmpty
                                      ? 'All active catalogue medicines are already in your inventory.'
                                      : 'No matching medicine found in the active catalogue.',
                                  style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                                ),
                                if (canRequest) ...[
                                  const SizedBox(height: AppSpacing.md),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: OutlinedButton.icon(
                                      onPressed: () => openMedicineRequestFlow(
                                        context,
                                        searchedName: _searchController.text.trim(),
                                      ),
                                      style: TabletControls.toolbarOutlined(),
                                      icon: const Icon(Icons.add_circle_outline, size: 18),
                                      label: const Text('Request this medicine'),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        }

                        return Container(
                          constraints: const BoxConstraints(maxHeight: 200),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: available.length,
                            separatorBuilder: (_, _) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final med = available[index];
                              return InkWell(
                                onTap: () => setState(() {
                                  _selectedMedicine = med;
                                  _error = null;
                                }),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                    vertical: AppSpacing.sm,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              med.label,
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            Text(
                                              '${med.genericName} · ${med.dosageForm}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.textMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (med.isRx) const StatusBadge.rx(),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ],

                  const SizedBox(height: 18),

                  AppTextField(
                    label: 'Stock quantity',
                    controller: _stockController,
                    hint: 'e.g. 100',
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (v) {
                      final n = int.tryParse((v ?? '').trim());
                      if (n == null || n < 0) {
                        return 'Enter a valid stock quantity (0 or more).';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  AppTextField(
                    label: 'Price per ${_selectedMedicine?.unit ?? 'unit'} (₱)',
                    controller: _priceController,
                    hint: 'e.g. 12.50',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) {
                      final p = double.tryParse((v ?? '').trim());
                      if (p == null || p <= 0) {
                        return 'Enter a price greater than 0.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  AppTextField(
                    label: 'Low-stock threshold',
                    controller: _thresholdController,
                    hint: '10',
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (v) {
                      final n = int.tryParse((v ?? '').trim());
                      if (n == null || n < 1) {
                        return 'Enter at least 1.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  const Text(
                    'Nearest expiry date (optional)',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: _pickExpiryDate,
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(
                      _expiryDate == null ? 'Pick a date' : _formatDate(_expiryDate!),
                    ),
                  ),
                  if (_expiryDate != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => setState(() => _expiryDate = null),
                        child: const Text('Clear expiry date'),
                      ),
                    ),
                  ],

                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.dangerLight,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.danger),
                      ),
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.danger,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),

        // Footer Save Button
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: SizedBox(
            height: TabletControls.actionHeight,
            width: double.infinity,
            child: FilledButton(
              onPressed: _isSaving ? null : _save,
              style: TabletControls.actionFilled(),
              child: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Add to inventory'),
            ),
          ),
        ),
      ],
    );
  }
}
