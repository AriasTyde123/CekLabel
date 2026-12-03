import 'dart:convert';

import 'package:ceklabel/models/risk_level.dart';
import 'package:ceklabel/models/shopping_tips.dart';
import 'package:ceklabel/services/shopping_tip_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _sampleRequest = TipRequest(
  resultId: '1',
  productName: 'Biskuit Cokelat Krim',
  overallLevel: RiskLevel.danger,
  allergenGroups: ['Susu'],
  crossContaminationGroups: ['Kacang'],
  hasHiddenSugar: true,
  hasAdditives: true,
  riskyIngredients: ['Susu', 'Maltodekstrin'],
  allIngredients: ['Tepung Terigu', 'Susu', 'Maltodekstrin', 'Garam'],
);

void main() {
  test('returns offline fallback tips and safer alternatives when API key is missing', () async {
    final service = ShoppingTipService(apiKey: '');
    final result = await service.generate(_sampleRequest);

    expect(result.isOffline, isTrue);
    expect(result.tips, isNotEmpty);
    expect(result.tips.first.toLowerCase(), contains('bebas susu'));
    expect(result.alternatives.length, greaterThanOrEqualTo(2));
    expect(result.alternatives.first.name, contains('Biskuit / Kue'));
    expect(result.alternatives.first.name, contains('Bebas Susu'));
  });

  test('returns empty alternatives when product is already safe', () async {
    final service = ShoppingTipService(apiKey: '');
    const safeRequest = TipRequest(
      resultId: '2',
      productName: 'Oat Gulung',
      overallLevel: RiskLevel.safe,
      allergenGroups: [],
      crossContaminationGroups: [],
      hasHiddenSugar: false,
      hasAdditives: false,
      riskyIngredients: [],
    );

    final result = await service.generate(safeRequest);
    expect(result.alternatives, isEmpty);
  });

  test('parses structured Gemini JSON tips and safer alternatives when online', () async {
    final client = MockClient((request) async {
      expect(request.headers['x-goog-api-key'], 'test-key');
      final payload = {
        'candidates': [
          {
            'content': {
              'parts': [
                {
                  'text': jsonEncode({
                    'tips': [
                      "Cari biskuit berlabel 'bebas susu/dairy-free' tanpa bubuk whey.",
                      'Pilih varian tanpa gula tambahan dan pewarna sintetis.',
                    ],
                    'alternatives': [
                      {
                        'name': 'Biskuit Oat Bebas Susu (Dairy-Free)',
                        'reason': 'Menggunakan minyak nabati tanpa bubuk whey maupun susu bubuk.',
                        'labelHint': "Cari label 'Dairy-Free'",
                      },
                      {
                        'name': 'Biskuit Kelapa Tanpa Kacang',
                        'reason': 'Renyah alami tanpa kacang tanah maupun pengemulsi susu.',
                        'labelHint': "Cari label 'Bebas Kacang'",
                      },
                    ],
                  }),
                },
              ],
            },
          },
        ],
      };
      return http.Response(jsonEncode(payload), 200);
    });

    final service = ShoppingTipService(client: client, apiKey: 'test-key');
    final result = await service.generate(_sampleRequest);

    expect(result.isOffline, isFalse);
    expect(result.tips.length, 2);
    expect(result.tips.first, contains('dairy-free'));
    expect(result.alternatives.length, 2);
    expect(result.alternatives.first.name, 'Biskuit Oat Bebas Susu (Dairy-Free)');
    expect(result.alternatives.first.labelHint, "Cari label 'Dairy-Free'");
  });

  test('falls back to offline tips and alternatives when Gemini API returns error', () async {
    final client = MockClient((_) async => http.Response('Internal Server Error', 500));
    final service = ShoppingTipService(client: client, apiKey: 'test-key');

    final result = await service.generate(_sampleRequest);
    expect(result.isOffline, isTrue);
    expect(result.tips, isNotEmpty);
    expect(result.alternatives, isNotEmpty);
  });
}
