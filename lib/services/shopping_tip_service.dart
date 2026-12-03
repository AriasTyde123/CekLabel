import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/failures.dart';
import '../models/risk_level.dart';
import '../models/shopping_tips.dart';

/// Generates generic shopping tips and safer similar product type alternatives with Gemini,
/// falling back to local rules when offline.
class ShoppingTipService {
  ShoppingTipService({http.Client? client, String? apiKey})
      : _client = client,
        _apiKey = apiKey ?? const String.fromEnvironment('GEMINI_API_KEY');

  static const String model = 'gemini-3.5-flash-lite';
  static const Duration timeout = Duration(seconds: 10);
  static const int maxTips = 3;
  static const int maxAlternatives = 3;

  http.Client? _client;
  final String _apiKey;

  http.Client get _httpClient => _client ??= http.Client();

  bool get hasApiKey => _apiKey.isNotEmpty;

  Future<ShoppingTips> generate(TipRequest request) async {
    if (!hasApiKey) {
      return ShoppingTips(
        tips: localTips(request),
        alternatives: localAlternatives(request),
        isOffline: true,
      );
    }
    try {
      final online = await _fetchOnline(request);
      return ShoppingTips(
        tips: online.tips,
        alternatives: request.overallLevel == RiskLevel.safe
            ? const []
            : (online.alternatives.isNotEmpty ? online.alternatives : localAlternatives(request)),
        isOffline: false,
      );
    } catch (_) {
      return ShoppingTips(
        tips: localTips(request),
        alternatives: localAlternatives(request),
        isOffline: true,
      );
    }
  }

  /// Rule-based tips used when Gemini is unavailable.
  List<String> localTips(TipRequest request) {
    const allergenTips = {
      'Susu': "Cari label 'bebas susu/dairy-free' dan hindari whey, kasein, mentega, atau susu bubuk di komposisi.",
      'Kacang': "Pilih produk berlabel 'bebas kacang' dan hindari minyak kacang atau pasta kacang.",
      'Gluten': "Cari label 'bebas gluten/gluten-free' atau produk berbahan tepung beras, jagung, atau singkong.",
      'Telur': 'Hindari produk dengan putih telur, kuning telur, atau albumin; cari kue tanpa telur (eggless).',
      'Udang': 'Hindari bumbu dengan ekstrak udang, terasi, atau rebon; pilih perisa berbahan nabati.',
      'Kedelai': "Cari pengemulsi selain lesitin kedelai, misalnya lesitin bunga matahari, atau label 'bebas kedelai'.",
    };
    final tips = <String>[
      for (final group in request.allergenGroups)
        if (allergenTips[group] != null) allergenTips[group]!,
      if (request.crossContaminationGroups.isNotEmpty)
        "Untuk alergi berat, pilih produk yang tidak mencantumkan peringatan 'dapat mengandung "
            "${request.crossContaminationGroups.join(', ').toLowerCase()}'.",
      if (request.hasSyubhat)
        'Pilih produk dengan logo Halal resmi dan hindari gelatin, karmin (E120), E471 tanpa keterangan nabati, mirin, atau lemak hewani.',
      if (request.hasHiddenSugar)
        "Pilih varian berlabel 'tanpa gula tambahan' dan pastikan gula tidak berada di urutan awal komposisi.",
      if (request.hasAdditives)
        'Pilih produk tanpa pewarna sintetis (seperti tartrazin/E102) dan tanpa MSG; utamakan pewarna alami.',
    ];
    if (tips.isEmpty) {
      tips.add(request.overallLevel == RiskLevel.safe
          ? 'Produk ini tampak sesuai profil aktif. Tetap cek ulang label karena resep produsen bisa berubah.'
          : 'Bandingkan komposisi dengan produk sejenis dan pilih yang daftar bahannya lebih pendek dan sederhana.');
    }
    return tips.take(maxTips).toList();
  }

