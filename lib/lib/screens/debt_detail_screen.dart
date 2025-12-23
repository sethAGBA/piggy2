import 'package:flutter/material.dart';

import '../controllers/finance_controller.dart';
import '../models/finance_models.dart';
import 'screen_helpers.dart';

class DebtDetailScreen extends StatefulWidget {
  const DebtDetailScreen({super.key, required this.controller, required this.debt});

  final FinanceController controller;
  final DebtItem debt;

  @override
  State<DebtDetailScreen> createState() => _DebtDetailScreenState();
}

class _DebtDetailScreenState extends State<DebtDetailScreen> {
  late Future<List<DebtPayment>> _paymentsFuture;

  @override
  void initState() {
    super.initState();
    _paymentsFuture = widget.controller.getDebtPayments(widget.debt.id);
  }

  void _reloadPayments() {
    setState(() {
      _paymentsFuture = widget.controller.getDebtPayments(widget.debt.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final debt = widget.controller.debts.firstWhere(
      (item) => item.id == widget.debt.id,
      orElse: () => widget.debt,
    );
    final account = widget.controller.accounts.firstWhere(
      (acc) => acc.id == debt.accountId,
      orElse: () => AccountItem(
        id: 0,
        name: 'Compte',
        type: 'checking',
        balance: 0,
        color: const Color(0xFF9CA3AF),
      ),
    );
    final typeLabel = debt.type == 'owed_to_me' ? 'Avoir' : 'Doit';
    final typeColor = debt.type == 'owed_to_me' ? const Color(0xFF0EA5E9) : const Color(0xFFF97316);
    final statusLabel = debt.status == 'soldee' ? 'Soldee' : 'En cours';

    return Scaffold(
      appBar: AppBar(title: Text(debt.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          sectionCard(
            title: 'Resume',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _detailRow('Type', typeLabel),
                _detailRow('Compte', account.name),
                if (debt.dueDate != null) _detailRow('Echeance', formatDate(debt.dueDate!)),
                _detailRow('Statut', statusLabel),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Solde restant', style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(
                      '${formatCurrency(debt.remainingAmount)} FCFA',
                      style: TextStyle(fontWeight: FontWeight.bold, color: typeColor),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Montant initial'),
                    Text('${formatCurrency(debt.totalAmount)} FCFA', style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
                if (debt.note != null && debt.note!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Note', style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(debt.note!),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          sectionCard(
            title: 'Paiements',
            actions: [
              TextButton(
                onPressed: () => _openPaymentDialog(context),
                child: const Text('Ajouter'),
              ),
            ],
            child: FutureBuilder<List<DebtPayment>>(
              future: _paymentsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final payments = snapshot.data ?? [];
                if (payments.isEmpty) {
                  return const Text('Aucun paiement enregistre.');
                }
                return Column(
                  children: payments.map((payment) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(formatDate(payment.date)),
                          Text(
                            '${formatCurrency(payment.amount)} FCFA',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Future<void> _openPaymentDialog(BuildContext context) async {
    final debt = widget.controller.debts.firstWhere(
      (item) => item.id == widget.debt.id,
      orElse: () => widget.debt,
    );
    if (debt.remainingAmount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dette deja soldee.')));
      return;
    }

    final categories = widget.controller.categories.where((c) {
      return debt.type == 'owed_to_me' ? c.type == 'income' : c.type == 'expense';
    }).toList();

    if (categories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ajoutez d abord une categorie adaptee.')),
      );
      return;
    }

    final amountController = TextEditingController(text: debt.remainingAmount.toStringAsFixed(0));
    final descriptionController = TextEditingController();
    int categoryId = categories.first.id;
    int accountId = debt.accountId;
    DateTime date = DateTime.now();

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Enregistrer un paiement'),
        content: SingleChildScrollView(
          child: Column(
            children: [
              TextField(
                controller: amountController,
                decoration: const InputDecoration(labelText: 'Montant'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                value: accountId,
                decoration: const InputDecoration(labelText: 'Compte'),
                items: widget.controller.accounts
                    .map((acc) => DropdownMenuItem(value: acc.id, child: Text(acc.name)))
                    .toList(),
                onChanged: (value) => accountId = value ?? accountId,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                value: categoryId,
                decoration: const InputDecoration(labelText: 'Categorie'),
                items: categories.map((cat) => DropdownMenuItem(value: cat.id, child: Text(cat.name))).toList(),
                onChanged: (value) => categoryId = value ?? categoryId,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.calendar_today, size: 18),
                      label: Text(formatDate(date)),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: date,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) {
                          date = picked;
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descriptionController,
                decoration: const InputDecoration(labelText: 'Description'),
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
      final amount = double.tryParse(amountController.text.replaceAll(',', '.')) ?? 0;
      if (amount <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Montant invalide.')));
        return;
      }
      if (amount > debt.remainingAmount) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Montant superieur au solde restant.')),
        );
        return;
      }
      await widget.controller.recordDebtPayment(
        debt: debt,
        amount: amount,
        categoryId: categoryId,
        accountId: accountId,
        date: date,
        description: descriptionController.text.trim().isEmpty ? null : descriptionController.text.trim(),
      );
      if (!context.mounted) {
        return;
      }
      Navigator.pop(context);
      _reloadPayments();
    }
  }
}
