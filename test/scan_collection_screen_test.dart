import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ceklabel/models/family_profile.dart';
import 'package:ceklabel/models/risk_level.dart';
import 'package:ceklabel/models/scan_result.dart';
import 'package:ceklabel/providers/profile_provider.dart';
import 'package:ceklabel/providers/scan_provider.dart';
import 'package:ceklabel/routes.dart';
import 'package:ceklabel/screens/scan_collection_screen.dart';
import 'package:ceklabel/services/detection_service.dart';
import 'package:ceklabel/services/dictionary_service.dart';
import 'package:ceklabel/services/history_service.dart';
import 'package:ceklabel/services/ocr_service.dart';
import 'package:ceklabel/services/profile_service.dart';

class _StubOcr implements OcrService {
  String text = '';

  @override
  Future<String?> pickImage(ScanSource source) async => 'label.jpg';

  @override
  Future<String?> retrieveLostImagePath() async => null;

  @override
  Future<String> recognizeText(String imagePath) async => text;

  @override
  Future<void> dispose() async {}
}

void main() {
  final dictionary = DictionaryService().parse(File('assets/ingredients.json').readAsStringSync());

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<(ScanProvider, ProfileProvider)> seedData({required bool saveAll}) async {
    final ocr = _StubOcr();
    final detection = DetectionService();
    final history = HistoryService();
    final scanProvider = ScanProvider(ocr, detection, history);
    final profileProvider = ProfileProvider(ProfileService());

    await profileProvider.saveProfile(const FamilyProfile(
      id: 'p1',
      name: 'Anak',
      role: 'Anak',
      allergens: {'Susu'},
    ));
    scanProvider.updateDependencies(dictionary, profileProvider.activeProfiles);

    // 1. Safe item (oldest, starts with 'Z')
    final r1 = ScanResult(
      id: '1',
      rawText: 'Zaitun Crackers\nKomposisi: Garam',
      detectedIngredients: detection.detect(rawText: 'Garam', dictionary: dictionary, selectedAllergens: {'Susu'}),
      dangerCount: 0,
      cautionCount: 0,
      safeCount: 1,
      scannedAt: DateTime(2026, 1, 1, 10),
      createdAt: DateTime(2026, 1, 1, 10),
      productName: 'Zaitun Crackers',
      brand: 'Sehat',
      isSaved: saveAll,
    );
    // 2. Caution item (middle, starts with 'B')
    final r2 = ScanResult(
      id: '2',
      rawText: 'Biskuit Gula\nKomposisi: Maltodekstrin',
      detectedIngredients:
          detection.detect(rawText: 'Maltodekstrin', dictionary: dictionary, selectedAllergens: {'Susu'}),
      dangerCount: 0,
      cautionCount: 1,
      safeCount: 0,
      scannedAt: DateTime(2026, 1, 2, 10),
      createdAt: DateTime(2026, 1, 2, 10),
      productName: 'Biskuit Gula',
      brand: 'Manis',
      isSaved: saveAll,
    );
    // 3. Danger item (newest, starts with 'A')
    final r3 = ScanResult(
      id: '3',
      rawText: 'Almond Milk\nKomposisi: Susu Bubuk',
      detectedIngredients: detection.detect(rawText: 'Susu Bubuk', dictionary: dictionary, selectedAllergens: {'Susu'}),
      dangerCount: 1,
      cautionCount: 0,
      safeCount: 0,
      scannedAt: DateTime(2026, 1, 3, 10),
      createdAt: DateTime(2026, 1, 3, 10),
      productName: 'Almond Milk',
      brand: 'DairyCo',
      isSaved: saveAll,
    );

    await history.save([r3, r2, r1]);
    await scanProvider.loadHistory();
    return (scanProvider, profileProvider);
  }

  testWidgets('Riwayat Pindaian omits row icons and deletes a scan with confirmation', (tester) async {
    late ScanProvider scanProvider;
    late ProfileProvider profileProvider;
    await tester.runAsync(() async {
      final seeded = await seedData(saveAll: false);
      scanProvider = seeded.$1;
      profileProvider = seeded.$2;
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ScanProvider>.value(value: scanProvider),
          ChangeNotifierProvider<ProfileProvider>.value(value: profileProvider),
        ],
        child: MaterialApp(
          home: const ScanCollectionScreen(safeOnly: false),
          onGenerateRoute: AppRoutes.generate,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // No leading receipt icon on scan rows
    expect(find.byIcon(Icons.receipt_long_rounded), findsNothing);
    expect(find.text('Almond Milk'), findsOneWidget);

    // Tap delete on the first row (Almond Milk) and confirm
    await tester.tap(find.byTooltip('Hapus riwayat').first);
    await tester.pumpAndSettle();
    expect(find.text('Hapus riwayat pindaian?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
    await tester.pumpAndSettle();

    expect(find.text('Almond Milk'), findsNothing);
    expect(scanProvider.history.length, 2);
  });

  testWidgets('Daftar Aman supports search, risk filter, and sorting (date/alphabet/risk + asc/desc)', (tester) async {
    late ScanProvider scanProvider;
    late ProfileProvider profileProvider;
    await tester.runAsync(() async {
      final seeded = await seedData(saveAll: true);
      scanProvider = seeded.$1;
      profileProvider = seeded.$2;
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ScanProvider>.value(value: scanProvider),
          ChangeNotifierProvider<ProfileProvider>.value(value: profileProvider),
        ],
        child: MaterialApp(
          home: const ScanCollectionScreen(safeOnly: true),
          onGenerateRoute: AppRoutes.generate,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Default sort: Date Desc -> Almond Milk (Jan 3) above Zaitun Crackers (Jan 1)
    expect(
      tester.getTopLeft(find.text('Almond Milk')).dy,
      lessThan(tester.getTopLeft(find.text('Zaitun Crackers')).dy),
    );

    // Sort by Alphabet (Desc: Zaitun > Biskuit > Almond)
    await tester.tap(find.widgetWithText(ChoiceChip, 'Abjad'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Zaitun Crackers')).dy,
      lessThan(tester.getTopLeft(find.text('Almond Milk')).dy),
    );

    // Toggle to Ascending (Asc: Almond < Biskuit < Zaitun)
    await tester.tap(find.text('Desc'));
    await tester.pumpAndSettle();
    expect(find.text('Asc'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Almond Milk')).dy,
      lessThan(tester.getTopLeft(find.text('Zaitun Crackers')).dy),
    );

    // Sort by Risk (Asc: Aman [Zaitun] < Waspada [Biskuit] < Bahaya [Almond])
    await tester.tap(find.widgetWithText(ChoiceChip, 'Risiko'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Zaitun Crackers')).dy,
      lessThan(tester.getTopLeft(find.text('Almond Milk')).dy),
    );

    // Filter by Risk: Aman -> only Zaitun Crackers visible
    await tester.tap(find.widgetWithText(ChoiceChip, 'Aman'));
    await tester.pumpAndSettle();
    expect(find.text('Zaitun Crackers'), findsOneWidget);
    expect(find.text('Almond Milk'), findsNothing);
    expect(find.text('Biskuit Gula'), findsNothing);

    // Reset filter to Semua, then search by brand "Manis" -> only Biskuit Gula visible
    await tester.tap(find.widgetWithText(ChoiceChip, 'Semua'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Manis');
    await tester.pumpAndSettle();
    expect(find.text('Biskuit Gula'), findsOneWidget);
    expect(find.text('Zaitun Crackers'), findsNothing);
  });
}