  /// Rule-based generic safer product type alternatives when offline.
  List<SafeAlternative> localAlternatives(TipRequest request) {
    if (request.overallLevel == RiskLevel.safe) return const [];

    final category = _inferFoodKind(request);
    final avoidedAllergens = {...request.allergenGroups, ...request.crossContaminationGroups};
    final items = <SafeAlternative>[];

    if (avoidedAllergens.contains('Susu')) {
      items.add(SafeAlternative(
        name: '$category Bebas Susu (Dairy-Free)',
        reason: 'Dibuat dengan minyak nabati atau santan tanpa bubuk whey, kasein, maupun susu bubuk.',
        labelHint: "Cari label 'Dairy-Free' / 'Vegan'",
      ));
    }
    if (avoidedAllergens.contains('Kacang')) {
      items.add(SafeAlternative(
        name: '$category Berbasis Oat atau Biji-bijian',
        reason: 'Memberikan tekstur renyah serupa tanpa kacang tanah, almond, maupun minyak kacang.',
        labelHint: "Cari label 'Nut-Free' / 'Bebas Kacang'",
      ));
    }
    if (avoidedAllergens.contains('Gluten')) {
      items.add(SafeAlternative(
        name: '$category Tepung Beras / Singkong',
        reason: 'Mengganti tepung terigu dengan pati bebas gluten yang aman bagi sensitif gluten.',
        labelHint: "Cari label 'Gluten-Free'",
      ));
    }
    if (avoidedAllergens.contains('Telur')) {
      items.add(SafeAlternative(
        name: '$category Tanpa Telur (Eggless)',
        reason: 'Menggunakan pengembang nabati tanpa putih telur, kuning telur, atau albumin.',
        labelHint: "Cari label 'Eggless' / 'Vegan'",
      ));
    }
    if (avoidedAllergens.contains('Kedelai')) {
      items.add(SafeAlternative(
        name: '$category Tanpa Lesitin Kedelai',
        reason: 'Memakai lesitin bunga matahari atau tanpa pengemulsi berbahan kedelai.',
        labelHint: "Cari 'Sunflower Lecithin' / 'Soy-Free'",
      ));
    }
    if (avoidedAllergens.contains('Udang')) {
      items.add(SafeAlternative(
        name: '$category Rasa Kaldu Jamur / Nabati',
        reason: 'Gurih alami dari jamur atau sayuran tanpa ekstrak udang, terasi, maupun krustasea.',
        labelHint: "Cari 'Kaldu Jamur' / 'Vegetarian'",
      ));
    }
    if (request.hasSyubhat) {
      items.add(SafeAlternative(
        name: '$category Berlogo Halal Resmi',
        reason: 'Menggunakan bahan nabati atau bersertifikat halal tanpa gelatin, karmin, atau mirin.',
        labelHint: "Cari logo 'Halal Indonesia'",
      ));
    }
    if (request.hasHiddenSugar) {
      items.add(SafeAlternative(
        name: '$category Tanpa Gula Tambahan',
        reason: 'Mengurangi lonjakan gula darah dengan menghindari maltodekstrin dan sirup glukosa.',
        labelHint: "Cari 'No Added Sugar' / 'Rendah Gula'",
      ));
    }
    if (request.hasAdditives && items.length < 2) {
      items.add(SafeAlternative(
        name: '$category Komposisi Alami Minimalis',
        reason: 'Tanpa pewarna sintetis, pengawet berlebih, maupun penguat rasa buatan.',
        labelHint: "Cari 'Tanpa Pewarna & Pengawet'",
      ));
    }

    if (items.length < 2) {
      items.add(SafeAlternative(
        name: '$category Gandum Utuh / Oat Sederhana',
        reason: 'Daftar bahan lebih pendek sehingga lebih mudah dipastikan keamanannya di kemasan.',
        labelHint: 'Pilih daftar bahan < 6 item',
      ));
    }

    return items.take(maxAlternatives).toList();
  }

  String _inferFoodKind(TipRequest request) {
    final probe = '${request.productName} ${request.allIngredients.join(' ')}'.toLowerCase();
    if (RegExp(r'biskuit|biscuit|wafer|kukis|cookie|kue|cracker|roti|oat').hasMatch(probe)) return 'Biskuit / Kue';
    if (RegExp(r'susu|milk|minuman|teh|kopi|jus|yogurt|cokelat cair').hasMatch(probe)) return 'Minuman';
    if (RegExp(r'mi |mie |ramen|pasta|spageti').hasMatch(probe)) return 'Mi / Pasta';
    if (RegExp(r'saus|kecap|bumbu|sambal|kaldu').hasMatch(probe)) return 'Bumbu / Saus';
    if (RegExp(r'permen|cokelat|marshmallow|jelly|jeli').hasMatch(probe)) return 'Camilan Manis';
    return 'Camilan Sejenis';
  }

