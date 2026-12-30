import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/aurora_buttons.dart';
import 'package:wisefox/core/common/widgets/aurora_content.dart';
import 'package:wisefox/core/common/widgets/aurora_page.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';

/// Explains what deleting the account removes and asks the user to type
/// [confirmationWord] before the destructive button is enabled.
///
/// The match is exact: case-sensitive and without trimming, so `delete`,
/// `Delete` and `DELETE ` (trailing space) all keep the button disabled.
///
/// The loading and error dialogs come from the shell's
/// ProfileFeedbackListener. On success the session ends and the gate lands
/// on Sign In; on failure the user stays here with the error shown.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  static const confirmationWord = 'DELETE';

  /// The warning under the icon. No manual line break: it wraps to fit.
  static const introText =
      'This permanently deletes your WiseFox account. It cannot be undone.';

  /// What the account deletion removes, in the order shown.
  static const deletedItems = [
    'Your profile: name, email and currency',
    'All of your incomes',
    'All of your spendings',
    'All of your savings goals',
    'Every saving contribution and withdrawal',
    'Your profile photo',
  ];

  static bool isConfirmed(String text) => text == confirmationWord;

  /// Design height kept visible under the confirmation field while typing:
  /// the case hint, the gap and the button, plus a margin.
  static const revealBelowField = 150.0;

  /// Shown under the field when the word is right but not in capitals.
  static const wrongCaseHint = 'Type DELETE in capital letters.';

  /// True for `delete`, `Delete` and the like: the right word, wrong case.
  /// Spaces are not forgiven, so they get no hint either.
  static bool isWrongCase(String text) =>
      text != confirmationWord && text.toUpperCase() == confirmationWord;

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onChanged() => setState(() {});

  bool get _confirmed => DeleteAccountScreen.isConfirmed(_controller.text);

  void _delete() {
    if (!_confirmed) return;
    final bloc = context.read<ProfileBloc>();
    if (bloc.state.isBusy) return;
    FocusScope.of(context).unfocus();
    bloc.add(const AccountDeletionRequested());
  }

  @override
  Widget build(BuildContext context) {
    final textStyle = TextStyle(
      color: AppColors.ink,
      fontSize: 15.sp,
      fontWeight: FontWeight.w500,
    );
    return AuroraPage(
      titleBar: const AuroraTitleBar(title: 'Delete account'),
      header: Column(
        children: [
          SizedBox(height: 14.h),
          Icon(
            CupertinoIcons.exclamationmark_triangle,
            size: 48.r,
            color: AppColors.dangerOnSky,
          ),
          SizedBox(height: 12.h),
          Text(
            DeleteAccountScreen.introText,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.haze, fontSize: 15.sp),
          ),
          SizedBox(height: 12.h),
        ],
      ),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            24.w,
            8.h,
            24.w,
            MediaQuery.paddingOf(context).bottom + 32.h,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader('What will be deleted'),
                SizedBox(height: 4.h),
                for (final item in DeleteAccountScreen.deletedItems)
                  Padding(
                    padding: EdgeInsets.only(bottom: 10.h),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // As tall as a line of text, so the icon sits on
                        // the first line at any text size.
                        SizedBox(
                          height:
                              MediaQuery.textScalerOf(context).scale(15.sp) *
                              1.3,
                          child: Icon(
                            CupertinoIcons.minus_circle,
                            size: 20.r,
                            color: AppColors.danger,
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Text(
                            item,
                            style: textStyle.copyWith(height: 1.3),
                          ),
                        ),
                      ],
                    ),
                  ),
                SizedBox(height: 14.h),
                Text.rich(
                  const TextSpan(
                    text: 'Type ',
                    children: [
                      TextSpan(
                        text: DeleteAccountScreen.confirmationWord,
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      TextSpan(text: ' to confirm.'),
                    ],
                  ),
                  style: textStyle.copyWith(fontWeight: FontWeight.w600),
                ),
                SizedBox(height: 10.h),
                // At least 44 px tall, also on short screens where 14.h
                // shrinks.
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: kMinInteractiveDimensionCupertino,
                  ),
                  child: CupertinoTextField(
                    key: const ValueKey('delete-confirm-field'),
                    controller: _controller,
                    placeholder: DeleteAccountScreen.confirmationWord,
                    placeholderStyle: TextStyle(
                      color: AppColors.muted,
                      fontSize: 16.sp,
                    ),
                    cursorColor: AppColors.indigo,
                    // When the keyboard opens, the field scrolls into view
                    // with this much room below it, so the hint and the
                    // button stay above the keyboard too.
                    scrollPadding: EdgeInsets.fromLTRB(
                      20,
                      AuroraPage.fieldClearance,
                      20,
                      DeleteAccountScreen.revealBelowField.h,
                    ),
                    // enableSuggestions stays on: turning it off makes
                    // Android use a visible-password keyboard, which
                    // ignores the capitalization below.
                    autocorrect: false,
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _delete(),
                    padding: EdgeInsets.symmetric(
                      horizontal: 16.w,
                      vertical: 14.h,
                    ),
                    style: textStyle.copyWith(fontSize: 16.sp),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(18.r),
                      border: Border.all(
                        color:
                            DeleteAccountScreen.isWrongCase(_controller.text)
                                ? AppColors.danger
                                : AppColors.line,
                      ),
                    ),
                  ),
                ),
                if (DeleteAccountScreen.isWrongCase(_controller.text))
                  Padding(
                    padding: EdgeInsets.only(top: 6.h, left: 12.w),
                    child: Text(
                      DeleteAccountScreen.wrongCaseHint,
                      key: const ValueKey('delete-confirm-case-hint'),
                      style: TextStyle(
                        color: AppColors.danger,
                        fontSize: 12.sp,
                      ),
                    ),
                  ),
                SizedBox(height: 24.h),
                AuroraButton(
                  key: const ValueKey('delete-account-confirm'),
                  label: 'Delete my account',
                  style: AuroraButtonStyle.danger,
                  onPressed: _confirmed ? _delete : null,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
