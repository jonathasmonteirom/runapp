import 'package:flutter_test/flutter_test.dart';
import 'package:runapp/main.dart';

void main() {
  testWidgets('Inicializa o RunApp sem erros', (WidgetTester tester) async {
    await tester.pumpWidget(const RunApp(usuarioInicial: null));
  });
}