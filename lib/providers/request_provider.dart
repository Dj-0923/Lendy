// lib/providers/request_provider.dart
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/borrow_request_model.dart';
import '../models/equipment_model.dart';
import '../utils/checkout_system_message.dart';
import 'equipment_provider.dart';

enum LoanRequestTab { pending, approved, borrowed, history }

/// Streams borrower requests from the same Firestore collection used by admin.
class RequestProvider extends ChangeNotifier {
  RequestProvider(this._equipmentProvider, {FirebaseFirestore? firestore})
    : _firestore = firestore;

  final FirebaseFirestore? _firestore;
  EquipmentProvider _equipmentProvider;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _requestSubscription;
  String? _userId;
  String? _errorMessage;
  bool _loanPageVisible = false;
  Future<void> _seenRequestVersionsLoad = Future<void>.value();
  final Set<String> _submittingEquipmentIds = {};
  int _localRequestGroupSequence = 0;
  static const int _dayBasedDueHour = 6;
  final Map<LoanRequestTab, Set<String>> _seenRequestVersions = {
    for (final tab in LoanRequestTab.values) tab: <String>{},
  };

  /// Called by the ProxyProviders whenever a dependency changes.
  void updateEquipmentProvider(EquipmentProvider equipmentProvider) {
    _equipmentProvider = equipmentProvider;
  }

  void setLoanPageVisible(bool visible) {
    if (_loanPageVisible == visible) return;
    _loanPageVisible = visible;
    final userId = _userId;
    if (visible && userId != null) {
      unawaited(markRejectedReturnsSeen(userId));
    }
  }

  String? get errorMessage => _errorMessage;

  final List<BorrowRequestModel> _requests = [];

  void updateAuthentication({required String? userId}) {
    if (_userId == userId) return;

    _userId = userId;
    _requestSubscription?.cancel();
    _requestSubscription = null;
    _requests.clear();
    _errorMessage = null;
    for (final versions in _seenRequestVersions.values) {
      versions.clear();
    }
    _seenRequestVersionsLoad = userId == null
        ? Future<void>.value()
        : _loadSeenRequestVersions(userId);

    if (userId != null && _firestore != null) {
      // Keep each user's request history scoped to their own Firebase account.
      _requestSubscription = _firestore
          .collection('loans')
          .where('borrowerUid', isEqualTo: userId)
          .snapshots()
          .listen(
            (snapshot) {
              try {
                final requests = snapshot.docs
                    .map(_requestFromDocument)
                    .toList();
                _requests
                  ..clear()
                  ..addAll(requests);
                _errorMessage = null;
                final userId = _userId;
                if (_loanPageVisible && userId != null) {
                  unawaited(markRejectedReturnsSeen(userId));
                }
              } on FormatException catch (error) {
                _errorMessage = 'Could not read your loan data: $error';
              } on TypeError catch (error) {
                _errorMessage = 'Could not read your loan data: $error';
              }
              notifyListeners();
            },
            onError: (Object error) {
              _errorMessage = 'Could not load your requests: $error';
              notifyListeners();
            },
          );
    }
    notifyListeners();
  }

  List<BorrowRequestModel> requestsForUser(String userId) =>
      _requests.where((r) => r.studentOrFacultyId == userId).toList();

  bool hasPendingRequest(String userId, String equipmentId) => _requests.any(
    (request) =>
        request.studentOrFacultyId == userId &&
        request.equipmentId == equipmentId &&
        request.status == RequestStatus.pending,
  );

  List<BorrowRequestModel> approvedRequests(String userId) => _sortedByActivity(
    requestsForUser(
      userId,
    ).where((r) => r.status == RequestStatus.approved).toList(),
  );

  List<BorrowRequestModel> borrowedRequests(String userId) => _sortedByActivity(
    requestsForUser(
      userId,
    ).where((r) => r.status == RequestStatus.borrowed).toList(),
  );

  List<BorrowRequestModel> returnVerificationRequests(String userId) =>
      _sortedByActivity(
        requestsForUser(
          userId,
        ).where((r) => r.status == RequestStatus.returnPending).toList(),
      );

  List<BorrowRequestModel> activeRequests(String userId) =>
      approvedRequests(userId);

  List<BorrowRequestModel> readyToReturnRequests(String userId) =>
      borrowedRequests(userId);

