import 'package:flutter_test/flutter_test.dart';
import 'package:asistencia_mecanica/app/theme/app_theme.dart';

void main() {
  test('tema de la aplicación usa Material 3 y un color primario definido', () {
    expect(AppTheme.light.useMaterial3, isTrue);
    expect(AppTheme.light.colorScheme.primary, isNotNull);
  });
}
