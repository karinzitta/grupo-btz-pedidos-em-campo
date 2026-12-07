import 'dart:async';
import 'dart:io';

import 'adb.dart';
import 'demo_server.dart';
import 'seed_data.dart';
import 'media.dart';
import 'ui_dump.dart';

const appPackage = 'br.karinzitta.example.btz_group.field_orders';

/// Labels as the Portuguese interface shows them, see lib/l10n/app_pt.arb.
const _newOrder = 'Novo pedido';
const _save = 'Salvar';
const _edit = 'Editar';
const _markAsSent = 'Marcar como enviado';
const _reviewConflict = 'Revisar o conflito';
const _keepMine = 'Manter a minha';

/// The user menu button keeps its place but not its name when the language
/// changes, and the menu shows the user's name in either language.
const _userName = 'Sam Seller';

/// The card of the order every scenario revolves around: it is the only one
/// that has both the name and the total below.
const _conflictCard = ['Vale Verde', '289,80'];

class CaptureSession {
  CaptureSession({
    required this.adb,
    required this.server,
    required this.media,
    required this.screenshots,
    required this.gif,
  });

  final Adb adb;
  final DemoServer server;
  final Media media;
  final String screenshots;
  final String gif;

  Future<void> run() async {
    final wasDark = await adb.nightMode;
    final workDir = await Directory.systemTemp.createTemp('capture');
    Process? recording;
    try {
      await _prepare();
      await _stills();

      recording = await adb.startRecording();
      await _story();
      final video = '${workDir.path}/demo.mp4';
      await adb.stopRecording(recording, video);
      recording = null;

      await media.saveGif(video, gif);
      stdout.writeln('Wrote $gif');
    } finally {
      if (recording != null) await adb.shell('pkill -INT screenrecord');
      await adb.setAirplaneMode(on: false);
      await adb.setNightMode(on: wasDark);
      workDir.deleteSync(recursive: true);
    }
  }

  Future<void> _prepare() async {
    stdout.writeln('Creating the demo orders on the server');
    await server.signIn();
    await server.createFixtures();

    stdout.writeln('Resetting the app on the device');
    await adb.setAirplaneMode(on: false);
    await adb.setNightMode(on: false);
    await adb.clearData();
    await adb.setAppLocale('pt-BR');
    await adb.launch();

    await adb.waitFor('Entrar', exact: true);
    final fields = (await adb.dump()).textFields;
    await adb.tap(fields[0]);
    await adb.type(sellerEmail);
    await adb.tap((await adb.dump()).textFields[1]);
    await adb.type(demoPassword);
    await adb.enter();
    await _waitForCard();
  }

  Future<void> _stills() async {
    stdout.writeln('Taking the screenshots');
    await _shot('orders');

    await _toggleMenu();
    await adb.waitFor(_userName);
    await _shot('user-menu');
    await _toggleMenu();

    await _switchLanguage('EN');
    await adb.waitFor('Orders', exact: true);
    await _shot('orders-en');
    await _switchLanguage('PT');
    await adb.waitFor('Pedidos', exact: true);

    await adb.setNightMode(on: true);
    await _waitForCard();
    await _shot('orders-dark');
    await adb.setNightMode(on: false);
    await _waitForCard();

    await _openCard();
    await adb.waitFor(_markAsSent);
    await _shot('order-detail');
    await adb.back();
    await _waitForCard();
  }

  Future<void> _story() async {
    stdout.writeln('Recording the offline story');
    await adb.setAirplaneMode(on: true);
    await adb.waitFor('Você está offline');

    await _createOrderOffline();
    await _editOrderOffline();

    stdout.writeln('Changing the order on the server');
    await server.changeConflictOrder();
    await adb.setAirplaneMode(on: false);
    await adb.waitFor(_reviewConflict, timeout: const Duration(seconds: 60));
    await _shot('conflict-notice');
    await adb.tapLabel(_reviewConflict);
    await adb.waitFor(_keepMine);
    await adb.scrollDown();
    await _shot('conflict-resolution');
    await adb.tapLabel(_keepMine);
    await adb.waitUntilGone('Conflito');
    await Future<void>.delayed(const Duration(seconds: 2));
  }

  Future<void> _createOrderOffline() async {
    await adb.tapLabel(_newOrder);
    await adb.waitFor(_save);

    await _pick('Cliente', 'Mercado Bom Preço Ltda');
    await _pick('Produto', 'Arroz Branco 1kg');
    await _increaseLastQuantity();
    await _increaseLastQuantity();

    await adb.tapLabel('Adicionar item');
    await _pick('Produto', 'Óleo de Soja 900ml', exact: true);
    await _increaseLastQuantity();
    await _shot('new-order');

    await adb.tapLabel(_save);
    await adb.waitFor('Pendente');
    await _shot('offline-pending');
  }

  Future<void> _editOrderOffline() async {
    await _openCard();
    await adb.tapLabel(_edit);
    await adb.waitFor(_save);
    await adb.tapLabel('Diminuir quantidade');
    await adb.tapLabel(_save);
    await adb.waitFor('Pendente');
  }

  /// The most recent item row is the lowest one on the screen.
  Future<void> _increaseLastQuantity() async {
    final button = await adb.waitForNode(
      'a quantity button',
      (nodes) => nodes.findAllExact('Aumentar quantidade').lastOrNull,
    );
    await adb.tap(button);
  }

  /// Opens a dropdown and chooses the entry with the given name.
  Future<void> _pick(String field, String option, {bool exact = false}) async {
    await adb.tapLabel(field, exact: exact);
    await adb.tapLabel(option);
  }

  Future<void> _switchLanguage(String code) async {
    await _toggleMenu();
    await adb.tapLabel(code, exact: true);
    if (await adb.isShowing(_userName)) await _toggleMenu();
  }

  Future<void> _toggleMenu() async {
    final button = await adb.waitForNode(
      'the user menu button',
      (nodes) => nodes.findExact('Conta') ?? nodes.findExact('Account'),
    );
    await adb.tap(button);
  }

  Future<void> _openCard([List<String> parts = _conflictCard]) async {
    await adb.tap(await _waitForCard(parts));
  }

  Future<UiNode> _waitForCard([List<String> parts = _conflictCard]) =>
      adb.waitForNode('the order card', (nodes) => nodes.findWith(parts));

  Future<void> _shot(String name) async {
    await Future<void>.delayed(const Duration(seconds: 1));
    await media.saveScreenshot(
      await adb.screenshot(),
      '$screenshots/$name.png',
    );
    stdout.writeln('  $name.png');
  }
}
