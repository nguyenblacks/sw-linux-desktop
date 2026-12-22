import 'dart:io';

class DesktopApplication {
  const DesktopApplication({
    required this.desktopId,
    required this.name,
    required this.icon,
  });

  final String desktopId;
  final String name;
  final String? icon;

  static DesktopApplication? parse({
    required String desktopId,
    required String contents,
  }) {
    final fields = <String, String>{};
    var inDesktopEntry = false;

    for (final rawLine in contents.split('\n')) {
      final line = rawLine.trim();
      if (line.startsWith('[') && line.endsWith(']')) {
        inDesktopEntry = line == '[Desktop Entry]';
        continue;
      }
      if (!inDesktopEntry || line.isEmpty || line.startsWith('#')) {
        continue;
      }

      final separator = line.indexOf('=');
      if (separator <= 0) {
        continue;
      }
      fields[line.substring(0, separator).trim()] = _unescape(
        line.substring(separator + 1).trim(),
      );
    }

    if (fields['Type'] != 'Application' ||
        _isTrue(fields['Hidden']) ||
        _isTrue(fields['NoDisplay'])) {
      return null;
    }

    final name = fields['Name']?.trim();
    if (name == null || name.isEmpty) {
      return null;
    }

    return DesktopApplication(
      desktopId: desktopId,
      name: name,
      icon: fields['Icon']?.trim(),
    );
  }

  static Future<InstalledApplications> loadInstalledApplications({
    String? dataHome,
    List<String>? dataDirectories,
  }) async {
    final environment = Platform.environment;
    final resolvedDataHome =
        dataHome ??
        environment['XDG_DATA_HOME'] ??
        '${environment['HOME'] ?? Directory.current.path}/.local/share';
    final resolvedDataDirectories =
        dataDirectories ??
        (environment['XDG_DATA_DIRS'] ?? '/usr/local/share:/usr/share')
            .split(':')
            .where((directory) => directory.isNotEmpty)
            .toList();
    final applicationsDirectories = [
      Directory(_join(resolvedDataHome, 'applications')),
      ...resolvedDataDirectories.map(
        (directory) => Directory(_join(directory, 'applications')),
      ),
    ];

    final applications = <DesktopApplication>[];
    final errors = <String>[];
    final seenDesktopIds = <String>{};
    for (final applicationsDirectory in applicationsDirectories) {
      if (!await applicationsDirectory.exists()) {
        continue;
      }

      await for (final entity in applicationsDirectory.list(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.desktop')) {
          continue;
        }

        final relativePath = entity.path.substring(
          applicationsDirectory.path.length + 1,
        );
        final desktopId = relativePath
            .replaceAll(Platform.pathSeparator, '-')
            .replaceFirst(RegExp(r'\.desktop$'), '');
        if (!seenDesktopIds.add(desktopId)) {
          continue;
        }

        try {
          final application = parse(
            desktopId: desktopId,
            contents: await entity.readAsString(),
          );
          if (application != null) {
            applications.add(application);
          }
        } on FileSystemException catch (error) {
          errors.add('${entity.path}: ${error.message}');
        } on FormatException catch (error) {
          errors.add('${entity.path}: ${error.message}');
        }
      }
    }

    applications.sort(
      (first, second) =>
          first.name.toLowerCase().compareTo(second.name.toLowerCase()),
    );
    return InstalledApplications(applications: applications, errors: errors);
  }

  static bool _isTrue(String? value) => value?.toLowerCase() == 'true';

  static String _unescape(String value) {
    return value.replaceAllMapped(RegExp(r'\\([snrt\\])'), (match) {
      return switch (match[1]) {
        's' => ' ',
        'n' => '\n',
        'r' => '\r',
        't' => '\t',
        '\\' => r'\',
        _ => match[0]!,
      };
    });
  }

  static String _join(String first, String second) {
    if (first.endsWith(Platform.pathSeparator)) {
      return '$first$second';
    }
    return '$first${Platform.pathSeparator}$second';
  }
}

class InstalledApplications {
  const InstalledApplications({
    required this.applications,
    required this.errors,
  });

  final List<DesktopApplication> applications;
  final List<String> errors;
}
