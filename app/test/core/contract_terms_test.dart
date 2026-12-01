import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:strong_box/core/constants/contract_terms.g.dart';

/// Guards the storage contract's terms: fails if `contract_terms.g.dart` or
/// the functions' copy drifted from `packages/legal/contract_terms.json`
/// (run `node packages/legal/build.mjs`) — what the client sees when they
/// sign must be what the signed PDF records.
void main() {
  final source = File('../packages/legal/contract_terms.json');
  final json = jsonDecode(source.readAsStringSync()) as Map<String, dynamic>;

  test('the app shows the terms in contract_terms.json', () {
    expect(ContractTerms.title, json['title']);
    expect(ContractTerms.version, json['version']);
    expect(ContractTerms.termsUrl, json['termsUrl']);
    expect(ContractTerms.acceptance, json['acceptance']);
    expect(
      ContractTerms.terms,
      [
        for (final t in (json['terms'] as List).cast<Map<String, dynamic>>())
          (t['heading'], t['body']),
      ],
    );
  });

  test('the contract PDF prints the same terms', () {
    final functions = jsonDecode(
            File('../functions/src/contract-terms.g.json').readAsStringSync())
        as Map<String, dynamic>;
    expect(functions, json);
  });
}
