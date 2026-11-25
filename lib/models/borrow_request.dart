import '../core/booking.dart';
import 'category.dart';
import 'item.dart';

enum RequestStatus {
  pending('Waiting for a reply'),
  accepted('Accepted'),
  active('With the borrower'),
  completed('Done'),
  declined('Declined'),
  cancelled('Cancelled');

  const RequestStatus(this.label);
  final String label;

  bool get isOpen => this == pending || this == accepted || this == active;

  static RequestStatus fromName(String? name) =>
      RequestStatus.values.firstWhere((s) => s.name == name, orElse: () => RequestStatus.pending);
}

class BorrowRequest {
  const BorrowRequest({
    required this.id,
    required this.itemId,
    required this.ownerId,
    required this.ownerName,
    required this.borrowerId,
    required this.borrowerName,
    required this.itemTitle,
    required this.itemCategory,
    required this.itemPhoto,
    required this.mode,
    required this.startDay,
    required this.endDay,
    required this.message,
    required this.status,
    this.createdAt,
    this.updatedAt,
    this.lastMessageAt,
    this.lastMessageBy,
    this.ownerSeenAt,
    this.borrowerSeenAt,
  });

  final String id;
  final String itemId;
  final String ownerId;
  final String ownerName;
  final String borrowerId;
  final String borrowerName;
  final String itemTitle;
  final ItemCategory itemCategory;
  final String itemPhoto;
  final ItemMode mode;
  final String startDay;
  final String endDay;
  final String message;
  final RequestStatus status;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? lastMessageAt;
  final String? lastMessageBy;
  final DateTime? ownerSeenAt;
  final DateTime? borrowerSeenAt;

  bool get isLend => mode == ItemMode.lend;
  bool isOwner(String uid) => uid == ownerId;
  String otherName(String uid) => isOwner(uid) ? borrowerName : ownerName;

  List<String> get days => isLend && startDay.isNotEmpty ? daysInRange(startDay, endDay) : const [];

  /// A message from the other person arrived after this person last opened the request.
  bool hasUnreadFor(String uid) {
    final last = lastMessageAt;
    if (last == null || lastMessageBy == uid) return false;
    final seen = isOwner(uid) ? ownerSeenAt : borrowerSeenAt;
    return seen == null || seen.isBefore(last);
  }

  /// Needs this person to act: an owner with a new request.
  bool needsActionFrom(String uid) => isOwner(uid) && status == RequestStatus.pending;

  factory BorrowRequest.fromMap(String id, Map<String, dynamic> m) => BorrowRequest(
        id: id,
        itemId: m['itemId'] as String? ?? '',
        ownerId: m['ownerId'] as String? ?? '',
        ownerName: m['ownerName'] as String? ?? '',
        borrowerId: m['borrowerId'] as String? ?? '',
        borrowerName: m['borrowerName'] as String? ?? '',
        itemTitle: m['itemTitle'] as String? ?? '',
        itemCategory: ItemCategory.fromName(m['itemCategory'] as String?),
        itemPhoto: m['itemPhoto'] as String? ?? '',
        mode: ItemMode.fromName(m['mode'] as String?),
        startDay: m['startDay'] as String? ?? '',
        endDay: m['endDay'] as String? ?? '',
        message: m['message'] as String? ?? '',
        status: RequestStatus.fromName(m['status'] as String?),
        createdAt: readTime(m['createdAt']),
        updatedAt: readTime(m['updatedAt']),
        lastMessageAt: readTime(m['lastMessageAt']),
        lastMessageBy: m['lastMessageBy'] as String?,
        ownerSeenAt: readTime(m['ownerSeenAt']),
        borrowerSeenAt: readTime(m['borrowerSeenAt']),
      );
}

class ChatMessage {
  const ChatMessage({required this.id, required this.senderId, required this.text, this.createdAt});
  final String id;
  final String senderId;
  final String text;
  final DateTime? createdAt;

  factory ChatMessage.fromMap(String id, Map<String, dynamic> m) => ChatMessage(
        id: id,
        senderId: m['senderId'] as String? ?? '',
        text: m['text'] as String? ?? '',
        createdAt: readTime(m['createdAt']),
      );
}
