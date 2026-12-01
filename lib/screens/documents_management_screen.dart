import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_language.dart';
import '../models/auth_models.dart';
import '../services/app_update_bus.dart';
import '../services/auth_service.dart';
import '../theme/empora_theme.dart';

class DocumentsManagementScreen extends StatefulWidget {
  final LoginResponse session;
  final AuthService? authService;
  final VoidCallback? onBack;

  const DocumentsManagementScreen({
    super.key,
    required this.session,
    this.authService,
    this.onBack,
  });

  @override
  State<DocumentsManagementScreen> createState() =>
      _DocumentsManagementScreenState();
}

class _DocumentsManagementScreenState extends State<DocumentsManagementScreen> {
  late final AuthService _authService;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _docNumberController = TextEditingController();

  DocumentsListResponse? _documentsResponse;
  List<DocumentItem> _documents = [];
  bool _loading = true;
  bool _loadingMore = false;
  int _currentPage = 1;

  // Filters
  String _statusFilter = 'all'; // 'all', 'active', 'expired', 'pending', 'rejected'
  String _docTypeFilter = 'all'; // 'all', 'iqama', 'national_id', 'passport'
  bool? _verifiedFilter; // null = all, true = verified, false = unverified
  bool _includeDeleted = false;

  @override
  void initState() {
    super.initState();
    AppUpdateBus.updates.addListener(_onExternalAppUpdate);
    _authService = widget.authService ?? AuthService();
    _loadDocuments(page: 1, reset: true);
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    AppUpdateBus.updates.removeListener(_onExternalAppUpdate);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    _docNumberController.dispose();
    super.dispose();
  }

