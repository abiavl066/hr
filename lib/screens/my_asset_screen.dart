import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/empora_theme.dart';
import '../theme/asset_ui.dart';
import '../models/my_asset_models.dart';
import '../services/my_asset_service.dart';

class MyAssetScreen extends StatefulWidget {
  final String employeeId;
  final String baseUrl;
  final String token;

  const MyAssetScreen({
    super.key,
    required this.employeeId,
    required this.baseUrl,
    required this.token,
  });

  @override
  State<MyAssetScreen> createState() => _MyAssetScreenState();
}

class _MyAssetScreenState extends State<MyAssetScreen> {
  late final MyAssetService _service = MyAssetService(
    baseUrl: widget.baseUrl,
    token: widget.token,
  );
  late Future<MyAssetData?> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  void _reload() => setState(() => _future = _load());

  Future<MyAssetData?> _load() async {
    // Token-based endpoint: backend returns only the logged-in user's assets.
    final rows = await _service.fetchMyAssignments();

    final active =
        rows.map(MyAssignment.fromJson).where((a) => a.isActive).toList()..sort(
          (a, b) => (b.assignedDate ?? DateTime(1900)).compareTo(
            a.assignedDate ?? DateTime(1900),
          ),
        );

    if (active.isEmpty) return null;

    final current = active.first;
    final asset = current.assetId.isEmpty
        ? null
        : await _service.fetchAssetById(current.assetId);

    return MyAssetData(assignment: current, asset: asset);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EmporaTheme.bgWhite,
      appBar: assetAppBar(
        'My Asset',
        actions: [
          IconButton(onPressed: _reload, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: FutureBuilder<MyAssetData?>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(
              child: CircularProgressIndicator(color: EmporaTheme.goldPrimary),
            );
          }
          if (snap.hasError) {
            return _ErrorView(message: '${snap.error}', onRetry: _reload);
          }
          final data = snap.data;
          if (data == null) return const _NotFoundView();
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: _AssetDetail(data: data),
          );
        },
      ),
    );
  }
}

// ── Not found ───────────────────────────────────────────────

class _NotFoundView extends StatelessWidget {
  const _NotFoundView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: EmporaTheme.goldLight.withValues(alpha: 0.35),
              ),
              child: const Icon(
                Icons.inventory_2_outlined,
                size: 40,
                color: EmporaTheme.navyMidnight,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Asset not found',
              style: EmporaTheme.font(
                isHeading: true,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Ungalukku innum asset assign aagala.',
              textAlign: TextAlign.center,
              style: EmporaTheme.font(
                color: EmporaTheme.textMuted,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              color: EmporaTheme.errorRose,
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

// ── Detail ──────────────────────────────────────────────────

class _AssetDetail extends StatelessWidget {
  final MyAssetData data;
  const _AssetDetail({required this.data});

  static final _fmt = DateFormat('dd MMM yyyy');

  String _d(DateTime? d) => d == null ? '—' : _fmt.format(d);

  @override
  Widget build(BuildContext context) {
    final a = data.assignment;
    final asset = data.asset ?? <String, dynamic>{};
    final now = DateTime.now();

    final assignedDate = a.assignedDate;
    final expected = a.expectedReturnDate;
    final daysHeld = assignedDate == null
        ? null
        : now.difference(assignedDate).inDays;
    final overdueDays = (expected != null && expected.isBefore(now))
        ? now.difference(expected).inDays
        : 0;

    return ListView(
      // Needed so pull-to-refresh works even when content is short.
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        // Hero
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: EmporaTheme.liquidHeroGradient,
            borderRadius: BorderRadius.circular(18),
            border: EmporaTheme.goldBorder,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                data.assetName,
                style: EmporaTheme.font(
                  isHeading: true,
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                data.brandModel.isEmpty ? a.assetCode : data.brandModel,
                style: EmporaTheme.font(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _HeroChip(
                    icon: Icons.qr_code_2,
                    label: a.assetCode.isEmpty ? '—' : a.assetCode,
                  ),
                  if (daysHeld != null)
                    _HeroChip(
                      icon: Icons.schedule,
                      label: '$daysHeld days with you',
                    ),
                ],
              ),
            ],
          ),
        ),

        if (overdueDays > 0) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: EmporaTheme.errorRose.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: EmporaTheme.errorRose.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: EmporaTheme.errorRose,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Return date-ku $overdueDays days overdue',
                    style: EmporaTheme.font(
                      color: EmporaTheme.errorRose,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 14),

        // Dates
        AssetSurface(
          child: Column(
            children: [
              _DateRow(
                icon: Icons.event_available_outlined,
                label: 'Assigned Date',
                value: _d(assignedDate),
              ),
              const Divider(height: 20),
              _DateRow(
                icon: Icons.event_outlined,
                label: 'Expected Return',
                value: _d(expected),
              ),
              const Divider(height: 20),
              _DateRow(
                icon: Icons.assignment_return_outlined,
                label: 'Returned Date',
                value: _d(a.returnedDate),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Details
        AssetSurface(
          child: Column(
            children: [
              InfoRow(label: 'Condition', value: a.condition),
              InfoRow(
                label: 'Asset Type',
                value: asset['assetType']?.toString() ?? '',
              ),
              InfoRow(label: 'Serial / Code', value: a.assetCode),
              InfoRow(
                label: 'Location',
                value:
                    '${asset['buildingFloor'] ?? ''} ${asset['roomOrDesk'] ?? ''}'
                        .trim(),
              ),
              InfoRow(
                label: 'Warranty Ends',
                value: _d(
                  DateTime.tryParse('${asset['warrantyEndDate'] ?? ''}'),
                ),
              ),
              InfoRow(label: 'Handover Notes', value: a.handoverNotes),
            ],
          ),
        ),
      ],
    );
  }
}

class _DateRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DateRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: EmporaTheme.goldPrimary, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: EmporaTheme.font(color: EmporaTheme.textMuted, fontSize: 13),
          ),
        ),
        Text(
          value,
          style: EmporaTheme.font(
            color: EmporaTheme.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _HeroChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _HeroChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: EmporaTheme.goldLight),
          const SizedBox(width: 6),
          Text(
            label,
            style: EmporaTheme.font(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