  Future<({List<String> tips, List<SafeAlternative> alternatives})> _fetchOnline(TipRequest request) async {
    final uri = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent');
    final body = {
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': _prompt(request)},
          ],
        },
      ],
      'generationConfig': {
        'temperature': 0.35,
        'responseMimeType': 'application/json',
        'responseSchema': _schema,
      },
    };

    final http.Response response;
    try {
      response = await _httpClient
          .post(
            uri,
            headers: {'Content-Type': 'application/json', 'x-goog-api-key': _apiKey},
            body: jsonEncode(body),
          )
          .timeout(timeout);
    } catch (_) {
      throw const AiFailure('Tidak dapat terhubung ke layanan AI.');
    }
    if (response.statusCode != 200) throw AiFailure('Layanan AI menolak permintaan (${response.statusCode}).');

    try {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final text = _extractText(decoded);
      final payload = jsonDecode(text) as Map<String, dynamic>;

      final tips = List<String>.from(payload['tips'] as List? ?? const [])
          .map((tip) => tip.trim())
          .where((tip) => tip.isNotEmpty)
          .take(maxTips)
          .toList();

      final alternatives = <SafeAlternative>[];
      for (final raw in payload['alternatives'] as List? ?? const []) {
        final map = Map<String, dynamic>.from(raw as Map);
        final name = (map['name'] as String?)?.trim() ?? '';
        final reason = (map['reason'] as String?)?.trim() ?? '';
        final labelHint = (map['labelHint'] as String?)?.trim() ?? '';
        if (name.isEmpty || reason.isEmpty) continue;
        alternatives.add(SafeAlternative(
          name: name,
          reason: reason,
          labelHint: labelHint.isEmpty ? 'Cek label kemasan' : labelHint,
        ));
      }

      if (tips.isEmpty && alternatives.isEmpty) throw const AiFailure('Jawaban AI kosong.');
      return (
        tips: tips.isNotEmpty ? tips : localTips(request),
        alternatives: alternatives.take(maxAlternatives).toList(),
      );
    } on AiFailure {
      rethrow;
    } catch (_) {
      throw const AiFailure('Jawaban AI tidak dapat dibaca.');
    }
  }

  String _prompt(TipRequest request) {
    String list(List<String> items) => items.isEmpty ? '-' : items.join(', ');
    final needsAlternatives = request.overallLevel != RiskLevel.safe;
    return 'Kamu adalah asisten belanja makanan sehat untuk keluarga di Indonesia.\n'
        'Berdasarkan hasil analisis label berikut:\n'
        '- Nama produk: ${request.productName}\n'
        '- Status: ${request.overallLevel.headline}\n'
        '- Komposisi terdeteksi: ${list(request.allIngredients)}\n'
        '- Alergen yang terdeteksi dan dihindari profil: ${list(request.allergenGroups)}\n'
        '- Risiko kontaminasi silang: ${list(request.crossContaminationGroups)}\n'
        '- Gula tersembunyi: ${request.hasHiddenSugar ? 'ya' : 'tidak'}\n'
        '- Zat aditif/pewarna: ${request.hasAdditives ? 'ya' : 'tidak'}\n'
        '- Bahan syubhat/non-halal: ${request.hasSyubhat ? 'ya' : 'tidak'}\n'
        '- Bahan berisiko: ${list(request.riskyIngredients)}\n\n'
        'Tugasmu:\n'
        '1. "tips": berikan 2-3 tips belanja praktis dalam bahasa Indonesia (maksimal 25 kata per tips). '
        'JANGAN menyebut merek dagang tertentu.\n'
        '2. "alternatives": '
        '${needsAlternatives ? 'berikan 2-3 JENIS/VARIAN produk makanan serupa yang lebih aman (TANPA menyebut merek dagang) sesuai jenis produk yang dipindai dan bebas dari alergen/risiko di atas. Tiap item punya "name" (maks 7 kata), "reason" (alasan aman maks 16 kata), dan "labelHint" (kata kunci singkat untuk dicari di kemasan).' : 'kosongkan array [] karena produk sudah aman.'}';
  }

  static const Map<String, Object> _schema = {
    'type': 'OBJECT',
    'properties': {
      'tips': {
        'type': 'ARRAY',
        'items': {'type': 'STRING'},
      },
      'alternatives': {
        'type': 'ARRAY',
        'items': {
          'type': 'OBJECT',
          'properties': {
            'name': {'type': 'STRING'},
            'reason': {'type': 'STRING'},
            'labelHint': {'type': 'STRING'},
          },
          'required': ['name', 'reason', 'labelHint'],
        },
      },
    },
    'required': ['tips', 'alternatives'],
  };

  String _extractText(Map<String, dynamic> decoded) {
    final parts = decoded['candidates'][0]['content']['parts'] as List;
    for (final raw in parts.reversed) {
      final part = raw as Map<String, dynamic>;
      if (part['thought'] == true) continue;
      final text = part['text'];
      if (text is String && text.trim().isNotEmpty) return text;
    }
    throw const AiFailure('Jawaban AI kosong.');
  }

  void dispose() => _client?.close();
}
