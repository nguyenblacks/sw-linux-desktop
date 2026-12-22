import 'dart:io';

class IconLocator {
  IconLocator({List<String>? iconBases})
    : _iconBases = iconBases ?? _iconBasesForEnvironment(),
      _roots = _iconRoots(iconBases ?? _iconBasesForEnvironment());

  final List<String> _iconBases;
  final List<String> _roots;
  final Map<String, String?> _cache = {};
  late final Future<List<String>> _themeDirectories = _loadThemeDirectories();

  Future<String?> locate(String? icon) async {
    if (icon == null || icon.isEmpty) {
      return null;
    }
    if (_cache.containsKey(icon)) {
      return _cache[icon];
    }

    final directPath = File(icon);
    if (directPath.isAbsolute && directPath.existsSync()) {
      _cache[icon] = directPath.path;
      return directPath.path;
    }

    final filenames = _filenames(icon);
    final themeDirs = await _themeDirectories;

    // Prioritize primary system icon themes (Pop, Cosmic, Adwaita, Yaru) first
    final sortedThemes = List<String>.from(themeDirs)
      ..sort((a, b) {
        final aLower = a.toLowerCase();
        final bLower = b.toLowerCase();
        final aIsPrimary = aLower.contains('pop') ||
            aLower.contains('cosmic') ||
            aLower.contains('adwaita') ||
            aLower.contains('yaru') ||
            aLower.contains('breeze');
        final bIsPrimary = bLower.contains('pop') ||
            bLower.contains('cosmic') ||
            bLower.contains('adwaita') ||
            bLower.contains('yaru') ||
            bLower.contains('breeze');
        if (aIsPrimary && !bIsPrimary) return -1;
        if (!aIsPrimary && bIsPrimary) return 1;
        if (aLower.contains('hicolor')) return -1;
        if (bLower.contains('hicolor')) return 1;
        return 0;
      });

    for (final theme in sortedThemes) {
      for (final size in _themeSizes) {
        for (final category in _categories) {
          for (final filename in filenames) {
            final candidate =
                _join(_join(_join(theme, size), category), filename);
            if (File(candidate).existsSync()) {
              _cache[icon] = candidate;
              return candidate;
            }
          }
        }
      }
    }
    for (final root in _roots) {
      for (final filename in filenames) {
        final candidate = _join(root, filename);
        if (File(candidate).existsSync()) {
          _cache[icon] = candidate;
          return candidate;
        }
      }
    }

    _cache[icon] = null;
    return null;
  }

  Future<Map<String, String?>> preloadIcons(Iterable<String?> icons) async {
    final results = <String, String?>{};
    for (final icon in icons) {
      if (icon != null && icon.isNotEmpty && !results.containsKey(icon)) {
        results[icon] = await locate(icon);
      }
    }
    return results;
  }

  Future<List<String>> _loadThemeDirectories() async {
    final directories = <String>[];
    for (final base in _iconBases) {
      final baseDirectory = Directory(base);
      if (await baseDirectory.exists()) {
        for (final entity in await baseDirectory.list().toList()) {
          if (entity is Directory) {
            directories.add(entity.path);
          }
        }
      }
    }
    return directories;
  }

  static const _themeSizes = [
    'scalable',
    'scalable-up-to-32',
    'scalable-up-to-24',
    '512x512',
    '256x256',
    '192x192',
    '128x128',
    '96x96',
    '72x72',
    '64x64',
    '48x48',
    '32x32',
    '24x24',
    '22x22',
    '16x16',
  ];
  static const _categories = [
    'apps',
    'applications',
    'categories',
    'devices',
    'places',
    'status',
    'mimetypes',
  ];

  static List<String> _iconBasesForEnvironment() {
    final environment = Platform.environment;
    final home = environment['HOME'] ?? '';
    final dataDirectories =
        (environment['XDG_DATA_DIRS'] ?? '/usr/local/share:/usr/share')
            .split(':')
            .where((directory) => directory.isNotEmpty)
            .toList();
    final dataHome =
        environment['XDG_DATA_HOME'] ?? _join(home, '.local/share');
    return [
      _join(dataHome, 'icons'),
      if (home.isNotEmpty) _join(home, '.icons'),
      ...dataDirectories.map((directory) => _join(directory, 'icons')),
    ];
  }

  static List<String> _iconRoots(List<String> iconBases) {
    final environment = Platform.environment;
    final home = environment['HOME'] ?? '';
    final dataDirectories =
        (environment['XDG_DATA_DIRS'] ?? '/usr/local/share:/usr/share')
            .split(':')
            .where((directory) => directory.isNotEmpty);
    final roots = <String>[];

    for (final base in iconBases) {
      roots.addAll([
        _join(base, ''),
        _join(_join(base, 'hicolor'), ''),
      ]);
    }
    roots.addAll([
      if (home.isNotEmpty) _join(home, '.local/share/pixmaps'),
      ...dataDirectories.map((directory) => _join(directory, 'pixmaps')),
    ]);
    return roots;
  }

  static List<String> _filenames(String icon) {
    final hasExtension = RegExp(
      r'\.(svg|png|webp|jpg|jpeg|xpm)$',
      caseSensitive: false,
    ).hasMatch(icon);

    final rawNames = <String>[];
    if (hasExtension) {
      rawNames.add(icon);
    } else {
      rawNames.addAll([
        '$icon.svg',
        '$icon.png',
        '$icon.webp',
        '$icon.jpg',
        '$icon.jpeg',
        '$icon.xpm',
      ]);
      if (icon.contains('.')) {
        final shortName = icon.split('.').last;
        rawNames.add('$shortName.svg');
        rawNames.add('$shortName.png');
      }
    }

    return [
      for (final name in rawNames)
        for (final prefix in [
          '',
          'apps/',
          'categories/',
          'devices/',
          'places/',
          'status/',
        ])
          '$prefix$name',
    ];
  }

  static String _join(String first, String second) {
    if (first.endsWith(Platform.pathSeparator)) {
      return '$first$second';
    }
    return '$first${Platform.pathSeparator}$second';
  }
}
