import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/navigation/app_page_route.dart';
import '../../core/network/cloudreve_api.dart';
import '../../core/theme/app_colors.dart';
import '../../models/file_item.dart';
import '../../providers/api_provider.dart';
import '../common/cloud_folder_tree_browser.dart';

/// 文件夹选择结果。
///
/// 默认根目录用 `path = '/'`、`isRoot = true` 表示，此时 [folder] 为 null；
/// 自定义 `rootPath` 时 [path] 为传入的根路径。
class CloudFolderSelection {
  final String path;
  final String name;
  final bool isRoot;
  final FileItem? folder;

  const CloudFolderSelection({
    required this.path,
    required this.name,
    this.isRoot = false,
    this.folder,
  });
}

/// 打开通用云端文件夹选择页，返回用户选中的文件夹；取消时返回 null。
///
/// 默认从「我的文件」根目录开始，按需加载每一层子文件夹，适配移动端。
/// 分享等场景可以传入自己的 [api]、[rootPath] 和 [rootName]。
Future<CloudFolderSelection?> showCloudFolderPicker(
  BuildContext context, {
  String? title,
  String? confirmLabel,
  CloudreveApi? api,
  String rootPath = '/',
  String? rootName,
}) {
  return Navigator.of(context).push<CloudFolderSelection>(
    appPageRoute(
      builder: (_) => CloudFolderPickerPage(
        title: title,
        confirmLabel: confirmLabel,
        api: api,
        rootPath: rootPath,
        rootName: rootName,
      ),
    ),
  );
}

/// 通用云端文件夹选择页。
///
/// 结构：顶部标题栏 + 返回按钮，中间为按需加载的目录树，底部固定显示当前
/// 选中的文件夹和「确定」按钮。根目录「我的文件」默认选中并展开。
class CloudFolderPickerPage extends StatefulWidget {
  /// 页面标题，默认「选择文件夹」。
  final String? title;

  /// 确认按钮文案，默认「确定」。
  final String? confirmLabel;

  /// 自定义 API；为空时使用当前站点 API。
  final CloudreveApi? api;

  /// 树根路径，默认「我的文件」根目录 `/`；分享场景可传分享根目录 URI。
  final String rootPath;

  /// 树根显示名称，默认「我的文件」。
  final String? rootName;

  const CloudFolderPickerPage({
    super.key,
    this.title,
    this.confirmLabel,
    this.api,
    this.rootPath = '/',
    this.rootName,
  });

  @override
  State<CloudFolderPickerPage> createState() => _CloudFolderPickerPageState();
}

class _CloudFolderPickerPageState extends State<CloudFolderPickerPage> {
  /// 内容最大宽度，平板 / 桌面上避免目录树铺得过宽。
  static const double _maxContentWidth = 640;

  /// 当前选中的文件夹；null 表示根目录「我的文件」。
  FileItem? _selected;

  /// 防止确认 / 返回按钮被连点导致重复 pop。
  bool _popping = false;

  void _close() {
    if (_popping) return;
    _popping = true;
    Navigator.of(context).maybePop();
  }

  void _confirm() {
    if (_popping) return;
    _popping = true;
    final l10n = AppLocalizations.of(context);
    final selected = _selected;
    final rootName = widget.rootName ?? l10n.t('我的文件');
    Navigator.of(context).pop(
      CloudFolderSelection(
        path: selected?.path ?? widget.rootPath,
        name: selected == null
            ? rootName
            : (selected.name.trim().isEmpty ? selected.path : selected.name),
        isRoot: selected == null,
        folder: selected,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final title = widget.title ?? l10n.t('选择文件夹');

    return Scaffold(
      backgroundColor: colors.contentBg,
      appBar: AppBar(
        backgroundColor: colors.headerBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          key: const ValueKey('picker-back'),
          tooltip: l10n.t('返回'),
          icon: Icon(Icons.arrow_back, color: colors.textPrimary),
          onPressed: _close,
        ),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: colors.textPrimary),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxContentWidth),
                child: _buildTree(l10n),
              ),
            ),
          ),
          _buildFooter(l10n, colors),
        ],
      ),
    );
  }

  Widget _buildTree(AppLocalizations l10n) {
    final tree = CloudFolderTreeBrowser(
      rootPath: widget.rootPath,
      rootName: widget.rootName ?? l10n.t('我的文件'),
      showRoot: true,
      selectedPath: _selected?.path,
      onSelect: (folder) => setState(() => _selected = folder),
    );
    final api = widget.api;
    if (api == null) return tree;
    // 自定义 API 时只替换目录树作用域内的数据源，页面其余部分不受影响。
    return ProviderScope(
      overrides: [apiProvider.overrideWithValue(api)],
      child: tree,
    );
  }

  Widget _buildFooter(AppLocalizations l10n, AppColors colors) {
    final selected = _selected;
    final rootName = widget.rootName ?? l10n.t('我的文件');
    final name = selected == null
        ? rootName
        : (selected.name.trim().isEmpty ? selected.path : selected.name);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.contentBg,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      key: const ValueKey('picker-selected'),
                      constraints: const BoxConstraints(minHeight: 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border.all(color: colors.border),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            selected == null
                                ? Icons.home_outlined
                                : Icons.folder_outlined,
                            size: 18,
                            color: colors.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  key: const ValueKey('picker-confirm'),
                  onPressed: _confirm,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                  ),
                  child: Text(widget.confirmLabel ?? l10n.t('确定')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
