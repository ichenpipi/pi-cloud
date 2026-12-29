import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/logging/app_logger.dart';

/// Pi Cloud 应用入口函数
void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // 注册全局未捕获 Flutter 框架异常日志记录
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    AppLogger.error(
      modulePath: 'app',
      methodName: 'main',
      message: 'Unhandled Flutter framework error.',
      error: details.exception,
      stackTrace: details.stack,
    );
  };

  runApp(const ProviderScope(child: PiCloudApp()));
}
