import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/catalog_models.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_product_image.dart';
import '../../widgets/app_widgets.dart';
import '../customer/design/customer_design_system.dart';
import '../shell/app_shell.dart';

/// صفحة الأخبار والمنشورات والعروض من الإدارة (الزر البديل في الشريط السفلي).
/// تعرض منشورات الإدارة المثبتة والعادية مع العروض الفعّالة، مع إبقاء زر التنبيهات العلوي للإشعارات.
class AdminPostsFeedPage extends ConsumerStatefulWidget {
  const AdminPostsFeedPage({super.key});

  @override
  ConsumerState<AdminPostsFeedPage> createState() => _AdminPostsFeedPageState();
}

class _AdminPostsFeedPageState extends ConsumerState<AdminPostsFeedPage> {
  AdminPostCategory? _selectedCategory;
  SupabaseClient? _client;
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _subscribeRealtime();
  }

  void _subscribeRealtime() {
    try {
      final client = ref.read(supabaseClientProvider);
      _client = client;
      _channel = client
          .channel('admin_posts_feed_${DateTime.now().millisecondsSinceEpoch}')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'admin_posts',
            callback: (_) {
              if (!mounted) return;
              ref.invalidate(activeAdminPostsProvider);
              ref.invalidate(adminPostsProvider);
            },
          )
          .subscribe();
    } catch (_) {}
  }

  @override
  void dispose() {
    if (_channel != null && _client != null) {
      try {
        _client!.removeChannel(_channel!);
      } catch (_) {}
    }
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(activeAdminPostsProvider);
    ref.invalidate(activeOfferProvider);
    ref.invalidate(offersProvider);
    await ref.read(activeAdminPostsProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider);
    final isAdmin = profile?.isAdmin ?? false;
    final isCustomer = profile?.isCustomer ?? false;
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;
    final postsAsync = ref.watch(activeAdminPostsProvider);
    final activeOffer = ref.watch(activeOfferProvider).valueOrNull;
    final ctxVal = isCustomer
        ? ref.watch(customerLineContextProvider).valueOrNull
        : null;

    final body = ColoredBox(
      color: isCustomer
          ? CustomerColors.canvas(context)
          : AppColors.ofBg(context),
      child: Column(
        children: [
          // شريط تصفيات التصنيفات
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            decoration: BoxDecoration(
              color: isCustomer
                  ? CustomerColors.card(context)
                  : AppColors.ofSurface(context),
              border: Border(
                bottom: BorderSide(color: AppColors.ofBorder(context)),
              ),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  AppFilterChip(
                    label: 'الكل',
                    icon: Icons.dynamic_feed_rounded,
                    selected: _selectedCategory == null,
                    onSelected: (_) => setState(() => _selectedCategory = null),
                  ),
                  const SizedBox(width: 6),
                  for (final cat in AdminPostCategory.values) ...[
                    AppFilterChip(
                      label: cat.label,
                      icon: _categoryIcon(cat),
                      selected: _selectedCategory == cat,
                      onSelected: (_) =>
                          setState(() => _selectedCategory = cat),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _refresh,
              child: postsAsync.when(
                loading: () => const LoadingView(
                  message: 'جاري تحميل المنشورات والعروض...',
                ),
                error: (e, _) => ErrorView(
                  message: describeError(e),
                  onRetry: _refresh,
                ),
                data: (posts) {
                  final filtered = _selectedCategory == null
                      ? posts
                      : posts
                          .where((p) => p.category == _selectedCategory)
                          .toList();

                  final showOfferBanner = activeOffer != null &&
                      (_selectedCategory == null ||
                          _selectedCategory == AdminPostCategory.offer);

                  if (filtered.isEmpty && !showOfferBanner) {
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(24),
                      children: [
                        EmptyState(
                          icon: Icons.newspaper_rounded,
                          message: _selectedCategory == null
                              ? 'لا توجد منشورات أو عروض حالياً\nتابع هذا القسم لأحدث أخبار وعروض الإدارة'
                              : 'لا توجد منشورات ضمن تصنيف «${_selectedCategory!.label}»',
                        ),
                      ],
                    );
                  }

                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 96),
                    children: [
                      if (showOfferBanner) ...[
                        _FeaturedOfferCard(offer: activeOffer),
                        const SizedBox(height: 12),
                      ],
                      for (var i = 0; i < filtered.length; i++) ...[
                        _AdminPostCard(post: filtered[i]),
                        if (i != filtered.length - 1)
                          const SizedBox(height: 12),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );

    if (isAdmin) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('الأخبار والمنشورات'),
          actions: [
            IconButton(
              tooltip: 'إدارة المنشورات',
              onPressed: () => context.push('/admin-posts'),
              icon: const Icon(Icons.edit_note_rounded),
            ),
          ],
        ),
        floatingActionButton: AppPrimaryFab(
          label: 'نشر منشور',
          icon: Icons.add_rounded,
          onPressed: () => context.push('/admin-posts'),
        ),
        body: body,
      );
    }

    return AppShell(
      titleWidget: isCustomer
          ? CustomerStoreTitle(
              pageTitle: 'الأخبار والعروض',
              shopName: ctxVal?.shop?.name ?? ctxVal?.profile?.displayName,
            )
          : null,
      title: 'الأخبار والعروض',
      actions: [
        if (isCustomer)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: CustomerNotificationButton(
              unread: unread,
              onTap: () => context.push('/notifications'),
            ),
          )
        else
          ExecutiveNotificationButton(
            unread: unread,
            onTap: () => context.push('/notifications'),
          ),
      ],
      body: body,
    );
  }
}

class _FeaturedOfferCard extends StatelessWidget {
  const _FeaturedOfferCard({required this.offer});

  final AppOffer offer;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: AppRadius.borderMd,
        border: Border.all(color: AppColors.primaryBorder, width: 1.2),
        boxShadow: AppShadows.subtle,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
            child: Row(
              children: [
                const Icon(
                  Icons.local_fire_department_rounded,
                  color: AppColors.white,
                  size: 18,
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'العرض المميز الحالي',
                    style: TextStyle(
                      color: AppColors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (offer.productName != null && offer.productName!.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.white.withValues(alpha: 0.2),
                      borderRadius: AppRadius.borderFull,
                    ),
                    child: Text(
                      offer.productName!,
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (offer.imageUrl.trim().isNotEmpty)
            GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                showProductFullScreenImage(
                  context,
                  imageUrl: offer.imageUrl,
                  title: offer.title,
                );
              },
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: AppProductThumbnail(
                  imageUrl: offer.imageUrl,
                  size: 240,
                  borderRadius: 0,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  offer.title,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
                if (offer.description != null &&
                    offer.description!.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    offer.description!,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.55,
                      color: AppColors.ofTextSecondary(context),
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
}

class _AdminPostCard extends StatelessWidget {
  const _AdminPostCard({required this.post});

  final AdminPost post;

  @override
  Widget build(BuildContext context) {
    final accent = _categoryColor(post.category);

    return AppCard(
      padding: EdgeInsets.zero,
      isSelected: post.isPinned,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.12),
                        borderRadius: AppRadius.borderSm,
                      ),
                      child: Icon(
                        _categoryIcon(post.category),
                        color: accent,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'إدارة الجملاني',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ofTextPrimary(context),
                            ),
                          ),
                          Text(
                            Fmt.since(post.createdAt),
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.ofMuted(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (post.isPinned) ...[
                      const StatusChip(
                        label: 'مثبّت',
                        color: AppColors.primary,
                        icon: Icons.push_pin_rounded,
                        compact: true,
                      ),
                      const SizedBox(width: 6),
                    ],
                    StatusChip(
                      label: post.category.label,
                      color: accent,
                      compact: true,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  post.title,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ofTextPrimary(context),
                    height: 1.4,
                  ),
                ),
                if (post.body != null && post.body!.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    post.body!,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.6,
                      color: AppColors.ofTextSecondary(context),
                    ),
                  ),
                ],
                if (post.productName != null &&
                    post.productName!.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.ofPrimarySoft(context),
                      borderRadius: AppRadius.borderSm,
                      border: Border.all(
                        color: AppColors.ofPrimaryBorder(context),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.inventory_2_outlined,
                          size: 15,
                          color: AppColors.ofPrimaryText(context),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'منتج مرتبط: ${post.productName!}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ofPrimaryText(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (post.hasImage)
            GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                showProductFullScreenImage(
                  context,
                  imageUrl: post.imageUrl,
                  title: post.title,
                );
              },
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: AppProductThumbnail(
                  imageUrl: post.imageUrl,
                  size: 240,
                  borderRadius: 0,
                  fit: BoxFit.cover,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Color _categoryColor(AdminPostCategory cat) => switch (cat) {
      AdminPostCategory.offer => AppColors.coral,
      AdminPostCategory.newArrival => AppColors.teal,
      AdminPostCategory.priceUpdate => AppColors.sky,
      AdminPostCategory.announcement => AppColors.primary,
    };

IconData _categoryIcon(AdminPostCategory cat) => switch (cat) {
      AdminPostCategory.offer => Icons.local_offer_outlined,
      AdminPostCategory.newArrival => Icons.new_releases_outlined,
      AdminPostCategory.priceUpdate => Icons.price_change_outlined,
      AdminPostCategory.announcement => Icons.campaign_outlined,
    };
