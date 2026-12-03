import 'package:ceklabel/models/failures.dart';
import 'package:ceklabel/models/risk_level.dart';
import 'package:ceklabel/models/shopping_tips.dart';
import 'package:ceklabel/providers/scan_provider.dart';
import 'package:ceklabel/providers/shopping_tip_provider.dart';
import 'package:ceklabel/services/detection_service.dart';
import 'package:ceklabel/services/history_service.dart';
import 'package:ceklabel/services/ocr_service.dart';
import 'package:ceklabel/services/shopping_tip_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _OcrStub extends OcrService {
  String? path = 'label.jpg';
  String text = 'Air';
  bool fails = false;

  @override
  Future<String?> pickImage(ScanSource source) async => path;

  @override
  Future<String> recognizeText(String imagePath) async {
    if (fails) throw const OcrFailure('Teks tidak terbaca.');
    return text;
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('stores completed scans newest first and omits canceled and failed scans', () async {
    final ocr = _OcrStub();
    final provider = ScanProvider(ocr, DetectionService(), HistoryService());
    addTearDown(provider.dispose);

    final first = await provider.scan(ScanSource.gallery);
    ocr.text = 'Susu';
    final second = await provider.scan(ScanSource.camera);

    expect(first?.rawText, 'Air');
    expect(second?.rawText, 'Susu');
    expect(provider.history, [second, first]);

    ocr.fails = true;
    expect(await provider.scan(ScanSource.gallery), isNull);
    expect(provider.status, ScanStatus.error);

    ocr.path = null;
    expect(await provider.scan(ScanSource.gallery), isNull);
    expect(provider.history, [second, first]);
  });

  test('persists history, product info edits, and Safe List bookmarks across reloads', () async {
    final ocr = _OcrStub()..text = 'Biskuit Cokelat Krim\nKomposisi: Garam';
    final provider = ScanProvider(ocr, DetectionService(), HistoryService());
    addTearDown(provider.dispose);

    final scanned = await provider.scan(ScanSource.camera);
    expect(scanned, isNotNull);
    expect(scanned!.productName, 'Biskuit Cokelat Krim');

    expect(await provider.updateProductInfo(scanned.id, productName: 'Biskuit Oat', brand: 'Nusantara'), isTrue);
    expect(await provider.toggleSaved(scanned.id), isTrue);
    expect(provider.savedResults.length, 1);

    final reloaded = ScanProvider(ocr, DetectionService(), HistoryService());
    addTearDown(reloaded.dispose);
    await reloaded.loadHistory();

    expect(reloaded.history.length, 1);
    expect(reloaded.history.first.productName, 'Biskuit Oat');
    expect(reloaded.history.first.brand, 'Nusantara');
    expect(reloaded.savedResults.length, 1);
  });

  test('persists AI shopping tips & alternatives and reuses them offline without regenerating', () async {
    final ocr = _OcrStub()..text = 'Biskuit Susu\nKomposisi: Susu Bubuk, Maltodekstrin';
    final provider = ScanProvider(ocr, DetectionService(), HistoryService());
    addTearDown(provider.dispose);

    final scanned = await provider.scan(ScanSource.camera);
    expect(scanned, isNotNull);

    final summary = provider.summarize(scanned!);
    final request = TipRequest.fromSummary(scanned, summary);
    const aiTips = ShoppingTips(
      tips: ['Pilih biskuit berlabel dairy-free tanpa bubuk whey.'],
      alternatives: [
        SafeAlternative(
          name: 'Biskuit Oat Bebas Susu',
          reason: 'Tanpa susu bubuk dan whey.',
          labelHint: "Cari label 'Dairy-Free'",
        ),
      ],
      isOffline: false,
    );

    expect(await provider.saveTipsForResult(scanned.id, aiTips, request.cacheKey), isTrue);

    // Reload from SharedPreferences (simulating reopening app offline)
    final reloaded = ScanProvider(ocr, DetectionService(), HistoryService());
    addTearDown(reloaded.dispose);
    await reloaded.loadHistory();

    final restored = reloaded.history.first;
    expect(restored.savedTips, isNotNull);
    expect(restored.savedTips!.isOffline, isFalse);
    expect(restored.savedTips!.alternatives.single.name, 'Biskuit Oat Bebas Susu');

    // ShoppingTipProvider in offline mode (apiKey: '') reuses persisted AI tips directly
    final offlineTipProvider = ShoppingTipProvider(ShoppingTipService(apiKey: ''));
    await offlineTipProvider.load(
      request,
      persisted: restored.savedTips,
      persistedKey: restored.savedTipsKey,
    );
    final loaded = offlineTipProvider.tipsFor(request);
    expect(loaded, isNotNull);
    expect(loaded!.isOffline, isFalse);
    expect(loaded.tips.single, 'Pilih biskuit berlabel dairy-free tanpa bubuk whey.');
  });
}
