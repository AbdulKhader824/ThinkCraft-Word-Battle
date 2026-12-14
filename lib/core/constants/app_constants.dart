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

  static const fox = 'assets/images/animals/fox.svg';
  static const penguin = 'assets/images/animals/penguin.svg';
  static const owl = 'assets/images/animals/owl.svg';
  static const cat = 'assets/images/animals/cat.svg';
  static const bear = 'assets/images/animals/bear.svg';
  static const parrot = 'assets/images/animals/parrot.svg';
  static const frog = 'assets/images/animals/frog.svg';
  static const bunny = 'assets/images/animals/bunny.svg';

  static const crown = 'assets/images/stickers/crown.svg';
  static const star = 'assets/images/stickers/star.svg';
  static const sun = 'assets/images/stickers/sun.svg';
  static const cloud = 'assets/images/stickers/cloud.svg';
  static const pencil = 'assets/images/stickers/pencil.svg';
  static const stickers = [crown, star, sun, cloud, pencil];

  static const animals = [fox, penguin, owl, cat, bear, parrot, frog, bunny];
  static const animalNames = [
    'Fox',
    'Penguin',
    'Owl',
    'Cat',
    'Bear',
    'Parrot',
    'Frog',
    'Bunny',
  ];
}
