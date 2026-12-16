/// Fixed text used across the app.
abstract final class AppStrings {
  static const appName = 'PlayPals';
  static const tagline = 'Play together. Anywhere.';
  static const loading = 'Loading party games...';
  static const wordBattleTagline = 'Think fast. Find unique words.';
}

/// Paths to bundled artwork.
abstract final class AppAssets {
  static const logo = 'assets/images/logo.svg';
  static const tilo = 'assets/images/tilo.svg';

  /// The three pals on the splash screen (made by
  /// tool/import_pals_picture.py).
  static const pals = 'assets/images/pals.webp';

  /// The player characters: round glossy blobs, original SVG.
  static const kingPip = 'assets/images/pals/king_pip.svg';
  static const coolBlu = 'assets/images/pals/cool_blu.svg';
  static const sunnyCoral = 'assets/images/pals/sunny_coral.svg';
  static const starryMint = 'assets/images/pals/starry_mint.svg';
  static const zestyLemon = 'assets/images/pals/zesty_lemon.svg';
  static const berryPop = 'assets/images/pals/berry_pop.svg';
  static const peachyPuff = 'assets/images/pals/peachy_puff.svg';
  static const splash = 'assets/images/pals/splash.svg';

  static const crown = 'assets/images/stickers/crown.svg';
  static const star = 'assets/images/stickers/star.svg';
  static const sun = 'assets/images/stickers/sun.svg';
  static const cloud = 'assets/images/stickers/cloud.svg';
  static const pencil = 'assets/images/stickers/pencil.svg';
  static const stickers = [crown, star, sun, cloud, pencil];

  /// In this order, because a player's character travels between phones
  /// as its position here.
  static const characters = [
    kingPip,
    coolBlu,
    sunnyCoral,
    starryMint,
    zestyLemon,
    berryPop,
    peachyPuff,
    splash,
  ];
  static const characterNames = [
    'King Pip',
    'Cool Blu',
    'Sunny Coral',
    'Starry Mint',
    'Zesty Lemon',
    'Berry Pop',
    'Peachy Puff',
    'Splash',
  ];
}
