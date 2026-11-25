import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiriki/models/borrow_request.dart';
import 'package:shiriki/models/category.dart';

void main() {
  final t = DateTime.utc(2026, 12, 1, 9);
  Map<String, dynamic> base([Map<String, dynamic> extra = const {}]) => {
        'itemId': 'drill',
        'ownerId': 'amina',
        'ownerName': 'Amina',
        'borrowerId': 'brian',
        'borrowerName': 'Brian',
        'itemTitle': 'Cordless drill',
        'itemPhoto': '',
        'mode': 'lend',
        'startDay': '2026-12-05',
        'endDay': '2026-12-07',
        'message': 'For the weekend',
        'status': 'pending',
        'createdAt': Timestamp.fromDate(t),
        ...extra,
      };

  test('reads a request', () {
    final r = BorrowRequest.fromMap('r1', base());
    expect(r.mode, ItemMode.lend);
    expect(r.status, RequestStatus.pending);
    expect(r.days, ['2026-12-05', '2026-12-06', '2026-12-07']);
    expect(r.otherName('amina'), 'Brian');
    expect(r.otherName('brian'), 'Amina');
  });

  test('free items have no days', () {
    final r = BorrowRequest.fromMap('r1', base({'mode': 'give', 'startDay': '', 'endDay': ''}));
    expect(r.days, isEmpty);
  });

  test('a new request needs action from the owner only', () {
    final r = BorrowRequest.fromMap('r1', base());
    expect(r.needsActionFrom('amina'), isTrue);
    expect(r.needsActionFrom('brian'), isFalse);
  });

  test('unread messages are tracked per person', () {
    final later = Timestamp.fromDate(t.add(const Duration(hours: 1)));
    final r = BorrowRequest.fromMap('r1', base({'lastMessageAt': later, 'lastMessageBy': 'brian'}));
    expect(r.hasUnreadFor('amina'), isTrue);
    expect(r.hasUnreadFor('brian'), isFalse);

    final seen = BorrowRequest.fromMap('r1', base({
      'lastMessageAt': later,
      'lastMessageBy': 'brian',
      'ownerSeenAt': Timestamp.fromDate(t.add(const Duration(hours: 2))),
    }));
    expect(seen.hasUnreadFor('amina'), isFalse);
  });

  test('open and closed statuses', () {
    expect(RequestStatus.values.where((s) => s.isOpen), [RequestStatus.pending, RequestStatus.accepted, RequestStatus.active]);
  });
}
