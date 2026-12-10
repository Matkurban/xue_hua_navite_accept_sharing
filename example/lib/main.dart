import 'package:material_ui/material_ui.dart';
import 'package:signal_wire/signal_wire.dart';

import 'router/app_router.dart';
import 'services/sharing_service.dart';

void _ensureServicesRegistered() {
  if (!Wire.isRegistered<SharingService>()) {
    Wire.put<SharingService>(SharingService());
  }
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  _ensureServicesRegistered();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
    _ensureServicesRegistered();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Accept Sharing Example',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        useMaterial3: true,
      ),
      routerConfig: appRouter,
    );
  }
}
