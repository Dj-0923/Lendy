// lib/screens/my_requests_screen.dart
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

enum _RequestTab { pending, approved, borrowed, history }

class MyRequestsScreen extends StatefulWidget {
  final VoidCallback onBackTap;

  const MyRequestsScreen({super.key, required this.onBackTap});

  @override
  State<MyRequestsScreen> createState() => _MyRequestsScreenState();
}

class _MyRequestsScreenState extends State<MyRequestsScreen> {
  _RequestTab _selectedTab = _RequestTab.pending;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final requestProvider = context.watch<RequestProvider>();
    final equipmentProvider = context.watch<EquipmentProvider>();
    final userId = auth.currentUser?.id ?? '';

    List<BorrowRequestModel> requests;
    List<List<BorrowRequestModel>> pendingGroups = [];
    switch (_selectedTab) {
      case _RequestTab.pending:
        requests = requestProvider.returnVerificationRequests(userId);
        pendingGroups = requestProvider.pendingRequestGroups(userId);
        break;
      case _RequestTab.approved:
        requests = requestProvider.approvedRequests(userId);
        break;
      case _RequestTab.borrowed:
        requests = requestProvider.borrowedRequests(userId);
        break;
      case _RequestTab.history:
        requests = requestProvider.historyRequests(userId);
        break;
    }

    final pendingCards = <({DateTime activityDate, Widget card})>[];
    if (_selectedTab == _RequestTab.pending) {
      for (final group in pendingGroups) {
        final equipment = group
            .map((request) => equipmentProvider.findById(request.equipmentId))
            .toList();
        final card = group.length > 1
            ? GroupedRequestCard(
                requests: group,
                equipments: equipment,
                onCancel: () => _confirmCancelRequest(
                  group.first,
                  pendingItemCount: group.length,
                ),
              )
            : RequestCard(
                request: group.single,
                equipment: equipment.single,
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
                          selected: _selectedTab == _RequestTab.pending,
                          onTap: () => setState(
                            () => _selectedTab = _RequestTab.pending,
                          ),
                        ),
                        _TabChip(
                          label: 'Approved',
                          selected: _selectedTab == _RequestTab.approved,
                          onTap: () => setState(
                            () => _selectedTab = _RequestTab.approved,
                          ),
                        ),
                        _TabChip(
                          label: 'Borrowed',
                          selected: _selectedTab == _RequestTab.borrowed,
                          onTap: () => setState(
                            () => _selectedTab = _RequestTab.borrowed,
                          ),
                        ),
                        _TabChip(
                          label: 'History',
                          selected: _selectedTab == _RequestTab.history,
                          onTap: () => setState(
                            () => _selectedTab = _RequestTab.history,
                          ),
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
                    else if (_selectedTab == _RequestTab.pending)
                      ...pendingCards.map((entry) => entry.card)
                    else
                      ...requests.map((request) {
                        final equipment = equipmentProvider.findById(
                          request.equipmentId,
                        );

                        String? actionLabel;
                        VoidCallback? onAction;

                        if (_selectedTab == _RequestTab.approved &&
                            request.status == RequestStatus.approved) {
                          actionLabel = 'Check Out';
                          onAction = () => _scanAndCheckOut(request);
                        } else if (_selectedTab == _RequestTab.borrowed &&
                            request.status == RequestStatus.borrowed) {
                          actionLabel =
                              request.returnVerificationStatus == 'rejected'
                              ? 'Request Return Again'
                              : 'Report Return';
                          onAction = () => _runRequestAction(
                            () => requestProvider.reportReturn(request.id),
                            onSuccess: () => setState(
                              () => _selectedTab = _RequestTab.pending,
                            ),
                          );
                        }

                        return RequestCard(
                          request: request,
                          equipment: equipment,
                          actionLabel: actionLabel,
                          onAction: onAction,
                          showRequestDate: _selectedTab == _RequestTab.approved,
                          showBorrowDates:
                              _selectedTab == _RequestTab.borrowed ||
                              _selectedTab == _RequestTab.history,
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

  Future<void> _runRequestAction(
    Future<void> Function() action, {
    VoidCallback? onSuccess,
  }) async {
    try {
      await action();
      if (!mounted) return;
      onSuccess?.call();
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
        title: const Text('Cancel request?'),
        content: Text(
          pendingItemCount > 1
              ? 'This will cancel all $pendingItemCount pending items in this request.'
              : 'This request will be cancelled.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep request'),
          ),
          TextButton(
            key: const Key('confirm-cancel-request'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Cancel request',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    await _runRequestAction(
      () => context.read<RequestProvider>().cancelRequest(request.id),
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
  final bool selected;
  final VoidCallback onTap;

  const _TabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryLight : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primaryLight : AppColors.fieldBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.textPrimary,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
