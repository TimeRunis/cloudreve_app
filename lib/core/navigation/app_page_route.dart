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
