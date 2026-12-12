import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/file_item.dart';
import '../../providers/directory_provider.dart';
import 'cloud_folder_tree.dart';

/// 业务版云端目录树。
///
/// 包装纯 UI 的 [CloudFolderTree]，负责：
/// - 通过 [directoryProvider] 按需加载每一层目录；
/// - 维护展开状态；
/// - 过滤收藏的分享快捷方式（带 `sys:shared_redirect` 元数据）；
/// - 把异步加载状态转换成加载中 / 失败 / 空目录节点。
///
/// 侧边栏与文件夹选择页共用，避免各自重复实现请求和过滤逻辑。
class CloudFolderTreeBrowser extends ConsumerStatefulWidget {
  /// 树根路径，默认「我的文件」根目录 `/`；分享场景可传分享根目录 URI。
  final String rootPath;

  /// 根节点显示名称；[showRoot] 为 true 时必填。
  final String rootName;

  /// 是否显示根节点。侧边栏已有「我的文件」分组标题，因此传 false；
  /// 文件夹选择页需要展示根节点，传 true。
  final bool showRoot;

  /// 当前选中的文件夹 path；null 表示根节点（仅在 [showRoot] 为 true 时）。
  final String? selectedPath;

  /// 点击文件夹主体时回调；点击根节点时传入 null。
  final ValueChanged<FileItem?>? onSelect;

  /// 紧凑模式：行高和留白与悬浮侧边栏保持一致。
  final bool dense;

  /// 是否自带滚动。嵌入到已有滚动容器时传 false，组件会渲染为 Column。
  final bool scrollable;

  /// 树内容边距，默认给选中高亮留出足够的四周空间。
  final EdgeInsetsGeometry padding;

  const CloudFolderTreeBrowser({
    super.key,
    this.rootPath = '/',
    this.rootName = '',
    this.showRoot = false,
    this.selectedPath,
    this.onSelect,
    this.dense = false,
    this.scrollable = true,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 24),
  }) : assert(
          !showRoot || rootName != '',
          'showRoot 为 true 时必须提供 rootName',
        );

  @override
  ConsumerState<CloudFolderTreeBrowser> createState() =>
      _CloudFolderTreeBrowserState();
}

class _CloudFolderTreeBrowserState
    extends ConsumerState<CloudFolderTreeBrowser> {
  /// 已展开的目录 path。根节点默认展开。
  late final Set<String> _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = {widget.rootPath};
  }

  @override
  void didUpdateWidget(covariant CloudFolderTreeBrowser oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.rootPath != oldWidget.rootPath) {
      _expanded
        ..clear()
        ..add(widget.rootPath);
      return;
    }
    if (widget.showRoot && !oldWidget.showRoot) {
      _expanded.add(widget.rootPath);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CloudFolderTree(
      entries: _buildEntries(),
      onSelect: _select,
      onToggle: _toggle,
      onRetry: _retry,
      dense: widget.dense,
      scrollable: widget.scrollable,
      padding: widget.padding,
    );
  }

  /// 把当前展开状态展开成扁平的可见节点，交给纯 UI 组件渲染。
  List<CloudFolderTreeEntry> _buildEntries() {
    final entries = <CloudFolderTreeEntry>[];
    if (widget.showRoot) {
      final rootExpanded = _expanded.contains(widget.rootPath);
      entries.add(CloudFolderTreeEntry.folder(
        id: widget.rootPath,
        label: widget.rootName,
        depth: 0,
        isRoot: true,
        expanded: rootExpanded,
        selected: widget.selectedPath == null,
      ));
      if (rootExpanded) {
        _appendChildren(entries, widget.rootPath, 1);
      }
    } else {
      // 侧边栏不显示根节点，但不影响根目录子项的展示。
      _appendChildren(entries, widget.rootPath, 1);
    }
    return entries;
  }

  void _appendChildren(
    List<CloudFolderTreeEntry> entries,
    String path,
    int depth,
  ) {
    final listing = ref.watch(directoryProvider(DirectoryQuery(path)));
    if (listing.hasValue) {
      // 收藏的分享快捷方式带有 sys:shared_redirect 元数据，指向的是分享
      // 内容而不是本地目录，统一只在「与我共享」中展示。
      final folders = listing.requireValue.files
          .where((f) => f.isFolder && !f.isShareShortcut)
          .toList();
      if (folders.isEmpty) {
        entries.add(CloudFolderTreeEntry.empty(id: path, depth: depth));
        return;
      }
      for (final folder in folders) {
        final expanded = _expanded.contains(folder.path);
        entries.add(CloudFolderTreeEntry.folder(
          id: folder.path,
          label: folder.name,
          depth: depth,
          folder: folder,
          expanded: expanded,
          selected: widget.selectedPath == folder.path,
        ));
        if (expanded) {
          _appendChildren(entries, folder.relativePath, depth + 1);
        }
      }
      return;
    }
    if (listing.hasError) {
      entries.add(CloudFolderTreeEntry.error(id: path, depth: depth));
    } else {
      entries.add(CloudFolderTreeEntry.loading(id: path, depth: depth));
    }
  }

  void _select(CloudFolderTreeEntry entry) {
    if (entry.kind != CloudFolderTreeEntryKind.folder) return;
    widget.onSelect?.call(entry.folder);
  }

  void _toggle(CloudFolderTreeEntry entry) {
    if (entry.kind != CloudFolderTreeEntryKind.folder) return;
    setState(() {
      if (!_expanded.remove(entry.id)) {
        _expanded.add(entry.id);
      }
    });
  }

  void _retry(CloudFolderTreeEntry entry) {
    ref.invalidate(directoryProvider(DirectoryQuery(entry.id)));
  }
}
