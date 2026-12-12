import 'package:flutter/material.dart';

import '../../core/network/cloudreve_api.dart';
import '../../core/theme/app_colors.dart';
import '../../models/file_item.dart';
import '../common/instant_ink.dart';
import 'file_icon.dart';
import 'file_thumbnail.dart';

/// 文件卡片的 Hero tag，预览页使用同一个 tag 完成卡片飞入动画。
///
/// [scope] 用于区分目录切换动画期间同时存在的旧 / 新列表，避免同 path
/// 的卡片在两份列表里出现重复 Hero tag。
String fileHeroTag(FileItem file, {String scope = ''}) =>
    'file-preview:$scope:${file.path}';

/// 文件卡片（网格视图，纵向：名字行 + 缩略图）。
/// 纯组件：通过 [onSelect] / [onOpen] 把交互传出去。
class FileCard extends StatelessWidget {
  final FileItem file;
  final bool isSelected;

  /// 是否处于多选状态：此时双击不再打开文件（只保留单击切换选择）。
  final bool selectionMode;
  final bool showThumb;
  final VoidCallback onSelect;

  /// 打开时回传缩略图区域，供 Hero 从缩略图位置飞行。
  final ValueChanged<Rect> onOpen;
  final CloudreveApi? api;

  /// 缩略图的 Hero tag；为空时不参与 Hero。
  final String? heroTag;

  const FileCard({
    super.key,
    required this.file,
    required this.isSelected,
    required this.onSelect,
    required this.onOpen,
    this.selectionMode = false,
    this.showThumb = true,
    this.api,
    this.heroTag,
  });

  void _openFromCard(BuildContext context) {
    final render = context.findRenderObject();
    if (render is! RenderBox || !render.hasSize) {
      onOpen(Rect.zero);
      return;
    }
    final card = render.localToGlobal(Offset.zero) & render.size;
    // 卡片头部固定为 8 + 20 + 8，缩略图区域从头部下方开始。
    const headerHeight = 36.0;
    onOpen(
      Rect.fromLTRB(
        card.left,
        card.top + headerHeight,
        card.right,
        card.bottom,
      ),
    );
  }

  Widget _thumbnailContent(BuildContext context) {
    return showThumb
        ? FileThumbnail(file: file, size: 64, fill: true, api: api)
        : Icon(fileIcon(file), size: 40, color: fileIconColor(context, file));
  }

  Widget _thumbnailArea(BuildContext context) {
    return Container(
      color: context.appColors.surfaceMuted,
      alignment: Alignment.center,
      child: _thumbnailContent(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: context.appColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: context.appColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  child: Row(
                    children: [
                      if (isSelected)
                        const SelectionCheck(size: 20)
                      else
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: fileIconColor(context, file),
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: Icon(fileIcon(file),
                              size: 14, color: Colors.white),
                        ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          file.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 13,
                              color: context.appColors.textPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: heroTag == null
                      ? _thumbnailArea(context)
                      : Hero(
                          tag: heroTag!,
                          flightShuttleBuilder: (
                            flightContext,
                            animation,
                            direction,
                            fromContext,
                            toContext,
                          ) =>
                              _thumbnailArea(flightContext),
                          child: _thumbnailArea(context),
                        ),
                ),
              ],
            ),
            // 覆盖整卡（含缩略图区域）的墨水展开层，置于内容之上。
            // 用 InstantInk 而不是 InkWell：带双击时 InkWell 的墨水要等
            // 双击判定（约 300ms）才出现，第一次点选会明显滞后。
            Positioned.fill(
              child: Material(
                color: Colors.transparent,
                child: InstantInk(
                  onTap: onSelect,
                  onLongPress: onSelect,
                  onDoubleTap:
                      selectionMode ? null : () => _openFromCard(context),
                  // 文件卡片打开会触发 Hero，源卡片可能很快被替换；
                  // 不挂 InkFeature，避免 Material 带着活动 ticker 被销毁。
                  enableSplash: false,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
