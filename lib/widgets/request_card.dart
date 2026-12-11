// lib/widgets/request_card.dart
import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../models/borrow_request_model.dart';
import '../models/equipment_model.dart';
import '../theme/app_colors.dart';
import '../utils/date_utils.dart';
import '../utils/status_style.dart';
import 'status_badge.dart';

/// Card shown in the My Requests list.
/// [actionLabel] and [onAction] are optional — pass null to hide the button
/// (used for History tab items, which are read-only).
class RequestCard extends StatelessWidget {
  final BorrowRequestModel request;
  final EquipmentModel? equipment;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onCancel;
  final bool showRequestDate;
  final bool showBorrowDates;
  final bool isUnread;

  const RequestCard({
    super.key,
    required this.request,
    required this.equipment,
    this.actionLabel,
    this.onAction,
    this.onCancel,
    this.showRequestDate = false,
    this.showBorrowDates = false,
    this.isUnread = false,
  });

  void _showLoanReminders(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('loan-reminders-dialog'),
        title: const Text('Loan reminders'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Do not take borrowed items home.'),
            SizedBox(height: 8),
            Text(
              'Borrowers are responsible for repair or replacement costs '
              'for lost or damaged items.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name =
        equipment?.name ??
        (request.equipmentName.isNotEmpty
            ? request.equipmentName
            : 'Unknown equipment');
    final location = equipment?.location ?? '';
    final tag = equipment?.displayTag ?? 'Tag unavailable';
    final today = DateUtils.dateOnly(DateTime.now());
    final dueDate = DateUtils.dateOnly(request.requestedReturnDate);
    final isOverdue =
        request.status == RequestStatus.borrowed && dueDate.isBefore(today);
    final showLoanReminder = {
      RequestStatus.approved,
      RequestStatus.borrowed,
    }.contains(request.status);
    final borrowPeriod = request.durationType == BorrowDurationType.hours
        ? '${formatShortDate(request.requestedBorrowDate)} · '
              '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(request.requestedBorrowDate))}'
              ' – ${formatShortDate(request.requestedReturnDate)} · '
              '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(request.requestedReturnDate))}'
        : formatDateRange(
            request.requestedBorrowDate,
            request.requestedReturnDate,
          );

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isOverdue
            ? const Color(0xFFFFEBEE)
            : isUnread
            ? const Color(0xFFE6F3F1)
            : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isOverdue
              ? AppColors.danger
              : isUnread
              ? AppColors.primaryLight
              : AppColors.fieldBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _RequestItemImage(
                key: const Key('request-card-item-image'),
                imageBytes: equipment?.imageBytes,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (showLoanReminder)
                          IconButton(
                            key: const Key('loan-policy-reminder'),
                            tooltip: 'Loan reminders',
                            onPressed: () => _showLoanReminders(context),
                            icon: const Icon(
                              Icons.info_outline_rounded,
                              color: AppColors.primaryLight,
                            ),
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 32,
                              height: 32,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tag,
                      key: const Key('request-card-equipment-tag'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      borrowPeriod,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (location.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on,
                            size: 14,
                            color: AppColors.primaryLight,
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (showRequestDate || showBorrowDates) ...[
                      const SizedBox(height: 8),
                      if (showRequestDate)
                        _DateDetail(
                          label: 'Request date',
                          value: formatFullDateTime(request.requestDate),
                        ),
                      if (showBorrowDates) ...[
                        _DateDetail(
                          label: 'Checkout date',
                          value: request.checkedOutDate == null
                              ? 'Not checked out'
                              : formatFullDateTime(request.checkedOutDate!),
                        ),
                        _DateDetail(
                          label: request.status == RequestStatus.returned
                              ? 'Return date'
                              : 'Expected return',
                          value: request.returnedDate != null
                              ? formatFullDate(request.returnedDate!)
                              : request.durationType == BorrowDurationType.hours
                              ? formatFullDateTime(request.requestedReturnDate)
                              : formatFullDate(request.requestedReturnDate),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (request.status == RequestStatus.borrowed &&
              request.returnVerificationStatus == 'rejected' &&
              request.returnRejectionReason != null) ...[
            const SizedBox(height: 8),
            Text(
              'Return not verified: ${request.returnRejectionReason}',
              style: const TextStyle(color: Colors.redAccent, fontSize: 12.5),
            ),
          ],
          if (request.status == RequestStatus.returned &&
              request.returnRequestedAt != null) ...[
            const SizedBox(height: 8),
            Text(
              'Return reported: '
              '${formatFullDateTime(request.returnRequestedAt!)}',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          if (request.status == RequestStatus.returned &&
              request.returnVerifiedAt != null) ...[
            const SizedBox(height: 4),
            Text(
              'Verified by Admin: '
              '${formatFullDateTime(request.returnVerifiedAt!)}',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
          ] else if (request.status == RequestStatus.returned &&
              request.returnedDate != null) ...[
            const SizedBox(height: 4),
            Text(
              'Verified by Admin: ${formatFullDate(request.returnedDate!)}',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isUnread) ...[
                  const _NewRequestBadge(),
                  const SizedBox(width: 8),
                ],
                StatusBadge(style: requestStatusStyle(request.status)),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: ElevatedButton(
                onPressed: onAction,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryLight,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  actionLabel!,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
          if (onCancel != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              key: const Key('request-cancel-button'),
              width: double.infinity,
              height: 42,
              child: FilledButton(
                onPressed: onCancel,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.danger,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'Cancel request',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RequestItemImage extends StatelessWidget {
  const _RequestItemImage({
    super.key,
    required this.imageBytes,
    this.width = 82,
    this.height = 96,
    this.borderRadius = 10,
  });

  final Uint8List? imageBytes;
  final double width;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: ColoredBox(
        color: const Color(0xFFF2F6F6),
        child: SizedBox(
          width: width,
          height: height,
          child: imageBytes == null
              ? const Center(
                  child: Icon(
                    Icons.inventory_2_outlined,
                    size: 30,
                    color: AppColors.textSecondary,
                  ),
                )
              : Image.memory(
                  imageBytes!,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Center(
                    child: Icon(
                      Icons.inventory_2_outlined,
                      size: 30,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _DateDetail extends StatelessWidget {
  const _DateDetail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Text(
        '$label: $value',
        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
      ),
    );
  }
}

class _NewRequestBadge extends StatelessWidget {
  const _NewRequestBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Text(
        'NEW',
        style: TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class GroupedRequestCard extends StatelessWidget {
  const GroupedRequestCard({
    super.key,
    required this.requests,
    required this.equipments,
    this.isUnread = false,
    this.onCancel,
  });

  final List<BorrowRequestModel> requests;
  final List<EquipmentModel?> equipments;
  final bool isUnread;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final request = requests.first;
    final borrowPeriod = request.durationType == BorrowDurationType.hours
        ? '${formatShortDate(request.requestedBorrowDate)} · '
              '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(request.requestedBorrowDate))}'
              ' – ${formatShortDate(request.requestedReturnDate)} · '
              '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(request.requestedReturnDate))}'
        : formatDateRange(
            request.requestedBorrowDate,
            request.requestedReturnDate,
          );

    return Container(
      key: Key('request-group-card-${request.requestGroupId}'),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isUnread ? const Color(0xFFE6F3F1) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isUnread ? AppColors.primaryLight : AppColors.fieldBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${requests.length} items requested',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          for (var index = 0; index < requests.length; index++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  _RequestItemImage(
                    imageBytes: equipments[index]?.imageBytes,
                    width: 44,
                    height: 44,
                    borderRadius: 8,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      equipments[index]?.name ??
                          (requests[index].equipmentName.isNotEmpty
                              ? requests[index].equipmentName
                              : 'Unknown equipment'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    equipments[index]?.displayTag ?? 'Tag unavailable',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Text(
            borrowPeriod,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Request date: ${formatFullDateTime(request.requestDate)}',
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isUnread) ...[
                  const _NewRequestBadge(),
                  const SizedBox(width: 8),
                ],
                StatusBadge(style: requestStatusStyle(request.status)),
              ],
            ),
          ),
          if (onCancel != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: FilledButton(
                onPressed: onCancel,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.danger,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'Cancel request',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
