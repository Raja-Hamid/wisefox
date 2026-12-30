import 'dart:ui';

class AppColors {
  // The Aurora palette. Screens open on a night sky ([night], [skyPurple],
  // [skyIndigo], [skyBlue] and the glows); their content sits on [snow].

  static const Color white = Color(0xffFFFFFF);

  /// Text and icons on [lilac] and [auroraGreen] fills.
  static const Color night = Color(0xff0C0835);
  static const Color skyPurple = Color(0xff52297F);
  static const Color skyIndigo = Color(0xff1D1259);
  static const Color skyBlue = Color(0xff073E9C);
  static const Color glowPurple = Color(0xff9A5BBE);
  static const Color glowBlue = Color(0xff0A62C4);
  static const Color glowTeal = Color(0xff5FB6D8);

  /// Money in, progress and the add button. Too light for text on [snow];
  /// use [incomeText] there.
  static const Color auroraGreen = Color(0xffA5EA75);
  static const Color incomeText = Color(0xff2F7A26);

  /// Primary buttons, always with [night] text.
  static const Color lilac = Color(0xffC795E0);
  static const Color lilacSoft = Color(0xffE9E2F6);

  /// Selected tab, selected category, secondary button text.
  static const Color indigo = Color(0xff42307D);

  /// Page background, and the snow line under the sky.
  static const Color snow = Color(0xffF8F6FD);

  /// Main and secondary text on [snow] and white.
  static const Color ink = Color(0xff1B1440);
  static const Color muted = Color(0xff676088);

  /// Secondary text on the sky.
  static const Color haze = Color(0xffE4DFF7);

  /// Text buttons ("See all") on [snow] and white.
  static const Color link = Color(0xff7A3F9A);

  /// Hairlines, field borders and empty chart or progress tracks.
  static const Color line = Color(0xffDDD5EE);
  static const Color track = Color(0xffE8E2F5);
  static const Color barIdle = Color(0xffDCD5EF);

  /// Errors and destructive actions on [snow]; [dangerOnSky] on the sky.
  static const Color danger = Color(0xffB3263E);
  static const Color dangerSoft = Color(0xffFBE6EA);
  static const Color dangerOnSky = Color(0xffFFB3BC);

  // Category tints: a pale circle and the icon on it.
  static const Color tintLilac = Color(0xffF1E4F9);
  static const Color onTintLilac = Color(0xff84459F);
  static const Color tintBlue = Color(0xffE0EDFD);
  static const Color onTintBlue = Color(0xff0A5BBC);
  static const Color tintIndigo = Color(0xffE6E1F6);
  static const Color tintGreen = Color(0xffE5F7DA);
  static const Color tintGrey = Color(0xffEAE8F1);
  static const Color onTintGrey = Color(0xff55507A);

  // Chart slices. [indigo] is the first.
  static const Color chartLilac = Color(0xffB87CD2);
  static const Color chartBlue = Color(0xff0666D5);
  static const Color chartGreen = Color(0xff7CC653);
  static const Color chartGrey = Color(0xff8E88AD);
}
