import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:wisefox/core/common/widgets/back_chevron_button.dart';
import 'package:wisefox/core/common/widgets/background_gradient.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';
import 'package:wisefox/features/profile/presentation/screens/change_password_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/delete_account_screen.dart';
import 'package:wisefox/features/profile/presentation/widgets/confirm_sign_out.dart';

/// Settings: display currency, change password, about, sign out and
/// account deletion. Pushed from the Profile screen's Settings tile.
///
/// Feedback for the currency change and sign-out comes from the shell's
/// ProfileFeedbackListener; sign-out navigation from the session gate.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  static const defaultCurrency = 'PKR';

  /// The bundled app name, shown until (or if) [PackageInfo] has none.
  static const fallbackAppName = 'WiseFox';

  /// `1.0.0 (1)`: the version and, when there is one, the build number.
  static String versionLabel(PackageInfo info) =>
      info.buildNumber.isEmpty
          ? info.version
          : '${info.version} (${info.buildNumber})';

  /// The grey of iOS grouped-list headers and footers: about 5:1 on
  /// eggWhite (AppColors.darkGrey is just under 4.5:1).
  static const sectionTextColor = AppColors.sectionGrey;

  /// Section headers: small grey capitals, as in iOS Settings.
  static TextStyle headerStyle() => TextStyle(
    color: sectionTextColor,
    fontSize: 13.sp,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.3,
  );

  /// Section footers (explanations under a group).
  static TextStyle footerStyle() =>
      TextStyle(color: sectionTextColor, fontSize: 12.sp);

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();

  void _selectCurrency(String code) {
    final bloc = context.read<ProfileBloc>();
    if (bloc.state.isBusy) return;
    final current =
        bloc.state.profile?.currency ?? SettingsScreen.defaultCurrency;
    if (current.toUpperCase() == code) return;
    bloc.add(CurrencyChanged(code));
  }

  void _push(WidgetBuilder builder) {
    Navigator.of(context).push(CupertinoPageRoute(builder: builder));
  }

  @override
  Widget build(BuildContext context) {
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
                      'Settings',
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
                  // Same width as the back button, so the title stays
                  // centred.
                  const SizedBox(width: kMinInteractiveDimensionCupertino),
                ],
              ),
            ),
            SizedBox(height: 20.h),
            Expanded(
              child: Container(
                width: double.infinity,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: AppColors.eggWhite,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(30.0.r),
                    topRight: Radius.circular(30.0.r),
                  ),
                ),
                child: ListView(
                  key: const ValueKey('settings-list'),
                  padding: EdgeInsets.only(
                    top: 10.h,
                    bottom: MediaQuery.of(context).padding.bottom + 20.h,
                  ),
                  children: [
                    _currencySection(),
                    _section(
                      header: 'Account',
                      children: [
                        CupertinoListTile(
                          key: const ValueKey('settings-change-password'),
                          leading: _icon(CupertinoIcons.lock),
                          title: _title('Change Password'),
                          trailing: const CupertinoListTileChevron(),
                          onTap:
                              () => _push((_) => const ChangePasswordScreen()),
                        ),
                        CupertinoListTile(
                          key: const ValueKey('settings-sign-out'),
                          leading: _icon(CupertinoIcons.square_arrow_left),
                          title: _title('Sign Out'),
                          onTap: () => confirmSignOut(context),
                        ),
                      ],
                    ),
                    _aboutSection(),
                    _section(
                      header: 'Danger zone',
                      footer:
                          'Permanently deletes your account and all of its '
                          'data. This cannot be undone.',
                      children: [
                        CupertinoListTile(
                          key: const ValueKey('settings-delete-account'),
                          leading: _icon(
                            CupertinoIcons.delete,
                            color: CupertinoColors.destructiveRed,
                          ),
                          title: _title(
                            'Delete Account',
                            color: CupertinoColors.destructiveRed,
                          ),
                          trailing: const CupertinoListTileChevron(),
                          onTap:
                              () => _push((_) => const DeleteAccountScreen()),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _currencySection() {
    return BlocSelector<ProfileBloc, ProfileState, String>(
      selector:
          (state) =>
              (state.profile?.currency ?? SettingsScreen.defaultCurrency)
                  .toUpperCase(),
      builder: (context, selected) {
        return _section(
          header: 'Currency',
          footer: 'Amounts are shown in this currency. They are not converted.',
          children: [
            for (final entry in currencyNames.entries)
              CupertinoListTile(
                key: ValueKey('settings-currency-${entry.key}'),
                leading: _CurrencySymbol(currencySymbols[entry.key]!.trim()),
                title: _title(entry.value),
                subtitle: Text(entry.key),
                trailing:
                    entry.key == selected
                        ? Icon(
                          CupertinoIcons.check_mark,
                          key: const ValueKey('settings-currency-selected'),
                          color: AppColors.purple,
                          size: 20.sp,
                          semanticLabel: 'Selected',
                        )
                        : null,
                onTap: () => _selectCurrency(entry.key),
              ),
          ],
        );
      },
    );
  }

  Widget _aboutSection() {
    return FutureBuilder<PackageInfo>(
      future: _packageInfo,
      builder: (context, snapshot) {
        final info = snapshot.data;
        final appName =
            (info?.appName ?? '').isEmpty
                ? SettingsScreen.fallbackAppName
                : info!.appName;
        return _section(
          header: 'About',
          children: [
            CupertinoListTile(
              key: const ValueKey('settings-app-name'),
              leading: _icon(CupertinoIcons.info),
              title: _title('App'),
              additionalInfo: Text(appName),
            ),
            CupertinoListTile(
              key: const ValueKey('settings-version'),
              leading: _icon(CupertinoIcons.number),
              title: _title('Version'),
              additionalInfo: Text(
                info == null
                    ? (snapshot.hasError ? 'Unknown' : '…')
                    : SettingsScreen.versionLabel(info),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _section({
    required String header,
    String? footer,
    required List<Widget> children,
  }) {
    // insetGrouped styles header and footer from the theme's text style,
    // which has no colour here (it renders near-white on eggWhite) and a
    // 20 pt bold header, so both get explicit styles.
    return CupertinoListSection.insetGrouped(
      backgroundColor: AppColors.eggWhite,
      header: Text(header.toUpperCase(), style: SettingsScreen.headerStyle()),
      footer:
          footer == null
              ? null
              : Text(footer, style: SettingsScreen.footerStyle()),
      children: children,
    );
  }

  Widget _icon(IconData icon, {Color? color}) =>
      Icon(icon, size: 22.sp, color: color ?? AppColors.darkBlue);

  Widget _title(String text, {Color? color}) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      color: color ?? AppColors.black,
      fontSize: 16.sp,
      fontWeight: FontWeight.w500,
    ),
  );
}

/// The currency symbol in a small circle, scaled down when it is long
/// (`AED`, `Rs.`).
class _CurrencySymbol extends StatelessWidget {
  final String symbol;

  const _CurrencySymbol(this.symbol);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28.r,
      height: 28.r,
      padding: EdgeInsets.all(3.r),
      decoration: const BoxDecoration(
        color: AppColors.lightPurple,
        shape: BoxShape.circle,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          symbol,
          style: TextStyle(
            color: AppColors.darkBlue,
            fontSize: 13.sp,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
