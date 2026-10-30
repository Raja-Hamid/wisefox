import 'dart:ui';

class AppColors {
  static const Color primaryColor1 = Color(0xff92A3FD);
  static const Color primaryColor2 = Color(0xff9DCEFF);

  static const Color secondaryColor1 = Color(0xffC58BF2);
  static const Color secondaryColor2 = Color(0xffEEA4CE);

  static const List<Color> primaryButtonGradient = [
    Color(0xffe3a59d),
    Color(0xffe39f96),
  ];

  static const List<Color> roundedButtonGradient = [
    Color(0xffB87CD2),
    Color(0xffD0A6E6),
  ];

  static const List<Color> welcomeButtonGradient = [
    Color(0xfff96d41),
    Color(0xfffa521b),
  ];
  static const List<Color> secondaryGradient = [
    secondaryColor1,
    secondaryColor2,
  ];
  static const List<Color> bgGradient = [Color(0xff003f5c), Color(0xffFF6E40)];

  static const Color black = Color(0xff1D1617);
  static const Color lightBlack = Color(0xff06070B);
  static const Color darkBlack = Color(0xFF000000);
  static const Color white = Color(0xffFFFFFF);
  static const Color eggWhite = Color(0xfff8fbff);
  static const Color offWhite = Color(0xffEFEFEF);

  /// Secondary text. #717171 keeps 4.5:1 on [eggWhite] as well as on
  /// white (#767676 only reaches 4.4 on [eggWhite]).
  static const Color darkGrey = Color(0xff717171);
  static const Color grey = Color(0xff786F72);
  static const Color lightGrey = Color(0xffF7F8F8);
  static const Color lightGreyish = Color(0xffFFFBFC);
  static const Color green = Color(0xff367C2D);
  static const Color mediumGreen = Color(0xff4EA016);
  static const Color lightGreen = Color(0xffA5EA75);
  static const Color purple = Color(0xffB87CD2);

  /// [purple] darkened for text links ("See all", "+ Add New") on the light
  /// backgrounds: 5.2:1 on [eggWhite], where [purple] reaches only 3:1.
  static const Color linkPurple = Color(0xff8E4FAD);
  static const Color lightPurple = Color(0xffF4E0FF);
  static const Color violet = Color(0xffA855F7);
  static const Color blue = Color(0xff0165DD);
  static const Color darkBlue = Color(0xff42307D);
  static const Color lightRed = Color(0xffFF8A80);
  static const Color softRed = Color(0xffFF9C9C);
  static const Color lightOrange = Color(0xffFFD580);

  /// The iOS grouped-list section header and footer grey.
  static const Color sectionGrey = Color(0xff6D6D72);

  /// The toast's 90% opaque near-black pill.
  static const Color toastBackground = Color(0xE6222222);

  /// The three layers of [BackgroundGradient], over transparent.
  static const Color gradientPurple = purple;
  static const Color gradientBlue = Color(0xff0666D5);
  static const Color gradientNavy = Color(0xff0C0835);

  /// The blue cards (stats, savings) run from [blue] to [cardNavy].
  static const Color cardNavy = Color(0xff013677);

  /// The segmented controls' track runs from [segmentDark] to
  /// [segmentLight]; the thumb is [lightGreyish].
  static const Color segmentDark = Color(0xff01306A);
  static const Color segmentLight = Color(0xff015FD0);
}
