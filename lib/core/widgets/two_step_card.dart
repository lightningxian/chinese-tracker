import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../l10n/l10n.dart';
import '../../services/auth_service.dart';
import '../../services/two_step_service.dart';
import '../theme/app_theme.dart';
import '../utils/load_errors.dart';
import 'app_card.dart';
import 'first_load.dart';

/// Asks for the 6-digit code at sign-in. Null when the person cancels.
Future<String?> askTwoStepCode(BuildContext context, bool wrong) {
  final code = TextEditingController();
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      final l = ctx.l10n;
      void done() {
        if (code.text.trim().length >= 6) Navigator.pop(ctx, code.text);
      }

      return AlertDialog(
        title: Text(l.twoStepCodeTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.twoStepCodeBody),
            const SizedBox(height: 16),
            _CodeField(controller: code, error: wrong ? l.twoStepWrong : null, onDone: done),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.commonCancel)),
          FilledButton(onPressed: done, child: Text(l.twoStepContinue)),
        ],
      );
    },
  );
}

class _CodeField extends StatelessWidget {
  const _CodeField({required this.controller, required this.onDone, this.error});

  final TextEditingController controller;
  final VoidCallback onDone;
  final String? error;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        autofillHints: const [AutofillHints.oneTimeCode],
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(6),
        ],
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.w700),
        decoration: InputDecoration(labelText: context.l10n.twoStepCodeLabel, errorText: error),
        onSubmitted: (_) => onDone(),
      );
}

/// The admin's account page: two-step sign-in on or off.
class TwoStepCard extends StatefulWidget {
  const TwoStepCard({super.key});

  @override
  State<TwoStepCard> createState() => _TwoStepCardState();
}

class _TwoStepCardState extends State<TwoStepCard> {
  final _service = TwoStepService();
  late Future<MultiFactorInfo?> _factor = _service.current();

  Future<void> _change(MultiFactorInfo? factor) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    if (factor == null && !_service.emailVerified) {
      try {
        await _service.sendEmailCheck();
        messenger.showSnackBar(SnackBar(content: Text(l.twoStepVerifyEmail)));
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
      }
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _TwoStepDialog(service: _service, factor: factor),
    );
    if (ok != true || !mounted) return;
    messenger.showSnackBar(
        SnackBar(content: Text(factor == null ? l.twoStepNowOn : l.twoStepNowOff)));
    setState(() => _factor = _service.current());
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return FutureBuilder<MultiFactorInfo?>(
      future: _factor,
      builder: (context, snap) {
        if (snap.firstLoad) return const LoadingBlock(height: 72);
        final factor = snap.data;
        return AppCard(
          child: Row(
            children: [
              Icon(factor == null ? Icons.shield_outlined : Icons.verified_user_outlined,
                  color: factor == null ? AppColors.navy : AppColors.success),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.twoStepTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(factor == null ? l.twoStepOffHint : l.twoStepOnHint,
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: snap.hasError ? null : () => _change(factor),
                child: Text(factor == null ? l.twoStepTurnOn : l.twoStepTurnOff),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Password first (Firebase wants a fresh sign-in), then the picture to scan
/// and the first code. With a [factor] it turns the second step off instead.
class _TwoStepDialog extends StatefulWidget {
  const _TwoStepDialog({required this.service, this.factor});

  final TwoStepService service;
  final MultiFactorInfo? factor;

  @override
  State<_TwoStepDialog> createState() => _TwoStepDialogState();
}

class _TwoStepDialogState extends State<_TwoStepDialog> {
  final _password = TextEditingController();
  final _code = TextEditingController();
  TotpSecret? _secret;
  String? _qr;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    final l = context.l10n;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final secret = _secret;
      if (secret != null) {
        await widget.service.turnOn(secret, _code.text);
        if (mounted) Navigator.pop(context, true);
        return;
      }
      await context.read<AuthService>().reauthenticate(
            _password.text,
            askCode: (wrong) => mounted ? askTwoStepCode(context, wrong) : Future.value(),
          );
      final factor = widget.factor;
      if (factor != null) {
        await widget.service.turnOff(factor);
        if (mounted) Navigator.pop(context, true);
        return;
      }
      final fresh = await widget.service.begin();
      final url = await widget.service.qrUrl(fresh);
      if (mounted) {
        setState(() {
          _secret = fresh;
          _qr = url;
        });
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        setState(() => _error = switch (e.code) {
              'invalid-verification-code' => l.twoStepWrong,
              'wrong-password' || 'invalid-credential' => l.passwordCurrentWrong,
              'operation-not-allowed' || 'unsupported-first-factor' => l.twoStepNotReady,
              _ => friendlyError(e),
            });
      }
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final qr = _qr;
    return AlertDialog(
      title: Text(widget.factor == null ? l.twoStepTitle : l.twoStepTurnOff),
      scrollable: true,
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (qr == null) ...[
              Text(widget.factor == null ? l.twoStepIntro : l.twoStepOffBody),
              const SizedBox(height: 16),
              TextField(
                controller: _password,
                obscureText: true,
                autofocus: true,
                decoration: InputDecoration(
                    labelText: l.commonPassword, errorText: _error, errorMaxLines: 4),
                onSubmitted: (_) => _next(),
              ),
            ] else ...[
              Text(l.twoStepScan),
              const SizedBox(height: 12),
              Center(
                child: Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(12),
                  child: QrImageView(data: qr, size: 180),
                ),
              ),
              const SizedBox(height: 8),
              Text(l.twoStepKey, style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
              SelectableText(_secret!.secretKey,
                  style: const TextStyle(fontWeight: FontWeight.w600, letterSpacing: 1)),
              const SizedBox(height: 12),
              _CodeField(controller: _code, error: _error, onDone: _next),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context, false),
            child: Text(l.commonCancel)),
        FilledButton(
          onPressed: _busy ? null : _next,
          child: Text(qr == null ? l.twoStepContinue : l.twoStepTurnOn),
        ),
      ],
    );
  }
}
