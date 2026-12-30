import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:wisefox/core/common/widgets/aurora_content.dart';
import 'package:wisefox/core/common/widgets/aurora_page.dart';
import 'package:wisefox/core/utilities/app_colors.dart';
import 'package:wisefox/core/utilities/formatters.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_event.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_state.dart';
import 'package:wisefox/features/profile/presentation/screens/change_password_screen.dart';
import 'package:wisefox/features/profile/presentation/screens/delete_account_screen.dart';
import 'package:wisefox/features/profile/presentation/widgets/confirm_sign_out.dart';
import 'package:wisefox/features/profile/presentation/widgets/profile_tile.dart';

/// Settings: display currency, change password, about, sign out and
/// account deletion. Pushed from the Profile screen's Settings row.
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
    return AuroraPage(
      scrollKey: const ValueKey('settings-list'),
      titleBar: const AuroraTitleBar(title: 'Settings'),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            24.w,
            0,
            24.w,
            MediaQuery.paddingOf(context).bottom + 32.h,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _currencySection(),
                SizedBox(height: 20.h),
                _Section(
                  title: 'Account',
                  children: [
                    ProfileTile(
                      key: const ValueKey('settings-change-password'),
                      icon: CupertinoIcons.lock,
                      title: 'Change password',
                      chevron: true,
                      onTap: () => _push((_) => const ChangePasswordScreen()),
                    ),
                    ProfileTile(
                      key: const ValueKey('settings-sign-out'),
                      icon: CupertinoIcons.square_arrow_left,
                      title: 'Sign out',
                      onTap: () => confirmSignOut(context),
                    ),
                  ],
                ),
                SizedBox(height: 20.h),
                _aboutSection(),
                SizedBox(height: 20.h),
                _Section(
                  title: 'Danger zone',
                  footer:
                      'Permanently deletes your account and all of its '
                      'data. This cannot be undone.',
                  children: [
                    ProfileTile(
                      key: const ValueKey('settings-delete-account'),
                      icon: CupertinoIcons.delete,
                      title: 'Delete account',
                      danger: true,
                      chevron: true,
                      onTap: () => _push((_) => const DeleteAccountScreen()),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _currencySection() {
    return BlocSelector<ProfileBloc, ProfileState, String>(
      selector:
          (state) =>
              (state.profile?.currency ?? SettingsScreen.defaultCurrency)
                  .toUpperCase(),
      builder: (context, selected) {
        return _Section(
          title: 'Currency',
          footer: 'Amounts are shown in this currency. They are not converted.',
          children: [
            for (final entry in currencyNames.entries)
              ProfileTile(
                key: ValueKey('settings-currency-${entry.key}'),
                leading: _CurrencySymbol(
                  currencySymbols[entry.key]!.trim(),
                  selected: entry.key == selected,
                ),
                title: entry.value,
                subtitle: entry.key,
                trailing:
                    entry.key == selected
                        ? Icon(
                          CupertinoIcons.check_mark_circled_solid,
                          key: const ValueKey('settings-currency-selected'),
                          color: AppColors.indigo,
                          size: 24.r,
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
        return _Section(
          title: 'About',
          children: [
            ProfileTile(
              key: const ValueKey('settings-app-name'),
              icon: CupertinoIcons.info,
              title: 'App',
              value: appName,
            ),
            ProfileTile(
              key: const ValueKey('settings-version'),
              icon: CupertinoIcons.number,
              title: 'Version',
              value:
                  info == null
                      ? (snapshot.hasError ? 'Unknown' : '…')
                      : SettingsScreen.versionLabel(info),
            ),
          ],
        );
      },
    );
  }
}

/// A titled group of rows on a white card, with an optional explanation
/// under it.
class _Section extends StatelessWidget {
  final String title;
  final String? footer;
  final List<Widget> children;

  const _Section({required this.title, this.footer, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title),
        SizedBox(height: 4.h),
        SnowCard(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 6.h),
          child: Column(
            children: [
              for (final (i, child) in children.indexed) ...[
                // A hairline that starts under the titles.
                if (i > 0)
                  Container(
                    height: 1,
                    margin: EdgeInsets.only(
                      left: ProfileTile.leadingSize + 14.w,
                    ),
                    color: AppColors.track,
                  ),
                child,
              ],
            ],
          ),
        ),
        if (footer != null)
          Padding(
            padding: EdgeInsets.fromLTRB(4.w, 10.h, 4.w, 0),
            child: Text(
              footer!,
              style: TextStyle(color: AppColors.muted, fontSize: 13.sp),
            ),
          ),
      ],
    );
  }
}

/// The currency symbol in a tinted circle, scaled down when it is long
/// (`AED`, `Rs.`).
class _CurrencySymbol extends StatelessWidget {
  final String symbol;
  final bool selected;

  const _CurrencySymbol(this.symbol, {required this.selected});

  @override
  Widget build(BuildContext context) {
    return IconCircle(
      size: ProfileTile.leadingSize,
      background: selected ? AppColors.indigo : AppColors.tintIndigo,
      child: Padding(
        padding: EdgeInsets.all(7.r),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            symbol,
            style: TextStyle(
              color: selected ? AppColors.white : AppColors.indigo,
              fontSize: 15.sp,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
