import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/chat_models.dart';
import '../../data/models/user_models.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_product_image.dart';
import '../../widgets/app_widgets.dart';
import '../tracking/order_tracking_widgets.dart';

/// صفحة الشات الاحترافية للعميل (تفتح محادثته تلقائياً).
class CustomerChatEntryPage extends ConsumerStatefulWidget {
  const CustomerChatEntryPage({
    super.key,
    this.attachInvoiceId,
    this.attachRequestId,
  });

  final String? attachInvoiceId;
  final String? attachRequestId;

  @override
  ConsumerState<CustomerChatEntryPage> createState() =>
      _CustomerChatEntryPageState();
}

class _CustomerChatEntryPageState extends ConsumerState<CustomerChatEntryPage> {
  @override
  Widget build(BuildContext context) {
    final convAsync = ref.watch(customerMyConversationProvider);
    return convAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('محادثة الإدارة')),
        body: const LoadingView(message: 'جاري فتح المحادثة...'),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text('محادثة الإدارة')),
        body: ErrorView(
          message: describeError(e),
          onRetry: () => ref.invalidate(customerMyConversationProvider),
        ),
      ),
      data: (conv) => ChatRoomPage(
        conversationId: conv.id,
        attachInvoiceId: widget.attachInvoiceId,
        attachRequestId: widget.attachRequestId,
      ),
    );
  }
}

/// غرفة الشات الاحترافية الكاملة:
/// • رسائل فورية لحظية عبر Supabase Realtime مع علامات القراءة ✓✓
/// • إرسال نص + صور + تحديد وإرسال فاتورة أو طلب فاتورة تفاعلية
/// • الرد (Quote) على أي رسالة + التوجيه (Forward) لعملاء آخرين
/// • توجيه المحادثة لمندوب (للإدارة)
class ChatRoomPage extends ConsumerStatefulWidget {
  const ChatRoomPage({
    super.key,
    required this.conversationId,
    this.attachInvoiceId,
    this.attachRequestId,
  });

  final String conversationId;
  final String? attachInvoiceId;
  final String? attachRequestId;

  @override
  ConsumerState<ChatRoomPage> createState() => _ChatRoomPageState();
}

class _ChatRoomPageState extends ConsumerState<ChatRoomPage> {
  final _textCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  SupabaseClient? _client;
  RealtimeChannel? _channel;
  List<ChatMessage> _liveMessages = [];
  final List<ChatMessage> _pendingMessages = [];
  bool _initialLoaded = false;
  bool _initialScrolled = false;
  Object? _loadError;

  ChatMessage? _replyTo;
  String? _pendingInvoiceId;
  String? _pendingRequestId;
  String? _pendingAttachLabel;
  bool _sending = false;
  bool _uploadingImage = false;
  bool _showScrollDown = false;
  int _newWhileScrolled = 0;

  // البحث داخل المحادثة
  bool _searching = false;
  String _searchQuery = '';
  int _activeMatchCursor = 0;

