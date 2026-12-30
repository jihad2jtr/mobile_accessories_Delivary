import '../../core/constants/enums.dart';
import '../../core/utils/formatters.dart';

/// محادثة شات بين العميل والإدارة (مع إمكانية توجيهها لمندوب).
class ChatConversation {
  const ChatConversation({
    required this.id,
    required this.customerId,
    this.shopId,
    this.assignedDistributorId,
    this.lastMessageText,
    this.lastMessageType = ChatMessageType.text,
    this.lastMessageAt,
    this.adminUnreadCount = 0,
    this.customerUnreadCount = 0,
    this.customerName,
    this.customerPhone,
    this.customerLastSeenAt,
    this.shopName,
    this.distributorName,
    this.createdAt,
  });

  final String id;
  final String customerId;
  final String? shopId;
  final String? assignedDistributorId;
  final String? lastMessageText;
  final ChatMessageType lastMessageType;
  final DateTime? lastMessageAt;
  final int adminUnreadCount;
  final int customerUnreadCount;
  final String? customerName;
  final String? customerPhone;
  final DateTime? customerLastSeenAt;
  final String? shopName;
  final String? distributorName;
  final DateTime? createdAt;

  bool get isCustomerOnline =>
      customerLastSeenAt != null &&
      DateTime.now().difference(customerLastSeenAt!).inMinutes < 4;

  String get displayTitle {
    if (shopName != null && shopName!.trim().isNotEmpty) {
      return shopName!.trim();
    }
    if (customerName != null && customerName!.trim().isNotEmpty) {
      return customerName!.trim();
    }
    return 'عميل';
  }

  factory ChatConversation.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic>? map(Object? v) =>
        v is Map ? Map<String, dynamic>.from(v) : null;

    final cust = map(json['customer']) ?? map(json['profiles']);
    final dist = map(json['distributor']);
    final shop = map(json['shops']);

    return ChatConversation(
      id: json['id'] as String,
      customerId: json['customer_id'] as String,
      shopId: json['shop_id'] as String?,
      assignedDistributorId: json['assigned_distributor_id'] as String?,
      lastMessageText: json['last_message_text'] as String?,
      lastMessageType:
          ChatMessageType.fromDb(json['last_message_type'] as String?),
      lastMessageAt: Fmt.parse(json['last_message_at']),
      adminUnreadCount: Fmt.toInt(json['admin_unread_count']) ?? 0,
      customerUnreadCount: Fmt.toInt(json['customer_unread_count']) ?? 0,
      customerName: cust?['full_name'] as String?,
      customerPhone: cust?['phone'] as String?,
      customerLastSeenAt: Fmt.parse(cust?['last_seen_at']),
      shopName: shop?['name'] as String?,
      distributorName: dist?['full_name'] as String?,
      createdAt: Fmt.parse(json['created_at']),
    );
  }
}

/// لقطة فاتورة أو طلب مرفقة داخل رسالة شات.
class ChatInvoiceSnapshot {
  const ChatInvoiceSnapshot({
    required this.kind,
    this.invoiceId,
    this.requestId,
    this.invoiceNumber,
    this.shopName,
    this.total = 0,
    this.subtotal = 0,
    this.discount = 0,
    this.currency = AppCurrency.usd,
    this.status,
    this.paymentStatus,
    this.trackingStage = OrderTrackingStage.received,
    this.itemsCount = 0,
    this.createdAt,
  });

  final String kind; // 'invoice' | 'invoice_request'
  final String? invoiceId;
  final String? requestId;
  final int? invoiceNumber;
  final String? shopName;
  final double total;
  final double subtotal;
  final double discount;
  final AppCurrency currency;
  final String? status;
  final String? paymentStatus;
  final OrderTrackingStage trackingStage;
  final int itemsCount;
  final DateTime? createdAt;

  bool get isInvoice => kind == 'invoice';

  String get referenceLabel {
    if (invoiceNumber != null) return 'فاتورة #$invoiceNumber';
    if (requestId != null && requestId!.isNotEmpty) {
      final clean = requestId!.replaceAll('-', '');
      final part = clean.length >= 6 ? clean.substring(0, 6) : clean;
      return 'طلب #${part.toUpperCase()}';
    }
    return isInvoice ? 'فاتورة' : 'طلب فاتورة';
  }

  factory ChatInvoiceSnapshot.fromJson(Map<String, dynamic> json) =>
      ChatInvoiceSnapshot(
        kind: (json['kind'] as String?) ?? 'invoice',
        invoiceId: json['invoice_id'] as String?,
        requestId: json['request_id'] as String?,
        invoiceNumber: Fmt.toInt(json['invoice_number']),
        shopName: json['shop_name'] as String?,
        total: Fmt.toDouble(json['total']) ?? 0,
        subtotal: Fmt.toDouble(json['subtotal']) ?? 0,
        discount: Fmt.toDouble(json['discount']) ?? 0,
        currency: AppCurrency.fromDb(json['currency'] as String?),
        status: json['status'] as String?,
        paymentStatus: json['payment_status'] as String?,
        trackingStage:
            OrderTrackingStage.fromDb(json['tracking_stage'] as String?),
        itemsCount: Fmt.toInt(json['items_count']) ?? 0,
        createdAt: Fmt.parse(json['created_at']),
      );
}

/// رسالة داخل محادثة الشات.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.senderRole,
    required this.senderName,
    required this.messageType,
    this.body,
    this.imageUrl,
    this.invoiceId,
    this.invoiceRequestId,
    this.invoiceSnapshot,
    this.replyToMessageId,
    this.forwardedFromId,
    this.isRead = false,
    this.readAt,
    this.createdAt,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final UserRole senderRole;
  final String senderName;
  final ChatMessageType messageType;
  final String? body;
  final String? imageUrl;
  final String? invoiceId;
  final String? invoiceRequestId;
  final ChatInvoiceSnapshot? invoiceSnapshot;
  final String? replyToMessageId;
  final String? forwardedFromId;
  final bool isRead;
  final DateTime? readAt;
  final DateTime? createdAt;

  bool get isForwarded => forwardedFromId != null;
  bool get isSystem => messageType == ChatMessageType.system;
  bool get hasInvoiceCard =>
      invoiceSnapshot != null ||
      invoiceId != null ||
      invoiceRequestId != null;

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final snap = json['invoice_snapshot'];
    return ChatMessage(
      id: json['id'] as String,
      conversationId: json['conversation_id'] as String,
      senderId: json['sender_id'] as String,
      senderRole: UserRole.fromDb(json['sender_role'] as String?),
      senderName: (json['sender_name'] as String?) ?? '',
      messageType: ChatMessageType.fromDb(json['message_type'] as String?),
      body: json['body'] as String?,
      imageUrl: json['image_url'] as String?,
      invoiceId: json['invoice_id'] as String?,
      invoiceRequestId: json['invoice_request_id'] as String?,
      invoiceSnapshot: snap is Map
          ? ChatInvoiceSnapshot.fromJson(Map<String, dynamic>.from(snap))
          : null,
      replyToMessageId: json['reply_to_message_id'] as String?,
      forwardedFromId: json['forwarded_from_id'] as String?,
      isRead: (json['is_read'] as bool?) ?? false,
      readAt: Fmt.parse(json['read_at']),
      createdAt: Fmt.parse(json['created_at']),
    );
  }
}
