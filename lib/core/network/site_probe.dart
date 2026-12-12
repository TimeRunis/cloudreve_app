import 'dart:async';

import 'package:dio/dio.dart';

import '../../models/site.dart';
import 'api_exception.dart';
import 'cloudreve_api.dart';
import 'tls_override.dart';

/// 站点连通性检查结果。
class SiteProbeResult {
  final bool success;
  final String? message;

  const SiteProbeResult.ok()
      : success = true,
        message = null;

  const SiteProbeResult.failure(this.message) : success = false;
}

/// 在保存站点前实际请求一次站点配置，确认域名、端口和证书可用。
///
/// 语法合法但域名不存在的地址不能只靠 URL 校验拦截，否则保存后
/// 所有请求都只能等超时，界面会一直停在加载状态。
Future<SiteProbeResult> probeSite(
  Site site, {
  Duration timeout = const Duration(seconds: 8),
}) async {
  final previousSkipVerify = TlsTrustManager.skipVerify;
  final dio = createDio();
  final api = CloudreveApi(dio: dio, site: site);
  try {
    await api.getSiteConfig().timeout(timeout);
    return const SiteProbeResult.ok();
  } on TimeoutException {
    return const SiteProbeResult.failure('连接站点超时，请检查域名、端口和网络');
  } on DioException catch (e) {
    if (e.response?.statusCode != null) {
      return const SiteProbeResult.failure('站点响应异常，请确认地址是 Cloudreve 站点');
    }
    return const SiteProbeResult.failure('无法连接站点，请检查域名、端口和网络');
  } on ApiException catch (e) {
    return SiteProbeResult.failure(
      e.message.isEmpty ? '站点返回数据无法识别' : e.message,
    );
  } catch (_) {
    return const SiteProbeResult.failure('站点返回数据无法识别');
  } finally {
    // 测试用 Dio 会临时修改全局证书开关，结束后恢复当前站点设置。
    TlsTrustManager.skipVerify = previousSkipVerify;
    dio.close(force: true);
  }
}
