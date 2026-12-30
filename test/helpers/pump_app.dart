import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

extension PumpApp on WidgetTester {
  /// Pumps [widget] inside the same shell as the app: ScreenUtilInit
  /// (393x873) and a CupertinoApp, with optional (usually mock) [blocs]
  /// provided above it.
  Future<void> pumpApp(
    Widget widget, {
    List<BlocProvider> blocs = const [],
  }) async {
    Widget app = CupertinoApp(debugShowCheckedModeBanner: false, home: widget);
    if (blocs.isNotEmpty) {
      app = MultiBlocProvider(providers: blocs, child: app);
    }
    await pumpWidget(
      ScreenUtilInit(
        designSize: const Size(393, 873),
        minTextAdapt: true,
        splitScreenMode: true,
        child: app,
      ),
    );
  }
}
