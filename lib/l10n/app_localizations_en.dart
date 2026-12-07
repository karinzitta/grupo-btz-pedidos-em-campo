// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get splashCredentialsError => 'Could not read the stored credentials.';

  @override
  String get account => 'Account';

  @override
  String get language => 'Language';

  @override
  String get signOut => 'Sign out';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get signIn => 'Sign in';

  @override
  String get loginSubtitle =>
      'Sign in to see and edit your orders, even without a connection.';

  @override
  String get changeApiKey => 'Change API key';

  @override
  String get enterEmail => 'Enter your email';

  @override
  String get enterPassword => 'Enter your password';

  @override
  String get loginWrongCredentials => 'Wrong email or password.';

  @override
  String get loginOffline => 'No connection. Signing in needs the internet.';

  @override
  String loginPendingChanges(String email) {
    return '$email still has changes on this device waiting to be sent. Sign in as that user to send them first.';
  }

  @override
  String get tooManyAttempts => 'Too many attempts. Try again in a moment.';

  @override
  String tooManyAttemptsWait(int seconds) {
    return 'Too many attempts. Try again in ${seconds}s.';
  }

  @override
  String get apiKey => 'API key';

  @override
  String get apiKeyRejected =>
      'The server rejected the saved API key. Enter a new one.';

  @override
  String get apiKeyIntro =>
      'Paste the X-Api-Key issued for this challenge. It is kept in the device secure storage.';

  @override
  String get showKey => 'Show key';

  @override
  String get hideKey => 'Hide key';

  @override
  String get enterApiKey => 'Enter the API key';

  @override
  String get saveKey => 'Save key';

  @override
  String get backToLogin => 'Back to login';

  @override
  String get orders => 'Orders';

  @override
  String get newOrder => 'New order';

  @override
  String get editOrder => 'Edit order';

  @override
  String get filterAll => 'All';

  @override
  String get statusDraft => 'Draft';

  @override
  String get statusSent => 'Sent';

  @override
  String get statusInvoiced => 'Invoiced';

  @override
  String get syncSynced => 'Synced';

  @override
  String get syncPending => 'Pending';

  @override
  String get syncConflict => 'Conflict';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get noOrdersYet => 'No orders yet.';

  @override
  String noOrdersWithStatus(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'draft': 'No draft orders.',
      'sent': 'No sent orders.',
      'invoiced': 'No invoiced orders.',
      'other': 'No orders.',
    });
    return '$_temp0';
  }

  @override
  String get searchOrders => 'Search by customer';

  @override
  String get clearSearch => 'Clear search';

  @override
  String noOrdersMatch(String query) {
    return 'No orders match “$query” on this device.';
  }

  @override
  String get loadingOrders => 'Loading orders';

  @override
  String get tryAgain => 'Try again';

  @override
  String get ordersOffline =>
      'No connection. Showing what is saved on this device.';

  @override
  String get offlineTitle => 'You are offline';

  @override
  String get offlineSaved => 'Changes are saved on this device.';

  @override
  String ordersWaitingSync(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count orders waiting to sync',
      one: '1 order waiting to sync',
    );
    return '$_temp0';
  }

  @override
  String offlineOrdersWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count orders will sync when you are back online.',
      one: '1 order will sync when you are back online.',
    );
    return '$_temp0';
  }

  @override
  String get order => 'Order';

  @override
  String get edit => 'Edit';

  @override
  String get orderNotFound => 'Order not found.';

  @override
  String get orderLoadFailed => 'Could not load this order.';

  @override
  String get saveFailed => 'Could not save the order. Try again.';

  @override
  String createdAt(String date) {
    return 'Created $date';
  }

  @override
  String get items => 'Items';

  @override
  String get total => 'Total';

  @override
  String get notes => 'Notes';

  @override
  String get itemsLoading => 'Loading items…';

  @override
  String get itemsNotSaved =>
      'Items are not saved on this device yet. Connect to load them.';

  @override
  String get conflictNotice =>
      'The server has a different version of this order. Your changes have not been sent.';

  @override
  String get reviewConflict => 'Review the conflict';

  @override
  String markAs(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'sent': 'Mark as sent',
      'invoiced': 'Mark as invoiced',
      'other': 'Mark as draft',
    });
    return '$_temp0';
  }

  @override
  String markAsTitle(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'sent': 'Mark as sent?',
      'invoiced': 'Mark as invoiced?',
      'other': 'Mark as draft?',
    });
    return '$_temp0';
  }

  @override
  String markAsConsequence(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'sent': 'A sent order can no longer be edited.',
      'invoiced': 'An invoiced order is final.',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get cancel => 'Cancel';

  @override
  String get customer => 'Customer';

  @override
  String get product => 'Product';

  @override
  String get quantityShort => 'Qty';

  @override
  String get quantityMin => 'Min 1';

  @override
  String quantityMax(int max) {
    return 'Max $max';
  }

  @override
  String get decreaseQuantity => 'Decrease quantity';

  @override
  String get increaseQuantity => 'Increase quantity';

  @override
  String get removeItem => 'Remove item';

  @override
  String get addItem => 'Add item';

  @override
  String get estimatedTotal => 'Estimated total';

  @override
  String get pricesNote =>
      'Prices come from this device. The server sets the final total.';

  @override
  String get save => 'Save';

  @override
  String get chooseCustomer => 'Choose a customer';

  @override
  String get chooseProduct => 'Choose a product';

  @override
  String get catalogMissing =>
      'Customers and products are not on this device yet. Connect once to download them.';

  @override
  String get resolveConflict => 'Resolve conflict';

  @override
  String get conflictChanged =>
      'This order changed on the server after you last synced it. Choose which version to keep.';

  @override
  String get conflictDeleted => 'This order was deleted on the server.';

  @override
  String conflictLocked(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'draft': 'draft',
      'sent': 'sent',
      'invoiced': 'invoiced',
      'other': 'closed',
    });
    return 'The server does not accept your change any more: the order is $_temp0 there. You can only take the server\'s version.';
  }

  @override
  String get yourVersion => 'Your version';

  @override
  String get serverVersion => 'Server version';

  @override
  String get fieldStatus => 'Status';

  @override
  String fieldDiffers(String field) {
    return '$field · differs';
  }

  @override
  String get keepMine => 'Keep mine';

  @override
  String get useServerVersion => 'Use the server version';

  @override
  String get discardMyOrder => 'Discard my order';

  @override
  String get useServerTitle => 'Use the server version?';

  @override
  String get useServerMessage => 'Your changes to this order will be lost.';

  @override
  String get useServerAction => 'Use server version';

  @override
  String get discardTitle => 'Discard this order?';

  @override
  String get discardMessage =>
      'It no longer exists on the server. Your copy will be removed.';

  @override
  String get discardAction => 'Discard';

  @override
  String get conflictOffline =>
      'Connect to the internet to compare with the server.';
}
