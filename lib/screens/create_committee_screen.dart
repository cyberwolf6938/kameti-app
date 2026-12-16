import 'package:flutter/material.dart';

import '../data/store.dart';
import '../models/models.dart';
import '../utils/format.dart';

class CreateCommitteeScreen extends StatefulWidget {
  const CreateCommitteeScreen({super.key});

  @override
  State<CreateCommitteeScreen> createState() => _CreateCommitteeScreenState();
}

class _CreateCommitteeScreenState extends State<CreateCommitteeScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _members = TextEditingController(text: '10');
  final TextEditingController _amount = TextEditingController(text: '5000');

  Frequency _frequency = Frequency.monthly;
  late DateTime _start = DateTime(DateTime.now().year, DateTime.now().month + 1, 1);

  @override
  void initState() {
    super.initState();
    // Rebuild the pot preview whenever a number changes.
    _members.addListener(_refresh);
    _amount.addListener(_refresh);
  }

  @override
  void dispose() {
    _name.dispose();
    _members.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  int get _memberCount => int.tryParse(_members.text.trim()) ?? 0;
  int get _amountValue => int.tryParse(_amount.text.trim()) ?? 0;

  Future<void> _pickStart() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: now,
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null) setState(() => _start = picked);
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    AppStore.instance.createCommittee(
      name: _name.text.trim(),
      memberCount: _memberCount,
      frequency: _frequency,
      amount: _amountValue,
      startDate: _start,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('New committee')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Committee name'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _members,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Number of members',
                helperText: 'You are the first member (admin). Add names later.',
              ),
              validator: (v) {
                final n = int.tryParse(v?.trim() ?? '');
                if (n == null || n < 2 || n > 50) return 'Between 2 and 50';
                return null;
              },
            ),
            const SizedBox(height: 20),
            Text('Payment frequency', style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            SegmentedButton<Frequency>(
              segments: const [
                ButtonSegment(value: Frequency.daily, label: Text('Daily')),
                ButtonSegment(value: Frequency.weekly, label: Text('Weekly')),
                ButtonSegment(value: Frequency.monthly, label: Text('Monthly')),
              ],
              selected: {_frequency},
              onSelectionChanged: (s) => setState(() => _frequency = s.first),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _amount,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Amount per member (Rs.)',
              ),
              validator: (v) {
                final n = int.tryParse(v?.trim() ?? '');
                if (n == null || n <= 0) return 'Enter a valid amount';
                return null;
              },
            ),
            const SizedBox(height: 20),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              tileColor: cs.surfaceContainerLowest,
              leading: const Icon(Icons.calendar_month_outlined),
              title: const Text('Start date'),
              subtitle: Text(
                '${_start.day}/${_start.month}/${_start.year}',
              ),
              onTap: _pickStart,
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total pot per cycle',
                          style: TextStyle(color: cs.onPrimaryContainer),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          formatRs(_amountValue * _memberCount),
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: cs.onPrimaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '$_memberCount × ${formatRs(_amountValue)}',
                    style: TextStyle(color: cs.onPrimaryContainer),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _submit,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              child: const Text('Create committee'),
            ),
          ],
        ),
      ),
    );
  }
}
