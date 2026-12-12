import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// 创建平台适配的页面路由。
///
/// iOS 使用 [CupertinoPageRoute]，从而支持系统边缘右滑返回；
/// 其他平台保持 [MaterialPageRoute] 的原有转场和返回行为。
///
/// 页面内部若使用 `PopScope(canPop: false)`，系统会禁用边缘返回手势，
/// 需要页面自己提供返回按钮或手势处理。
Route<T> appPageRoute<T>({
  required WidgetBuilder builder,
  RouteSettings? settings,
  bool fullscreenDialog = false,
}) {
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    return CupertinoPageRoute<T>(
      builder: builder,
      settings: settings,
      fullscreenDialog: fullscreenDialog,
    );
  }
  return MaterialPageRoute<T>(
    builder: builder,
    settings: settings,
    fullscreenDialog: fullscreenDialog,
  );
}

/// 以缩放 + 淡入的方式打开页面，用于图片 / 视频等「从卡片进入」的场景。
///
/// iOS 仍走 [appPageRoute] 保留系统边缘返回手势；其他平台使用缩放转场。
Route<T> appZoomPageRoute<T>({
  required WidgetBuilder builder,
  RouteSettings? settings,
}) {
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    return appPageRoute<T>(builder: builder, settings: settings);
  }
  return PageRouteBuilder<T>(
    settings: settings,
    transitionDuration: const Duration(milliseconds: 260),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.86, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// 图片预览路由：缩略图 Hero 飞到预览页底部，预览页从缩略图位置展开。
///
/// [tag] 必须与文件卡片缩略图上的 Hero tag 一致；[thumbnailRect] 是缩略图
/// 在屏幕上的区域。预览页的底部缩略图条会等入场动画结束后再显示。
Route<T> appImagePreviewRoute<T>({
  required WidgetBuilder builder,
  required String tag,
  required Rect thumbnailRect,
  RouteSettings? settings,
}) {
  return appMediaPreviewRoute<T>(
    builder: builder,
    tag: tag,
    thumbnailRect: thumbnailRect,
    targetRect: _bottomThumbnailRect,
    settings: settings,
  );
}

/// 视频预览路由：缩略图飞到屏幕中央的视频区域，预览页从缩略图位置展开。
Route<T> appVideoPreviewRoute<T>({
  required WidgetBuilder builder,
  required String tag,
  required Rect thumbnailRect,
  RouteSettings? settings,
}) {
  return appMediaPreviewRoute<T>(
    builder: builder,
    tag: tag,
    thumbnailRect: thumbnailRect,
    targetRect: _videoPreviewRect,
    settings: settings,
  );
}

/// 通用媒体预览路由。
Route<T> appMediaPreviewRoute<T>({
  required WidgetBuilder builder,
  required String tag,
  required Rect thumbnailRect,
  required Rect Function(BuildContext context) targetRect,
  RouteSettings? settings,
}) {
  Widget withHeroTarget(BuildContext context) {
    final page = builder(context);
    final target = targetRect(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        page,
        Positioned.fromRect(
          rect: target,
          child: IgnorePointer(
            child: Hero(tag: tag, child: const SizedBox.expand()),
          ),
        ),
      ],
    );
  }

  if (defaultTargetPlatform == TargetPlatform.iOS) {
    return CupertinoPageRoute<T>(
      builder: withHeroTarget,
      settings: settings,
    );
  }

  return PageRouteBuilder<T>(
    settings: settings,
    opaque: false,
    transitionDuration: const Duration(milliseconds: 360),
    reverseTransitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (context, animation, secondaryAnimation) => _MediaPreviewPage(
      animation: animation,
      thumbnailRect: thumbnailRect,
      targetRect: targetRect(context),
      tag: tag,
      child: builder(context),
    ),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        child,
  );
}

/// Android 下的媒体预览页：只缩放页面内容，Hero 目标固定在页面上。
///
/// Hero 目标必须和页面一起放在 [PageRouteBuilder.pageBuilder] 的子树里，
/// 放在 transitionsBuilder 里时 HeroController 找不到目标，表现就是
/// 缩略图没有飞到底部缩略图行。
class _MediaPreviewPage extends StatelessWidget {
  final Animation<double> animation;
  final Rect thumbnailRect;
  final Rect targetRect;
  final String tag;
  final Widget child;

  const _MediaPreviewPage({
    required this.animation,
    required this.thumbnailRect,
    required this.targetRect,
    required this.tag,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedBuilder(
          animation: animation,
          child: child,
          builder: (context, page) {
            final screen = MediaQuery.sizeOf(context);
            final t = Curves.easeOutCubic.transform(animation.value);
            final startScale = (thumbnailRect.width / screen.width)
                .clamp(0.05, 1.0)
                .toDouble();
            final scale = startScale + (1 - startScale) * t;
            final center = screen.center(Offset.zero);
            final offset = Offset(
              (thumbnailRect.center.dx - center.dx) * (1 - t),
              (thumbnailRect.center.dy - center.dy) * (1 - t),
            );
            return Transform.translate(
              offset: offset,
              child: Transform.scale(
                scale: scale,
                alignment: Alignment.center,
                child: Opacity(opacity: animation.value, child: page),
              ),
            );
          },
        ),
        Positioned.fromRect(
          rect: targetRect,
          child: IgnorePointer(
            child: Hero(tag: tag, child: const SizedBox.expand()),
          ),
        ),
      ],
    );
  }
}

/// 预览页底部选中缩略图的固定落点（与 [ImageViewer] 的布局一致）。
Rect _bottomThumbnailRect(BuildContext context) {
  final screen = MediaQuery.sizeOf(context);
  final safe = MediaQuery.paddingOf(context);
  const double thumbSize = 52;
  const double stripHeight = 72;
  const double verticalPadding = 10;
  return Rect.fromLTWH(
    (screen.width - thumbSize) / 2,
    screen.height - safe.bottom - stripHeight + verticalPadding,
    thumbSize,
    thumbSize,
  );
}

/// 视频预览的缩略图落点：屏幕中央 16:9 区域。
Rect _videoPreviewRect(BuildContext context) {
  final screen = MediaQuery.sizeOf(context);
  final width = screen.width * 0.8;
  final height = width * 9 / 16;
  return Rect.fromCenter(
    center: screen.center(Offset.zero),
    width: width,
    height: height,
  );
}
