import 'package:bloc_test/bloc_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/core/common/widgets/custom_text_field.dart';
import 'package:wisefox/features/dashboard/domain/usecases/fetch_contributions_use_case.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_event.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_state.dart';

class MockDashboardBloc extends MockBloc<DashboardEvent, DashboardState>
    implements DashboardBloc {}

class MockFetchContributionsUseCase extends Mock
    implements FetchContributionsUseCase {}

/// Uses a phone-sized surface (the 393x873 design size).
void usePhoneSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(393 * 3, 873 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// The text input inside the [CustomTextField] titled [title].
Finder fieldTitled(String title) => find.descendant(
  of: find.widgetWithText(CustomTextField, title),
  matching: find.byType(CupertinoTextField),
);

/// A page with one "Open" button that runs [onOpen]; for sheets that are
/// opened with a modal popup and close with a result.
class OpenerPage extends StatelessWidget {
  final Future<void> Function(BuildContext context) onOpen;

  const OpenerPage({super.key, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      child: Center(
        child: CupertinoButton(
          onPressed: () => onOpen(context),
          child: const Text('Open'),
        ),
      ),
    );
  }
}
