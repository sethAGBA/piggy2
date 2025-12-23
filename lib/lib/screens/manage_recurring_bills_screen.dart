import 'package:flutter/material.dart';

import '../controllers/finance_controller.dart';
import '../models/finance_models.dart';
import 'screen_helpers.dart';

class ManageRecurringBillsScreen extends StatelessWidget {
  const ManageRecurringBillsScreen({super.key, required this.controller});

  final FinanceController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(title: const Text('Abonnements')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (controller.recurringBills.isEmpty)
                const Center(child: Text('Aucun abonnement enregistre.'))
              else
                ...controller.recurringBills.map((bill) {
                  final account = controller.accounts.firstWhere(
                    (acc) => acc.id == bill.accountId,
                    orElse: () => AccountItem(
                      id: 0,
                      name: 'Compte',
                      type: 'checking',
                      balance: 0,
                      color: const Color(0xFF9CA3AF),
                    ),
                  );
                  final category = controller.categories.firstWhere(
                    (cat) => cat.id == bill.categoryId,
                    orElse: () => CategoryItem(
                      id: 0,
                      name: 'Categorie',
                      color: const Color(0xFF9CA3AF),
                      type: 'expense',
                    ),
                  );
                  return Card(
                    child: ListTile(
                      title: Text(bill.name),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${category.name} • ${account.name}'),
                          Text('Frequence: ${_frequencyLabel(bill.frequency)}'),
                          Text('Prochaine: ${formatDate(bill.nextDueDate)}'),
                        ],
                      ),
                      trailing: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '-${formatCurrency(bill.amount)} FCFA',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFEF4444)),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 4,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.history),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: () => _openPaymentsDialog(context, controller, bill),
                              ),
                              IconButton(
                                icon: const Icon(Icons.edit),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: () => _openBillDialog(context, controller, bill: bill),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: () => _confirmDelete(context, controller, bill),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: () => _openBillDialog(context, controller),
            backgroundColor: const Color(0xFF0F766E),
            child: const Icon(Icons.add),
          ),
        );
      },
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    FinanceController controller,
    RecurringBillItem bill,
  ) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer l abonnement'),
        content: const Text('Supprimer cet abonnement ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Supprimer')),
        ],
      ),
    );

    if (result == true) {
      await controller.deleteRecurringBill(bill.id);
    }
  }

  Future<void> _openPaymentsDialog(
    BuildContext context,
    FinanceController controller,
    RecurringBillItem bill,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Historique • ${bill.name}'),
        content: SizedBox(
          width: double.maxFinite,
          child: FutureBuilder<List<RecurringBillPayment>>(
            future: controller.getRecurringBillPayments(bill.id),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final payments = snapshot.data ?? [];
              if (payments.isEmpty) {
                return const Text('Aucun prelevement enregistre.');
              }
              return ListView.separated(
                shrinkWrap: true,
                itemCount: payments.length,
                separatorBuilder: (_, __) => const Divider(),
                itemBuilder: (context, index) {
                  final payment = payments[index];
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(formatDate(payment.date)),
                      Text(
                        '-${formatCurrency(payment.amount)} FCFA',
                        style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFFEF4444)),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer')),
        ],
      ),
    );
  }

  Future<void> _openBillDialog(
    BuildContext context,
    FinanceController controller, {
    RecurringBillItem? bill,
  }) async {
    if (controller.accounts.isEmpty || controller.categories.where((c) => c.type == 'expense').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ajoutez d abord un compte et une categorie depense.')),
      );
      return;
    }

    final nameController = TextEditingController(text: bill?.name ?? '');
    final amountController = TextEditingController(
      text: bill == null ? '' : bill.amount.toStringAsFixed(0),
    );
    String frequency = bill?.frequency ?? 'monthly';
    int accountId = bill?.accountId ?? controller.accounts.first.id;
    final expenseCategories = controller.categories.where((c) => c.type == 'expense').toList();
    int categoryId = bill?.categoryId ?? expenseCategories.first.id;
    DateTime nextDueDate = bill?.nextDueDate ?? DateTime.now();
    bool autoCreate = bill?.autoCreate ?? true;
    bool isActive = bill?.isActive ?? true;

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(bill == null ? 'Nouvel abonnement' : 'Modifier l abonnement'),
        content: SingleChildScrollView(
          child: Column(
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Nom'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountController,
                decoration: const InputDecoration(labelText: 'Montant'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                value: accountId,
                decoration: const InputDecoration(labelText: 'Compte'),
                items: controller.accounts
                    .map((acc) => DropdownMenuItem(value: acc.id, child: Text(acc.name)))
                    .toList(),
                onChanged: (value) => accountId = value ?? accountId,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                value: categoryId,
                decoration: const InputDecoration(labelText: 'Categorie'),
                items: expenseCategories.map((cat) => DropdownMenuItem(value: cat.id, child: Text(cat.name))).toList(),
                onChanged: (value) => categoryId = value ?? categoryId,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: frequency,
                decoration: const InputDecoration(labelText: 'Frequence'),
                items: const [
                  DropdownMenuItem(value: 'monthly', child: Text('Mensuel')),
                  DropdownMenuItem(value: 'bimonthly', child: Text('Chaque 2 mois')),
                  DropdownMenuItem(value: 'quarterly', child: Text('Chaque 3 mois')),
                  DropdownMenuItem(value: 'yearly', child: Text('Annuel')),
                ],
                onChanged: (value) => frequency = value ?? frequency,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.calendar_today, size: 18),
                      label: Text('Prochaine: ${formatDate(nextDueDate)}'),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: nextDueDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) {
                          nextDueDate = picked;
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                value: autoCreate,
                onChanged: (value) => autoCreate = value,
                title: const Text('Prelever automatiquement'),
                contentPadding: EdgeInsets.zero,
              ),
              SwitchListTile(
                value: isActive,
                onChanged: (value) => isActive = value,
                title: const Text('Actif'),
                contentPadding: EdgeInsets.zero,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Enregistrer')),
        ],
      ),
    );

    if (result == true) {
      final name = nameController.text.trim();
      if (name.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nom invalide.')));
        return;
      }
      final amount = double.tryParse(amountController.text.replaceAll(',', '.')) ?? 0;
      if (amount <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Montant invalide.')));
        return;
      }
      final nextBill = RecurringBillItem(
        id: bill?.id ?? 0,
        name: name,
        amount: amount,
        categoryId: categoryId,
        accountId: accountId,
        frequency: frequency,
        dayOfMonth: nextDueDate.day,
        nextDueDate: nextDueDate,
        autoCreate: autoCreate,
        isActive: isActive,
      );
      if (bill == null) {
        await controller.createRecurringBill(nextBill);
      } else {
        await controller.updateRecurringBill(nextBill);
      }
    }
  }

  String _frequencyLabel(String value) {
    switch (value) {
      case 'bimonthly':
        return 'Chaque 2 mois';
      case 'quarterly':
        return 'Chaque 3 mois';
      case 'yearly':
        return 'Annuel';
      default:
        return 'Mensuel';
    }
  }
}