  void _onExternalAppUpdate() {
    if (!mounted) return;
    final type = AppUpdateBus.lastType.value;
    if (type == HrUpdateType.documents || type == HrUpdateType.all) {
      _loadDocuments(page: 1, reset: true);
    }
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      if (!_loadingMore && (_documentsResponse?.hasNextPage ?? false)) {
        _loadDocuments(page: _currentPage + 1, reset: false);
      }
    }
  }

  Future<void> _loadDocuments({int page = 1, bool reset = false}) async {
    final token = widget.session.tokens?.accessToken ?? '';
    if (reset) {
      setState(() {
        _loading = true;
        _currentPage = 1;
      });
    } else {
      setState(() => _loadingMore = true);
    }

    final res = await _authService.fetchDocuments(
      accessToken: token,
      page: page,
      limit: 15,
      search: _searchController.text.trim(),
      documentType: _docTypeFilter != 'all' ? _docTypeFilter : null,
      documentNumber: _docNumberController.text.trim(),
      verified: _verifiedFilter,
      status: _statusFilter != 'all' ? _statusFilter : null,
      includeDeleted: _includeDeleted ? true : null,
      sortBy: 'createdAt',
    );

    if (!mounted) return;
    setState(() {
      _loading = false;
      _loadingMore = false;
      _documentsResponse = res;
      _currentPage = page;
      if (reset) {
        _documents = List<DocumentItem>.from(res.data);
      } else {
        _documents.addAll(res.data);
      }
    });
  }

  Future<void> _launchFileUrl(String url) async {
    if (url.trim().isEmpty) return;
    final uri = Uri.tryParse(url.trim());
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _openDocumentDetailsModal(DocumentItem initialDoc, bool isAr) {
    DocumentItem doc = initialDoc;
    final token = widget.session.tokens?.accessToken ?? '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        bool fetching = true;
        bool triggered = false;

        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            if (!triggered) {
              triggered = true;
              _authService
                  .fetchDocumentById(
                      documentId: initialDoc.id, accessToken: token)
                  .then((fresh) {
                if (ctx.mounted) {
                  setSheetState(() {
                    if (fresh != null) doc = fresh;
                    fetching = false;
                  });
                }
              });
            }

            final isVerified = doc.verified;

            return DraggableScrollableSheet(
              initialChildSize: 0.88,
              minChildSize: 0.50,
              maxChildSize: 0.96,
              builder: (ctx, scrollController) {
                return Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFFF8FAFC),
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(32)),
                  ),
                  child: Column(
                    children: [
                      // Liquid Gradient Hero Header
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(32)),
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFF1E1B4B),
                              Color(0xFF4338CA),
                              Color(0xFF0284C7),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF4338CA)
                                  .withValues(alpha: 0.35),
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const SizedBox(width: 36),
                                Expanded(
                                  child: Center(
                                    child: Container(
                                      width: 44,
                                      height: 4.5,
                                      decoration: BoxDecoration(
                                        color: Colors.white
                                            .withValues(alpha: 0.35),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => Navigator.of(ctx).pop(),
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color:
                                          Colors.white.withValues(alpha: 0.16),
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      color: Colors.white,
                                      size: 19,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color:
                                        Colors.white.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Icon(
                                    doc.isPdf
                                        ? Icons.picture_as_pdf_rounded
                                        : Icons.badge_rounded,
                                    color: Colors.white,
                                    size: 30,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        doc.documentTypeLabel(isAr),
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          isHeading: true,
                                          fontSize: 18.5,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${doc.employeeFullName(isAr)} • ${doc.employeeNumber}',
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          fontSize: 12.5,
                                          color: Colors.white
                                              .withValues(alpha: 0.90),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (fetching)
                                  const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _buildGlassBadge(
                                  icon: Icons.numbers_rounded,
                                  label: '# ${doc.documentNumber}',
                                  color: Colors.white,
                                ),
                                _buildGlassBadge(
                                  icon: isVerified
                                      ? Icons.verified_rounded
                                      : Icons.pending_rounded,
                                  label: isVerified
                                      ? (isAr ? 'موثق رسمياً' : 'VERIFIED')
                                      : (isAr ? 'قيد المراجعة' : 'UNVERIFIED'),
                                  color: isVerified
                                      ? const Color(0xFF6EE7B7)
                                      : const Color(0xFFFDE68A),
                                ),
                                _buildGlassBadge(
                                  icon: Icons.notifications_active_rounded,
                                  label: isAr
                                      ? 'تنبيه قبل ${doc.reminderDays} يوم'
                                      : '${doc.reminderDays}d Reminder',
                                  color: const Color(0xFF67E8F9),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Body
                      Expanded(
                        child: ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.all(20),
                          children: [
                            // Document Preview Card (Image or PDF Viewer Action)
                            if (doc.fileUrl.isNotEmpty) ...[
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(
                                    color: const Color(0xFF4338CA)
                                        .withValues(alpha: 0.22),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF4338CA)
                                          .withValues(alpha: 0.06),
                                      blurRadius: 16,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (doc.isImage)
                                      Container(
                                        height: 220,
                                        color: const Color(0xFFF1F5F9),
                                        child: Image.network(
                                          doc.fileUrl,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) => Center(
                                            child: Icon(
                                              Icons.image_outlined,
                                              size: 48,
                                              color: const Color(0xFF94A3B8),
                                            ),
                                          ),
                                        ),
                                      )
                                    else
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 28, horizontal: 20),
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: [
                                              const Color(0xFFEF4444)
                                                  .withValues(alpha: 0.08),
                                              const Color(0xFF4338CA)
                                                  .withValues(alpha: 0.08),
                                            ],
                                          ),
                                        ),
                                        child: Column(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(14),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFEF4444)
                                                    .withValues(alpha: 0.14),
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                Icons.picture_as_pdf_rounded,
                                                color: Color(0xFFDC2626),
                                                size: 36,
                                              ),
                                            ),
                                            const SizedBox(height: 10),
                                            Text(
                                              isAr
                                                  ? 'ملف وثيقة رسمي معتمد'
                                                  : 'Certified Official PDF Document',
                                              style: EmporaTheme.font(
                                                isArabic: isAr,
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                                color: const Color(0xFF0F172A),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: ElevatedButton.icon(
                                        onPressed: () =>
                                            _launchFileUrl(doc.fileUrl),
                                        icon: const Icon(
                                            Icons.open_in_new_rounded,
                                            size: 18),
                                        label: Text(
                                          isAr
                                              ? 'فتح واستعراض الملف الأصلي الكامل'
                                              : 'Open & View Full Original Document',
                                          style: EmporaTheme.font(
                                            isArabic: isAr,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                          ),
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              const Color(0xFF4338CA),
                                          foregroundColor: Colors.white,
                                          elevation: 0,
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 13),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],

                            // Document Dates & Verification Details
                            _buildSectionCard(
                              title: isAr
                                  ? 'بيانات الوثيقة والصلاحية'
                                  : 'Document Validity & Verification',
                              icon: Icons.verified_user_rounded,
                              accent: const Color(0xFF0284C7),
                              isAr: isAr,
                              child: Column(
                                children: [
                                  _buildInfoRow(
                                    label: isAr
                                        ? 'رقم الوثيقة'
                                        : 'Document Number',
                                    value: doc.documentNumber,
                                    isAr: isAr,
                                    onCopy: () => Clipboard.setData(
                                      ClipboardData(text: doc.documentNumber),
                                    ),
                                  ),
                                  _buildInfoRow(
                                    label: isAr ? 'نوع الوثيقة' : 'Document Type',
                                    value: doc.documentTypeLabel(isAr),
                                    isAr: isAr,
                                  ),
                                  _buildInfoRow(
                                    label: isAr ? 'تاريخ الإصدار' : 'Issue Date',
                                    value: _formatDate(doc.issueDate),
                                    isAr: isAr,
                                  ),
                                  _buildInfoRow(
                                    label:
                                        isAr ? 'تاريخ الانتهاء' : 'Expiry Date',
                                    value: _formatDate(doc.expiryDate),
                                    isAr: isAr,
                                  ),
                                  _buildInfoRow(
                                    label: isAr
                                        ? 'التذكير قبل الانتهاء'
                                        : 'Expiry Reminder',
                                    value:
                                        '${doc.reminderDays} ${isAr ? "يوم" : "days"}',
                                    isAr: isAr,
                                  ),
                                  if (doc.verifiedByEmail.isNotEmpty)
                                    _buildInfoRow(
                                      label: isAr
                                          ? 'تم التوثيق بواسطة'
                                          : 'Verified By (Email)',
                                      value: doc.verifiedByEmail,
                                      isAr: isAr,
                                    ),
                                  _buildInfoRow(
                                    label: isAr
                                        ? 'معرف الوثيقة'
                                        : 'Document ID',
                                    value: doc.id,
                                    isAr: isAr,
                                    onCopy: () => Clipboard.setData(
                                      ClipboardData(text: doc.id),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  void _openAdvancedDocumentFilterSheet(bool isAr) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Container(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color:
                              const Color(0xFF4338CA).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.tune_rounded,
                          color: Color(0xFF4338CA),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isAr
                              ? 'تصفية وبحث متقدم في الوثائق'
                              : 'Advanced Documents Search',
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            isHeading: true,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setSheetState(() {
                            _docNumberController.clear();
                            _docTypeFilter = 'all';
                            _verifiedFilter = null;
                            _statusFilter = 'all';
                            _includeDeleted = false;
                          });
                        },
                        child: Text(isAr ? 'إعادة ضبط' : 'Reset'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _docNumberController,
                    decoration: InputDecoration(
                      labelText: isAr
                          ? 'رقم الوثيقة المحدد'
                          : 'Specific Document Number (e.g. 26621083183)',
                      prefixIcon: const Icon(Icons.pin_outlined, size: 19),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    isAr
                        ? 'نوع الوثيقة'
                        : 'Document Type (Iqama / National ID / Passport)',
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildChipOption(
                        label: isAr ? 'الكل' : 'All',
                        selected: _docTypeFilter == 'all',
                        onTap: () =>
                            setSheetState(() => _docTypeFilter = 'all'),
                      ),
                      _buildChipOption(
                        label: isAr ? 'الإقامة' : 'Iqama',
                        selected: _docTypeFilter == 'iqama',
                        onTap: () =>
                            setSheetState(() => _docTypeFilter = 'iqama'),
                      ),
                      _buildChipOption(
                        label: isAr ? 'الهوية الوطنية' : 'National ID',
                        selected: _docTypeFilter == 'national_id',
                        onTap: () =>
                            setSheetState(() => _docTypeFilter = 'national_id'),
                      ),
                      _buildChipOption(
                        label: isAr ? 'جواز السفر' : 'Passport',
                        selected: _docTypeFilter == 'passport',
                        onTap: () =>
                            setSheetState(() => _docTypeFilter = 'passport'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    isAr ? 'حالة التوثيق' : 'Verification Status',
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _buildChipOption(
                        label: isAr ? 'الكل' : 'All',
                        selected: _verifiedFilter == null,
                        onTap: () =>
                            setSheetState(() => _verifiedFilter = null),
                      ),
                      const SizedBox(width: 8),
                      _buildChipOption(
                        label: isAr ? 'موثق' : 'Verified',
                        selected: _verifiedFilter == true,
                        onTap: () =>
                            setSheetState(() => _verifiedFilter = true),
                      ),
                      const SizedBox(width: 8),
                      _buildChipOption(
                        label: isAr ? 'غير موثق' : 'Unverified',
                        selected: _verifiedFilter == false,
                        onTap: () =>
                            setSheetState(() => _verifiedFilter = false),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _loadDocuments(page: 1, reset: true);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4338CA),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        isAr ? 'تطبيق الفلتر' : 'Apply Document Filters',
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: appLanguageController,
      builder: (context, lang, _) {
        final isAr = lang == AppLanguage.ar;
        final counts = _documentsResponse?.counts ??
            DocumentsCounts.fromJson({}, _documents);

        return Directionality(
          textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            backgroundColor: const Color(0xFFF4F7FE),
            body: RefreshIndicator(
              onRefresh: () => _loadDocuments(page: 1, reset: true),
              color: const Color(0xFF4338CA),
              child: CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  // Liquid Glass SliverAppBar
                  SliverAppBar(
                    expandedHeight: 205,
                    pinned: true,
                    elevation: 0,
                    backgroundColor: const Color(0xFF1E1B4B),
                    leadingWidth: 54,
                    leading: Padding(
                      padding: const EdgeInsetsDirectional.only(start: 12),
                      child: IconButton(
                        icon: Container(
                          padding: const EdgeInsets.all(7.5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isAr
                                ? Icons.arrow_forward_ios_rounded
                                : Icons.arrow_back_ios_rounded,
                            color: Colors.white,
                            size: 15,
                          ),
                        ),
                        onPressed: () {
                          if (widget.onBack != null) {
                            widget.onBack!();
                          } else {
                            Navigator.of(context).maybePop();
                          }
                        },
                      ),
                    ),
                    title: Text(
                      isAr
                          ? 'الأرشيف الرقمي والوثائق الرسمية'
                          : 'Official Documents Vault',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        isHeading: true,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    actions: [
                      IconButton(
                        onPressed: () => _openAdvancedDocumentFilterSheet(isAr),
                        icon: Container(
                          padding: const EdgeInsets.all(7.5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.tune_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => _loadDocuments(page: 1, reset: true),
                        icon: Container(
                          padding: const EdgeInsets.all(7.5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.refresh_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    flexibleSpace: FlexibleSpaceBar(
                      background: Stack(
                        fit: StackFit.expand,
                        children: [
                          Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFF1E1B4B),
                                  Color(0xFF4338CA),
                                  Color(0xFF0284C7),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            top: -35,
                            right: -25,
                            child: Container(
                              width: 170,
                              height: 170,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    const Color(0xFF818CF8)
                                        .withValues(alpha: 0.42),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                          SafeArea(
                            bottom: false,
                            child: Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 56, 16, 16),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(20),
                                    child: BackdropFilter(
                                      filter: ImageFilter.blur(
                                          sigmaX: 12, sigmaY: 12),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white
                                              .withValues(alpha: 0.15),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          border: Border.all(
                                            color: Colors.white
                                                .withValues(alpha: 0.28),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceAround,
                                          children: [
                                            _buildStatItem(
                                              label: isAr ? 'الإجمالي' : 'Total',
                                              value: '${counts.total}',
                                              color: Colors.white,
                                              isAr: isAr,
                                            ),
                                            _buildVertDivider(),
                                            _buildStatItem(
                                              label: isAr ? 'نشط' : 'Active',
                                              value: '${counts.active}',
                                              color: const Color(0xFF6EE7B7),
                                              isAr: isAr,
                                            ),
                                            _buildVertDivider(),
                                            _buildStatItem(
                                              label:
                                                  isAr ? 'موثق' : 'Verified',
                                              value: '${counts.verified}',
                                              color: const Color(0xFF67E8F9),
                                              isAr: isAr,
                                            ),
                                            _buildVertDivider(),
                                            _buildStatItem(
                                              label:
                                                  isAr ? 'منتهي' : 'Expired',
                                              value: '${counts.expired}',
                                              color: const Color(0xFFFCA5A5),
                                              isAr: isAr,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Search & Type Filter Bar
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                      child: Column(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border:
                                  Border.all(color: const Color(0xFFE2E8F0)),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF4338CA)
                                      .withValues(alpha: 0.05),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: TextField(
                              controller: _searchController,
                              onSubmitted: (_) =>
                                  _loadDocuments(page: 1, reset: true),
                              style:
                                  EmporaTheme.font(isArabic: isAr, fontSize: 13),
                              decoration: InputDecoration(
                                hintText: isAr
                                    ? 'البحث برقم الوثيقة أو الهوية أو اسم الموظف...'
                                    : 'Search by document number, employee or type...',
                                hintStyle: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontSize: 12.5,
                                  color: const Color(0xFF94A3B8),
                                ),
                                prefixIcon: const Icon(
                                  Icons.search_rounded,
                                  color: Color(0xFF4338CA),
                                  size: 20,
                                ),
                                suffixIcon: _searchController.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.close_rounded,
                                            size: 18),
                                        onPressed: () {
                                          _searchController.clear();
                                          _loadDocuments(page: 1, reset: true);
                                        },
                                      )
                                    : IconButton(
                                        icon: const Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 18,
                                          color: Color(0xFF4338CA),
                                        ),
                                        onPressed: () => _loadDocuments(
                                            page: 1, reset: true),
                                      ),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 13),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _buildTypePill(
                                  label: isAr ? 'الكل' : 'All Docs',
                                  count: counts.total,
                                  isActive: _docTypeFilter == 'all' &&
                                      _statusFilter == 'all',
                                  onTap: () {
                                    setState(() {
                                      _docTypeFilter = 'all';
                                      _statusFilter = 'all';
                                    });
                                    _loadDocuments(page: 1, reset: true);
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildTypePill(
                                  label: isAr ? 'الإقامة' : 'Iqama',
                                  isActive: _docTypeFilter == 'iqama',
                                  onTap: () {
                                    setState(() => _docTypeFilter = 'iqama');
                                    _loadDocuments(page: 1, reset: true);
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildTypePill(
                                  label:
                                      isAr ? 'الهوية الوطنية' : 'National ID',
                                  isActive: _docTypeFilter == 'national_id',
                                  onTap: () {
                                    setState(
                                        () => _docTypeFilter = 'national_id');
                                    _loadDocuments(page: 1, reset: true);
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildTypePill(
                                  label: isAr ? 'جواز السفر' : 'Passport',
                                  isActive: _docTypeFilter == 'passport',
                                  onTap: () {
                                    setState(() => _docTypeFilter = 'passport');
                                    _loadDocuments(page: 1, reset: true);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Documents List
                  if (_loading)
                    const SliverFillRemaining(
                      child: Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF4338CA),
                        ),
                      ),
                    )
                  else if (_documents.isEmpty)
                    SliverFillRemaining(
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: const Color(0xFF4338CA)
                                    .withValues(alpha: 0.10),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.folder_off_rounded,
                                size: 44,
                                color: Color(0xFF4338CA),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              isAr
                                  ? 'لا توجد وثائق مطابقة'
                                  : 'No documents found',
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF334155),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 30),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (ctx, idx) {
                            if (idx == _documents.length) {
                              return _loadingMore
                                  ? const Center(
                                      child: Padding(
                                        padding: EdgeInsets.all(16),
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Color(0xFF4338CA),
                                        ),
                                      ),
                                    )
                                  : const SizedBox.shrink();
                            }
                            final doc = _documents[idx];
                            return _buildDocumentLiquidCard(doc, isAr);
                          },
                          childCount: _documents.length +
                              ((_documentsResponse?.hasNextPage ?? false)
                                  ? 1
                                  : 0),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDocumentLiquidCard(DocumentItem doc, bool isAr) {
    final isNationalId = doc.documentType.toLowerCase() == 'national_id';
    final accent =
        isNationalId ? const Color(0xFF0D9488) : const Color(0xFF4338CA);

    return GestureDetector(
      onTap: () => _openDocumentDetailsModal(doc, isAr),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: accent.withValues(alpha: 0.22)),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.06),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isNationalId
                      ? const [Color(0xFF0D9488), Color(0xFF0284C7)]
                      : const [Color(0xFF4338CA), Color(0xFF2563EB)],
                ),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.28),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(
                doc.isPdf
                    ? Icons.picture_as_pdf_rounded
                    : Icons.badge_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          doc.employeeFullName(isAr),
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            isHeading: true,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: const Color(0xFF0F172A),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (doc.employeeNumber.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            doc.employeeNumber,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        doc.documentTypeLabel(isAr),
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '• #${doc.documentNumber}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.event_rounded,
                          size: 12, color: Color(0xFF64748B)),
                      const SizedBox(width: 4),
                      Text(
                        '${isAr ? "الانتهاء" : "Exp"}: ${_formatDate(doc.expiryDate)}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      const Spacer(),
                      if (doc.verified)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.verified_rounded,
                                size: 11,
                                color: Color(0xFF059669),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                isAr ? 'موثق' : 'Verified',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF059669),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem({
    required String label,
    required String value,
    required Color color,
    required bool isAr,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: EmporaTheme.font(
            isArabic: isAr,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Colors.white.withValues(alpha: 0.85),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildVertDivider() {
    return Container(
      width: 1,
      height: 26,
      color: Colors.white.withValues(alpha: 0.22),
    );
  }

  Widget _buildTypePill({
    required String label,
    int? count,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7.5),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFF4338CA) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color:
                isActive ? const Color(0xFF4338CA) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: isActive ? Colors.white : const Color(0xFF334155),
              ),
            ),
            if (count != null) ...[
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  color: isActive
                      ? Colors.white.withValues(alpha: 0.25)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: isActive ? Colors.white : const Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildGlassBadge({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Color accent,
    required bool isAr,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    isHeading: true,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required String label,
    required String value,
    required bool isAr,
    VoidCallback? onCopy,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: EmporaTheme.font(
                isArabic: isAr,
                fontSize: 12,
                color: const Color(0xFF64748B),
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Flexible(
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (onCopy != null) ...[
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: onCopy,
                    child: const Icon(
                      Icons.copy_rounded,
                      size: 14,
                      color: Color(0xFF0284C7),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChipOption({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF4338CA) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color:
                selected ? const Color(0xFF4338CA) : const Color(0xFFCBD5E1),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: selected ? Colors.white : const Color(0xFF334155),
          ),
        ),
      ),
    );
  }

  String _formatDate(String raw) {
    if (raw.isEmpty) return '—';
    try {
      final dt = DateTime.parse(raw).toLocal();
      return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    } catch (_) {
      return raw.split('T').first;
    }
  }
}

