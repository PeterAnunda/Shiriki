/// A tiny reader for the terms and privacy documents: headings, bullet points and
/// paragraphs, with **bold** spans. Shared by the app screens and the web pages.
library;

import '../config.dart';

enum LegalBlockType { title, heading, bullet, paragraph }

class LegalBlock {
  const LegalBlock(this.type, this.text);
  final LegalBlockType type;
  final String text;
}

String fillLegalPlaceholders(String source) => source
    .replaceAll('{{SUPPORT_EMAIL}}', AppConfig.supportEmail)
    .replaceAll('{{UPDATED}}', AppConfig.legalUpdated);

List<LegalBlock> parseLegal(String source) {
  final blocks = <LegalBlock>[];
  final paragraph = <String>[];
  void flush() {
    if (paragraph.isNotEmpty) {
      blocks.add(LegalBlock(LegalBlockType.paragraph, paragraph.join(' ')));
      paragraph.clear();
    }
  }

  for (final raw in fillLegalPlaceholders(source).split('\n')) {
    final line = raw.trim();
    if (line.isEmpty) {
      flush();
    } else if (line.startsWith('## ')) {
      flush();
      blocks.add(LegalBlock(LegalBlockType.heading, line.substring(3)));
    } else if (line.startsWith('# ')) {
      flush();
      blocks.add(LegalBlock(LegalBlockType.title, line.substring(2)));
    } else if (line.startsWith('- ')) {
      flush();
      blocks.add(LegalBlock(LegalBlockType.bullet, line.substring(2)));
    } else {
      paragraph.add(line);
    }
  }
  flush();
  return blocks;
}

/// Splits text into plain and **bold** runs: (text, isBold).
List<(String, bool)> boldRuns(String text) {
  final parts = text.split('**');
  return [
    for (var i = 0; i < parts.length; i++)
      if (parts[i].isNotEmpty) (parts[i], i.isOdd),
  ];
}
