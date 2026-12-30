/// Paths of every bundled icon and image. Use these instead of raw
/// `'assets/...'` strings; `test/core/utilities/asset_paths_test.dart`
/// checks that each one exists on disk.
class AppAssets {
  AppAssets._();

  static const String _icons = 'assets/icons';
  static const String _images = 'assets/images';

  // Icons (SVG)
  static const String apple = '$_icons/Apple.svg';
  static const String arrowDown = '$_icons/Arrow-Down-Icon.svg';
  static const String arrowRight = '$_icons/Arrow-Right.svg';
  static const String arrowUp = '$_icons/Arrow-Up-Icon.svg';
  static const String book = '$_icons/Book.svg';
  static const String business = '$_icons/Business-Icon.svg';
  static const String car = '$_icons/Car-Icon.svg';
  static const String chartSquare = '$_icons/Chart-Square.svg';
  static const String dollarCircle = '$_icons/Dollar-Circle.svg';
  static const String email = '$_icons/Email.svg';
  static const String emptyWallet = '$_icons/Empty-Wallet.svg';
  static const String entertainment = '$_icons/Entertainment-Icon.svg';
  static const String flag = '$_icons/Flag.svg';
  static const String food = '$_icons/Food-Icon.svg';
  static const String freelance = '$_icons/Freelance-Icon.svg';
  static const String gift = '$_icons/Gift.svg';
  static const String google = '$_icons/Google.svg';
  static const String home = '$_icons/Home.svg';
  static const String laptop = '$_icons/Laptop.svg';
  static const String lock = '$_icons/Lock.svg';
  static const String logo = '$_icons/Logo.svg';
  static const String microsoft = '$_icons/Microsoft.svg';
  static const String property = '$_icons/Property-Icon.svg';
  static const String receipt = '$_icons/Receipt.svg';
  static const String salary = '$_icons/Salary-Icon.svg';
  static const String savings = '$_icons/Savings-Icon.svg';
  static const String shopping = '$_icons/Shopping-Icon.svg';
  static const String sun = '$_icons/Sun.svg';
  static const String transport = '$_icons/Transport-Icon.svg';
  static const String warning = '$_icons/Warning-Icon.svg';

  // Images (PNG)
  static const String money = '$_images/Money.png';
  static const String password = '$_images/Password.png';
  static const String safebox = '$_images/Safebox.png';
  static const String wallet = '$_images/Wallet.png';

  static const List<String> icons = [
    apple,
    arrowDown,
    arrowRight,
    arrowUp,
    book,
    business,
    car,
    chartSquare,
    dollarCircle,
    email,
    emptyWallet,
    entertainment,
    flag,
    food,
    freelance,
    gift,
    google,
    home,
    laptop,
    lock,
    logo,
    microsoft,
    property,
    receipt,
    salary,
    savings,
    shopping,
    sun,
    transport,
    warning,
  ];

  static const List<String> images = [money, password, safebox, wallet];

  /// Every asset path above.
  static const List<String> all = [...icons, ...images];
}
