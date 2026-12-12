import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/api_exception.dart';
import '../core/network/site_url.dart';
import '../models/site_config.dart';
import 'api_provider.dart';
import 'settings_provider.dart';
import '../core/i18n/app_localizations.dart';

/// 当前站点的基础配置（标题 + 主题色）。
final siteConfigProvider = FutureProvider<SiteConfig>((ref) async {
  final site = ref.watch(currentSiteProvider);
  if (site == null) {
    throw ApiException(-1, tr('未配置站点'));
  }
  if (!isValidSiteUrl(site.baseUrl)) {
    throw ApiException(-1, tr('站点地址无效'));
  }
  final api = ref.watch(apiProvider);
  return api.getSiteConfig();
});

/// 当前站点登录页配置（验证码开关等）。
final loginConfigProvider = FutureProvider<LoginConfig>((ref) async {
  final site = ref.watch(currentSiteProvider);
  if (site == null) {
    throw ApiException(-1, tr('未配置站点'));
  }
  if (!isValidSiteUrl(site.baseUrl)) {
    throw ApiException(-1, tr('站点地址无效'));
  }
  final api = ref.watch(apiProvider);
  return api.getLoginConfig();
});
