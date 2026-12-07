import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/ui_dump.dart';

const _dump = r'''
<?xml version='1.0' encoding='UTF-8' standalone='yes' ?>
<hierarchy rotation="0">
  <node index="0" text="" package="br.app" class="android.view.View" content-desc="Novo pedido" clickable="true" bounds="[540,2000][1040,2150]" />
  <node index="1" text="E-mail" class="android.widget.EditText" content-desc="" clickable="true" bounds="[60,700][1020,860]" />
  <node index="2" text="" class="android.widget.EditText" content-desc="Senha" clickable="true" bounds="[60,300][1020,460]" />
  <node index="3" text="" class="android.view.View" content-desc="Mercado Bom Pre&#231;o &amp; Cia&#10;R$ 18,90" clickable="false" bounds="[40,900][1040,1200]" />
  <node index="4" text="" class="android.view.View" content-desc="Entregar antes do meio-dia, novo pedido" clickable="false" bounds="[40,1300][1040,1400]" />
  <node index="5" text="" class="android.view.View" content-desc="" clickable="false" bounds="[0,0][1080,2340]" />
  <node index="6" text="Clima" package="com.launcher" class="android.view.View" content-desc="" clickable="false" bounds="[0,0][100,100]" />
</hierarchy>
''';

void main() {
  final nodes = parseUiDump(_dump);

  test(
    'reads the label from the text, or from the description without one',
    () {
      expect(nodes.map((n) => n.label), [
        'Novo pedido',
        'E-mail',
        'Senha',
        'Mercado Bom Preço & Cia\nR\$ 18,90',
        'Entregar antes do meio-dia, novo pedido',
        '',
        'Clima',
      ]);
    },
  );

  test('keeps the package of each node', () {
    expect(nodes.map((n) => n.package).toSet(), {'br.app', '', 'com.launcher'});
  });

  test('computes the center from the bounds', () {
    final button = nodes.findExact('Novo pedido')!;

    expect((button.centerX, button.centerY), (790, 2075));
  });

  test('finds by part of the label, whatever the case', () {
    expect(nodes.find('mercado bom')?.label, startsWith('Mercado Bom'));
    expect(nodes.find('does not exist'), isNull);
  });

  test('prefers the shortest label among several matches', () {
    expect(nodes.find('novo pedido')?.label, 'Novo pedido');
  });

  test('lists every exact match from the top down', () {
    expect(nodes.findAllExact('SENHA').map((n) => n.top), [300]);
    expect(nodes.findAllExact('Senha e mais'), isEmpty);
  });

  test('finds a card by several parts of its label', () {
    expect(nodes.findWith(['mercado', '18,90'])?.centerY, 1050);
    expect(nodes.findWith(['mercado', '99,99']), isNull);
  });

  test('exact search does not match a longer label', () {
    expect(nodes.findExact('novo'), isNull);
  });

  test('lists the text fields from the top of the screen down', () {
    expect(nodes.textFields.map((n) => n.label), ['Senha', 'E-mail']);
  });

  test('skips nodes without bounds', () {
    expect(parseUiDump('<node text="x" class="a" />'), isEmpty);
  });
}
