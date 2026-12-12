import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n/app_localizations.dart';
import '../core/network/site_url.dart';
import '../models/site.dart';
import '../providers/sites_provider.dart';

/// 新增 / 编辑站点。
class SiteEditPage extends ConsumerStatefulWidget {
  final Site? site;

  const SiteEditPage({super.key, this.site});

  @override
  ConsumerState<SiteEditPage> createState() => _SiteEditPageState();
}

class _SiteEditPageState extends ConsumerState<SiteEditPage> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _urlCtrl;
  bool _saving = false;
  bool _skipTls = false;

  bool get _isEdit => widget.site != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.site?.name ?? '');
    _urlCtrl = TextEditingController(text: widget.site?.baseUrl ?? '');
    _skipTls = widget.site?.skipTlsVerify ?? false;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      _toast(tr('请输入站点名称'));
      return;
    }
    final validation = validateSiteUrl(_urlCtrl.text);
    if (!validation.isValid) {
      _toast(_urlErrorText(validation.error!));
      return;
    }
    final url = validation.normalized!;

    setState(() => _saving = true);
    final site = Site(
      id: _isEdit
          ? widget.site!.id
          : DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      baseUrl: url,
      skipTlsVerify: _skipTls,
    );
    await ref.read(sitesProvider.notifier).addSite(site);
    if (mounted) {
      setState(() => _saving = false);
      Navigator.of(context).pop();
    }
  }

  String _urlErrorText(SiteUrlError error) {
    switch (error) {
      case SiteUrlError.empty:
        return tr('请输入站点地址');
      case SiteUrlError.scheme:
        return tr('站点地址必须以 http:// 或 https:// 开头');
      case SiteUrlError.host:
        return tr('站点地址格式不正确，请填写合法的域名或 IP');
      case SiteUrlError.params:
        return tr('站点地址不要带查询参数或锚点');
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? tr('编辑站点') : tr('添加站点'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: tr('站点名称'),
                hintText: tr('例如：我的网盘'),
                prefixIcon: Icon(Icons.label_outline),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _urlCtrl,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: tr('站点地址'),
                hintText: 'https://your-cloudreve-site.com',
                prefixIcon: Icon(Icons.link),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              value: _skipTls,
              onChanged: (v) => setState(() => _skipTls = v),
              title: Text(tr('跳过 HTTPS 证书校验')),
              subtitle: Text(tr('站点使用自签名证书或证书链不完整时开启')),
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(tr('保存')),
            ),
          ],
        ),
      ),
    );
  }
}
