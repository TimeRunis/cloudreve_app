/// 站点地址校验结果。
enum SiteUrlError {
  /// 没有填写地址。
  empty,

  /// 不是 http / https 地址。
  scheme,

  /// 域名或 IP 格式不合法。
  host,

  /// 地址带查询参数或锚点。
  params,
}

/// 站点地址校验结果。
class SiteUrlValidation {
  /// 校验通过后的规范化地址（协议 + 域名 + 可选端口 + 可选路径）。
  final String? normalized;

  /// 校验失败原因；通过时为 null。
  final SiteUrlError? error;

  const SiteUrlValidation.valid(String this.normalized) : error = null;

  const SiteUrlValidation.invalid(SiteUrlError this.error) : normalized = null;

  bool get isValid => error == null;
}

final RegExp _domainLabel =
    RegExp(r'^[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$');
final RegExp _digits = RegExp(r'^\d+$');

/// 校验站点根地址，并返回去掉末尾斜杠后的规范形式。
///
/// 只接受 `http(s)://域名[:端口][/路径]`，允许 `localhost`、IPv4 和 IPv6；
/// 不接受查询参数、锚点或账号密码。这样保存前就能拦住
/// `https://abc`、`https://例子` 之类的无效数据，避免请求一直卡住。
SiteUrlValidation validateSiteUrl(String input) {
  final text = input.trim();
  if (text.isEmpty) {
    return const SiteUrlValidation.invalid(SiteUrlError.empty);
  }

  final uri = Uri.tryParse(text);
  if (uri == null) {
    return const SiteUrlValidation.invalid(SiteUrlError.host);
  }

  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') {
    return const SiteUrlValidation.invalid(SiteUrlError.scheme);
  }
  if (uri.host.isEmpty || uri.userInfo.isNotEmpty) {
    return const SiteUrlValidation.invalid(SiteUrlError.host);
  }
  if (uri.hasPort && (uri.port < 1 || uri.port > 65535)) {
    return const SiteUrlValidation.invalid(SiteUrlError.host);
  }
  if (uri.hasQuery || uri.hasFragment) {
    return const SiteUrlValidation.invalid(SiteUrlError.params);
  }
  if (!_isValidHost(uri.host)) {
    return const SiteUrlValidation.invalid(SiteUrlError.host);
  }

  var normalized = uri.toString();
  while (normalized.endsWith('/')) {
    normalized = normalized.substring(0, normalized.length - 1);
  }
  return SiteUrlValidation.valid(normalized);
}

/// 只判断已保存的站点地址是否可用，供启动时拦截历史脏数据。
///
/// 与用户输入校验不同，这里不允许首尾空白：保存后的地址会直接参与
/// URL 拼接，带空白说明是历史脏数据。
bool isValidSiteUrl(String input) =>
    input == input.trim() && validateSiteUrl(input).isValid;

bool _isValidHost(String host) {
  final lower = host.toLowerCase();
  if (lower == 'localhost') return true;
  if (_isIpv4(lower)) return true;
  if (lower.contains(':')) return _isIpv6(lower);
  if (lower.length > 253) return false;

  final labels = lower.split('.');
  if (labels.length < 2) return false;
  for (final label in labels) {
    if (!_domainLabel.hasMatch(label)) return false;
  }
  // 顶级域名不能是纯数字；拒绝 999.1.1.1 这类误输入的“IP”。
  final tld = labels.last;
  return tld.length >= 2 && !_digits.hasMatch(tld);
}

bool _isIpv4(String host) {
  final parts = host.split('.');
  if (parts.length != 4) return false;
  for (final part in parts) {
    if (part.isEmpty || part.length > 3 || !_digits.hasMatch(part)) {
      return false;
    }
    if (int.parse(part) > 255) return false;
  }
  return true;
}

bool _isIpv6(String host) {
  if (!host.contains(':') || !RegExp(r'^[0-9a-fA-F:.]+$').hasMatch(host)) {
    return false;
  }
  // 一个地址中最多出现一次 `::` 压缩。
  return '::'.allMatches(host).length <= 1;
}
