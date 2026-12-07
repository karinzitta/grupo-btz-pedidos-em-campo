import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_pt.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('pt'),
  ];

  /// No description provided for @splashCredentialsError.
  ///
  /// In en, this message translates to:
  /// **'Could not read the stored credentials.'**
  String get splashCredentialsError;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to see and edit your orders, even without a connection.'**
  String get loginSubtitle;

  /// No description provided for @changeApiKey.
  ///
  /// In en, this message translates to:
  /// **'Change API key'**
  String get changeApiKey;

  /// No description provided for @enterEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter your email'**
  String get enterEmail;

  /// No description provided for @enterPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get enterPassword;

  /// No description provided for @loginWrongCredentials.
  ///
  /// In en, this message translates to:
  /// **'Wrong email or password.'**
  String get loginWrongCredentials;

  /// No description provided for @loginOffline.
  ///
  /// In en, this message translates to:
  /// **'No connection. Signing in needs the internet.'**
  String get loginOffline;

  /// No description provided for @loginPendingChanges.
  ///
  /// In en, this message translates to:
  /// **'{email} still has changes on this device waiting to be sent. Sign in as that user to send them first.'**
  String loginPendingChanges(String email);

  /// No description provided for @tooManyAttempts.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again in a moment.'**
  String get tooManyAttempts;

  /// No description provided for @tooManyAttemptsWait.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again in {seconds}s.'**
  String tooManyAttemptsWait(int seconds);

  /// No description provided for @apiKey.
  ///
  /// In en, this message translates to:
  /// **'API key'**
  String get apiKey;

  /// No description provided for @apiKeyRejected.
  ///
  /// In en, this message translates to:
  /// **'The server rejected the saved API key. Enter a new one.'**
  String get apiKeyRejected;

  /// No description provided for @apiKeyIntro.
  ///
  /// In en, this message translates to:
  /// **'Paste the X-Api-Key issued for this challenge. It is kept in the device secure storage.'**
  String get apiKeyIntro;

  /// No description provided for @showKey.
  ///
  /// In en, this message translates to:
  /// **'Show key'**
  String get showKey;

  /// No description provided for @hideKey.
  ///
  /// In en, this message translates to:
  /// **'Hide key'**
  String get hideKey;

  /// No description provided for @enterApiKey.
  ///
  /// In en, this message translates to:
  /// **'Enter the API key'**
  String get enterApiKey;

  /// No description provided for @saveKey.
  ///
  /// In en, this message translates to:
  /// **'Save key'**
  String get saveKey;

  /// No description provided for @backToLogin.
  ///
  /// In en, this message translates to:
  /// **'Back to login'**
  String get backToLogin;

  /// No description provided for @orders.
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get orders;

  /// No description provided for @newOrder.
  ///
  /// In en, this message translates to:
  /// **'New order'**
  String get newOrder;

  /// No description provided for @editOrder.
  ///
  /// In en, this message translates to:
  /// **'Edit order'**
  String get editOrder;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @statusDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get statusDraft;

  /// No description provided for @statusSent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get statusSent;

  /// No description provided for @statusInvoiced.
  ///
  /// In en, this message translates to:
  /// **'Invoiced'**
  String get statusInvoiced;

  /// No description provided for @syncSynced.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get syncSynced;

  /// No description provided for @syncPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get syncPending;

  /// No description provided for @syncConflict.
  ///
  /// In en, this message translates to:
  /// **'Conflict'**
  String get syncConflict;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @noOrdersYet.
  ///
  /// In en, this message translates to:
  /// **'No orders yet.'**
  String get noOrdersYet;

  /// No description provided for @noOrdersWithStatus.
  ///
  /// In en, this message translates to:
  /// **'{status, select, draft{No draft orders.} sent{No sent orders.} invoiced{No invoiced orders.} other{No orders.}}'**
  String noOrdersWithStatus(String status);

  /// No description provided for @searchOrders.
  ///
  /// In en, this message translates to:
  /// **'Search by customer'**
  String get searchOrders;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @noOrdersMatch.
  ///
  /// In en, this message translates to:
  /// **'No orders match “{query}” on this device.'**
  String noOrdersMatch(String query);

  /// No description provided for @loadingOrders.
  ///
  /// In en, this message translates to:
  /// **'Loading orders'**
  String get loadingOrders;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @ordersOffline.
  ///
  /// In en, this message translates to:
  /// **'No connection. Showing what is saved on this device.'**
  String get ordersOffline;

  /// No description provided for @offlineTitle.
  ///
  /// In en, this message translates to:
  /// **'You are offline'**
  String get offlineTitle;

  /// No description provided for @offlineSaved.
  ///
  /// In en, this message translates to:
  /// **'Changes are saved on this device.'**
  String get offlineSaved;

  /// No description provided for @ordersWaitingSync.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 order waiting to sync} other{{count} orders waiting to sync}}'**
  String ordersWaitingSync(int count);

  /// No description provided for @offlineOrdersWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 order will sync when you are back online.} other{{count} orders will sync when you are back online.}}'**
  String offlineOrdersWaiting(int count);

  /// No description provided for @order.
  ///
  /// In en, this message translates to:
  /// **'Order'**
  String get order;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @orderNotFound.
  ///
  /// In en, this message translates to:
  /// **'Order not found.'**
  String get orderNotFound;

  /// No description provided for @orderLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load this order.'**
  String get orderLoadFailed;

  /// No description provided for @saveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the order. Try again.'**
  String get saveFailed;

  /// No description provided for @createdAt.
  ///
  /// In en, this message translates to:
  /// **'Created {date}'**
  String createdAt(String date);

  /// No description provided for @items.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get items;

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notes;

  /// No description provided for @itemsLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading items…'**
  String get itemsLoading;

  /// No description provided for @itemsNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Items are not saved on this device yet. Connect to load them.'**
  String get itemsNotSaved;

  /// No description provided for @conflictNotice.
  ///
  /// In en, this message translates to:
  /// **'The server has a different version of this order. Your changes have not been sent.'**
  String get conflictNotice;

  /// No description provided for @reviewConflict.
  ///
  /// In en, this message translates to:
  /// **'Review the conflict'**
  String get reviewConflict;

  /// No description provided for @markAs.
  ///
  /// In en, this message translates to:
  /// **'{status, select, sent{Mark as sent} invoiced{Mark as invoiced} other{Mark as draft}}'**
  String markAs(String status);

  /// No description provided for @markAsTitle.
  ///
  /// In en, this message translates to:
  /// **'{status, select, sent{Mark as sent?} invoiced{Mark as invoiced?} other{Mark as draft?}}'**
  String markAsTitle(String status);

  /// No description provided for @markAsConsequence.
  ///
  /// In en, this message translates to:
  /// **'{status, select, sent{A sent order can no longer be edited.} invoiced{An invoiced order is final.} other{}}'**
  String markAsConsequence(String status);

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @customer.
  ///
  /// In en, this message translates to:
  /// **'Customer'**
  String get customer;

  /// No description provided for @product.
  ///
  /// In en, this message translates to:
  /// **'Product'**
  String get product;

  /// No description provided for @quantityShort.
  ///
  /// In en, this message translates to:
  /// **'Qty'**
  String get quantityShort;

  /// No description provided for @quantityMin.
  ///
  /// In en, this message translates to:
  /// **'Min 1'**
  String get quantityMin;

  /// No description provided for @quantityMax.
  ///
  /// In en, this message translates to:
  /// **'Max {max}'**
  String quantityMax(int max);

  /// No description provided for @decreaseQuantity.
  ///
  /// In en, this message translates to:
  /// **'Decrease quantity'**
  String get decreaseQuantity;

  /// No description provided for @increaseQuantity.
  ///
  /// In en, this message translates to:
  /// **'Increase quantity'**
  String get increaseQuantity;

  /// No description provided for @removeItem.
  ///
  /// In en, this message translates to:
  /// **'Remove item'**
  String get removeItem;

  /// No description provided for @addItem.
  ///
  /// In en, this message translates to:
  /// **'Add item'**
  String get addItem;

  /// No description provided for @estimatedTotal.
  ///
  /// In en, this message translates to:
  /// **'Estimated total'**
  String get estimatedTotal;

  /// No description provided for @pricesNote.
  ///
  /// In en, this message translates to:
  /// **'Prices come from this device. The server sets the final total.'**
  String get pricesNote;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @chooseCustomer.
  ///
  /// In en, this message translates to:
  /// **'Choose a customer'**
  String get chooseCustomer;

  /// No description provided for @chooseProduct.
  ///
  /// In en, this message translates to:
  /// **'Choose a product'**
  String get chooseProduct;

  /// No description provided for @catalogMissing.
  ///
  /// In en, this message translates to:
  /// **'Customers and products are not on this device yet. Connect once to download them.'**
  String get catalogMissing;

  /// No description provided for @resolveConflict.
  ///
  /// In en, this message translates to:
  /// **'Resolve conflict'**
  String get resolveConflict;

  /// No description provided for @conflictChanged.
  ///
  /// In en, this message translates to:
  /// **'This order changed on the server after you last synced it. Choose which version to keep.'**
  String get conflictChanged;

  /// No description provided for @conflictDeleted.
  ///
  /// In en, this message translates to:
  /// **'This order was deleted on the server.'**
  String get conflictDeleted;

  /// No description provided for @conflictLocked.
  ///
  /// In en, this message translates to:
  /// **'The server does not accept your change any more: the order is {status, select, draft{draft} sent{sent} invoiced{invoiced} other{closed}} there. You can only take the server\'s version.'**
  String conflictLocked(String status);

  /// No description provided for @yourVersion.
  ///
  /// In en, this message translates to:
  /// **'Your version'**
  String get yourVersion;

  /// No description provided for @serverVersion.
  ///
  /// In en, this message translates to:
  /// **'Server version'**
  String get serverVersion;

  /// No description provided for @fieldStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get fieldStatus;

  /// No description provided for @fieldDiffers.
  ///
  /// In en, this message translates to:
  /// **'{field} · differs'**
  String fieldDiffers(String field);

  /// No description provided for @keepMine.
  ///
  /// In en, this message translates to:
  /// **'Keep mine'**
  String get keepMine;

  /// No description provided for @useServerVersion.
  ///
  /// In en, this message translates to:
  /// **'Use the server version'**
  String get useServerVersion;

  /// No description provided for @discardMyOrder.
  ///
  /// In en, this message translates to:
  /// **'Discard my order'**
  String get discardMyOrder;

  /// No description provided for @useServerTitle.
  ///
  /// In en, this message translates to:
  /// **'Use the server version?'**
  String get useServerTitle;

  /// No description provided for @useServerMessage.
  ///
  /// In en, this message translates to:
  /// **'Your changes to this order will be lost.'**
  String get useServerMessage;

  /// No description provided for @useServerAction.
  ///
  /// In en, this message translates to:
  /// **'Use server version'**
  String get useServerAction;

  /// No description provided for @discardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard this order?'**
  String get discardTitle;

  /// No description provided for @discardMessage.
  ///
  /// In en, this message translates to:
  /// **'It no longer exists on the server. Your copy will be removed.'**
  String get discardMessage;

  /// No description provided for @discardAction.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discardAction;

  /// No description provided for @conflictOffline.
  ///
  /// In en, this message translates to:
  /// **'Connect to the internet to compare with the server.'**
  String get conflictOffline;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'pt'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
