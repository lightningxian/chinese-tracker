import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/l10n.dart';
import '../../models/landing_content.dart';

/// Owner 2026-12-14: "Need help? Chat with us" on the pages before the app
/// opens (sign in, waiting for approval, privacy). The number is the one the
/// admin set on **Landing page**, the built-in one until it is read.
class ContactCentreButton extends StatefulWidget {
  const ContactCentreButton({super.key});

  @override
  State<ContactCentreButton> createState() => _ContactCentreButtonState();
}

class _ContactCentreButtonState extends State<ContactCentreButton> {
  var _content = const LandingContent();

  @override
  void initState() {
    super.initState();
    // Read before the tap: Safari blocks a new tab opened after a wait.
    LandingContentStore().read().then((c) {
      if (mounted) setState(() => _content = c);
    });
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: () => launchUrl(
          Uri.parse('https://wa.me/${_content.whatsAppNumber}'),
          mode: LaunchMode.externalApplication,
        ),
        icon: const Icon(Icons.chat_outlined),
        label: Text(context.l10n.contactNeedHelp),
      );
}
