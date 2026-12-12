import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/site_url.dart';
import '../models/site.dart';
import 'storage_provider.dart';

/// 站点列表（本地持久化）。
final sitesProvider = NotifierProvider<SitesNotifier, List<Site>>(
  SitesNotifier.new,
);

class SitesNotifier extends Notifier<List<Site>> {
  @override
  List<Site> build() => ref.read(storageProvider).getSites();

  Future<void> _persist() => ref.read(storageProvider).saveSites(state);

  Future<void> addSite(Site site) async {
    final others = state.where((e) => e.id != site.id).toList();
    state = [...others, site];
    await _persist();
  }

  Future<void> updateSite(Site site) => addSite(site);

  Future<void> removeSite(String id) async {
    state = state.where((e) => e.id != id).toList();
    await _persist();
    await ref.read(storageProvider).clearToken(id);
  }

  /// 清除所有地址无效的站点，并一并删除它们的本地登录状态。
  ///
  /// 用于兜底历史版本写入的脏数据，避免用户只能去系统设置里清空应用数据。
  Future<void> removeInvalidSites() async {
    final invalid = state.where((e) => !isValidSiteUrl(e.baseUrl)).toList();
    if (invalid.isEmpty) return;
    state = state.where((e) => isValidSiteUrl(e.baseUrl)).toList();
    await _persist();
    final storage = ref.read(storageProvider);
    for (final site in invalid) {
      await storage.clearToken(site.id);
    }
  }
}
