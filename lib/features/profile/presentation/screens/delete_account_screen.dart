import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:wisefox/core/common/widgets/back_chevron_button.dart';
import 'package:wisefox/core/common/widgets/background_gradient.dart';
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
      color: AppColors.black,
      fontSize: 14.sp,
      fontWeight: FontWeight.w500,
    );
    return CupertinoPageScaffold(
      child: BackgroundGradient(
        child: Column(
          children: [
            SizedBox(height: MediaQuery.of(context).padding.top + 8.h),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 10.w),
              child: Row(
                children: [
                  BackChevronButton(
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Text(
                      'Delete Account',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 22.sp,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(width: kMinInteractiveDimensionCupertino),
                ],
              ),
            ),
            SizedBox(height: 20.h),
            Icon(
              CupertinoIcons.exclamationmark_triangle,
              size: 64.r,
              color: AppColors.white,
            ),
            SizedBox(height: 12.h),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 30.w),
              child: Text(
                DeleteAccountScreen.introText,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.lightGreyish,
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            SizedBox(height: 25.h),
            Expanded(
              child: Container(
                width: double.infinity,
                // Keeps scrolled content inside the rounded top corners.
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: AppColors.eggWhite,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(30.0.r),
                    topRight: Radius.circular(30.0.r),
                  ),
                ),
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    30.r,
                    30.r,
                    30.r,
                    MediaQuery.of(context).viewInsets.bottom +
                        MediaQuery.of(context).padding.bottom +
                        30.r,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'The following will be deleted:',
                        style: textStyle.copyWith(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 10.h),
                      for (final item in DeleteAccountScreen.deletedItems)
                        Padding(
                          padding: EdgeInsets.only(bottom: 8.h),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: EdgeInsets.only(top: 2.h),
                                child: Icon(
                                  CupertinoIcons.minus_circle,
                                  size: 16.sp,
                                  color: CupertinoColors.destructiveRed,
                                ),
                              ),
                              SizedBox(width: 8.w),
                              Expanded(child: Text(item, style: textStyle)),
                            ],
                          ),
                        ),
                      SizedBox(height: 20.h),
                      Text.rich(
                        const TextSpan(
                          text: 'Type ',
                          children: [
                            TextSpan(
                              text: DeleteAccountScreen.confirmationWord,
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            TextSpan(text: ' to confirm.'),
                          ],
                        ),
                        style: textStyle,
                      ),
                      SizedBox(height: 10.h),
                      // At least 44 px tall, also on short screens where 12.h shrinks.
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: kMinInteractiveDimensionCupertino,
                        ),
                        child: CupertinoTextField(
                          key: const ValueKey('delete-confirm-field'),
                          controller: _controller,
                          placeholder: DeleteAccountScreen.confirmationWord,
                          // When the keyboard opens, the field scrolls into
                          // view with this much room below it, so the hint and
                          // the button stay above the keyboard too.
                          scrollPadding: EdgeInsets.fromLTRB(
                            20,
                            20,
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
                            horizontal: 14.w,
                            vertical: 12.h,
                          ),
                          style: textStyle.copyWith(fontSize: 16.sp),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius: BorderRadius.circular(12.r),
                            border: Border.all(
                              color:
                                  _confirmed
                                      ? CupertinoColors.destructiveRed
                                      : AppColors.offWhite,
                            ),
                          ),
                        ),
                      ),
                      if (DeleteAccountScreen.isWrongCase(_controller.text))
                        Padding(
                          padding: EdgeInsets.only(top: 8.h),
                          child: Text(
                            DeleteAccountScreen.wrongCaseHint,
                            key: const ValueKey('delete-confirm-case-hint'),
                            style: textStyle.copyWith(
                              color: CupertinoColors.destructiveRed,
                              fontSize: 13.sp,
                            ),
                          ),
                        ),
                      SizedBox(height: 25.h),
                      SizedBox(
                        width: double.infinity,
                        child: CupertinoButton(
                          key: const ValueKey('delete-account-confirm'),
                          color: CupertinoColors.destructiveRed,
                          disabledColor: CupertinoColors.systemGrey4,
                          borderRadius: BorderRadius.circular(25.r),
                          onPressed: _confirmed ? _delete : null,
                          child: Text(
                            'Delete My Account',
                            style: TextStyle(
                              color: AppColors.white,
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
