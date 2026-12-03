import 'package:flutter/material.dart';

import '../models/family_profile.dart';
import '../models/reaction_log.dart';
import '../models/scan_result.dart';

const _logRed = Color(0xFFB91C1C);
const _logInk = Color(0xFF111827);
const _logMuted = Color(0xFF4B5563);

String translateSymptom(String symptom, {required bool isEn}) {
  if (!isEn) return symptom;
  return switch (symptom) {
    'Gatal' => 'Itching',
    'Ruam / Bentol' => 'Rash / Hives',
    'Sakit Perut' => 'Stomachache',
    'Mual / Muntah' => 'Nausea / Vomiting',
    'Bengkak Bibir / Mata' => 'Lip / Eye Swelling',
    'Sesak Napas' => 'Shortness of Breath',
    'Pusing' => 'Dizziness',
    _ => symptom,
  };
}

class ReactionLogSection extends StatelessWidget {
  const ReactionLogSection({
    super.key,
    required this.logs,
    required this.isEn,
    required this.onAdd,
    required this.onDelete,
  });

  final List<ReactionLog> logs;
  final bool isEn;
  final VoidCallback onAdd;
  final ValueChanged<ReactionLog> onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.assignment_outlined, color: _logRed, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEn ? 'Allergy Reaction Log' : 'Catatan Reaksi Alergi',
                      style: const TextStyle(color: _logInk, fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      isEn
                          ? 'Record foods & symptoms for doctor visits'
                          : 'Catat makanan & gejala untuk kontrol dokter',
                      style: const TextStyle(color: _logMuted, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded, size: 17),
                label: Text(isEn ? 'Log' : 'Catat'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFEE2E2),
                  foregroundColor: _logRed,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (logs.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Text(
                isEn
                    ? 'No reactions logged yet. Tap "Log" if symptoms like itching, rash, or stomachache appear after eating.'
                    : 'Belum ada catatan reaksi. Ketuk "Catat" jika muncul gejala seperti gatal, ruam, atau sakit perut setelah makan.',
                style: const TextStyle(color: _logMuted, fontSize: 13, height: 1.45),
              ),
            )
          else
            for (var i = 0; i < logs.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _ReactionLogTile(
                log: logs[i],
                isEn: isEn,
                onDelete: () => onDelete(logs[i]),
              ),
            ],
        ],
      ),
    );
  }
}

class _ReactionLogTile extends StatelessWidget {
  const _ReactionLogTile({
    required this.log,
    required this.isEn,
    required this.onDelete,
  });

