import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/l10n.dart';
import '../../models/landing_content.dart';

/// Owner 2026-12-14: "Need help? Chat with us" on the pages before the app
/// opens (sign in, waiting for approval, privacy); since 2026-12-22 also on
/// the profile tabs and the student's class page. The number is the one the
/// admin set on **Landing page**, the built-in one until it is read.
class ContactCentreButton extends StatefulWidget {
  const ContactCentreButton({super.key, this.message, this.label});

  /// Text already typed in the WhatsApp chat. It travels in a web address:
  /// never a name, a phone number or other personal details.
  final String? message;

  /// "Need help? WhatsApp us" when null.
  final String? label;

  static Uri chatUri(LandingContent content, [String? message]) {
    final text = message?.trim() ?? '';
    return Uri.parse('https://wa.me/${content.whatsAppNumber}'
        '${text.isEmpty ? '' : '?text=${Uri.encodeComponent(text)}'}');
  }

  @visibleForTesting
  static Future<LandingContent> Function() readContent =
      () => LandingContentStore().read();

  @visibleForTesting
  static Future<void> Function(Uri uri) openUri =
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication);

  @override
  State<ContactCentreButton> createState() => _ContactCentreButtonState();
}

class _ContactCentreButtonState extends State<ContactCentreButton> {
  var _content = const LandingContent();

  @override
  void initState() {
    super.initState();
    // Read before the tap: Safari blocks a new tab opened after a wait.
    ContactCentreButton.readContent().then((c) {
      if (mounted) setState(() => _content = c);
    });
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: () => ContactCentreButton.openUri(
          ContactCentreButton.chatUri(_content, widget.message),
        ),
        icon: const Icon(Icons.chat_outlined),
        label: Text(widget.label ?? context.l10n.contactNeedHelp),
      );
}
