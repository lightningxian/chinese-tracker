import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/money_format.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/shell_nested_page.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels_admin.dart';
import '../../l10n/labels_reports.dart';
import '../../models/pricing_settings.dart';
import '../../services/firestore_service.dart';
import '../../core/widgets/discard_guard.dart';
import '../../core/utils/load_errors.dart';

/// Admin → Payments → Price list. The things a payment can be for: name,
/// price and what the student gets. Invoices pick a row from here and the
/// server charges that price, so changing a row changes future invoices only.
class AdminPriceListScreen extends StatelessWidget {
  const AdminPriceListScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final firestore = context.read<FirestoreService>();
    return ShellNestedPage(
      embedded: embedded,
      title: l.adminPriceTitle,
      child: StreamBuilder<PricingSettings>(
        stream: firestore.watchPricing(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return _PriceListBody(pricing: snap.data!);
        },
      ),
    );
  }
}

class _PriceListBody extends StatefulWidget {
  const _PriceListBody({required this.pricing});

  final PricingSettings pricing;

  @override
  State<_PriceListBody> createState() => _PriceListBodyState();
}

class _PriceListBodyState extends State<_PriceListBody> {
  bool _busy = false;

  Future<void> _save(PricingSettings next) async {
    final l = context.l10n;
    setState(() => _busy = true);
    try {
      await context.read<FirestoreService>().updatePricing(next);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.adminPriceSaved)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.adminPriceSaveFailed(friendlyError(e)))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit([PriceItem? existing]) async {
    final result = await showDialog<PriceItem>(
      context: context,
      builder: (_) => _PriceItemDialog(
        existing: existing,
        takenIds: widget.pricing.items.map((i) => i.id).toSet(),
      ),
    );
    if (result == null) return;
    final items = [...widget.pricing.items];
    final index = items.indexWhere((i) => i.id == result.id);
    if (index >= 0) {
      items[index] = result;
    } else {
      items.add(result);
    }
    await _save(widget.pricing.copyWith(items: items));
  }

