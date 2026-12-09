import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/feedback_model.dart';
import '../models/property_model.dart';
import '../providers/feedback_provider.dart';
import '../theme/app_color.dart';
import '../widget/app_image.dart';
import '../widget/property_card.dart';
import '../widget/skeleton.dart';
import '../widget/state_views.dart';

/// Messages tenants sent about the owner's properties.
class OwnerFeedbackScreen extends StatefulWidget {
  const OwnerFeedbackScreen({super.key});

  @override
  State<OwnerFeedbackScreen> createState() => _OwnerFeedbackScreenState();
}

class _OwnerFeedbackScreenState extends State<OwnerFeedbackScreen> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    final provider = context.read<FeedbackProvider>();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 400) provider.inbox.loadMore();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => provider.loadInbox());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FeedbackProvider>();
    final list = provider.inbox;

    Widget body;
    if (list.initialLoading) {
      body = ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: 6,
        itemBuilder: (_, _) => const ListTileSkeleton(),
      );
    } else if (list.error != null && list.isEmpty) {
      body = ScrollableFill(child: ErrorView(message: list.error!, onRetry: provider.loadInbox));
    } else if (list.isEmpty) {
      body = const ScrollableFill(
        child: EmptyView(
          icon: Icons.forum_outlined,
          title: 'No messages yet',
          message: 'When someone asks about one of your properties, it will show up here.',
        ),
      );
    } else {
      body = ListView.separated(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        itemCount: list.items.length + (list.hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, i) => i >= list.items.length ? const LoadMoreIndicator() : _MessageCard(list.items[i]),
      );
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Inbox'),
        actions: [
          if (list.total > 0)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(child: StatusChip('${list.total}', color: AppColors.primary)),
            ),
        ],
      ),
      body: RefreshIndicator(onRefresh: provider.loadInbox, child: body),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard(this.feedback);

  final FeedbackModel feedback;

  @override
  Widget build(BuildContext context) {
    final f = feedback;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openProperty(
          context,
          PropertyModel(
            uuid: f.propertyUuid,
            name: f.propertyName,
            type: '',
            address: '',
            price: '0',
            category: '',
            thumbnail: f.propertyThumbnail,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  UserAvatar(initials: f.senderName.isEmpty ? '?' : f.senderName[0].toUpperCase(), size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(f.senderName, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(
                          f.createdAtFormatted,
                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(f.message, style: const TextStyle(height: 1.4)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(12)),
                child: Row(
                  children: [
                    AppImage(f.propertyThumbnail, width: 40, height: 40, radius: 8),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        f.propertyName.isEmpty ? 'View property' : f.propertyName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
