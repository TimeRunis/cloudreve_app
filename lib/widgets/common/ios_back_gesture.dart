import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// iOS 风格的左边缘右滑返回手势。
///
/// 适用于没有可 pop 的导航栈、但页面内部有「返回上一级」逻辑的场景，
/// 或者页面用 `PopScope(canPop: false)` 禁用了系统返回手势的场景。
/// 非 iOS 平台原样返回 [child]，不参与任何手势。
class IosBackGesture extends StatefulWidget {
  final Widget child;

  /// 手势完成时触发；通常接到页面的返回 / 关闭逻辑上。
  final VoidCallback onBack;

  /// 为 false 时不监听手势，也不额外占用任何布局。
  final bool enabled;

  const IosBackGesture({
    super.key,
    required this.child,
    required this.onBack,
    this.enabled = true,
  });

  @override
  State<IosBackGesture> createState() => _IosBackGestureState();
}

class _IosBackGestureState extends State<IosBackGesture> {
  /// 与 Flutter 自带 Cupertino 返回手势一致，从屏幕左边缘约 20pt 内开始。
  static const double _edgeWidth = 20;

  late final HorizontalDragGestureRecognizer _recognizer;

  /// 当前手势在“返回方向”上的累计位移。
  double _distance = 0;

  @override
  void initState() {
    super.initState();
    _recognizer = HorizontalDragGestureRecognizer(debugOwner: this)
      ..onStart = ((_) => _distance = 0)
      ..onUpdate = _handleUpdate
      ..onEnd = _handleEnd
      ..onCancel = _reset;
  }

  @override
  void dispose() {
    _recognizer.dispose();
    super.dispose();
  }

  bool get _isRtl => Directionality.of(context) == TextDirection.rtl;

  void _handleUpdate(DragUpdateDetails details) {
    final delta = details.primaryDelta ?? 0;
    _distance += _isRtl ? -delta : delta;
  }

  void _handleEnd(DragEndDetails details) {
    final width = context.size?.width ?? MediaQuery.sizeOf(context).width;
    final velocity = details.velocity.pixelsPerSecond.dx * (_isRtl ? -1 : 1);
    final draggedFarEnough = _distance > width * 0.15;
    final flungBack = velocity > 500 && _distance > 12;
    _reset();
    if (draggedFarEnough || flungBack) {
      widget.onBack();
    }
  }

  void _reset() {
    _distance = 0;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || defaultTargetPlatform != TargetPlatform.iOS) {
      return widget.child;
    }
    final safeInset = _isRtl
        ? MediaQuery.paddingOf(context).right
        : MediaQuery.paddingOf(context).left;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        PositionedDirectional(
          start: 0,
          top: 0,
          bottom: 0,
          width: math.max(safeInset, _edgeWidth),
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (event) {
              if (widget.enabled) _recognizer.addPointer(event);
            },
            child: const SizedBox.expand(),
          ),
        ),
      ],
    );
  }
}