  Future<void> _remove(PriceItem item) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.adminPriceRemoveTitle(item.name)),
        content: Text(l.adminPriceRemoveBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: Text(l.loginRemove),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _save(
      widget.pricing.copyWith(
        items: widget.pricing.items.where((i) => i.id != item.id).toList(),
      ),
    );
  }

  Future<void> _editValidity() async {
    final l = context.l10n;
    final controller =
        TextEditingController(text: '${widget.pricing.termValidDays}');
    final days = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.adminPriceVoucherValidity),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: InputDecoration(
            labelText: l.adminPriceValidityDaysLabel,
            helperText: l.adminPriceValidityHelper,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(ctx, int.tryParse(controller.text.trim())),
            child: Text(l.adminPriceSave),
          ),
        ],
      ),
    );
    controller.dispose();
    if (days == null || days <= 0) return;
    await _save(widget.pricing.copyWith(termValidDays: days));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = widget.pricing;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          l.adminPriceIntro,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                l.adminPriceItems,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: AppColors.navy,
                ),
              ),
            ),
            FilledButton.icon(
              onPressed: _busy ? null : () => _edit(),
              icon: const Icon(Icons.add, size: 18),
              label: Text(l.adminPriceAddItem),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final item in p.items) ...[
          AppCard(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    switch (item.kind) {
                      PriceKind.sessions => Icons.confirmation_number_outlined,
                      PriceKind.book => Icons.menu_book_outlined,
                      PriceKind.registration => Icons.how_to_reg_outlined,
                      PriceKind.other => Icons.sell_outlined,
                    },
                    color: AppColors.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.nameChinese.isEmpty
                            ? item.name
                            : '${item.nameChinese} · ${item.name}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        [
                          l.adminPriceGives(item.givesLocalized(l)),
                          if (item.creditsSessions && item.validDays > 0)
                            l.voucherValidFor(item.validDays),
                          if (item.creditsSessions && !item.active)
                            l.voucherNotSoldInApp,
                        ].join(' · '),
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  formatRupiah(item.price),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: AppColors.navy,
                  ),
                ),
                IconButton(
                  tooltip: l.adminPriceEdit,
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: _busy ? null : () => _edit(item),
                ),
                IconButton(
                  tooltip: l.loginRemove,
                  icon: const Icon(Icons.delete_outline, size: 20),
                  color: AppColors.error,
                  onPressed: _busy ? null : () => _remove(item),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 12),
        AppCard(
          onTap: _busy ? null : _editValidity,
          child: Row(
            children: [
              Icon(Icons.event_available_outlined, color: AppColors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.adminPriceVoucherValidity,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      l.adminPriceValiditySummary(
                        p.termValidDays,
                        (p.termValidDays / 30).toStringAsFixed(
                          p.termValidDays % 30 == 0 ? 0 : 1,
                        ),
                      ),
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ],
          ),
        ),
        if (p.updatedAt != null) ...[
          const SizedBox(height: 12),
          Text(
            l.adminPriceLastSaved(
              '${p.updatedAt!.day}/${p.updatedAt!.month}/${p.updatedAt!.year}',
            ),
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }
}

class _PriceItemDialog extends StatefulWidget {
  const _PriceItemDialog({this.existing, required this.takenIds});

  final PriceItem? existing;
  final Set<String> takenIds;

  @override
  State<_PriceItemDialog> createState() => _PriceItemDialogState();
}

class _PriceItemDialogState extends State<_PriceItemDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _price = TextEditingController(
    text: widget.existing == null ? '' : '${widget.existing!.price}',
  );
  late final _sessions = TextEditingController(
    text: widget.existing == null || widget.existing!.sessions == 0
        ? ''
        : '${widget.existing!.sessions}',
  );
  late PriceKind _kind = widget.existing?.kind ?? PriceKind.sessions;
  // Build 5: the Chinese name, validity and whether the app sells it.
  late final _nameChinese =
      TextEditingController(text: widget.existing?.nameChinese ?? '');
  late final _validDays = TextEditingController(
    text: (widget.existing?.validDays ?? 0) > 0
        ? '${widget.existing!.validDays}'
        : (widget.existing == null ? '60' : ''),
  );
  late bool _active = widget.existing?.active ?? true;

  @override
  void dispose() {
    _nameChinese.dispose();
    _validDays.dispose();
    _name.dispose();
    _price.dispose();
    _sessions.dispose();
    super.dispose();
  }

  String _newId() {
    final base = _name.text
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    var id = base.isEmpty ? 'item' : base;
    var n = 2;
    while (widget.takenIds.contains(id)) {
      id = '${base}_$n';
      n++;
    }
    return id;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      PriceItem(
        id: widget.existing?.id ?? _newId(),
        name: _name.text.trim(),
        price: int.parse(_price.text.trim()),
        kind: _kind,
        sessions:
            _kind == PriceKind.sessions ? int.parse(_sessions.text.trim()) : 0,
        nameChinese: _nameChinese.text.trim(),
        validDays: _kind == PriceKind.sessions
            ? int.tryParse(_validDays.text.trim()) ?? 0
            : 0,
        active: _active,
      ),
    );
  }

  /// Owner 2026-11-24: what the editor held when it opened (or loaded).
  String? _startSig;
  String _sig() => [_name.text, _price.text, _sessions.text, _kind.name, _nameChinese.text, _validDays.text, '$_active'].join('|');
  bool get _dirty => _startSig != null && _sig() != _startSig;

  @override
  Widget build(BuildContext context) {
    if (_startSig == null && (true)) _startSig = _sig();
    return DiscardGuard(isDirty: () => _dirty, child: _buildEditor(context));
  }

  Widget _buildEditor(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(
        widget.existing == null ? l.adminPriceNewItem : l.adminPriceEditItem,
      ),
      content: Form(
        key: _formKey,
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: l.adminPriceName,
                  hintText: l.adminPriceNameHint,
                ),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? l.adminPriceNameRequired : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameChinese,
                decoration: InputDecoration(
                  labelText: l.voucherNameChinese,
                  hintText: '8次课程',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _price,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: l.adminPricePriceLabel,
                  hintText: '2450000',
                ),
                validator: (v) {
                  final n = int.tryParse((v ?? '').trim());
                  return n == null || n <= 0 ? l.adminPricePriceInvalid : null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<PriceKind>(
                initialValue: _kind,
                decoration: InputDecoration(labelText: l.adminPriceWhatItGives),
                items: [
                  for (final k in PriceKind.values)
                    DropdownMenuItem(value: k, child: Text(k.localized(l))),
                ],
                onChanged: (k) => setState(() => _kind = k ?? _kind),
              ),
              if (_kind == PriceKind.sessions) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _sessions,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: l.adminPriceSessionsLabel,
                    hintText: '8',
                  ),
                  validator: (v) {
                    final n = int.tryParse((v ?? '').trim());
                    return n == null || n <= 0
                        ? l.adminPriceSessionsInvalid
                        : null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _validDays,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: l.voucherValidDays,
                    hintText: '60',
                  ),
                  validator: (v) {
                    final t = (v ?? '').trim();
                    if (t.isEmpty) return null;
                    final n = int.tryParse(t);
                    return n == null || n <= 0 ? l.adminPriceSessionsInvalid : null;
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _active,
                  onChanged: (v) => setState(() => _active = v),
                  title: Text(l.voucherSoldInApp),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.maybePop(context),
          child: Text(l.commonCancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l.adminPriceSave)),
      ],
    );
  }
}