  List<BorrowRequestModel> pendingRequests(String userId) =>
      requestsForUser(
          userId,
        ).where((r) => r.status == RequestStatus.pending).toList()
        ..sort((a, b) => b.requestDate.compareTo(a.requestDate));

  List<List<BorrowRequestModel>> pendingRequestGroups(String userId) {
    final groups = <String, List<BorrowRequestModel>>{};
    for (final request in pendingRequests(userId)) {
      final key = request.requestGroupId ?? request.id;
      groups.putIfAbsent(key, () => []).add(request);
    }
    return groups.values.toList()
      ..sort((a, b) => b.first.requestDate.compareTo(a.first.requestDate));
  }

  List<BorrowRequestModel> historyRequests(String userId) => _sortedByActivity(
    requestsForUser(userId)
        .where(
          (r) =>
              r.status == RequestStatus.rejected ||
              r.status == RequestStatus.returned ||
              r.status == RequestStatus.cancelled,
        )
        .toList(),
  );

  int unreadRequestCount(String userId, LoanRequestTab tab) {
    final seenVersions = _seenRequestVersions[tab]!;
    return _requestsForTab(userId, tab)
        .where((request) => !seenVersions.contains(_requestVersion(request)))
        .length;
  }

  int unreadLoanTabCount(String userId) => LoanRequestTab.values.fold(
    0,
    (total, tab) => total + unreadRequestCount(userId, tab),
  );

  bool isUnreadRequest(
    String userId,
    LoanRequestTab tab,
    BorrowRequestModel request,
  ) => !_seenRequestVersions[tab]!.contains(_requestVersion(request));

