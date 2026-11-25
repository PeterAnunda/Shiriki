import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/legal_doc.dart';

enum LegalDoc {
  terms('Terms of use', 'assets/legal/terms.md'),
  privacy('Privacy policy', 'assets/legal/privacy.md');

  const LegalDoc(this.title, this.asset);
  final String title;
  final String asset;
}

/// The terms or privacy policy. Readable without signing in.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.doc});
  final LegalDoc doc;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(doc.title)),
      body: FutureBuilder<String>(
        future: rootBundle.loadString(doc.asset),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final blocks = parseLegal(snap.data!).where((b) => b.type != LegalBlockType.title).toList();
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                children: [for (final b in blocks) _block(theme, b)],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _block(ThemeData theme, LegalBlock b) {
    final body = theme.textTheme.bodyLarge?.copyWith(height: 1.5);
    TextSpan rich(TextStyle? style) => TextSpan(
          style: style,
          children: [
            for (final (text, bold) in boldRuns(b.text))
              TextSpan(text: text, style: bold ? const TextStyle(fontWeight: FontWeight.w700) : null),
          ],
        );
    switch (b.type) {
      case LegalBlockType.heading:
        return Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 8),
          child: Text(b.text, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        );
      case LegalBlockType.bullet:
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(padding: const EdgeInsets.only(right: 10), child: Text('•', style: body)),
              Expanded(child: Text.rich(rich(body))),
            ],
          ),
        );
      case LegalBlockType.paragraph:
      case LegalBlockType.title:
        return Padding(padding: const EdgeInsets.only(bottom: 12), child: Text.rich(rich(body)));
    }
  }
}
