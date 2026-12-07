// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get splashCredentialsError =>
      'Não foi possível ler as credenciais salvas.';

  @override
  String get account => 'Conta';

  @override
  String get language => 'Idioma';

  @override
  String get signOut => 'Sair';

  @override
  String get email => 'E-mail';

  @override
  String get password => 'Senha';

  @override
  String get signIn => 'Entrar';

  @override
  String get loginSubtitle =>
      'Entre para ver e editar seus pedidos, mesmo sem conexão.';

  @override
  String get changeApiKey => 'Trocar a API key';

  @override
  String get enterEmail => 'Informe seu e-mail';

  @override
  String get enterPassword => 'Informe sua senha';

  @override
  String get loginWrongCredentials => 'E-mail ou senha incorretos.';

  @override
  String get loginOffline => 'Sem conexão. Para entrar é preciso estar online.';

  @override
  String loginPendingChanges(String email) {
    return 'Há pedidos de $email com alterações para enviar. Entre com esse usuário para enviá-los antes.';
  }

  @override
  String get tooManyAttempts =>
      'Muitas tentativas. Tente de novo em instantes.';

  @override
  String tooManyAttemptsWait(int seconds) {
    return 'Muitas tentativas. Tente de novo em ${seconds}s.';
  }

  @override
  String get apiKey => 'API key';

  @override
  String get apiKeyRejected =>
      'O servidor recusou a API key salva. Informe uma nova.';

  @override
  String get apiKeyIntro =>
      'Cole a X-Api-Key gerada para este desafio. Ela fica guardada no armazenamento seguro do aparelho.';

  @override
  String get showKey => 'Mostrar chave';

  @override
  String get hideKey => 'Ocultar chave';

  @override
  String get enterApiKey => 'Informe a API key';

  @override
  String get saveKey => 'Salvar chave';

  @override
  String get backToLogin => 'Voltar ao login';

  @override
  String get orders => 'Pedidos';

  @override
  String get newOrder => 'Novo pedido';

  @override
  String get editOrder => 'Editar pedido';

  @override
  String get filterAll => 'Todos';

  @override
  String get statusDraft => 'Rascunho';

  @override
  String get statusSent => 'Enviado';

  @override
  String get statusInvoiced => 'Faturado';

  @override
  String get syncSynced => 'Sincronizado';

  @override
  String get syncPending => 'Pendente';

  @override
  String get syncConflict => 'Conflito';

  @override
  String get today => 'Hoje';

  @override
  String get yesterday => 'Ontem';

  @override
  String get noOrdersYet => 'Nenhum pedido ainda.';

  @override
  String noOrdersWithStatus(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'draft': 'Nenhum pedido em rascunho.',
      'sent': 'Nenhum pedido enviado.',
      'invoiced': 'Nenhum pedido faturado.',
      'other': 'Nenhum pedido.',
    });
    return '$_temp0';
  }

  @override
  String get searchOrders => 'Buscar por cliente';

  @override
  String get clearSearch => 'Limpar busca';

  @override
  String noOrdersMatch(String query) {
    return 'Nenhum pedido de “$query” neste aparelho.';
  }

  @override
  String get loadingOrders => 'Carregando pedidos';

  @override
  String get tryAgain => 'Tentar de novo';

  @override
  String get ordersOffline =>
      'Sem conexão. Mostrando o que está salvo neste aparelho.';

  @override
  String get offlineTitle => 'Você está offline';

  @override
  String get offlineSaved => 'As alterações ficam salvas neste aparelho.';

  @override
  String ordersWaitingSync(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pedidos aguardando sincronização',
      one: '1 pedido aguardando sincronização',
    );
    return '$_temp0';
  }

  @override
  String offlineOrdersWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pedidos serão sincronizados quando a conexão voltar.',
      one: '1 pedido será sincronizado quando a conexão voltar.',
    );
    return '$_temp0';
  }

  @override
  String get order => 'Pedido';

  @override
  String get edit => 'Editar';

  @override
  String get orderNotFound => 'Pedido não encontrado.';

  @override
  String get orderLoadFailed => 'Não foi possível carregar este pedido.';

  @override
  String get saveFailed => 'Não foi possível salvar o pedido. Tente de novo.';

  @override
  String createdAt(String date) {
    return 'Criado em $date';
  }

  @override
  String get items => 'Itens';

  @override
  String get total => 'Total';

  @override
  String get notes => 'Observações';

  @override
  String get itemsLoading => 'Carregando itens…';

  @override
  String get itemsNotSaved =>
      'Os itens ainda não estão salvos neste aparelho. Conecte-se para carregá-los.';

  @override
  String get conflictNotice =>
      'O servidor tem uma versão diferente deste pedido. Suas alterações não foram enviadas.';

  @override
  String get reviewConflict => 'Revisar o conflito';

  @override
  String markAs(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'sent': 'Marcar como enviado',
      'invoiced': 'Marcar como faturado',
      'other': 'Marcar como rascunho',
    });
    return '$_temp0';
  }

  @override
  String markAsTitle(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'sent': 'Marcar como enviado?',
      'invoiced': 'Marcar como faturado?',
      'other': 'Marcar como rascunho?',
    });
    return '$_temp0';
  }

  @override
  String markAsConsequence(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'sent': 'Um pedido enviado não pode mais ser editado.',
      'invoiced': 'Um pedido faturado é definitivo.',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get cancel => 'Cancelar';

  @override
  String get customer => 'Cliente';

  @override
  String get product => 'Produto';

  @override
  String get quantityShort => 'Qtd';

  @override
  String get quantityMin => 'Mín. 1';

  @override
  String quantityMax(int max) {
    return 'Máx. $max';
  }

  @override
  String get decreaseQuantity => 'Diminuir quantidade';

  @override
  String get increaseQuantity => 'Aumentar quantidade';

  @override
  String get removeItem => 'Remover item';

  @override
  String get addItem => 'Adicionar item';

  @override
  String get estimatedTotal => 'Total estimado';

  @override
  String get pricesNote =>
      'Os preços vêm deste aparelho. O servidor define o total final.';

  @override
  String get save => 'Salvar';

  @override
  String get chooseCustomer => 'Escolha um cliente';

  @override
  String get chooseProduct => 'Escolha um produto';

  @override
  String get catalogMissing =>
      'Clientes e produtos ainda não estão neste aparelho. Conecte-se uma vez para baixá-los.';

  @override
  String get resolveConflict => 'Resolver conflito';

  @override
  String get conflictChanged =>
      'Este pedido mudou no servidor depois da sua última sincronização. Escolha qual versão manter.';

  @override
  String get conflictDeleted => 'Este pedido foi excluído no servidor.';

  @override
  String conflictLocked(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'draft': 'em rascunho',
      'sent': 'enviado',
      'invoiced': 'faturado',
      'other': 'fechado',
    });
    return 'O servidor não aceita mais a sua alteração: o pedido está $_temp0 lá. Só é possível ficar com a versão do servidor.';
  }

  @override
  String get yourVersion => 'Sua versão';

  @override
  String get serverVersion => 'Versão do servidor';

  @override
  String get fieldStatus => 'Status';

  @override
  String fieldDiffers(String field) {
    return '$field · difere';
  }

  @override
  String get keepMine => 'Manter a minha';

  @override
  String get useServerVersion => 'Usar a do servidor';

  @override
  String get discardMyOrder => 'Descartar meu pedido';

  @override
  String get useServerTitle => 'Usar a versão do servidor?';

  @override
  String get useServerMessage => 'Suas alterações neste pedido serão perdidas.';

  @override
  String get useServerAction => 'Usar a do servidor';

  @override
  String get discardTitle => 'Descartar este pedido?';

  @override
  String get discardMessage =>
      'Ele não existe mais no servidor. Sua cópia será removida.';

  @override
  String get discardAction => 'Descartar';

  @override
  String get conflictOffline =>
      'Conecte-se à internet para comparar com o servidor.';
}
