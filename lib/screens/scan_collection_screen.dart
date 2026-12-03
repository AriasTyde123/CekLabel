import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/risk_level.dart';
import '../models/scan_result.dart';
import '../providers/profile_provider.dart';
import '../providers/scan_provider.dart';
import '../routes.dart';
import '../widgets/empty_state.dart';
import '../widgets/home_cards.dart';
import '../widgets/home_scan_rows.dart';

enum ScanSortField { date, alphabet, risk }

extension ScanSortFieldLabel on ScanSortField {
  String get label => switch (this) {
        ScanSortField.date => 'Tanggal',
        ScanSortField.alphabet => 'Abjad',
        ScanSortField.risk => 'Risiko',
      };
}

class ScanCollectionScreen extends StatefulWidget {
  const ScanCollectionScreen({super.key, this.safeOnly = false, this.embedded = false});

  final bool safeOnly;
  final bool embedded;

  @override
  State<ScanCollectionScreen> createState() => _ScanCollectionScreenState();
}

class _ScanCollectionScreenState extends State<ScanCollectionScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  RiskLevel? _riskFilter;
  ScanSortField _sortField = ScanSortField.date;
  bool _descending = true;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  int _riskWeight(RiskLevel level) => switch (level) {
        RiskLevel.safe => 0,
        RiskLevel.caution => 1,
        RiskLevel.danger => 2,
      };

  Future<void> _confirmDeleteScan(ScanResult result) async {
    final scan = context.read<ScanProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus riwayat pindaian?'),
        content: Text('Riwayat "${result.productName}" akan dihapus dari perangkat ini.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await scan.deleteScan(result.id);
    messenger.showSnackBar(SnackBar(
      content: Text(ok ? 'Riwayat pindaian dihapus' : (scan.storageError ?? 'Gagal menghapus riwayat.')),
    ));
  }

  Future<void> _confirmClearHistory() async {
    final scan = context.read<ScanProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus semua riwayat?'),
        content: const Text('Semua riwayat pindaian (kecuali yang disimpan di Daftar Aman) akan dihapus.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            child: const Text('Hapus Semua'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await scan.clearHistory(keepSaved: true);
    messenger.showSnackBar(SnackBar(
      content: Text(ok ? 'Riwayat pindaian dibersihkan' : (scan.storageError ?? 'Gagal membersihkan riwayat.')),
    ));
  }

  Future<void> _removeFromSafeList(ScanResult result) async {
    final scan = context.read<ScanProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await scan.toggleSaved(result.id);
    messenger.showSnackBar(SnackBar(
      content: Text(ok ? '"${result.productName}" dihapus dari Daftar Aman' : (scan.storageError ?? 'Gagal memperbarui Daftar Aman.')),
    ));
  }

  List<({ScanResult result, RiskLevel risk})> _prepareEntries(ScanProvider scan) {
    final source = widget.safeOnly ? scan.savedResults : scan.history;
    var entries = [
      for (final result in source) (result: result, risk: scan.summarize(result).overallLevel),
    ];

    if (widget.safeOnly) {
      final keyword = _query.trim().toLowerCase();
      if (keyword.isNotEmpty) {
        entries = entries.where((entry) {
          final r = entry.result;
          return r.productName.toLowerCase().contains(keyword) ||
              r.brand.toLowerCase().contains(keyword) ||
              r.detectedIngredients.any((item) => item.ingredientName.toLowerCase().contains(keyword));
        }).toList();
      }
      if (_riskFilter != null) {
        entries = entries.where((entry) => entry.risk == _riskFilter).toList();
      }
      entries.sort((a, b) {
        final cmp = switch (_sortField) {
          ScanSortField.date => a.result.scannedAt.compareTo(b.result.scannedAt),
          ScanSortField.alphabet => a.result.productName.toLowerCase().compareTo(b.result.productName.toLowerCase()),
          ScanSortField.risk => _riskWeight(a.risk).compareTo(_riskWeight(b.risk)),
        };
        if (cmp != 0) return _descending ? -cmp : cmp;
        return b.result.scannedAt.compareTo(a.result.scannedAt);
      });
    }
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final scan = context.watch<ScanProvider>();
    context.watch<ProfileProvider>();
    final entries = _prepareEntries(scan);
    final rows = [
      for (final entry in entries)
        HomeScanRow.result(
          entry.result,
          context: context,
          risk: entry.risk,
          onTap: () => Navigator.pushNamed(context, AppRoutes.scanResult, arguments: entry.result),
          onDelete: widget.safeOnly
              ? () => _removeFromSafeList(entry.result)
              : () => _confirmDeleteScan(entry.result),
          deleteTooltip: widget.safeOnly ? 'Hapus dari Daftar Aman' : 'Hapus riwayat',
        ),
    ];
    final hasAnySourceItems = widget.safeOnly ? scan.savedResults.isNotEmpty : scan.history.isNotEmpty;
    final hasNonSavedHistory = scan.history.any((r) => !r.isSaved);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        title: Text(widget.safeOnly ? 'Daftar Aman' : 'Riwayat Pindaian'),
        actions: [
          if (!widget.safeOnly && hasNonSavedHistory)
            TextButton.icon(
              onPressed: _confirmClearHistory,
              icon: const Icon(Icons.delete_sweep_outlined, size: 18),
              label: const Text('Hapus Semua'),
              style: TextButton.styleFrom(foregroundColor: const Color(0xFFB91C1C)),
            ),
        ],
      ),
      body: SafeArea(
        bottom: !widget.embedded,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (widget.safeOnly) ...[
              Card(
                color: scheme.primaryContainer,
                margin: EdgeInsets.zero,
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    'Produk yang Anda tandai dengan ikon bookmark tersimpan di sini secara lokal. '
                    'Selalu periksa ulang label kemasan karena komposisi produsen dapat berubah.',
                    style: TextStyle(color: scheme.onPrimaryContainer, fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _buildSafeListControls(),
              const SizedBox(height: 14),
            ],
            if (rows.isEmpty)
              EmptyState(
                icon: widget.safeOnly
                    ? (hasAnySourceItems ? Icons.filter_alt_off_outlined : Icons.bookmark_border_rounded)
                    : Icons.history_rounded,
                title: widget.safeOnly
                    ? (hasAnySourceItems ? 'Tidak ada produk yang cocok' : 'Belum ada produk di Daftar Aman')
                    : 'Belum ada pindaian',
                message: widget.safeOnly
                    ? (hasAnySourceItems
                        ? 'Ubah kata kunci pencarian atau reset filter risiko.'
                        : 'Ketuk ikon bookmark di halaman hasil pindaian untuk menyimpan produk favorit Anda.')
                    : 'Pindai label makanan untuk menambahkan hasil ke riwayat perangkat ini.',
                actionLabel: widget.safeOnly && hasAnySourceItems ? 'Reset Filter' : null,
                onAction: widget.safeOnly && hasAnySourceItems
                    ? () => setState(() {
                          _searchController.clear();
                          _query = '';
                          _riskFilter = null;
                        })
                    : null,
              )
            else
              HomeScanRows(rows: rows),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => Navigator.pushNamed(context, AppRoutes.scan),
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('Pindai Label'),
            ),
            if (widget.safeOnly) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => Navigator.pushNamed(context, AppRoutes.dictionary),
                icon: const Icon(Icons.search_rounded),
                label: const Text('Buka Kamus Bahan'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSafeListControls() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _searchController,
          onChanged: (value) => setState(() => _query = value),
          decoration: InputDecoration(
            hintText: 'Cari produk, merek, atau bahan...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _query.isNotEmpty
                ? IconButton(
                    tooltip: 'Bersihkan pencarian',
                    onPressed: () => setState(() {
                      _searchController.clear();
                      _query = '';
                    }),
                    icon: const Icon(Icons.close_rounded),
                  )
                : null,
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: homeBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: homeBorder),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              const Text('Urutkan:', style: TextStyle(color: homeMuted, fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(width: 6),
              for (final field in ScanSortField.values) ...[
                ChoiceChip(
                  label: Text(field.label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  selected: _sortField == field,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _sortField = field),
                ),
                const SizedBox(width: 6),
              ],
              ActionChip(
                avatar: Icon(
                  _descending ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                  size: 16,
                  color: homeGreen,
                ),
                label: Text(
                  _descending ? 'Desc' : 'Asc',
                  style: const TextStyle(color: homeGreen, fontSize: 12, fontWeight: FontWeight.w800),
                ),
                visualDensity: VisualDensity.compact,
                backgroundColor: const Color(0xFFECFDF5),
                side: const BorderSide(color: Color(0xFFA7F3D0)),
                onPressed: () => setState(() => _descending = !_descending),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              const Text('Risiko:', style: TextStyle(color: homeMuted, fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Semua', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                selected: _riskFilter == null,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => setState(() => _riskFilter = null),
              ),
              const SizedBox(width: 6),
              for (final level in [RiskLevel.safe, RiskLevel.caution, RiskLevel.danger]) ...[
                ChoiceChip(
                  label: Text(level.label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  selected: _riskFilter == level,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _riskFilter = level),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
