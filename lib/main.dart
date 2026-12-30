import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/app.dart';
import 'package:wisefox/core/common/widgets/aurora_page.dart';
import 'package:wisefox/core/config/licenses.dart';
import 'package:wisefox/dependency_injection.dart';
import 'package:wisefox/features/authorization/presentation/bloc/auth_bloc.dart';
import 'package:wisefox/features/authorization/presentation/bloc/session_bloc.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicenses();
  // The UI is laid out for portrait only. Info.plist and the Android
  // manifest lock it too, so the launch screen never starts in landscape.
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
  ]);
  // Android 15 draws every app behind the system bars; this asks older
  // versions (10 and up) to do the same.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(AuroraPage.overlayStyle);
  await ScreenUtil.ensureScreenSize();
  await init();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Only app-wide blocs live here. DashboardBloc and ProfileBloc belong to
    // the AuthenticatedShell, so they are recreated for every session.
    return ScreenUtilInit(
      designSize: const Size(393, 873),
      minTextAdapt: true,
      splitScreenMode: true,
      child: MultiBlocProvider(
        providers: [
          BlocProvider<SessionBloc>(
            create: (_) => di<SessionBloc>()..add(const SessionStarted()),
          ),
          BlocProvider<AuthBloc>(create: (_) => di<AuthBloc>()),
        ],
        child: WiseFoxApp(onboardingStore: di()),
      ),
    );
  }
}
