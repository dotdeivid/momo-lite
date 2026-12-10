import 'package:material_ui/material_ui.dart';

import 'app/momo_app.dart';
import 'platform/platform_gateway.dart';
import 'preview/preview_controller.dart';
import 'storage/settings_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MomoApp(
      gateway: MethodChannelPlatformGateway(),
      store: await SettingsStore.load(),
      preview: WebViewPreviewController(),
    ),
  );
}