  final ReactionLog log;
  final bool isEn;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
    final dt = log.occurredAt.toLocal();
    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(dt),
      alwaysUse24HourFormat: true,
    );
    final dateLabel = '${dt.day} ${months[dt.month - 1]} ${dt.year}, $time';

    final (bg, fg, border) = switch (log.severity) {
      ReactionSeverity.severe => (const Color(0xFFFEE2E2), const Color(0xFF991B1B), const Color(0xFFFCA5A5)),
      ReactionSeverity.moderate => (const Color(0xFFFEF3C7), const Color(0xFF92400E), const Color(0xFFFCD34D)),
      ReactionSeverity.mild => (const Color(0xFFECFDF5), const Color(0xFF065F46), const Color(0xFFA7F3D0)),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAFA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${log.profileName} · $dateLabel',
                  style: const TextStyle(color: _logMuted, fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: border),
                ),
                child: Text(
                  isEn ? log.severity.englishLabel : log.severity.label,
                  style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 2),
              IconButton(
                tooltip: isEn ? 'Delete log' : 'Hapus catatan',
                onPressed: onDelete,
                visualDensity: VisualDensity.compact,
                iconSize: 18,
                color: _logRed,
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            log.foodConsumed,
            style: const TextStyle(color: _logInk, fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final symptom in log.symptoms)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Text(
                    translateSymptom(symptom, isEn: isEn),
                    style: const TextStyle(color: Color(0xFF991B1B), fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          if (log.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              log.notes,
              style: const TextStyle(color: _logMuted, fontSize: 12.5, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}

Future<ReactionLog?> showAddReactionLogSheet(
  BuildContext context, {
  required List<FamilyProfile> profiles,
  required List<ScanResult> recentScans,
  required bool isEn,
}) {
  return showModalBottomSheet<ReactionLog>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (sheetContext) => _AddReactionLogSheet(
      profiles: profiles,
      recentScans: recentScans,
      isEn: isEn,
    ),
  );
}

class _AddReactionLogSheet extends StatefulWidget {
  const _AddReactionLogSheet({
    required this.profiles,
    required this.recentScans,
    required this.isEn,
  });

  final List<FamilyProfile> profiles;
  final List<ScanResult> recentScans;
  final bool isEn;

  @override
  State<_AddReactionLogSheet> createState() => _AddReactionLogSheetState();
}

class _AddReactionLogSheetState extends State<_AddReactionLogSheet> {
  late final TextEditingController _profileController;
  final TextEditingController _foodController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  final Set<String> _selectedSymptoms = {};
  ReactionSeverity _severity = ReactionSeverity.mild;
  String? _foodError;
  String? _symptomError;

  @override
  void initState() {
    super.initState();
    final initialName = widget.profiles.isNotEmpty ? widget.profiles.first.name : 'Saya';
    _profileController = TextEditingController(text: initialName);
  }

  @override
  void dispose() {
    _profileController.dispose();
    _foodController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _submit() {
    final food = _foodController.text.trim();
    final name = _profileController.text.trim();
    setState(() {
      _foodError = food.isEmpty
          ? (widget.isEn ? 'Please enter the food consumed' : 'Nama makanan wajib diisi')
          : null;
      _symptomError = _selectedSymptoms.isEmpty
          ? (widget.isEn ? 'Select at least 1 symptom' : 'Pilih minimal 1 gejala yang muncul')
          : null;
    });
    if (_foodError != null || _symptomError != null) return;

    final orderedSymptoms = [
      for (final s in commonSymptoms) if (_selectedSymptoms.contains(s)) s,
    ];
    Navigator.pop(
      context,
      ReactionLog.create(
        profileName: name.isEmpty ? 'Saya' : name,
        foodConsumed: food,
        symptoms: orderedSymptoms,
        severity: _severity,
        notes: _notesController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEn = widget.isEn;
    final recentFoods = widget.recentScans
        .map((r) => r.productName)
        .where((name) => name != defaultProductName && name.trim().isNotEmpty)
        .toSet()
        .take(5)
        .toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isEn ? 'Log Allergy Reaction' : 'Catat Reaksi Alergi',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(color: _logInk, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              if (widget.profiles.isNotEmpty) ...[
                Text(
                  isEn ? 'Family Member' : 'Anggota Keluarga',
                  style: const TextStyle(color: _logMuted, fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final p in widget.profiles)
                      ChoiceChip(
                        label: Text(p.name),
                        selected: _profileController.text == p.name,
                        onSelected: (_) => setState(() => _profileController.text = p.name),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ] else ...[
                TextField(
                  controller: _profileController,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: isEn ? 'Name' : 'Nama anggota keluarga',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _foodController,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) {
                  if (_foodError != null) setState(() => _foodError = null);
                },
                decoration: InputDecoration(
                  labelText: isEn ? 'Food / drink consumed' : 'Makanan / minuman yang dikonsumsi',
                  hintText: isEn ? 'e.g. Chocolate Cream Biscuits' : 'Mis. Biskuit Cokelat Krim',
                  errorText: _foodError,
                  border: const OutlineInputBorder(),
                ),
              ),
              if (recentFoods.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  isEn ? 'Quick pick from recent scans:' : 'Pilih cepat dari riwayat pindaian:',
                  style: const TextStyle(color: _logMuted, fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final food in recentFoods)
                      ActionChip(
                        label: Text(food, style: const TextStyle(fontSize: 12)),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() {
                          _foodController.text = food;
                          _foodError = null;
                        }),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              Text(
                isEn ? 'Symptoms Observed' : 'Gejala yang Muncul',
                style: const TextStyle(color: _logMuted, fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final symptom in commonSymptoms)
                    FilterChip(
                      label: Text(translateSymptom(symptom, isEn: isEn)),
                      selected: _selectedSymptoms.contains(symptom),
                      onSelected: (selected) => setState(() {
                        selected ? _selectedSymptoms.add(symptom) : _selectedSymptoms.remove(symptom);
                        if (_symptomError != null) _symptomError = null;
                      }),
                    ),
                ],
              ),
              if (_symptomError != null) ...[
                const SizedBox(height: 4),
                Text(_symptomError!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
              ],
              const SizedBox(height: 14),
              Text(
                isEn ? 'Severity' : 'Tingkat Reaksi',
                style: const TextStyle(color: _logMuted, fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<ReactionSeverity>(
                  segments: [
                    ButtonSegment(
                      value: ReactionSeverity.mild,
                      label: Text(isEn ? 'Mild' : 'Ringan'),
                    ),
                    ButtonSegment(
                      value: ReactionSeverity.moderate,
                      label: Text(isEn ? 'Moderate' : 'Sedang'),
                    ),
                    ButtonSegment(
                      value: ReactionSeverity.severe,
                      label: Text(isEn ? 'Severe' : 'Berat'),
                    ),
                  ],
                  selected: {_severity},
                  onSelectionChanged: (value) => setState(() => _severity = value.first),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _notesController,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: isEn ? 'Notes for doctor (optional)' : 'Catatan untuk dokter (opsional)',
                  hintText: isEn
                      ? 'e.g. Appeared 15 mins after eating, took antihistamine'
                      : 'Mis. Muncul 15 menit setelah makan, sudah minum cetirizine',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: _logRed,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(isEn ? 'Save Reaction Log' : 'Simpan Catatan Reaksi'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

