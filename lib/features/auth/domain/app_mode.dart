enum AppMode { client, mechanic }

extension AppModeValue on AppMode {
  String get value => this == AppMode.mechanic ? 'MECHANIC' : 'CLIENT';
  String get label =>
      this == AppMode.mechanic ? 'Modo mecánico' : 'Modo cliente';

  static AppMode? parse(Object? value) => switch (value) {
    'MECHANIC' => AppMode.mechanic,
    'CLIENT' => AppMode.client,
    _ => null,
  };
}
