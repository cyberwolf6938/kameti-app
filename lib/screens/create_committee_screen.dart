import 'package:flutter/material.dart';

import '../ads/ads.dart';
import '../l10n/strings.dart';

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

  /// How often members pay.
  Frequency _frequency = Frequency.monthly;

  /// How often the committee opens (payout).
  Frequency _payout = Frequency.monthly;

  int get _perCycle => _frequency.perCycle(_payout);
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
      frequency: _payout,
      payFrequency: _frequency,
      amount: _amountValue,
      startDate: _start,
    );
    Navigator.of(context).pop();
    // Only after the committee is saved and the form is closed.
    Ads.showAfterCommitteeCreated();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(tr('New committee'))),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _name,
              decoration: InputDecoration(labelText: tr('Committee name')),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? tr('Enter a name') : null,
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _members,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: tr('Number of members'),
                helperText: tr('You are the first member (admin). Add names later.'),
              ),
              validator: (v) {
                final n = int.tryParse(v?.trim() ?? '');
                if (n == null || n < 2 || n > 50) return tr('Between 2 and 50');
                return null;
              },
            ),
            const SizedBox(height: 20),
            Text(tr('Payout frequency'), style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            SegmentedButton<Frequency>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: Frequency.daily, label: Text(tr('Daily'))),
                ButtonSegment(value: Frequency.weekly, label: Text(tr('Weekly'))),
                ButtonSegment(value: Frequency.monthly, label: Text(tr('Monthly'))),
              ],
              selected: {_payout},
              onSelectionChanged: (s) => setState(() {
                _payout = s.first;
                // Members can't pay less often than the committee opens.
                if (_frequency.index > _payout.index) _frequency = _payout;
              }),
            ),
            const SizedBox(height: 20),
            Text(tr('Payment frequency'), style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            SegmentedButton<Frequency>(
              showSelectedIcon: false,
              segments: [
                for (final f in Frequency.values)
                  if (f.index <= _payout.index)
                    ButtonSegment(value: f, label: Text(f.label)),
              ],
              selected: {_frequency},
              onSelectionChanged: (s) => setState(() => _frequency = s.first),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _amount,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: tr('Amount per payment (Rs.)'),
                helperText: _perCycle > 1
                    ? tr('{n} payments per {period}', {'n': _perCycle, 'period': tr(_payout == Frequency.weekly ? 'week' : 'month')})
                    : null,
              ),
              validator: (v) {
                final n = int.tryParse(v?.trim() ?? '');
                if (n == null || n <= 0) return tr('Enter a valid amount');
                return null;
              },
            ),
            const SizedBox(height: 20),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: cs.outlineVariant),
              ),
              tileColor: cs.surfaceContainerLowest,
              leading: const Icon(Icons.calendar_month_outlined),
              title: Text(tr('Start date')),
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
                          tr(_payout == Frequency.daily ? 'Pot per day' : _payout == Frequency.weekly ? 'Pot per week' : 'Pot per month'),
                          style: TextStyle(color: cs.onPrimaryContainer),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          formatRs(_amountValue * _perCycle * _memberCount),
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: cs.onPrimaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _perCycle > 1
                        ? '$_memberCount × $_perCycle × ${formatRs(_amountValue)}'
                        : '$_memberCount × ${formatRs(_amountValue)}',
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
              child: Text(tr('Create committee')),
            ),
          ],
        ),
      ),
    );
  }
}