  @override
  void initState() {
    super.initState();
    _pendingInvoiceId = widget.attachInvoiceId;
    _pendingRequestId = widget.attachRequestId;
    if (_pendingInvoiceId != null) {
      _pendingAttachLabel = 'فاتورة محددة للإرسال';
    } else if (_pendingRequestId != null) {
      _pendingAttachLabel = 'طلب فاتورة محدد للإرسال';
    }
    _scrollCtrl.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadMessages();
      _markRead();
      _subscribeRealtime();
    });
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final distFromBottom =
        _scrollCtrl.position.maxScrollExtent - _scrollCtrl.offset;
    final shouldShow = distFromBottom > 220;
    if (shouldShow != _showScrollDown) {
      setState(() {
        _showScrollDown = shouldShow;
        if (!shouldShow) _newWhileScrolled = 0;
      });
    }
  }

  Future<void> _loadMessages() async {
    try {
      final list = await ref
          .read(chatRepositoryProvider)
          .listMessages(widget.conversationId);
      if (!mounted) return;
      setState(() {
        _liveMessages = list;
        _initialLoaded = true;
        _loadError = null;
      });
      if (!_initialScrolled) {
        _initialScrolled = true;
        _scrollToBottom(jump: true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e;
        _initialLoaded = true;
      });
    }
  }

  @override
  void didUpdateWidget(covariant ChatRoomPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.conversationId != widget.conversationId) {
      if (_channel != null) {
        ref.read(supabaseClientProvider).removeChannel(_channel!);
        _channel = null;
      }
      _liveMessages = [];
      _pendingMessages.clear();
      _initialLoaded = false;
      _initialScrolled = false;
      _loadMessages();
      _markRead();
      _subscribeRealtime();
    }
  }

  void _markRead() {
    ref.read(chatRepositoryProvider).markConversationRead(widget.conversationId);
    ref.invalidate(unreadChatCountProvider);
    ref.invalidate(chatConversationsProvider);
  }

  void _subscribeRealtime() {
    try {
      final client = ref.read(supabaseClientProvider);
      _client = client;
      final filter = PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'conversation_id',
        value: widget.conversationId,
      );
      _channel = client
          .channel(
            'chat_room_${widget.conversationId}_${DateTime.now().millisecondsSinceEpoch}',
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'chat_messages',
            filter: filter,
            callback: (payload) {
              if (!mounted) return;
              final raw = payload.newRecord;
              if (raw.isEmpty) return;
              final incoming =
                  ChatMessage.fromJson(Map<String, dynamic>.from(raw));
              final myId = ref.read(currentProfileProvider)?.id;
              final isNearBottom = !_scrollCtrl.hasClients ||
                  (_scrollCtrl.position.maxScrollExtent - _scrollCtrl.offset) <
                      200;

              setState(() {
                final exists = _liveMessages.any((m) => m.id == incoming.id);
                if (!exists) {
                  _liveMessages = [..._liveMessages, incoming];
                }
                if (!isNearBottom && incoming.senderId != myId) {
                  _newWhileScrolled += 1;
                }
              });

              ref.invalidate(
                chatConversationDetailProvider(widget.conversationId),
              );
              if (incoming.senderId != myId) {
                _markRead();
              }
              if (isNearBottom || incoming.senderId == myId) {
                _scrollToBottom();
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'chat_messages',
            filter: filter,
            callback: (payload) {
              if (!mounted) return;
              final raw = payload.newRecord;
              if (raw.isEmpty) return;
              final updated =
                  ChatMessage.fromJson(Map<String, dynamic>.from(raw));
              final idx = _liveMessages.indexWhere((m) => m.id == updated.id);
              if (idx >= 0) {
                setState(() {
                  final copy = [..._liveMessages];
                  copy[idx] = updated;
                  _liveMessages = copy;
                });
              }
            },
          )
          .subscribe();
    } catch (_) {}
  }

  void _scrollToBottom({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      final target = _scrollCtrl.position.maxScrollExtent + 120;
      if (jump) {
        _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
      } else {
        _scrollCtrl.animateTo(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      }
      if (_newWhileScrolled > 0) {
        setState(() => _newWhileScrolled = 0);
      }
    });
  }

  @override
  void dispose() {
    if (_channel != null && _client != null) {
      try {
        _client!.removeChannel(_channel!);
      } catch (_) {}
    }
    _scrollCtrl.removeListener(_onScroll);
    _textCtrl.dispose();
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendTextOrAttachment(ChatConversation? conv) async {
    if (_uploadingImage) return;
    final text = _textCtrl.text.trim();
    final hasInvoice =
        _pendingInvoiceId != null && _pendingInvoiceId!.isNotEmpty;
    final hasRequest =
        _pendingRequestId != null && _pendingRequestId!.isNotEmpty;
    if (text.isEmpty && !hasInvoice && !hasRequest) return;

    final profile = ref.read(currentProfileProvider);
    final isCustomer = profile?.isCustomer ?? false;
    final replySnapshot = _replyTo;
    final invId = _pendingInvoiceId;
    final reqId = _pendingRequestId;

    // إضافة رسالة تفاؤلية فورية (Optimistic UI) لسرعة استجابة فورية مثل واتساب/تيليغرام
    final tempId = 'pending_${DateTime.now().microsecondsSinceEpoch}';
    final optimistic = ChatMessage(
      id: tempId,
      conversationId: widget.conversationId,
      senderId: profile?.id ?? '',
      senderRole: profile?.role ?? UserRole.customer,
      senderName: profile?.displayName ?? 'أنا',
      messageType: hasInvoice
          ? ChatMessageType.invoice
          : (hasRequest ? ChatMessageType.invoiceRequest : ChatMessageType.text),
      body: text.isEmpty ? null : text,
      invoiceId: hasInvoice ? invId : null,
      invoiceRequestId: hasRequest ? reqId : null,
      replyToMessageId: replySnapshot?.id,
      isRead: false,
      createdAt: DateTime.now(),
    );

    _textCtrl.clear();
    HapticFeedback.lightImpact();
    setState(() {
      _pendingMessages.add(optimistic);
      _replyTo = null;
      _pendingInvoiceId = null;
      _pendingRequestId = null;
      _pendingAttachLabel = null;
      _sending = true;
    });
    _scrollToBottom();

    try {
      final sent = await ref.read(chatRepositoryProvider).sendMessage(
            conversationId: widget.conversationId,
            messageType: optimistic.messageType,
            body: text.isEmpty ? null : text,
            invoiceId: hasInvoice ? invId : null,
            invoiceRequestId: hasRequest ? reqId : null,
            replyToMessageId: replySnapshot?.id,
            recipientCustomerId: conv?.customerId,
            senderIsCustomer: isCustomer,
          );
      if (!mounted) return;
      setState(() {
        _pendingMessages.removeWhere((m) => m.id == tempId);
        if (!_liveMessages.any((m) => m.id == sent.id)) {
          _liveMessages = [..._liveMessages, sent];
        }
        _sending = false;
      });
      ref.invalidate(chatConversationsProvider);
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        setState(() {
          _pendingMessages.removeWhere((m) => m.id == tempId);
          _sending = false;
          if (_textCtrl.text.isEmpty && text.isNotEmpty) {
            _textCtrl.text = text;
          }
        });
        AppFeedback.fromError(context, e);
      }
    }
  }

  Future<void> _pickImageSourceSheet(ChatConversation? conv) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      useSafeArea: true,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.photo_library_outlined,
                color: AppColors.primary,
              ),
              title: const Text('اختيار صورة من المعرض'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(
                Icons.camera_alt_outlined,
                color: AppColors.teal,
              ),
              title: const Text('التقاط صورة بالكاميرا'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source != null && mounted) {
      await _pickAndSendImage(source, conv);
    }
  }

  Future<void> _pickAndSendImage(
    ImageSource source,
    ChatConversation? conv,
  ) async {
    if (_sending || _uploadingImage) return;
    final picker = ImagePicker();
    final file = await picker.pickImage(source: source, imageQuality: 85);
    if (file == null || !mounted) return;

    final captionSnapshot = _textCtrl.text.trim();
    setState(() => _uploadingImage = true);
    try {
      final bytes = await file.readAsBytes();
      final url = await ref
          .read(productImageServiceProvider)
          .processAndUploadImage(bytes);
      if (!mounted) return;
      final profile = ref.read(currentProfileProvider);
      final sent = await ref.read(chatRepositoryProvider).sendMessage(
            conversationId: widget.conversationId,
            messageType: ChatMessageType.image,
            imageUrl: url,
            body: captionSnapshot.isEmpty ? null : captionSnapshot,
            replyToMessageId: _replyTo?.id,
            recipientCustomerId: conv?.customerId,
            senderIsCustomer: profile?.isCustomer ?? false,
          );
      _textCtrl.clear();
      if (mounted) {
        setState(() {
          _replyTo = null;
          _uploadingImage = false;
          if (!_liveMessages.any((m) => m.id == sent.id)) {
            _liveMessages = [..._liveMessages, sent];
          }
        });
      }
      ref.invalidate(chatConversationsProvider);
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        setState(() => _uploadingImage = false);
        AppFeedback.fromError(context, e);
      }
    }
  }

  Future<void> _openInvoicePicker(ChatConversation? conv) async {
    final shopId = conv?.shopId ??
        ref.read(customerLineContextProvider).valueOrNull?.shop?.id;
    if (shopId == null || shopId.isEmpty) {
      AppFeedback.info(context, 'هذا العميل غير مرتبط بمحل لعرض فواتيره');
      return;
    }

    final result = await showModalBottomSheet<
        ({String? invoiceId, String? requestId, String label})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _SelectInvoiceForChatSheet(shopId: shopId),
    );
    if (result == null || !mounted) return;
    setState(() {
      _pendingInvoiceId = result.invoiceId;
      _pendingRequestId = result.requestId;
      _pendingAttachLabel = result.label;
    });
  }

  Future<void> _forwardMessage(ChatMessage msg) async {
    final users = await ref.read(usersProvider.future);
    if (!mounted) return;
    final customers = users.where((u) => u.isCustomer && u.isActive).toList();
    if (customers.isEmpty) {
      AppFeedback.info(context, 'لا يوجد عملاء لتوجيه الرسالة إليهم');
      return;
    }

    final result =
        await showDialog<({List<String> customerIds, String? note})>(
      context: context,
      builder: (_) => _ForwardMessageDialog(customers: customers),
    );
    if (result == null || result.customerIds.isEmpty || !mounted) return;

    try {
      final count = await ref.read(chatRepositoryProvider).forwardMessage(
            messageId: msg.id,
            targetCustomerIds: result.customerIds,
            extraNote: result.note,
          );
      ref.invalidate(chatConversationsProvider);
      if (mounted) {
        AppFeedback.success(
          context,
          'تم توجيه الرسالة بنجاح إلى $count عميل',
        );
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _assignDistributor(ChatConversation conv) async {
    final dists = await ref.read(distributorsProvider.future);
    if (!mounted) return;

    String? selectedId = conv.assignedDistributorId;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('توجيه المحادثة لمندوب'),
          content: DropdownButtonFormField<String?>(
            initialValue: selectedId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'المندوب المسؤول'),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('بدون مندوب (الإدارة فقط)'),
              ),
              for (final d in dists.where((u) => u.isActive))
                DropdownMenuItem<String?>(
                  value: d.id,
                  child: Text(d.displayName),
                ),
            ],
            onChanged: (v) => setLocal(() => selectedId = v),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('حفظ التوجيه'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ref.read(chatRepositoryProvider).assignDistributor(
            conversationId: conv.id,
            distributorId: selectedId,
          );
      ref.invalidate(chatConversationDetailProvider(conv.id));
      ref.invalidate(chatMessagesProvider(conv.id));
      ref.invalidate(chatConversationsProvider);
      if (mounted) {
        AppFeedback.success(context, 'تم تحديث توجيه المحادثة بنجاح');
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  void _showMessageActions(
    ChatMessage msg, {
    required bool canForward,
  }) {
    if (msg.isSystem) return;
    HapticFeedback.mediumImpact();
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.reply_rounded, color: AppColors.primary),
              title: const Text('الرد على الرسالة'),
              onTap: () {
                Navigator.of(ctx).pop();
                setState(() => _replyTo = msg);
              },
            ),
            if (canForward)
              ListTile(
                leading: const Icon(
                  Icons.forward_to_inbox_rounded,
                  color: AppColors.info,
                ),
                title: const Text('توجيه إلى عميل آخر'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _forwardMessage(msg);
                },
              ),
            if (msg.body != null && msg.body!.trim().isNotEmpty)
              ListTile(
                leading: const Icon(Icons.copy_rounded),
                title: const Text('نسخ النص'),
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: msg.body!));
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (mounted) AppFeedback.success(context, 'تم نسخ النص');
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider);
    final myId = profile?.id ?? '';
    final isAdmin = profile?.isAdmin ?? false;
    final isCustomer = profile?.isCustomer ?? false;
    final canForward = isAdmin || (profile?.isDistributor ?? false);

    final convAsync =
        ref.watch(chatConversationDetailProvider(widget.conversationId));
    final conv = convAsync.valueOrNull;

    final allMessages = [..._liveMessages, ..._pendingMessages];
    final q = _searchQuery.trim().toLowerCase();
    final matchIndices = <int>[];
    if (_searching && q.isNotEmpty) {
      for (var i = 0; i < allMessages.length; i++) {
        final m = allMessages[i];
        final hitBody = (m.body ?? '').toLowerCase().contains(q);
        final hitInv =
            (m.invoiceSnapshot?.referenceLabel ?? '').toLowerCase().contains(q);
        if (hitBody || hitInv) matchIndices.add(i);
      }
    }
    final activeMatchIndex = matchIndices.isEmpty
        ? -1
        : matchIndices[_activeMatchCursor.clamp(0, matchIndices.length - 1)];

    final headerTitle = isCustomer
        ? 'إدارة الجملاني للاتصالات'
        : (conv?.displayTitle ?? 'محادثة عميل');
    final headerSubtitle = isCustomer
        ? (conv?.distributorName != null
            ? 'متابعة مع المندوب: ${conv!.distributorName}'
            : 'تواصل مباشر لمتابعة الفواتير والطلبات')
        : (conv?.isCustomerOnline == true
            ? 'متصل الآن'
            : (conv?.customerName ?? ''));

    void jumpToMatch(int cursor) {
      if (matchIndices.isEmpty || !_scrollCtrl.hasClients) return;
      final wrapped = (cursor % matchIndices.length + matchIndices.length) %
          matchIndices.length;
      setState(() => _activeMatchCursor = wrapped);
      final targetIdx = matchIndices[wrapped];
      final ratio = allMessages.length <= 1
          ? 0.0
          : (targetIdx / (allMessages.length - 1)).clamp(0.0, 1.0);
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent * ratio,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }

    return Scaffold(
      backgroundColor: AppColors.ofBg(context),
      appBar: AppBar(
        titleSpacing: 4,
        title: _searching
            ? TextField(
                controller: _searchCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'ابحث في الرسائل...',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  suffixText: q.isNotEmpty
                      ? (matchIndices.isEmpty
                          ? '0'
                          : '${_activeMatchCursor.clamp(0, matchIndices.length - 1) + 1}/${matchIndices.length}')
                      : null,
                ),
                onChanged: (v) => setState(() {
                  _searchQuery = v;
                  _activeMatchCursor = 0;
                }),
              )
            : Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: AppColors.ofPrimarySoft(context),
                        child: Icon(
                          isCustomer
                              ? Icons.support_agent_rounded
                              : Icons.storefront_rounded,
                          size: 18,
                          color: AppColors.ofPrimaryText(context),
                        ),
                      ),
                      if (!isCustomer && conv?.isCustomerOnline == true)
                        PositionedDirectional(
                          bottom: 0,
                          end: 0,
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: AppColors.success,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.ofSurface(context),
                                width: 1.8,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          headerTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (headerSubtitle.isNotEmpty)
                          Text(
                            headerSubtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: conv?.isCustomerOnline == true && !isCustomer
                                  ? AppColors.ofSuccess(context)
                                  : AppColors.ofTextSecondary(context),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
        actions: _searching
            ? [
                IconButton(
                  tooltip: 'النتيجة السابقة',
                  onPressed: matchIndices.isEmpty
                      ? null
                      : () => jumpToMatch(_activeMatchCursor - 1),
                  icon: const Icon(Icons.keyboard_arrow_up_rounded),
                ),
                IconButton(
                  tooltip: 'النتيجة التالية',
                  onPressed: matchIndices.isEmpty
                      ? null
                      : () => jumpToMatch(_activeMatchCursor + 1),
                  icon: const Icon(Icons.keyboard_arrow_down_rounded),
                ),
                IconButton(
                  tooltip: 'إغلاق البحث',
                  onPressed: () {
                    _searchCtrl.clear();
                    setState(() {
                      _searching = false;
                      _searchQuery = '';
                      _activeMatchCursor = 0;
                    });
                  },
                  icon: const Icon(Icons.close_rounded),
                ),
              ]
            : [
                IconButton(
                  tooltip: 'بحث داخل المحادثة',
                  onPressed: () => setState(() => _searching = true),
                  icon: const Icon(Icons.search_rounded),
                ),
                if (isAdmin && conv != null)
                  IconButton(
                    tooltip: 'توجيه المحادثة لمندوب',
                    onPressed: () => _assignDistributor(conv),
                    icon: const Icon(Icons.person_add_alt_1_outlined),
                  ),
                if (isAdmin && conv?.shopId != null)
                  IconButton(
                    tooltip: 'حسم المحل',
                    onPressed: () =>
                        context.push('/shop/${conv!.shopId}/discounts'),
                    icon: const Icon(Icons.percent_rounded),
                  ),
              ],
      ),
      body: Column(
        children: [
          if (conv?.distributorName != null &&
              conv!.distributorName!.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              color: AppColors.infoSoft,
              child: Row(
                children: [
                  const Icon(
                    Icons.local_shipping_outlined,
                    size: 15,
                    color: AppColors.info,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'المندوب الموجَّه للمحادثة: ${conv.distributorName}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ofInfo(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // قائمة الرسائل (عصرية مع فواصل التواريخ + سحب للرد + زر النزول للأسفل)
          Expanded(
            child: Stack(
              children: [
                if (!_initialLoaded)
                  const LoadingView(message: 'جاري تحميل الرسائل...')
                else if (_loadError != null && allMessages.isEmpty)
                  ErrorView(
                    message: describeError(_loadError!),
                    onRetry: _loadMessages,
                  )
                else if (allMessages.isEmpty)
                  const EmptyState(
                    icon: Icons.chat_bubble_outline_rounded,
                    message:
                        'ابدأ المحادثة الآن\nيمكنك إرسال نص أو صورة أو تحديد فاتورة لمتابعتها مباشرة',
                  )
                else
                  Builder(
                    builder: (_) {
                      final byId = <String, ChatMessage>{
                        for (final m in allMessages) m.id: m,
                      };
                      return ListView.builder(
                        controller: _scrollCtrl,
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                        itemCount: allMessages.length,
                        itemBuilder: (_, i) {
                          final msg = allMessages[i];
                          final prev = i > 0 ? allMessages[i - 1] : null;
                          final isMine = msg.senderId == myId;
                          final isPending = msg.id.startsWith('pending_');
                          final repliedMsg = msg.replyToMessageId != null
                              ? byId[msg.replyToMessageId!]
                              : null;

                          final showDateHeader = _shouldShowDateSeparator(
                            prev?.createdAt,
                            msg.createdAt,
                          );
                          final isGrouped = !showDateHeader &&
                              prev != null &&
                              !prev.isSystem &&
                              !msg.isSystem &&
                              prev.senderId == msg.senderId &&
                              msg.createdAt != null &&
                              prev.createdAt != null &&
                              msg.createdAt!
                                      .difference(prev.createdAt!)
                                      .inMinutes <
                                  4;

                          Widget item;
                          if (msg.isSystem) {
                            item = Center(
                              child: Container(
                                margin:
                                    const EdgeInsets.symmetric(vertical: 8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.ofSurfaceSubtle(context),
                                  borderRadius: AppRadius.borderFull,
                                ),
                                child: Text(
                                  msg.body ?? '',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ofTextSecondary(context),
                                  ),
                                ),
                              ),
                            );
                          } else {
                            final bubble = _ChatMessageBubble(
                              message: msg,
                              isMine: isMine,
                              isPending: isPending,
                              isGrouped: isGrouped,
                              isCustomerViewer: isCustomer,
                              canForward: canForward,
                              repliedMessage: repliedMsg,
                              highlightQuery: _searching ? _searchQuery : '',
                              isActiveSearchMatch: i == activeMatchIndex,
                              onLongPress: () => _showMessageActions(
                                msg,
                                canForward: canForward,
                              ),
                              onForward:
                                  canForward ? () => _forwardMessage(msg) : null,
                              onOpenInvoice: (snap) {
                                if (!isCustomer &&
                                    snap.invoiceId != null &&
                                    snap.invoiceId!.isNotEmpty) {
                                  context.push('/invoice/${snap.invoiceId}');
                                } else {
                                  final uri = Uri(
                                    path: '/track-order',
                                    queryParameters: {
                                      if (snap.requestId != null &&
                                          snap.requestId!.isNotEmpty)
                                        'requestId': snap.requestId!,
                                      if (snap.invoiceId != null &&
                                          snap.invoiceId!.isNotEmpty)
                                        'invoiceId': snap.invoiceId!,
                                    },
                                  ).toString();
                                  context.push(uri);
                                }
                              },
                              onTrackInvoice: (snap) {
                                final uri = Uri(
                                  path: '/track-order',
                                  queryParameters: {
                                    if (snap.requestId != null &&
                                        snap.requestId!.isNotEmpty)
                                      'requestId': snap.requestId!,
                                    if (snap.invoiceId != null &&
                                        snap.invoiceId!.isNotEmpty)
                                      'invoiceId': snap.invoiceId!,
                                  },
                                ).toString();
                                context.push(uri);
                              },
                            );

                            // سحب الرسالة للرد السريع مثل واتساب وتيليغرام
                            item = Dismissible(
                              key: ValueKey('swipe_${msg.id}'),
                              direction: DismissDirection.startToEnd,
                              dismissThresholds: const {
                                DismissDirection.startToEnd: 0.22,
                              },
                              background: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    start: 16,
                                  ),
                                  child: CircleAvatar(
                                    radius: 16,
                                    backgroundColor:
                                        AppColors.ofPrimarySoft(context),
                                    child: const Icon(
                                      Icons.reply_rounded,
                                      size: 18,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ),
                              confirmDismiss: (_) async {
                                HapticFeedback.selectionClick();
                                setState(() => _replyTo = msg);
                                return false;
                              },
                              child: bubble,
                            );
                          }

                          if (!showDateHeader) return item;
                          return Column(
                            children: [
                              _DateSeparatorPill(date: msg.createdAt),
                              item,
                            ],
                          );
                        },
                      );
                    },
                  ),
                if (_showScrollDown)
                  PositionedDirectional(
                    bottom: 12,
                    end: 14,
                    child: Material(
                      color: AppColors.ofSurface(context),
                      elevation: 3,
                      shape: const StadiumBorder(),
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () => _scrollToBottom(),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: AppRadius.borderFull,
                            border: Border.all(
                              color: AppColors.ofBorder(context),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_newWhileScrolled > 0) ...[
                                AppBadge(
                                  count: _newWhileScrolled,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 4),
                              ],
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 20,
                                color: AppColors.ofTextPrimary(context),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // شريط الرد على رسالة أو الفاتورة المحددة للإرسال
          if (_replyTo != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.ofSurfaceSubtle(context),
                border: Border(
                  top: BorderSide(color: AppColors.ofBorder(context)),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 3,
                    height: 30,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'الرد على ${_replyTo!.senderName}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        Text(
                          _replyTo!.body ??
                              _replyTo!.invoiceSnapshot?.referenceLabel ??
                              'رسالة مرفقة',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.ofTextSecondary(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => _replyTo = null),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
            ),

          if (_pendingInvoiceId != null || _pendingRequestId != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.ofPrimarySoft(context),
                border: Border(
                  top: BorderSide(color: AppColors.ofPrimaryBorder(context)),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.receipt_long_rounded,
                    size: 18,
                    color: AppColors.ofPrimaryText(context),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _pendingAttachLabel ?? 'فاتورة محددة للإرسال في الشات',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() {
                      _pendingInvoiceId = null;
                      _pendingRequestId = null;
                      _pendingAttachLabel = null;
                    }),
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ],
              ),
            ),

          // شريط كتابة وإرسال الرسائل والمرفقات
          Container(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
            decoration: BoxDecoration(
              color: AppColors.ofSurface(context),
              border: Border(
                top: BorderSide(color: AppColors.ofBorder(context)),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'تحديد وإرسال فاتورة',
                    onPressed: _sending ? null : () => _openInvoicePicker(conv),
                    icon: const Icon(
                      Icons.receipt_long_rounded,
                      color: AppColors.primary,
                    ),
                  ),
                  IconButton(
                    tooltip: 'إرسال صورة (المعرض أو الكاميرا)',
                    onPressed: _uploadingImage
                        ? null
                        : () => _pickImageSourceSheet(conv),
                    icon: _uploadingImage
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            Icons.add_a_photo_outlined,
                            color: AppColors.ofTextSecondary(context),
                          ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _textCtrl,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.newline,
                      decoration: InputDecoration(
                        hintText: 'اكتب رسالة',
                        isDense: true,
                        filled: true,
                        fillColor: AppColors.ofSurfaceSubtle(context),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Material(
                    color: AppColors.primary,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: (_sending || _uploadingImage)
                          ? null
                          : () => _sendTextOrAttachment(conv),
                      child: SizedBox(
                        width: 42,
                        height: 42,
                        child: _sending
                            ? const Padding(
                                padding: EdgeInsets.all(11),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.send_rounded,
                                color: Colors.white,
                                size: 20,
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
    );
  }
}

bool _shouldShowDateSeparator(DateTime? prev, DateTime? curr) {
  if (curr == null) return false;
  if (prev == null) return true;
  final a = prev.toLocal();
  final b = curr.toLocal();
  return a.year != b.year || a.month != b.month || a.day != b.day;
}

class _DateSeparatorPill extends StatelessWidget {
  const _DateSeparatorPill({required this.date});

  final DateTime? date;

  @override
  Widget build(BuildContext context) {
    if (date == null) return const SizedBox.shrink();
    final d = date!.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    final label = diff == 0
        ? 'اليوم'
        : (diff == 1 ? 'أمس' : Fmt.date(d));

    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.ofSurface(context),
          borderRadius: AppRadius.borderFull,
          border: Border.all(color: AppColors.ofBorder(context)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.ofTextSecondary(context),
          ),
        ),
      ),
    );
  }
}

class _ChatMessageBubble extends StatelessWidget {
  const _ChatMessageBubble({
    required this.message,
    required this.isMine,
    required this.isCustomerViewer,
    required this.canForward,
    required this.onLongPress,
    required this.onOpenInvoice,
    required this.onTrackInvoice,
    this.isPending = false,
    this.isGrouped = false,
    this.highlightQuery = '',
    this.isActiveSearchMatch = false,
    this.repliedMessage,
    this.onForward,
  });

  final ChatMessage message;
  final bool isMine;
  final bool isPending;
  final bool isGrouped;
  final bool isCustomerViewer;
  final bool canForward;
  final String highlightQuery;
  final bool isActiveSearchMatch;
  final ChatMessage? repliedMessage;
  final VoidCallback onLongPress;
  final VoidCallback? onForward;
  final ValueChanged<ChatInvoiceSnapshot> onOpenInvoice;
  final ValueChanged<ChatInvoiceSnapshot> onTrackInvoice;

  Widget _buildHighlightedBody(
    String text,
    TextStyle baseStyle,
  ) {
    final q = highlightQuery.trim();
    if (q.isEmpty) {
      return Text(text, style: baseStyle);
    }
    final lowerText = text.toLowerCase();
    final lowerQ = q.toLowerCase();
    final spans = <TextSpan>[];
    var start = 0;
    while (true) {
      final idx = lowerText.indexOf(lowerQ, start);
      if (idx < 0) {
        spans.add(TextSpan(text: text.substring(start)));
        break;
      }
      if (idx > start) {
        spans.add(TextSpan(text: text.substring(start, idx)));
      }
      spans.add(
        TextSpan(
          text: text.substring(idx, idx + q.length),
          style: baseStyle.copyWith(
            backgroundColor: isActiveSearchMatch
                ? AppColors.warning
                : AppColors.warning.withValues(alpha: 0.45),
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
      start = idx + q.length;
    }
    return RichText(text: TextSpan(style: baseStyle, children: spans));
  }

  @override
  Widget build(BuildContext context) {
    final bubbleBg = isMine
        ? AppColors.primary
        : AppColors.ofSurface(context);
    final textColor = isMine
        ? AppColors.white
        : AppColors.ofTextPrimary(context);
    final mutedColor = isMine
        ? AppColors.white.withValues(alpha: 0.80)
        : AppColors.ofMuted(context);

    return Align(
      alignment:
          isMine ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.82,
          ),
          margin: EdgeInsets.only(bottom: isGrouped ? 3 : 8),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          decoration: BoxDecoration(
            color: bubbleBg,
            gradient: isMine ? AppColors.primaryGradient : null,
            borderRadius: BorderRadiusDirectional.only(
              topStart: Radius.circular(isMine && isGrouped ? 8 : 16),
              topEnd: Radius.circular(!isMine && isGrouped ? 8 : 16),
              bottomStart: Radius.circular(isMine ? 4 : 16),
              bottomEnd: Radius.circular(isMine ? 16 : 4),
            ),
            border: isActiveSearchMatch
                ? Border.all(color: AppColors.warning, width: 2)
                : (isMine ? null : Border.all(color: AppColors.ofBorder(context))),
            boxShadow: AppShadows.subtle,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isMine && !isGrouped)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    message.senderName,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ),

              if (message.isForwarded)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.forward_rounded,
                        size: 13,
                        color: mutedColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'رسالة موجّهة',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontStyle: FontStyle.italic,
                          fontWeight: FontWeight.w600,
                          color: mutedColor,
                        ),
                      ),
                    ],
                  ),
                ),

              if (repliedMessage != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: isMine
                        ? Colors.black.withValues(alpha: 0.16)
                        : AppColors.ofSurfaceSubtle(context),
                    borderRadius: BorderRadius.circular(8),
                    border: BorderDirectional(
                      start: BorderSide(
                        color: isMine ? Colors.white : AppColors.primary,
                        width: 3,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        repliedMessage!.senderName,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: isMine ? Colors.white : AppColors.primary,
                        ),
                      ),
                      Text(
                        repliedMessage!.body ??
                            repliedMessage!.invoiceSnapshot?.referenceLabel ??
                            'مرفق',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: mutedColor,
                        ),
                      ),
                    ],
                  ),
                ),

              // بطاقة فاتورة تفاعلية داخل الشات
              if (message.invoiceSnapshot != null) ...[
                _InvoiceChatBubbleCard(
                  snapshot: message.invoiceSnapshot!,
                  isCustomerViewer: isCustomerViewer,
                  canForward: canForward,
                  onOpen: () => onOpenInvoice(message.invoiceSnapshot!),
                  onTrack: () => onTrackInvoice(message.invoiceSnapshot!),
                  onForward: onForward,
                ),
                if (message.body != null && message.body!.trim().isNotEmpty)
                  const SizedBox(height: 6),
              ],

              // صورة مرفقة
              if (message.imageUrl != null &&
                  message.imageUrl!.trim().isNotEmpty) ...[
                GestureDetector(
                  onTap: () => showProductFullScreenImage(
                    context,
                    imageUrl: message.imageUrl,
                    title: message.senderName,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 220),
                      child: AppProductThumbnail(
                        imageUrl: message.imageUrl,
                        size: 220,
                        borderRadius: 10,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
                if (message.body != null && message.body!.trim().isNotEmpty)
                  const SizedBox(height: 6),
              ],

              // نص الرسالة
              if (message.body != null && message.body!.trim().isNotEmpty)
                _buildHighlightedBody(
                  message.body!,
                  TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 13.5,
                    height: 1.45,
                    color: textColor,
                  ),
                ),

              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    Fmt.time(message.createdAt),
                    style: TextStyle(fontSize: 10, color: mutedColor),
                  ),
                  if (isMine) ...[
                    const SizedBox(width: 4),
                    Icon(
                      isPending
                          ? Icons.schedule_rounded
                          : (message.isRead
                              ? Icons.done_all_rounded
                              : Icons.done_rounded),
                      size: 14,
                      color: isPending
                          ? mutedColor
                          : (message.isRead
                              ? AppColors.skyLight
                              : mutedColor),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InvoiceChatBubbleCard extends StatelessWidget {
  const _InvoiceChatBubbleCard({
    required this.snapshot,
    required this.isCustomerViewer,
    required this.canForward,
    required this.onOpen,
    required this.onTrack,
    this.onForward,
  });

  final ChatInvoiceSnapshot snapshot;
  final bool isCustomerViewer;
  final bool canForward;
  final VoidCallback onOpen;
  final VoidCallback onTrack;
  final VoidCallback? onForward;

  @override
  Widget build(BuildContext context) {
    final (stageCol, stageIcon) = trackingStageStyle(snapshot.trackingStage);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.ofBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  color: AppColors.primaryDark,
                  size: 19,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      snapshot.referenceLabel,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                    if (snapshot.shopName != null &&
                        snapshot.shopName!.isNotEmpty)
                      Text(
                        snapshot.shopName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.ofTextSecondary(context),
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                Fmt.moneyWithCurrency(snapshot.total),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ofPrimaryText(context),
                  fontFeatures: AppTypography.tabularFigures,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 5,
            runSpacing: 4,
            children: [
              StatusChip(
                label: snapshot.trackingStage.label,
                color: stageCol,
                icon: stageIcon,
                compact: true,
              ),
              StatusChip(
                label: '${snapshot.itemsCount} أصناف',
                color: AppColors.muted,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    textStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: onTrack,
                  icon: const Icon(Icons.timeline_rounded, size: 14),
                  label: const Text('تتبع'),
                ),
              ),
              const SizedBox(width: 6),
              if (!isCustomerViewer && snapshot.invoiceId != null)
                Expanded(
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      textStyle: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: onOpen,
                    icon: const Icon(Icons.open_in_new_rounded, size: 14),
                    label: const Text('فتح'),
                  ),
                ),
              if (canForward && onForward != null) ...[
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'توجيه الفاتورة',
                  visualDensity: VisualDensity.compact,
                  onPressed: onForward,
                  icon: const Icon(
                    Icons.forward_rounded,
                    size: 18,
                    color: AppColors.info,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// نافذة تحديد فاتورة أو طلب فاتورة لإرسالها داخل الشات.
class _SelectInvoiceForChatSheet extends ConsumerStatefulWidget {
  const _SelectInvoiceForChatSheet({required this.shopId});

  final String shopId;

  @override
  ConsumerState<_SelectInvoiceForChatSheet> createState() =>
      _SelectInvoiceForChatSheetState();
}

class _SelectInvoiceForChatSheetState
    extends ConsumerState<_SelectInvoiceForChatSheet> {
  bool _showRequests = false;

  @override
  Widget build(BuildContext context) {
    final invoicesAsync = ref.watch(shopInvoicesProvider(widget.shopId));
    final requestsAsync = ref.watch(invoiceRequestsProvider);

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.72,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.ofBorder(context),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'تحديد فاتورة لإرسالها في الشات',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.ofTextPrimary(context),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: AppFilterChip(
                    label: 'الفواتير المعتمدة',
                    selected: !_showRequests,
                    onSelected: (_) => setState(() => _showRequests = false),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AppFilterChip(
                    label: 'طلبات الفواتير',
                    selected: _showRequests,
                    onSelected: (_) => setState(() => _showRequests = true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: !_showRequests
                  ? invoicesAsync.when(
                      loading: () => const LoadingView(),
                      error: (e, _) => ErrorView(message: describeError(e)),
                      data: (invoices) {
                        if (invoices.isEmpty) {
                          return const EmptyState(
                            message: 'لا توجد فواتير لهذا المحل',
                            icon: Icons.receipt_long_outlined,
                          );
                        }
                        return ListView.separated(
                          itemCount: invoices.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final inv = invoices[i];
                            return AppCard(
                              padding: const EdgeInsets.all(12),
                              onTap: () => Navigator.of(context).pop((
                                invoiceId: inv.id,
                                requestId: null,
                                label:
                                    'فاتورة ${inv.numberLabel} (${Fmt.moneyWithCurrency(inv.total)})',
                              )),
                              child: Row(
                                children: [
                                  const AppIconTile(
                                    icon: Icons.receipt_long_rounded,
                                    color: AppColors.primary,
                                    size: 38,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'فاتورة ${inv.numberLabel}',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.ofTextPrimary(
                                              context,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          '${Fmt.dateTime(inv.createdAt)} · ${inv.trackingStage.label}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: AppColors.ofMuted(context),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    Fmt.moneyWithCurrency(inv.total),
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.ofPrimaryText(context),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    )
                  : requestsAsync.when(
                      loading: () => const LoadingView(),
                      error: (e, _) => ErrorView(message: describeError(e)),
                      data: (allReqs) {
                        final reqs = allReqs
                            .where((r) => r.shopId == widget.shopId)
                            .toList();
                        if (reqs.isEmpty) {
                          return const EmptyState(
                            message: 'لا توجد طلبات فواتير لهذا المحل',
                            icon: Icons.inbox_outlined,
                          );
                        }
                        return ListView.separated(
                          itemCount: reqs.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final r = reqs[i];
                            final shortId = r.id
                                .replaceAll('-', '')
                                .substring(0, 6)
                                .toUpperCase();
                            return AppCard(
                              padding: const EdgeInsets.all(12),
                              onTap: () => Navigator.of(context).pop((
                                invoiceId: null,
                                requestId: r.id,
                                label:
                                    'طلب #$shortId (${Fmt.moneyWithCurrency(r.netEstimatedTotal)})',
                              )),
                              child: Row(
                                children: [
                                  const AppIconTile(
                                    icon: Icons.assignment_outlined,
                                    color: AppColors.info,
                                    size: 38,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'طلب #$shortId (${r.items.length} أصناف)',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.ofTextPrimary(
                                              context,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          '${Fmt.dateTime(r.createdAt)} · ${r.trackingStage.label}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: AppColors.ofMuted(context),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    Fmt.moneyWithCurrency(r.netEstimatedTotal),
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.ofPrimaryText(context),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ForwardMessageDialog extends StatefulWidget {
  const _ForwardMessageDialog({required this.customers});

  final List<Profile> customers;

  @override
  State<_ForwardMessageDialog> createState() => _ForwardMessageDialogState();
}

class _ForwardMessageDialogState extends State<_ForwardMessageDialog> {
  final Set<String> _selectedIds = {};
  final _noteCtrl = TextEditingController();
  String _search = '';

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.trim().toLowerCase();
    final filtered = q.isEmpty
        ? widget.customers
        : widget.customers
            .where((c) => c.displayName.toLowerCase().contains(q))
            .toList();

    return AlertDialog(
      title: const Text('توجيه الرسالة إلى عملاء'),
      content: SizedBox(
        width: 420,
        height: 380,
        child: Column(
          children: [
            AppSearchField(
              hintText: 'ابحث عن عميل...',
              isCompact: true,
              onChanged: (v) => setState(() => _search = v),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: filtered.length,
                itemBuilder: (_, i) {
                  final c = filtered[i];
                  final checked = _selectedIds.contains(c.id);
                  return CheckboxListTile(
                    dense: true,
                    value: checked,
                    title: Text(c.displayName),
                    subtitle: c.phone != null ? Text(c.phone!) : null,
                    onChanged: (v) {
                      setState(() {
                        if (v == true) {
                          _selectedIds.add(c.id);
                        } else {
                          _selectedIds.remove(c.id);
                        }
                      });
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'ملاحظة إضافية (اختياري)',
                isDense: true,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _selectedIds.isEmpty
              ? null
              : () => Navigator.of(context).pop((
                    customerIds: _selectedIds.toList(),
                    note: _noteCtrl.text.trim(),
                  )),
          child: Text('توجيه (${_selectedIds.length})'),
        ),
      ],
    );
  }
}
