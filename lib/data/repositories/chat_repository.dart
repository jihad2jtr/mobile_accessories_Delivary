import 'dart:developer' as dev;

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/enums.dart';
import '../models/chat_models.dart';

/// مستودع الشات الاحترافي مع العملاء (محادثات + رسائل + فواتير مرفقة + توجيه).
class ChatRepository {
  ChatRepository(this._client);

  final SupabaseClient _client;

  static const String _convSelect =
      '*, customer:profiles!chat_conversations_customer_id_fkey(full_name, phone, last_seen_at), '
      'distributor:profiles!chat_conversations_assigned_distributor_id_fkey(full_name), '
      'shops(name)';

  Future<List<ChatConversation>> listConversations() async {
    try {
      final rows = await _client
          .from('chat_conversations')
          .select(_convSelect)
          .order('last_message_at', ascending: false);
      return rows
          .map((e) => ChatConversation.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (e) {
      dev.log('listConversations error: $e');
      return [];
    }
  }

  Future<ChatConversation?> getConversationById(String conversationId) async {
    try {
      final row = await _client
          .from('chat_conversations')
          .select(_convSelect)
          .eq('id', conversationId)
          .maybeSingle();
      if (row == null) return null;
      return ChatConversation.fromJson(Map<String, dynamic>.from(row));
    } catch (e) {
      dev.log('getConversationById error: $e');
      return null;
    }
  }

  /// جلب أو إنشاء المحادثة الخاصة بعميل محدد (أو بالعميل الحالي عند تمرير null).
  Future<ChatConversation> getOrCreateConversation([String? customerId]) async {
    final res = await _client.rpc(
      'get_or_create_customer_conversation',
      params: {'p_customer_id': ?customerId},
    );
    final convMap = Map<String, dynamic>.from(res as Map);
    final id = convMap['id'] as String;
    final full = await getConversationById(id);
    return full ?? ChatConversation.fromJson(convMap);
  }

  Future<List<ChatMessage>> listMessages(
    String conversationId, {
    int limit = 200,
  }) async {
    final rows = await _client
        .from('chat_messages')
        .select()
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: true)
        .limit(limit);
    return rows
        .map((e) => ChatMessage.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// إرسال رسالة (نص / صورة / فاتورة / طلب فاتورة) مع إشعار Push للمستلم.
  Future<ChatMessage> sendMessage({
    required String conversationId,
    ChatMessageType messageType = ChatMessageType.text,
    String? body,
    String? imageUrl,
    String? invoiceId,
    String? invoiceRequestId,
    String? replyToMessageId,
    String? recipientCustomerId,
    bool senderIsCustomer = false,
  }) async {
    final res = await _client.rpc('send_chat_message', params: {
      'p_conversation_id': conversationId,
      'p_message_type': messageType.db,
      'p_body': body,
      'p_image_url': imageUrl,
      'p_invoice_id': invoiceId,
      'p_invoice_request_id': invoiceRequestId,
      'p_reply_to_message_id': replyToMessageId,
    });
    final msg = ChatMessage.fromJson(Map<String, dynamic>.from(res as Map));

    // إرسال إشعار Push فوري
    try {
      final preview = switch (msg.messageType) {
        ChatMessageType.image => msg.body ?? 'صورة',
        ChatMessageType.invoice =>
          '${msg.invoiceSnapshot?.referenceLabel ?? 'فاتورة'}${msg.body != null ? ' — ${msg.body}' : ''}',
        ChatMessageType.invoiceRequest =>
          '${msg.invoiceSnapshot?.referenceLabel ?? 'طلب فاتورة'}${msg.body != null ? ' — ${msg.body}' : ''}',
        _ => msg.body ?? '',
      };

      await _client.functions.invoke(
        'send-push-notification',
        body: {
          'record': {
            'target_role': senderIsCustomer ? 'admin' : 'customer',
            if (!senderIsCustomer && recipientCustomerId != null)
              'recipient_id': recipientCustomerId,
            'type': 'chat',
            'title': 'رسالة جديدة من ${msg.senderName}',
            'body': preview,
            if (msg.imageUrl != null) 'image_url': msg.imageUrl,
            'data': {
              'conversation_id': conversationId,
              'message_id': msg.id,
              'chat_message_type': msg.messageType.db,
            },
          },
        },
      );
    } catch (_) {}

    return msg;
  }

  Future<void> markConversationRead(String conversationId) async {
    try {
      await _client.rpc('mark_conversation_read', params: {
        'p_conversation_id': conversationId,
      });
    } catch (_) {}
  }

  /// توجيه رسالة أو فاتورة إلى عميل واحد أو أكثر.
  Future<int> forwardMessage({
    required String messageId,
    required List<String> targetCustomerIds,
    String? extraNote,
  }) async {
    final res = await _client.rpc('forward_chat_message', params: {
      'p_message_id': messageId,
      'p_target_customer_ids': targetCustomerIds,
      'p_extra_note': extraNote,
    });
    return (res as num?)?.toInt() ?? targetCustomerIds.length;
  }

  /// توجيه المحادثة إلى مندوب محدد (للإدارة فقط).
  Future<void> assignDistributor({
    required String conversationId,
    String? distributorId,
  }) async {
    await _client.rpc('admin_assign_chat_distributor', params: {
      'p_conversation_id': conversationId,
      'p_distributor_id': distributorId,
    });

    if (distributorId != null && distributorId.isNotEmpty) {
      try {
        await _client.functions.invoke(
          'send-push-notification',
          body: {
            'record': {
              'target_role': 'distributor',
              'recipient_id': distributorId,
              'type': 'chat',
              'title': 'تم توجيه محادثة عميل إليك',
              'body': 'وجّهت الإدارة محادثة عميل لمتابعتها.',
              'data': {'conversation_id': conversationId},
            },
          },
        );
      } catch (_) {}
    }
  }

  /// مجموع الرسائل غير المقروءة للمستخدم الحالي عبر دالة SQL خفيفة.
  Future<int> totalUnreadCount({required bool isCustomer}) async {
    try {
      final res = await _client.rpc('get_my_unread_chat_count');
      if (res is num) return res.toInt();
    } catch (_) {}
    try {
      final list = await listConversations();
      return list.fold<int>(
        0,
        (sum, c) =>
            sum + (isCustomer ? c.customerUnreadCount : c.adminUnreadCount),
      );
    } catch (_) {
      return 0;
    }
  }
}