  Future<void> markRequestTabSeen(String userId, LoanRequestTab tab) async {
    await _seenRequestVersionsLoad;
    if (_userId != null && _userId != userId) return;

    final seenVersions = _seenRequestVersions[tab]!;
    final versions = _requestsForTab(userId, tab).map(_requestVersion).toSet();
    if (versions.every(seenVersions.contains)) return;
    seenVersions.addAll(versions);
    notifyListeners();

    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setStringList(
        _seenRequestVersionsKey(userId, tab),
        seenVersions.toList(),
      );
      if (!saved) {
        throw StateError('The seen loan updates could not be saved.');
      }
    } catch (error) {
      _errorMessage = 'Could not save which loan updates you have seen: $error';
      notifyListeners();
    }
  }

  Future<void> _loadSeenRequestVersions(String userId) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (_userId != userId) return;
      for (final tab in LoanRequestTab.values) {
        _seenRequestVersions[tab]!.addAll(
          preferences.getStringList(_seenRequestVersionsKey(userId, tab)) ??
              const <String>[],
        );
      }
      notifyListeners();
    } catch (error) {
      if (_userId != userId) return;
      _errorMessage = 'Could not load which loan updates you have seen: $error';
      notifyListeners();
    }
  }

  String _seenRequestVersionsKey(String userId, LoanRequestTab tab) =>
      'loan_request_seen_${Uri.encodeComponent(userId)}_${tab.name}';

  List<BorrowRequestModel> _requestsForTab(String userId, LoanRequestTab tab) =>
      switch (tab) {
        LoanRequestTab.pending => [
          ...pendingRequests(userId),
          ...returnVerificationRequests(userId),
        ],
        LoanRequestTab.approved => approvedRequests(userId),
        LoanRequestTab.borrowed => borrowedRequests(userId),
        LoanRequestTab.history => historyRequests(userId),
      };

  String _requestVersion(BorrowRequestModel request) =>
      '${request.id}:${request.status.name}:'
      '${request.activityDate.microsecondsSinceEpoch}:'
      '${request.returnVerificationStatus ?? ''}';

  List<BorrowRequestModel> _sortedByActivity(
    List<BorrowRequestModel> requests,
  ) => requests..sort((a, b) => b.activityDate.compareTo(a.activityDate));

  int rejectedReturnCount(String userId) => requestsForUser(userId)
      .where(
        (request) =>
            request.status == RequestStatus.borrowed &&
            request.returnVerificationStatus == 'rejected' &&
            !request.returnRejectionSeen,
      )
      .length;

  Future<void> markRejectedReturnsSeen(String userId) async {
    final unseenRequests = requestsForUser(userId)
        .where(
          (request) =>
              request.status == RequestStatus.borrowed &&
              request.returnVerificationStatus == 'rejected' &&
              !request.returnRejectionSeen,
        )
        .toList();
    if (unseenRequests.isEmpty) return;

    final firestore = _firestore;
    if (firestore == null) {
      for (final request in unseenRequests) {
        request.returnRejectionSeen = true;
      }
      notifyListeners();
      return;
    }

    try {
      final batch = firestore.batch();
      for (final request in unseenRequests) {
        batch.update(firestore.collection('loans').doc(request.id), {
          'returnRejectionSeen': true,
        });
      }
      await batch.commit();
      for (final request in unseenRequests) {
        request.returnRejectionSeen = true;
      }
      _errorMessage = null;
      notifyListeners();
    } catch (error) {
      _errorMessage = 'Could not mark return rejections as seen: $error';
      notifyListeners();
    }
  }

  /// Recent active, returned, or cancelled borrowing activity for the profile.
  List<BorrowRequestModel> recentBorrowings(String userId, {int limit = 3}) {
    final list =
        requestsForUser(userId)
            .where(
              (r) =>
                  r.status == RequestStatus.approved ||
                  r.status == RequestStatus.borrowed ||
                  r.status == RequestStatus.returnPending ||
                  r.status == RequestStatus.returned ||
                  r.status == RequestStatus.cancelled,
            )
            .toList()
          ..sort((a, b) {
            return b.activityDate.compareTo(a.activityDate);
          });
    return list.take(limit).toList();
  }

  // ----- Borrowing summary counts (used on the Profile screen) -----

  int totalBorrowedCount(String userId) =>
      requestsForUser(userId).where(_isBorrowingOrReturned).length;

  int currentBorrowedCount(String userId) =>
      requestsForUser(userId).where(_isCurrentlyBorrowed).length;

  int returnedCount(String userId) => requestsForUser(
    userId,
  ).where((r) => r.status == RequestStatus.returned).length;

  /// Active checked-out items past their due time or date.
  int overdueCount(String userId) {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    return requestsForUser(userId).where((r) {
      if (!_isCurrentlyBorrowed(r)) return false;
      if (r.durationType == BorrowDurationType.hours) {
        return r.requestedReturnDate.isBefore(now);
      }
      if (r.requestedReturnDate.hour != 0 ||
          r.requestedReturnDate.minute != 0 ||
          r.requestedReturnDate.second != 0 ||
          r.requestedReturnDate.millisecond != 0) {
        return r.requestedReturnDate.isBefore(now);
      }
      return DateUtils.dateOnly(r.requestedReturnDate).isBefore(today);
    }).length;
  }

  bool _isCurrentlyBorrowed(BorrowRequestModel request) =>
      request.status == RequestStatus.borrowed ||
      request.status == RequestStatus.returnPending;

  bool _isBorrowingOrReturned(BorrowRequestModel request) =>
      _isCurrentlyBorrowed(request) || request.status == RequestStatus.returned;

  /// Submits a new borrow request. Equipment stays "Available" until the
  /// request is Approved — per the system's lifecycle rules.
  Future<void> submitRequest({
    required String userId,
    required String equipmentId,
    required String equipmentName,
    required String borrowerName,
    required DateTime borrowDate,
    required DateTime returnDate,
    BorrowDurationType durationType = BorrowDurationType.days,
  }) async {
    final effectiveReturnDate = _returnDateAtDueTime(returnDate, durationType);
    _validateLoanPeriod(
      borrowDate: borrowDate,
      returnDate: effectiveReturnDate,
      durationType: durationType,
    );

    final submissionKey = '$userId::$equipmentId';
    if (hasPendingRequest(userId, equipmentId) ||
        !_submittingEquipmentIds.add(submissionKey)) {
      throw StateError('You already have a pending request for this item.');
    }

    final now = DateTime.now();
    try {
      if (_firestore == null) {
        _requests.add(
          BorrowRequestModel(
            id: 'r${_requests.length + 1}_${now.millisecondsSinceEpoch}',
            studentOrFacultyId: userId,
            borrowerName: borrowerName,
            equipmentId: equipmentId,
            equipmentName: equipmentName,
            requestedBorrowDate: borrowDate,
            requestedReturnDate: effectiveReturnDate,
            durationType: durationType,
            requestDate: now,
            status: RequestStatus.pending,
          ),
        );
        notifyListeners();
        return;
      }

      final document = _firestore.collection('loans').doc();
      await document.set({
        'id': document.id,
        'borrowerUid': userId,
        'equipmentId': equipmentId,
        'name': equipmentName,
        'requestedAt': now.millisecondsSinceEpoch,
        'borrower': borrowerName,
        'start': _dateOnly(borrowDate),
        'end': _dateOnly(effectiveReturnDate),
        'startAt': borrowDate.toIso8601String(),
        'endAt': effectiveReturnDate.toIso8601String(),
        'durationType': durationType.name,
        'status': 'pending',
        'returnedOn': null,
        'updatedAt': now.millisecondsSinceEpoch,
      });
      if (!_requests.any((request) => request.id == document.id)) {
        _requests.add(
          BorrowRequestModel(
            id: document.id,
            studentOrFacultyId: userId,
            borrowerName: borrowerName,
            equipmentId: equipmentId,
            equipmentName: equipmentName,
            requestedBorrowDate: borrowDate,
            requestedReturnDate: effectiveReturnDate,
            durationType: durationType,
            requestDate: now,
            status: RequestStatus.pending,
          ),
        );
      }
      notifyListeners();
    } finally {
      _submittingEquipmentIds.remove(submissionKey);
    }
  }

  /// Submits one shared request for several equipment items.
  Future<void> submitGroupRequest({
    required String userId,
    required List<EquipmentModel> equipment,
    required String borrowerName,
    required DateTime borrowDate,
    required DateTime returnDate,
    BorrowDurationType durationType = BorrowDurationType.days,
  }) async {
    final effectiveReturnDate = _returnDateAtDueTime(returnDate, durationType);
    _validateLoanPeriod(
      borrowDate: borrowDate,
      returnDate: effectiveReturnDate,
      durationType: durationType,
    );
    if (equipment.length < 2) {
      throw ArgumentError('A grouped request must contain at least two items.');
    }
    if (equipment.length > 500) {
      throw ArgumentError('A request can include up to 500 items.');
    }
    final equipmentIds = equipment.map((item) => item.id).toSet();
    if (equipmentIds.length != equipment.length) {
      throw ArgumentError('A request cannot contain the same item twice.');
    }

    final reservedKeys = <String>[];
    for (final item in equipment) {
      final key = '$userId::${item.id}';
      if (hasPendingRequest(userId, item.id) ||
          !_submittingEquipmentIds.add(key)) {
        _submittingEquipmentIds.removeAll(reservedKeys);
        throw StateError(
          'You already have a pending request for one of these items.',
        );
      }
      reservedKeys.add(key);
    }

    final now = DateTime.now();
    final groupId =
        _firestore?.collection('loans').doc().id ??
        'local_${now.microsecondsSinceEpoch}_${_localRequestGroupSequence++}';
    try {
      if (_firestore == null) {
        var localRequestNumber = _requests.length;
        _requests.addAll(
          equipment.map((item) {
            localRequestNumber++;
            return BorrowRequestModel(
              id: 'r${localRequestNumber}_${now.microsecondsSinceEpoch}',
              studentOrFacultyId: userId,
              borrowerName: borrowerName,
              equipmentId: item.id,
              equipmentName: item.name,
              requestGroupId: groupId,
              requestedBorrowDate: borrowDate,
              requestedReturnDate: effectiveReturnDate,
              durationType: durationType,
              requestDate: now,
              status: RequestStatus.pending,
            );
          }),
        );
        notifyListeners();
        return;
      }

      final firestore = _firestore;
      final batch = firestore.batch();
      final createdRequestIds = <String>[];
      for (final item in equipment) {
        final document = firestore.collection('loans').doc();
        createdRequestIds.add(document.id);
        batch.set(document, {
          'id': document.id,
          'borrowerUid': userId,
          'equipmentId': item.id,
          'name': item.name,
          'requestedAt': now.millisecondsSinceEpoch,
          'borrower': borrowerName,
          'start': _dateOnly(borrowDate),
          'end': _dateOnly(effectiveReturnDate),
          'startAt': borrowDate.toIso8601String(),
          'endAt': effectiveReturnDate.toIso8601String(),
          'durationType': durationType.name,
          'requestGroupId': groupId,
          'status': 'pending',
          'returnedOn': null,
          'updatedAt': now.millisecondsSinceEpoch,
        });
      }
      await batch.commit();
      for (var index = 0; index < equipment.length; index++) {
        final item = equipment[index];
        final requestId = createdRequestIds[index];
        if (_requests.any((request) => request.id == requestId)) continue;
        _requests.add(
          BorrowRequestModel(
            id: requestId,
            studentOrFacultyId: userId,
            borrowerName: borrowerName,
            equipmentId: item.id,
            equipmentName: item.name,
            requestGroupId: groupId,
            requestedBorrowDate: borrowDate,
            requestedReturnDate: effectiveReturnDate,
            durationType: durationType,
            requestDate: now,
            status: RequestStatus.pending,
          ),
        );
      }
      notifyListeners();
    } finally {
      _submittingEquipmentIds.removeAll(reservedKeys);
    }
  }

  Future<void> checkOut(String requestId) async {
    final request = _requests.firstWhere((r) => r.id == requestId);
    final now = DateTime.now();

    if (_firestore != null) {
      final firestore = _firestore;
      final borrowerUid = request.studentOrFacultyId;
      final chatRef = firestore.collection('chats').doc(borrowerUid);
      final accountRef = firestore.collection('accounts').doc(borrowerUid);
      final snapshots = await Future.wait([chatRef.get(), accountRef.get()]);
      final chatData = snapshots[0].data() ?? <String, dynamic>{};
      final accountData = snapshots[1].data() ?? <String, dynamic>{};
      final preferences = accountData['notificationPreferences'];
      final requestUpdatesEnabled = preferences is Map<String, dynamic>
          ? preferences['requestUpdatesEnabled'] != false
          : true;
      final text = buildCheckoutSystemMessage(
        itemName: request.equipmentName,
        borrowerName: request.borrowerName,
        checkedOutAt: now,
      );
      final checkedOutAt = now.millisecondsSinceEpoch;
      final messageRef = chatRef
          .collection('messages')
          .doc('checkout_$requestId');
      final notificationRef = firestore
          .collection('accounts')
          .doc(borrowerUid)
          .collection('notifications')
          .doc('${requestId}_checked_out');
      final batch = firestore.batch();

      batch.update(firestore.collection('loans').doc(requestId), {
        'checkedOutAt': checkedOutAt,
        'updatedAt': checkedOutAt,
      });
      batch.set(chatRef, {
        'userId': borrowerUid,
        'userName': chatData['userName'] is String
            ? chatData['userName']
            : request.borrowerName,
        'userEmail': chatData['userEmail'] is String
            ? chatData['userEmail']
            : '',
        'lastMessage': text,
        'lastMessageAt': FieldValue.serverTimestamp(),
        'lastSenderId': borrowerUid,
        'lastSenderRole': 'user',
      }, SetOptions(merge: true));
      batch.set(messageRef, {
        'senderId': 'system',
        'senderName': 'Lendy',
        'senderRole': 'system',
        'text': text,
        'loanId': requestId,
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (requestUpdatesEnabled) {
        batch.set(notificationRef, {
          'id': '${requestId}_checked_out',
          'loanId': requestId,
          'type': 'checkout',
          'title': 'Item checked out',
          'message': text,
          'isRead': false,
          'timestamp': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    } else {
      request.status = RequestStatus.borrowed;
      request.checkedOutDate = now;
      request.activityDate = now;
      _equipmentProvider.setStatus(
        request.equipmentId,
        EquipmentStatus.borrowed,
      );
      notifyListeners();
    }
  }

  Future<void> cancelRequest(String requestId) async {
    final request = _requests.firstWhere((r) => r.id == requestId);
    if (request.status != RequestStatus.pending) {
      throw StateError('This request is no longer pending.');
    }
    final group = request.requestGroupId == null
        ? [request]
        : _requests
              .where((r) => r.requestGroupId == request.requestGroupId)
              .where((r) => r.status == RequestStatus.pending)
              .toList();

    if (_firestore != null) {
      final batch = _firestore.batch();
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final member in group) {
        batch.update(_firestore.collection('loans').doc(member.id), {
          'status': 'cancelled',
          'updatedAt': now,
        });
      }
      await batch.commit();
    } else {
      for (final member in group) {
        member.status = RequestStatus.cancelled;
        member.activityDate = DateTime.now();
      }
      notifyListeners();
    }
  }

  Future<void> reportReturn(String requestId) async {
    final request = _requests.firstWhere((r) => r.id == requestId);
    final now = DateTime.now();
    if (_firestore != null) {
      await _firestore.collection('loans').doc(requestId).update({
        'status': 'return_pending',
        'returnRequestedAt': FieldValue.serverTimestamp(),
        'returnVerificationStatus': 'pending',
        'returnRejectionReason': null,
        'updatedAt': now.millisecondsSinceEpoch,
      });
    } else {
      request.status = RequestStatus.returnPending;
      request.returnVerificationStatus = 'pending';
      request.returnRejectionReason = null;
      request.activityDate = now;
      notifyListeners();
    }
  }

  BorrowRequestModel _requestFromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    final status = switch (data['status']) {
      'pending' => RequestStatus.pending,
      'approved' when _dateTimeFromFirestore(data['checkedOutAt']) != null =>
        RequestStatus.borrowed,
      'approved' => RequestStatus.approved,
      'return_pending' => RequestStatus.returnPending,
      'rejected' => RequestStatus.rejected,
      'returned' => RequestStatus.returned,
      'cancelled' => RequestStatus.cancelled,
      final value => throw FormatException('Unknown loan status: $value'),
    };
    final durationType = switch (data['durationType']) {
      'hours' => BorrowDurationType.hours,
      'days' || null => BorrowDurationType.days,
      final value => throw FormatException(
        'Unknown loan duration type: $value',
      ),
    };
    return BorrowRequestModel(
      id: document.id,
      studentOrFacultyId: data['borrowerUid'] as String,
      borrowerName: data['borrower'] as String? ?? '',
      equipmentId: data['equipmentId'] as String,
      equipmentName: data['name'] as String? ?? '',
      requestGroupId: data['requestGroupId'] as String?,
      requestedBorrowDate: _loanDateTime(data, 'startAt', 'start'),
      requestedReturnDate: _loanDateTime(data, 'endAt', 'end'),
      durationType: durationType,
      requestDate:
          _dateTimeFromFirestore(data['requestedAt']) ??
          _dateTimeFromFirestore(data['createdAt']) ??
          _dateTimeFromFirestore(data['updatedAt']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      activityDate: DateTime.fromMillisecondsSinceEpoch(
        data['updatedAt'] as int? ?? 0,
      ),
      checkedOutDate: _dateTimeFromFirestore(data['checkedOutAt']),
      returnedDate: data['returnedOn'] is String
          ? DateTime.tryParse(data['returnedOn'] as String)
          : null,
      returnVerificationStatus: data['returnVerificationStatus'] as String?,
      returnRejectionReason: data['returnRejectionReason'] as String?,
      returnRejectionSeen: data['returnRejectionSeen'] == true,
      returnRequestedAt: _dateTimeFromFirestore(data['returnRequestedAt']),
      returnVerifiedAt: _dateTimeFromFirestore(data['returnVerifiedAt']),
      status: status,
    );
  }

  DateTime? _dateTimeFromFirestore(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  DateTime _returnDateAtDueTime(
    DateTime returnDate,
    BorrowDurationType durationType,
  ) {
    if (durationType == BorrowDurationType.hours) return returnDate;
    return DateTime(
      returnDate.year,
      returnDate.month,
      returnDate.day,
      _dayBasedDueHour,
    );
  }

  DateTime _loanDateTime(
    Map<String, dynamic> data,
    String dateTimeField,
    String dateField,
  ) {
    final dateTime = data[dateTimeField];
    return DateTime.parse(
      dateTime is String ? dateTime : data[dateField] as String,
    );
  }

  void _validateLoanPeriod({
    required DateTime borrowDate,
    required DateTime returnDate,
    required BorrowDurationType durationType,
  }) {
    final borrowDay = DateTime.utc(
      borrowDate.year,
      borrowDate.month,
      borrowDate.day,
    );
    final returnDay = DateTime.utc(
      returnDate.year,
      returnDate.month,
      returnDate.day,
    );
    final dayCount = returnDay.difference(borrowDay).inDays;

    if (durationType == BorrowDurationType.hours) {
      if (dayCount != 0 ||
          !returnDate.isAfter(borrowDate) ||
          returnDate.difference(borrowDate) > const Duration(days: 1)) {
        throw ArgumentError(
          'Hourly requests must start and end on the same date, '
          'with the return time after the borrow time.',
        );
      }
      return;
    }

    if (dayCount < 0) {
      throw ArgumentError('Return date cannot be before the borrow date.');
    }
    if (dayCount > 14) {
      throw ArgumentError('The maximum borrowing period is 14 days.');
    }
  }

  @override
  void dispose() {
    _requestSubscription?.cancel();
    super.dispose();
  }
}
