// lib/screens/my_requests_screen.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/borrow_request_model.dart';
import '../providers/auth_provider.dart';
import '../providers/equipment_provider.dart';
import '../providers/request_provider.dart';
import '../theme/app_colors.dart';
import '../utils/responsive_layout.dart';
import '../widgets/request_card.dart';
import '../widgets/app_notice.dart';
import 'qr_scan_screen.dart';

class MyRequestsScreen extends StatefulWidget {
  final VoidCallback onBackTap;
  final bool isVisible;

  const MyRequestsScreen({
    super.key,
    required this.onBackTap,
    this.isVisible = true,
  });

  @override
  State<MyRequestsScreen> createState() => _MyRequestsScreenState();
}

class _MyRequestsScreenState extends State<MyRequestsScreen> {
  LoanRequestTab _selectedTab = LoanRequestTab.pending;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.isVisible) _markTabRead(_selectedTab);
    });
  }

  @override
  void didUpdateWidget(covariant MyRequestsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isVisible && !widget.isVisible) {
      final tab = _selectedTab;
      _selectedTab = LoanRequestTab.pending;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _markTabRead(tab);
      });
    } else if (!oldWidget.isVisible && widget.isVisible) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _markTabRead(_selectedTab);
      });
    }
  }

  void _markTabRead(LoanRequestTab tab) {
    final userId = context.read<AuthProvider>().currentUser?.id ?? '';
    unawaited(context.read<RequestProvider>().markRequestTabSeen(userId, tab));
  }

  void _visitTab(LoanRequestTab tab) {
    if (tab == _selectedTab) return;
    _markTabRead(_selectedTab);
    setState(() => _selectedTab = tab);
    _markTabRead(tab);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final requestProvider = context.watch<RequestProvider>();
    final equipmentProvider = context.watch<EquipmentProvider>();
    final userId = auth.currentUser?.id ?? '';
    final returnVerificationRequests = requestProvider
        .returnVerificationRequests(userId);
    final approvedRequests = requestProvider.approvedRequests(userId);
    final borrowedRequests = requestProvider.borrowedRequests(userId);
    final historyRequests = requestProvider.historyRequests(userId);
    List<BorrowRequestModel> requests;
    List<List<BorrowRequestModel>> pendingGroups = [];
    switch (_selectedTab) {
      case LoanRequestTab.pending:
        requests = returnVerificationRequests;
        pendingGroups = requestProvider.pendingRequestGroups(userId);
        break;
      case LoanRequestTab.approved:
        requests = approvedRequests;
        break;
      case LoanRequestTab.borrowed:
        requests = borrowedRequests;
        break;
      case LoanRequestTab.history:
        requests = historyRequests;
        break;
    }
    final pendingCards = <({DateTime activityDate, Widget card})>[];
    if (_selectedTab == LoanRequestTab.pending) {
      for (final group in pendingGroups) {
        final equipment = group
            .map((request) => equipmentProvider.findById(request.equipmentId))
            .toList();
        final card = group.length > 1
            ? GroupedRequestCard(
                requests: group,
                equipments: equipment,
                isUnread: group.any(
                  (request) => requestProvider.isUnreadRequest(
                    userId,
                    LoanRequestTab.pending,
                    request,
                  ),
                ),
                onCancel: () => _confirmCancelRequest(
                  group.first,
                  pendingItemCount: group.length,
                ),
              )
            : RequestCard(
                request: group.single,
                equipment: equipment.single,
                isUnread: requestProvider.isUnreadRequest(
                  userId,
                  LoanRequestTab.pending,
                  group.single,
                ),
                showRequestDate: true,
                onCancel: () =>
                    _confirmCancelRequest(group.single, pendingItemCount: 1),
              );
        pendingCards.add((activityDate: group.first.activityDate, card: card));
      }
      for (final request in requests) {
        pendingCards.add((
          activityDate: request.activityDate,
          card: RequestCard(
            request: request,
            equipment: equipmentProvider.findById(request.equipmentId),
            isUnread: requestProvider.isUnreadRequest(
              userId,
              LoanRequestTab.pending,
              request,
            ),
            showBorrowDates: true,
          ),
        ));
      }
      pendingCards.sort((a, b) => b.activityDate.compareTo(a.activityDate));
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        top: true,
        bottom: false,
        left: false,
        right: false,
        child: Column(
          children: [
            _LoansHeader(onBackTap: widget.onBackTap),
            Expanded(
              child: ResponsiveContent(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                  children: [
                    const Text(
                      "Track everything you've borrowed, requested, or returned.",
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (requestProvider.errorMessage != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          requestProvider.errorMessage!,
                          style: const TextStyle(color: Colors.redAccent),
                        ),
                      ),

                    // ----- Tab selector -----
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _TabChip(
                          label: 'Pending',
                          badgeCount: requestProvider.unreadRequestCount(
                            userId,
                            LoanRequestTab.pending,
                          ),
                          selected: _selectedTab == LoanRequestTab.pending,
                          onTap: () => _visitTab(LoanRequestTab.pending),
                        ),
                        _TabChip(
                          label: 'Approved',
                          badgeCount: requestProvider.unreadRequestCount(
                            userId,
                            LoanRequestTab.approved,
                          ),
                          selected: _selectedTab == LoanRequestTab.approved,
                          onTap: () => _visitTab(LoanRequestTab.approved),
                        ),
                        _TabChip(
                          label: 'Borrowed',
                          badgeCount: requestProvider.unreadRequestCount(
                            userId,
                            LoanRequestTab.borrowed,
                          ),
                          selected: _selectedTab == LoanRequestTab.borrowed,
                          onTap: () => _visitTab(LoanRequestTab.borrowed),
                        ),
                        _TabChip(
                          label: 'History',
                          badgeCount: requestProvider.unreadRequestCount(
                            userId,
                            LoanRequestTab.history,
                          ),
                          selected: _selectedTab == LoanRequestTab.history,
                          onTap: () => _visitTab(LoanRequestTab.history),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // ----- Request list -----
                    if (requests.isEmpty && pendingGroups.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 40),
                        child: Center(
                          child: Text(
                            'Nothing here yet.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ),
                      )
                    else if (_selectedTab == LoanRequestTab.pending)
                      ...pendingCards.map((entry) => entry.card)
                    else
                      ...requests.map((request) {
                        final equipment = equipmentProvider.findById(
                          request.equipmentId,
                        );

                        String? actionLabel;
                        VoidCallback? onAction;

                        if (_selectedTab == LoanRequestTab.approved &&
                            request.status == RequestStatus.approved) {
                          actionLabel = 'Check Out';
                          onAction = () => _scanAndCheckOut(request);
                        } else if (_selectedTab == LoanRequestTab.borrowed &&
                            request.status == RequestStatus.borrowed) {
                          actionLabel =
                              request.returnVerificationStatus == 'rejected'
                              ? 'Request Return Again'
                              : 'Report Return';
                          onAction = () => _reportReturn(request);
                        }

                        return RequestCard(
                          request: request,
                          equipment: equipment,
                          actionLabel: actionLabel,
                          onAction: onAction,
                          isUnread: requestProvider.isUnreadRequest(
                            userId,
                            _selectedTab,
                            request,
                          ),
                          showRequestDate:
                              _selectedTab == LoanRequestTab.approved,
                          showBorrowDates:
                              _selectedTab == LoanRequestTab.borrowed ||
                              _selectedTab == LoanRequestTab.history,
                        );
                      }),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _reportReturn(BorrowRequestModel request) async {
    _markTabRead(LoanRequestTab.borrowed);
    await _runRequestAction(
      () => context.read<RequestProvider>().reportReturn(request.id),
      onSuccess: () {
        setState(() => _selectedTab = LoanRequestTab.pending);
        _markTabRead(LoanRequestTab.pending);
      },
    );
  }

  Future<void> _runRequestAction(
    Future<void> Function() action, {
    VoidCallback? onSuccess,
    String? successMessage,
  }) async {
    try {
      await action();
      if (!mounted) return;
      onSuccess?.call();
      if (successMessage != null) {
        AppNotice.show(context, successMessage, type: AppNoticeType.success);
      }
    } catch (error) {
      if (!mounted) return;
      AppNotice.show(
        context,
        'Could not update this request: $error',
        type: AppNoticeType.error,
      );
    }
  }

  Future<void> _confirmCancelRequest(
    BorrowRequestModel request, {
    required int pendingItemCount,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('cancel-request-dialog'),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
        contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
        actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        title: const Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: Color(0xFFFFEEEE),
                shape: BoxShape.circle,
              ),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.danger,
                  size: 25,
                ),
              ),
            ),
            SizedBox(width: 14),
            Expanded(
              child: Text(
                'Cancel request?',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          pendingItemCount > 1
              ? 'This will cancel all $pendingItemCount pending items in this request.'
              : 'This request will be cancelled.',
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 14,
            height: 1.45,
          ),
        ),
        actions: [
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              side: const BorderSide(color: AppColors.fieldBorder),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep request'),
          ),
          FilledButton(
            key: const Key('confirm-cancel-request'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Cancel request'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    await _runRequestAction(
      () => context.read<RequestProvider>().cancelRequest(request.id),
      successMessage: 'Request cancelled.',
    );
  }

  Future<void> _scanAndCheckOut(BorrowRequestModel request) async {
    final checkedOut = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => QrScanScreen.forCheckout(
          checkoutRequestId: request.id,
          checkoutEquipmentId: request.equipmentId,
        ),
      ),
    );
    if (!mounted || checkedOut != true) return;
    final equipmentName = request.equipmentName.isNotEmpty
        ? request.equipmentName
        : context
                  .read<EquipmentProvider>()
                  .findById(request.equipmentId)
                  ?.name ??
              'Item';
    AppNotice.show(
      context,
      '$equipmentName checked out successfully.',
      type: AppNoticeType.success,
    );
  }
}

class _LoansHeader extends StatelessWidget {
  const _LoansHeader({required this.onBackTap});

  final VoidCallback onBackTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('loans-header'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 12, 20, 12),
      decoration: const BoxDecoration(color: AppColors.primary),
      child: Row(
        children: [
          IconButton(
            key: const Key('loans-back'),
            onPressed: onBackTap,
            tooltip: 'Back to Home',
            icon: const Icon(Icons.arrow_back, color: Colors.white),
          ),
          const Text(
            'Loans',
            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

/// Pill-style selector chip used to switch between loan tabs.
class _TabChip extends StatelessWidget {
  final String label;
  final int badgeCount;
  final bool selected;
  final VoidCallback onTap;

  const _TabChip({
    required this.label,
    required this.badgeCount,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: badgeCount > 0 ? '$label, $badgeCount new requests' : label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          key: Key('loans-tab-chip-${label.toLowerCase()}'),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? AppColors.primaryLight : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? AppColors.primaryLight : AppColors.fieldBorder,
            ),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: selected ? Colors.white : AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              if (badgeCount > 0)
                Positioned(
                  top: -19,
                  right: -16,
                  child: Container(
                    key: Key(
                      'loans-tab-badge-container-${label.toLowerCase()}',
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 18,
                      minHeight: 18,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: const BoxDecoration(
                      color: Colors.redAccent,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      key: Key('loans-tab-badge-${label.toLowerCase()}'),
                      badgeCount > 9 ? '9+' : '$badgeCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
