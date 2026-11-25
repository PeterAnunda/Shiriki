import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shiriki/core/legal_doc.dart';

void main() {
  test('parses titles, headings, bullets and joined paragraphs', () {
    final blocks = parseLegal('# Title\n\nFirst line\nsecond line.\n\n## Heading\n\n- One\n- **Two** items\n');
    expect(blocks.map((b) => b.type), [
      LegalBlockType.title,
      LegalBlockType.paragraph,
      LegalBlockType.heading,
      LegalBlockType.bullet,
      LegalBlockType.bullet,
    ]);
    expect(blocks[1].text, 'First line second line.');
  });

  test('splits bold runs', () {
    expect(boldRuns('**Your email**, to sign in.'), [('Your email', true), (', to sign in.', false)]);
    expect(boldRuns('plain'), [('plain', false)]);
  });

  test('the bundled documents have no unfilled placeholders', () {
    for (final name in ['terms', 'privacy']) {
      final text = parseLegal(File('assets/legal/$name.md').readAsStringSync()).map((b) => b.text).join('\n');
      expect(text, isNot(contains('{{')), reason: name);
    }
  });
}
