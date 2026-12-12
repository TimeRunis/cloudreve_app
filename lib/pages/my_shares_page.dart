import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/format/date_time.dart';
import '../core/navigation/app_page_route.dart';
import '../core/theme/app_colors.dart';
import '../models/share.dart';
import '../providers/api_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/common/empty_view.dart';
import '../widgets/common/error_view.dart';
import '../widgets/share/share_card.dart';
import 'share_viewer_page.dart';
import '../core/i18n/app_localizations.dart';

/// “我的分享”页面：查看、复制、打开、删除当前用户的分享链接。
class MySharesPage extends ConsumerStatefulWidget {
  const MySharesPage({super.key});

  @override
  ConsumerState<MySharesPage> createState() => _MySharesPageState();
}

class _MySharesPageState extends ConsumerState<MySharesPage> {
  late Future<List<ShareLink>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future =
        ref.read(apiProvider).listMyShares(pageSize: 100).then(_newestFirst);
  }

  /// 最新创建的分享排最前（服务端不保证顺序）。
  List<ShareLink> _newestFirst(List<ShareLink> shares) {
    final sorted = [...shares];
    sorted.sort(
      (a, b) => compareNewestFirst(
        DateTime.tryParse(a.createdAt),
        DateTime.tryParse(b.createdAt),
      ),
    );
    return sorted;
  }

  void _reload() {
    setState(_load);
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _copy(ShareLink share) async {
    await Clipboard.setData(ClipboardData(text: share.url));
    if (mounted) _toast(tr('链接已复制'));
  }

  Future<void> _delete(ShareLink share) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('删除分享')),
        content: Text(tr('确定删除分享「{name}」吗？', args: {'name': share.name})),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(tr('取消')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(tr('删除')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(apiProvider).deleteShare(share.id);
      if (!mounted) return;
      _toast(tr('已删除'));
      _reload();
    } catch (e) {
      print('[MySharesPage] 删除分享失败: $e');
      if (mounted) _toast(tr('删除失败，请重试'));
    }
  }

  void _open(ShareLink share) {
    final site = ref.read(currentSiteProvider);
    if (site == null) {
      _toast(tr('当前没有可用站点'));
      return;
    }
    Navigator.of(context).push(
      appPageRoute(
        builder: (_) => ShareViewerPage(
          site: site,
          shareId: share.id,
          password: share.password,
        ),
      ),
    );
  }

  void _handleMenu(ShareLink share, ShareCardAction action) {
    switch (action) {
      case ShareCardAction.open:
        _open(share);
        break;
      case ShareCardAction.copyLink:
        _copy(share);
        break;
      case ShareCardAction.delete:
        _delete(share);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Scaffold(
      backgroundColor: colors.contentBg,
      appBar: AppBar(
        backgroundColor: colors.headerBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: tr('返回'),
          icon: Icon(Icons.close, size: 18, color: colors.textSecondary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          tr('我的分享'),
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: colors.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: tr('刷新'),
            icon: Icon(Icons.refresh, size: 20, color: colors.textSecondary),
            onPressed: _reload,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: FutureBuilder<List<ShareLink>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErrorView(
                message:
                    tr('加载失败：{error}', args: {'error': '${snapshot.error}'}));
          }
          final shares = snapshot.data ?? const <ShareLink>[];
          if (shares.isEmpty) {
            return EmptyView(
              icon: Icons.share_outlined,
              iconSize: 48,
              title: tr('还没有分享链接'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: shares.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final share = shares[index];
              return ShareCard(
                share: share,
                onTap: () => _open(share),
                onAction: (action) => _handleMenu(share, action),
              );
            },
          );
        },
      ),
    );
  }
}
