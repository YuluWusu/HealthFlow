import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthcare/services/health_rag_service.dart';
import 'package:healthcare/utils/health_rule_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Map<String, dynamic> knowledge;
  late Map<String, dynamic> rules;
  late Map<String, dynamic> sourcesRegistry;
  late HealthRuleEngine engine;
  late HealthRagService rag;

  setUpAll(() async {
    knowledge = jsonDecode(
      await rootBundle.loadString('assets/health/health_knowledge.json'),
    ) as Map<String, dynamic>;
    rules = jsonDecode(
      await rootBundle.loadString('assets/health/health_rules.json'),
    ) as Map<String, dynamic>;
    sourcesRegistry = jsonDecode(
      await rootBundle.loadString('assets/health/health_sources.json'),
    ) as Map<String, dynamic>;
    engine = await HealthRuleEngine.load();
    rag = await HealthRagService.load();
  });

  test('knowledge base contains 45-50 unique entries matching rule set version', () {
    final chunks = (knowledge['chunks'] as List).cast<Map<String, dynamic>>();
    expect(chunks.length, inInclusiveRange(45, 50));
    expect(knowledge['rule_set_version'], rules['version']);
    expect(sourcesRegistry['rule_set_version'], rules['version']);

    final ids = chunks.map((c) => c['id'] as String).toList();
    expect(ids.toSet().length, ids.length, reason: 'Duplicate chunk IDs found');

    final normalizedTexts =
        chunks.map((c) => (c['text'] as String).trim().toLowerCase()).toList();
    expect(
      normalizedTexts.toSet().length,
      normalizedTexts.length,
      reason: 'Duplicate chunk text found',
    );
  });

  test('every chunk has complete citation metadata and resolves to registry and rules', () {
    final metrics = (rules['metrics'] as Map<String, dynamic>).keys.toSet();
    final ruleSources = rules['sources'] as Map<String, dynamic>;
    final registryById = {
      for (final s in (sourcesRegistry['sources'] as List).cast<Map<String, dynamic>>())
        s['source_id'] as String: s,
    };
    final validRuleIds = <String, String>{};
    (rules['metrics'] as Map<String, dynamic>).forEach((metricId, rawMetric) {
      for (final r in ((rawMetric as Map<String, dynamic>)['rules'] as List).cast<Map<String, dynamic>>()) {
        validRuleIds[r['id'] as String] = metricId;
      }
    });

    final chunks = (knowledge['chunks'] as List).cast<Map<String, dynamic>>();
    for (final c in chunks) {
      final id = c['id'] as String;
      final metric = c['metric'] as String;
      final sourceId = c['source_id'] as String;
      final url = c['url'] as String;
      final section = c['section'] as String;
      final citation = c['citation'] as Map<String, dynamic>;

      expect(metrics, contains(metric), reason: '$id uses unknown metric $metric');
      expect(ruleSources.containsKey(sourceId), isTrue, reason: '$id unknown rule source $sourceId');
      expect(registryById.containsKey(sourceId), isTrue, reason: '$id missing registry source $sourceId');
      expect(url, equals((ruleSources[sourceId] as Map<String, dynamic>)['url']));
      expect(url, startsWith('https://'));
      expect(url, isNot(anyOf('https://www.who.int/', 'https://www.cdc.gov/', 'https://example.org/')));
      expect(section.trim(), isNotEmpty, reason: '$id missing exact section');

      for (final key in [
        'issuing_organization',
        'document_title',
        'source_url',
        'source_type',
        'accessed_at',
        'verification_status',
        'evidence_statement',
      ]) {
        expect('${citation[key] ?? ''}'.trim(), isNotEmpty, reason: '$id missing citation.$key');
      }
      expect(citation['source_url'], equals(url));

      for (final ruleId in (c['rule_ids'] as List).cast<String>()) {
        expect(validRuleIds[ruleId], equals(metric), reason: '$id links mismatched rule $ruleId');
      }
    }
  });

  test('all five authoritative organizations are represented and all 32 rules have source attribution', () {
    final orgs = (sourcesRegistry['sources'] as List)
        .cast<Map<String, dynamic>>()
        .map((s) => s['organization'] as String)
        .toSet();
    expect(
      orgs,
      containsAll([
        'Bộ Y tế',
        'WHO',
        'American Diabetes Association',
        'American Heart Association',
        'CDC',
      ]),
    );

    final ruleSources = rules['sources'] as Map<String, dynamic>;
    final registryList = (sourcesRegistry['sources'] as List).cast<Map<String, dynamic>>();
    expect(registryList.length, ruleSources.length);
    final chunksBySource = <String, Set<String>>{};
    for (final c in (knowledge['chunks'] as List).cast<Map<String, dynamic>>()) {
      chunksBySource.putIfAbsent(c['source_id'] as String, () => <String>{}).add(c['id'] as String);
    }
    final rulesBySource = <String, Set<String>>{};
    var ruleCount = 0;
    for (final rawMetric in (rules['metrics'] as Map<String, dynamic>).values) {
      for (final r in ((rawMetric as Map<String, dynamic>)['rules'] as List).cast<Map<String, dynamic>>()) {
        ruleCount++;
        final sids = (r['source_ids'] as List).cast<String>();
        expect(sids, isNotEmpty, reason: 'Rule ${r['id']} has no source attribution');
        for (final sid in sids) {
          expect(ruleSources.containsKey(sid), isTrue, reason: 'Rule ${r['id']} cites unknown $sid');
          rulesBySource.putIfAbsent(sid, () => <String>{}).add(r['id'] as String);
        }
      }
    }
    for (final s in registryList) {
      final sid = s['source_id'] as String;
      expect(ruleSources.containsKey(sid), isTrue, reason: 'Registry source $sid missing in health_rules.json');
      expect(
        s['source_url'],
        equals((ruleSources[sid] as Map<String, dynamic>)['url']),
        reason: 'Registry source_url mismatch for $sid',
      );
      final sections = (s['sections_used'] as List).cast<String>();
      expect(sections.toSet().length, sections.length, reason: 'Duplicate sections_used for $sid');
      expect(
        (s['associated_chunk_ids'] as List).cast<String>().toSet(),
        equals(chunksBySource[sid] ?? const <String>{}),
        reason: 'associated_chunk_ids drift for $sid',
      );
      expect(
        (s['associated_rule_ids'] as List).cast<String>().toSet(),
        equals(rulesBySource[sid] ?? const <String>{}),
        reason: 'associated_rule_ids drift for $sid',
      );
    }
    expect(ruleCount, 32);
    expect((rules['evaluation'] as Map<String, dynamic>)['strategy'], 'first_match');
    expect(rag.retrieve(
      metric: 'bmi',
      result: engine.evaluate(
        metric: 'bmi',
        value: 24.5,
        context: const {'age_years': 25, 'pregnant': false, 'adult_asian': true},
      ),
      engine: engine,
    ), isNotEmpty);
  });
}
