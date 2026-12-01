import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_de.dart';
import 'app_localizations_el.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_id.dart';
import 'app_localizations_it.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_nl.dart';
import 'app_localizations_pl.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_ru.dart';
import 'app_localizations_sv.dart';
import 'app_localizations_th.dart';
import 'app_localizations_tr.dart';
import 'app_localizations_vi.dart';
import 'app_localizations_zh.dart';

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

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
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
    Locale('ar'),
    Locale('de'),
    Locale('el'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('hi'),
    Locale('id'),
    Locale('it'),
    Locale('ja'),
    Locale('ko'),
    Locale('nl'),
    Locale('pl'),
    Locale('pt'),
    Locale('ru'),
    Locale('sv'),
    Locale('th'),
    Locale('tr'),
    Locale('vi'),
    Locale('zh'),
  ];

  /// The title of the application
  ///
  /// In en, this message translates to:
  /// **'PackBuddy'**
  String get appName;

  /// Welcome message shown on the dashboard
  ///
  /// In en, this message translates to:
  /// **'Welcome to PackBuddy'**
  String get welcome;

  /// Subtitle underneath the welcome message
  ///
  /// In en, this message translates to:
  /// **'Minimalist, offline-first travel assistant & budget manager'**
  String get welcomeSubtitle;

  /// Label for budget feature
  ///
  /// In en, this message translates to:
  /// **'Budget'**
  String get budget;

  /// Description of budget feature
  ///
  /// In en, this message translates to:
  /// **'Multi-currency travel expense tracking'**
  String get budgetDescription;

  /// Label for document vault feature
  ///
  /// In en, this message translates to:
  /// **'Secure Vault'**
  String get vault;

  /// Description of vault feature
  ///
  /// In en, this message translates to:
  /// **'Passports, tickets and booking vouchers'**
  String get vaultDescription;

  /// Label for settings feature
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// Description of settings feature
  ///
  /// In en, this message translates to:
  /// **'Preferences, backup and sync configuration'**
  String get settingsDescription;

  /// Badge showing offline-first readiness
  ///
  /// In en, this message translates to:
  /// **'Offline Ready'**
  String get offlineReady;

  /// Badge showing two-way sync readiness
  ///
  /// In en, this message translates to:
  /// **'Two-Way Cloud Sync'**
  String get syncReady;

  /// Status text while synchronizing
  ///
  /// In en, this message translates to:
  /// **'Syncing...'**
  String get syncInProgress;

  /// Status text when synchronization is up to date
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get syncUpToDate;

  /// Status text when synchronization failed
  ///
  /// In en, this message translates to:
  /// **'Sync Failed'**
  String get syncFailed;

  /// Badge showing multi-currency feature
  ///
  /// In en, this message translates to:
  /// **'Multi-Currency'**
  String get multiCurrency;

  /// Header for trips screen
  ///
  /// In en, this message translates to:
  /// **'Trips'**
  String get trips;

  /// Button to add a new trip
  ///
  /// In en, this message translates to:
  /// **'Add Trip'**
  String get addTrip;

  /// Input field label for trip title
  ///
  /// In en, this message translates to:
  /// **'Trip Name'**
  String get tripName;

  /// Input field label for destination
  ///
  /// In en, this message translates to:
  /// **'Destination'**
  String get destination;

  /// Remaining budget label
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get remaining;

  /// Total spent amount label
  ///
  /// In en, this message translates to:
  /// **'Spent'**
  String get spent;

  /// Button to add an expense
  ///
  /// In en, this message translates to:
  /// **'Add Expense'**
  String get addExpense;

  /// Expense amount field label
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amount;

  /// Expense category dropdown label
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// Food category label
  ///
  /// In en, this message translates to:
  /// **'Food & Dining'**
  String get food;

  /// Transportation category label
  ///
  /// In en, this message translates to:
  /// **'Transportation'**
  String get transport;

  /// Accommodation category label
  ///
  /// In en, this message translates to:
  /// **'Accommodation'**
  String get accommodation;

  /// Entertainment category label
  ///
  /// In en, this message translates to:
  /// **'Entertainment'**
  String get entertainment;

  /// Other category label
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get other;

  /// Save button label
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// Cancel button label
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// Date label
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// Start date label
  ///
  /// In en, this message translates to:
  /// **'Start Date'**
  String get startDate;

  /// End date label
  ///
  /// In en, this message translates to:
  /// **'End Date'**
  String get endDate;

  /// Message when trips list is empty
  ///
  /// In en, this message translates to:
  /// **'No trips planned yet'**
  String get noTripsYet;

  /// Subtitle when trips list is empty
  ///
  /// In en, this message translates to:
  /// **'Tap the button below to add your first journey'**
  String get noTripsSubtitle;

  /// Message when expenses list is empty
  ///
  /// In en, this message translates to:
  /// **'No expenses recorded yet'**
  String get noExpensesYet;

  /// Subtitle when expenses list is empty
  ///
  /// In en, this message translates to:
  /// **'Track your spendings by adding an expense'**
  String get noExpensesSubtitle;

  /// Delete trip action
  ///
  /// In en, this message translates to:
  /// **'Delete Trip'**
  String get deleteTrip;

  /// Confirmation message when deleting trip
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this trip?'**
  String get deleteTripConfirm;

  /// Delete expense action
  ///
  /// In en, this message translates to:
  /// **'Delete Expense'**
  String get deleteExpense;

  /// Add document button label
  ///
  /// In en, this message translates to:
  /// **'Add Document'**
  String get addDocument;

  /// Document name input label
  ///
  /// In en, this message translates to:
  /// **'Document Name'**
  String get documentName;

  /// Passport category label
  ///
  /// In en, this message translates to:
  /// **'Passport'**
  String get passport;

  /// Ticket category label
  ///
  /// In en, this message translates to:
  /// **'Ticket'**
  String get ticket;

  /// Booking voucher category label
  ///
  /// In en, this message translates to:
  /// **'Booking Voucher'**
  String get booking;

  /// Camera picker button
  ///
  /// In en, this message translates to:
  /// **'Take Photo'**
  String get camera;

  /// Gallery picker button
  ///
  /// In en, this message translates to:
  /// **'Choose from Gallery'**
  String get gallery;

  /// View document title
  ///
  /// In en, this message translates to:
  /// **'View Document'**
  String get viewDocument;

  /// Message when vault is empty
  ///
  /// In en, this message translates to:
  /// **'No documents saved yet'**
  String get noDocumentsYet;

  /// Subtitle when vault is empty
  ///
  /// In en, this message translates to:
  /// **'Securely store your passports, tickets and reservations'**
  String get noDocumentsSubtitle;

  /// Delete document action
  ///
  /// In en, this message translates to:
  /// **'Delete Document'**
  String get deleteDocument;

  /// Confirmation message when deleting document
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this document?'**
  String get deleteDocumentConfirm;

  /// Theme settings label
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// System default theme option
  ///
  /// In en, this message translates to:
  /// **'System Default'**
  String get themeSystem;

  /// Light theme option
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// Dark theme option
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// Language settings label
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// Manual sync button label
  ///
  /// In en, this message translates to:
  /// **'Sync Now'**
  String get syncNow;

  /// Last sync time label
  ///
  /// In en, this message translates to:
  /// **'Last Sync'**
  String get lastSync;

  /// Upgrade to Pro banner text
  ///
  /// In en, this message translates to:
  /// **'Upgrade to PackBuddy Pro'**
  String get upgradeToPro;

  /// Pro badge label
  ///
  /// In en, this message translates to:
  /// **'PRO'**
  String get proBadge;

  /// Paywall title
  ///
  /// In en, this message translates to:
  /// **'PackBuddy Pro'**
  String get proTitle;

  /// Paywall subtitle
  ///
  /// In en, this message translates to:
  /// **'Unlock limitless travel and ultimate peace of mind'**
  String get proSubtitle;

  /// Pro paywall and entitlement string for proFeature1
  ///
  /// In en, this message translates to:
  /// **'Unlimited Trips & Active Journeys'**
  String get proFeature1;

  /// Pro paywall and entitlement string for proFeature2
  ///
  /// In en, this message translates to:
  /// **'Unlimited Document Vault & 5 GB Cloud Storage'**
  String get proFeature2;

  /// Pro paywall and entitlement string for proFeature3
  ///
  /// In en, this message translates to:
  /// **'All 16 Map Story Themes & 7 Premium Layouts'**
  String get proFeature3;

  /// Monthly subscription label
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get monthly;

  /// Annual subscription label
  ///
  /// In en, this message translates to:
  /// **'Annual'**
  String get annual;

  /// Annual discount badge
  ///
  /// In en, this message translates to:
  /// **'Save 58%'**
  String get annualSave;

  /// Subscription button label
  ///
  /// In en, this message translates to:
  /// **'Continue with Pro'**
  String get subscribeNow;

  /// Purchase success message
  ///
  /// In en, this message translates to:
  /// **'Welcome to PackBuddy Pro!'**
  String get purchaseSuccess;

  /// Phase status indicator
  ///
  /// In en, this message translates to:
  /// **'Phase 5: Full Product & 20 Languages Ready'**
  String get architecturePhase;

  /// Morning greeting
  ///
  /// In en, this message translates to:
  /// **'Good morning, Traveler ☀️'**
  String get goodMorning;

  /// Afternoon greeting
  ///
  /// In en, this message translates to:
  /// **'Good afternoon, Traveler ✈️'**
  String get goodAfternoon;

  /// Evening greeting
  ///
  /// In en, this message translates to:
  /// **'Good evening, Traveler 🌙'**
  String get goodEvening;

  /// All category filter
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allCategories;

  /// Clothing category
  ///
  /// In en, this message translates to:
  /// **'Clothing'**
  String get categoryClothing;

  /// Electronics category
  ///
  /// In en, this message translates to:
  /// **'Electronics'**
  String get categoryElectronics;

  /// Toiletries category
  ///
  /// In en, this message translates to:
  /// **'Toiletries'**
  String get categoryToiletries;

  /// Documents category
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get categoryDocuments;

  /// Accessories category
  ///
  /// In en, this message translates to:
  /// **'Accessories'**
  String get categoryAccessories;

  /// Item deleted snackbar label
  ///
  /// In en, this message translates to:
  /// **'deleted'**
  String get deleted;

  /// Undo action label
  ///
  /// In en, this message translates to:
  /// **'UNDO'**
  String get undo;

  /// Luggage checklist screen title
  ///
  /// In en, this message translates to:
  /// **'Luggage & Checklist'**
  String get luggageAndChecklist;

  /// Packing templates label
  ///
  /// In en, this message translates to:
  /// **'Smart Packing Templates'**
  String get smartPackingTemplates;

  /// Airline baggage guide title
  ///
  /// In en, this message translates to:
  /// **'Airline Baggage Guide'**
  String get airlineBaggageGuide;

  /// Vault locked status
  ///
  /// In en, this message translates to:
  /// **'Vault is Locked'**
  String get vaultLocked;

  /// Unlock vault action
  ///
  /// In en, this message translates to:
  /// **'Unlock Vault'**
  String get unlockVault;

  /// Security settings section
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get security;

  /// Upcoming trip badge
  ///
  /// In en, this message translates to:
  /// **'Upcoming Route'**
  String get upcomingRoute;

  /// Ongoing trip badge
  ///
  /// In en, this message translates to:
  /// **'Ongoing Trip'**
  String get ongoingTrip;

  /// Offline vault stat label
  ///
  /// In en, this message translates to:
  /// **'Offline Vault'**
  String get offlineVault;

  /// Empty items state
  ///
  /// In en, this message translates to:
  /// **'No items added yet'**
  String get noItemsYet;

  /// Items packed status
  ///
  /// In en, this message translates to:
  /// **'items ready'**
  String get itemsReady;

  /// Empty list badge
  ///
  /// In en, this message translates to:
  /// **'EMPTY LIST'**
  String get listEmpty;

  /// Quick actions section header
  ///
  /// In en, this message translates to:
  /// **'QUICK ACTIONS'**
  String get quickActions;

  /// Add packing item button
  ///
  /// In en, this message translates to:
  /// **'Add Item'**
  String get addItem;

  /// Recent items section header
  ///
  /// In en, this message translates to:
  /// **'RECENTLY ADDED ITEMS'**
  String get recentlyAdded;

  /// Travel assistant section header
  ///
  /// In en, this message translates to:
  /// **'TRAVEL ASSISTANT'**
  String get travelAssistant;

  /// View all items link
  ///
  /// In en, this message translates to:
  /// **'View All'**
  String get viewAll;

  /// Notification snackbar
  ///
  /// In en, this message translates to:
  /// **'All notifications are up to date.'**
  String get allNotificationsUpToDate;

  /// Empty trips banner subtitle
  ///
  /// In en, this message translates to:
  /// **'Create your first route and budget now.'**
  String get createFirstTrip;

  /// Edit trip sheet title
  ///
  /// In en, this message translates to:
  /// **'Edit Trip'**
  String get editTrip;

  /// Edit expense sheet title
  ///
  /// In en, this message translates to:
  /// **'Edit Expense'**
  String get editExpense;

  /// Expense title input label
  ///
  /// In en, this message translates to:
  /// **'Expense / Transaction Title'**
  String get expenseTitle;

  /// Expense title input hint
  ///
  /// In en, this message translates to:
  /// **'e.g. Dinner, Metro Ticket, Coffee...'**
  String get expenseTitleHint;

  /// Expense title validator error
  ///
  /// In en, this message translates to:
  /// **'Please enter an expense or transaction title'**
  String get pleaseEnterExpenseTitle;

  /// Custom category input label
  ///
  /// In en, this message translates to:
  /// **'Custom Category Name'**
  String get customCategoryName;

  /// Custom category input hint
  ///
  /// In en, this message translates to:
  /// **'e.g. Souvenir, Tip, Museum, Visa, Gas...'**
  String get customCategoryHint;

  /// Custom category validator error
  ///
  /// In en, this message translates to:
  /// **'Please enter custom category name'**
  String get pleaseEnterCustomCategory;

  /// Payment method header
  ///
  /// In en, this message translates to:
  /// **'Payment Method'**
  String get paymentMethod;

  /// Cash payment option
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get cash;

  /// Credit card payment option
  ///
  /// In en, this message translates to:
  /// **'Credit Card'**
  String get creditCard;

  /// Debit card payment option
  ///
  /// In en, this message translates to:
  /// **'Debit Card'**
  String get debitCard;

  /// Online payment option
  ///
  /// In en, this message translates to:
  /// **'Online Payment'**
  String get onlinePayment;

  /// Custom transport option
  ///
  /// In en, this message translates to:
  /// **'Custom Transport'**
  String get customTransport;

  /// Add custom transport button
  ///
  /// In en, this message translates to:
  /// **'+ Custom Transport'**
  String get addCustomTransport;

  /// Itinerary stops label
  ///
  /// In en, this message translates to:
  /// **'Itinerary Stops'**
  String get itineraryStops;

  /// Destination field hint
  ///
  /// In en, this message translates to:
  /// **'Destination city or country'**
  String get destinationHint;

  /// Luggage & checklist tooltip
  ///
  /// In en, this message translates to:
  /// **'Luggage & Checklist'**
  String get baggageAndChecklist;

  /// Travel documents tooltip
  ///
  /// In en, this message translates to:
  /// **'Travel Documents'**
  String get travelDocuments;

  /// Currency sync banner
  ///
  /// In en, this message translates to:
  /// **'Exchange rates automatically synchronized'**
  String get currencySynced;

  /// Offline rates banner
  ///
  /// In en, this message translates to:
  /// **'Offline reference rates active (Auto-syncs online)'**
  String get offlineRatesActive;

  /// Vault pin setup description
  ///
  /// In en, this message translates to:
  /// **'Create a 4-digit PIN code to keep your documents secure.'**
  String get createPinToProtect;

  /// Vault pin setup button
  ///
  /// In en, this message translates to:
  /// **'Create PIN & Protect'**
  String get createPinAndProtect;

  /// Skip pin button
  ///
  /// In en, this message translates to:
  /// **'Continue Unlocked for Now'**
  String get continueUnlocked;

  /// Vault settings pin change title
  ///
  /// In en, this message translates to:
  /// **'Change or Remove PIN Code'**
  String get changeOrRemovePin;

  /// Vault settings pin set title
  ///
  /// In en, this message translates to:
  /// **'Set Vault PIN Code'**
  String get setVaultPin;

  /// Boarding pass category
  ///
  /// In en, this message translates to:
  /// **'Boarding Pass & Travel Pass'**
  String get boardingPassAndPass;

  /// Vault encryption badge
  ///
  /// In en, this message translates to:
  /// **'Offline & Encrypted'**
  String get offlineAndEncrypted;

  /// Search items button
  ///
  /// In en, this message translates to:
  /// **'Search items'**
  String get searchItems;

  /// Close search button
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get closeSearch;

  /// Templates button
  ///
  /// In en, this message translates to:
  /// **'Ready Templates'**
  String get readyTemplates;

  /// Search field hint
  ///
  /// In en, this message translates to:
  /// **'Search item name or tag (e.g. carry-on, headphones)...'**
  String get searchItemsHint;

  /// Empty search results message
  ///
  /// In en, this message translates to:
  /// **'No matching items found'**
  String get noMatchingItems;

  /// Empty checklist message
  ///
  /// In en, this message translates to:
  /// **'Checklist is empty'**
  String get checklistEmpty;

  /// Empty checklist subtitle
  ///
  /// In en, this message translates to:
  /// **'Add your first item for your trip'**
  String get addFirstItem;

  /// Checklist completion status
  ///
  /// In en, this message translates to:
  /// **'completed'**
  String get completed;

  /// Budget limit field label
  ///
  /// In en, this message translates to:
  /// **'Budget Limit'**
  String get budgetLimit;

  /// Change action label
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get change;

  /// Set action label
  ///
  /// In en, this message translates to:
  /// **'Set'**
  String get set;

  /// Notifications button tooltip
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// Plan trip button
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get plan;

  /// Checklist preparing status
  ///
  /// In en, this message translates to:
  /// **'PREPARING'**
  String get preparing;

  /// Trips planned counter label
  ///
  /// In en, this message translates to:
  /// **'trips planned'**
  String get tripsPlanned;

  /// Documents saved counter label
  ///
  /// In en, this message translates to:
  /// **'saved documents & tickets'**
  String get documentsSaved;

  /// Standard luggage limit note
  ///
  /// In en, this message translates to:
  /// **'Standard Limit: Cabin 8 kg • Checked 20-23 kg'**
  String get standardBaggageLimitNote;

  /// Airline baggage limits button
  ///
  /// In en, this message translates to:
  /// **'Airline Limits'**
  String get airlineBaggageLimits;

  /// Compartment breakdown title
  ///
  /// In en, this message translates to:
  /// **'Compartment Breakdown'**
  String get compartmentBreakdown;

  /// Smart packing tip banner
  ///
  /// In en, this message translates to:
  /// **'Tip: Rolling clothes instead of folding them saves 30% space.'**
  String get packingTip;

  /// Empty search subtitle
  ///
  /// In en, this message translates to:
  /// **'Try a different keyword or category'**
  String get tryDifferentKeyword;

  /// Luggage guide title
  ///
  /// In en, this message translates to:
  /// **'Luggage Preparation & Baggage Guide'**
  String get luggagePreparationGuide;

  /// Digital wallet payment method
  ///
  /// In en, this message translates to:
  /// **'Digital Wallet'**
  String get digitalWallet;

  /// Flight transport mode
  ///
  /// In en, this message translates to:
  /// **'Flight'**
  String get flight;

  /// High-speed train transport mode
  ///
  /// In en, this message translates to:
  /// **'High-Speed Train'**
  String get bulletTrain;

  /// Train transport mode
  ///
  /// In en, this message translates to:
  /// **'Train'**
  String get train;

  /// Car transport mode
  ///
  /// In en, this message translates to:
  /// **'Car / Rental'**
  String get car;

  /// Bus transport mode
  ///
  /// In en, this message translates to:
  /// **'Bus'**
  String get bus;

  /// Ferry transport mode
  ///
  /// In en, this message translates to:
  /// **'Ferry / Ship'**
  String get ferry;

  /// Motorcycle transport mode
  ///
  /// In en, this message translates to:
  /// **'Motorcycle'**
  String get motorcycle;

  /// Camper transport mode
  ///
  /// In en, this message translates to:
  /// **'Camper / RV'**
  String get camper;

  /// Bicycle transport mode
  ///
  /// In en, this message translates to:
  /// **'Bicycle'**
  String get bicycle;

  /// Subway transport mode
  ///
  /// In en, this message translates to:
  /// **'Subway / Tram'**
  String get subway;

  /// Hiking transport mode
  ///
  /// In en, this message translates to:
  /// **'Hiking / Trekking'**
  String get hiking;

  /// Transport mode label
  ///
  /// In en, this message translates to:
  /// **'Transport Mode'**
  String get transportMode;

  /// Custom transport dialog title
  ///
  /// In en, this message translates to:
  /// **'Custom Transport Type'**
  String get customTransportType;

  /// Custom transport field label
  ///
  /// In en, this message translates to:
  /// **'Vehicle / Transport Mode'**
  String get customTransportVehicle;

  /// Custom transport field hint
  ///
  /// In en, this message translates to:
  /// **'e.g. Helicopter, Yacht, Cable Car, Safari...'**
  String get customTransportHint;

  /// Itinerary stop input hint
  ///
  /// In en, this message translates to:
  /// **'Enter city or stop (e.g. Paris, Rome, Tokyo)...'**
  String get cityOrStopHint;

  /// Itinerary stops header
  ///
  /// In en, this message translates to:
  /// **'Travel Route / Stops'**
  String get travelRouteOrStops;

  /// Add country button
  ///
  /// In en, this message translates to:
  /// **'Add Country'**
  String get addCountry;

  /// Trip name input hint
  ///
  /// In en, this message translates to:
  /// **'e.g. Italy Tour, Summer Vacation...'**
  String get tripNameHint;

  /// Trip notes field label
  ///
  /// In en, this message translates to:
  /// **'Trip Notes (Hotel, Reservation, Route...)'**
  String get tripNotesLabel;

  /// Trip notes field hint
  ///
  /// In en, this message translates to:
  /// **'e.g. Hotel check-in 14:00, don\'t forget passports...'**
  String get tripNotesHint;

  /// Change currency tooltip
  ///
  /// In en, this message translates to:
  /// **'Change Currency'**
  String get changeCurrency;

  /// Expense note field label
  ///
  /// In en, this message translates to:
  /// **'Expense Note (Details, Receipt No...)'**
  String get expenseNotesLabel;

  /// Expense note field hint
  ///
  /// In en, this message translates to:
  /// **'e.g. Dinner including tip...'**
  String get expenseNotesHint;

  /// Wrong PIN snackbar error
  ///
  /// In en, this message translates to:
  /// **'Incorrect PIN! Please try again.'**
  String get wrongPinTryAgain;

  /// 4-digit PIN input label
  ///
  /// In en, this message translates to:
  /// **'4-Digit PIN'**
  String get fourDigitPin;

  /// Save PIN and open vault button
  ///
  /// In en, this message translates to:
  /// **'Save & Unlock'**
  String get saveAndOpen;

  /// Vault lock subtitle when PIN is set
  ///
  /// In en, this message translates to:
  /// **'Enter your PIN code to access your passports and travel documents'**
  String get enterPinToUnlockVault;

  /// Vault lock subtitle when no PIN
  ///
  /// In en, this message translates to:
  /// **'Your vault is not yet protected with a PIN code'**
  String get vaultNotProtectedWithPin;

  /// Last completed trip badge
  ///
  /// In en, this message translates to:
  /// **'Last Trip'**
  String get lastTrip;

  /// OK dialog button
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// Custom prefix label
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get custom;

  /// Generic add button
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// Generic close button
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// Generic delete button
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// Generic edit button
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// Tickets category label
  ///
  /// In en, this message translates to:
  /// **'Tickets'**
  String get tickets;

  /// ID & Passport category label
  ///
  /// In en, this message translates to:
  /// **'ID & Passport'**
  String get idAndPassport;

  /// Health & Insurance category label
  ///
  /// In en, this message translates to:
  /// **'Health & Insurance'**
  String get healthAndInsurance;

  /// Other Documents category label
  ///
  /// In en, this message translates to:
  /// **'Other Documents'**
  String get otherDocuments;

  /// All Documents filter label
  ///
  /// In en, this message translates to:
  /// **'All Documents'**
  String get allDocuments;

  /// All Tickets filter label
  ///
  /// In en, this message translates to:
  /// **'All Tickets'**
  String get allTickets;

  /// Flight Tickets filter label
  ///
  /// In en, this message translates to:
  /// **'Flight Tickets'**
  String get flightTickets;

  /// Bus Tickets filter label
  ///
  /// In en, this message translates to:
  /// **'Bus Tickets'**
  String get busTickets;

  /// Ferry / Boat filter label
  ///
  /// In en, this message translates to:
  /// **'Ferry / Boat'**
  String get ferryBoat;

  /// Train Tickets filter label
  ///
  /// In en, this message translates to:
  /// **'Train Tickets'**
  String get trainTickets;

  /// All Trips filter label
  ///
  /// In en, this message translates to:
  /// **'All Trips'**
  String get allTrips;

  /// General scope filter label
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get general;

  /// General Document dropdown option
  ///
  /// In en, this message translates to:
  /// **'🌐 General Document (All Trips)'**
  String get generalDocumentAllTrips;

  /// Document Scope field label
  ///
  /// In en, this message translates to:
  /// **'Document Scope / Trip'**
  String get documentScope;

  /// Document note field label
  ///
  /// In en, this message translates to:
  /// **'Document Note (PNR, Seat, Expiry...)'**
  String get documentNotesLabel;

  /// Document note field hint
  ///
  /// In en, this message translates to:
  /// **'e.g. PNR: TK7890, Seat: 12A, Terminal 2'**
  String get documentNotesHint;

  /// Upload document section header
  ///
  /// In en, this message translates to:
  /// **'Upload Document (Photo or PDF)'**
  String get uploadDocumentPrompt;

  /// PDF or file picker button
  ///
  /// In en, this message translates to:
  /// **'PDF / File'**
  String get pdfOrFile;

  /// Ticket sub-category header
  ///
  /// In en, this message translates to:
  /// **'Ticket Type / Sub-Category'**
  String get ticketTypeSubCategory;

  /// Document name input hint
  ///
  /// In en, this message translates to:
  /// **'e.g. Airline Ticket, Hotel Booking...'**
  String get documentNameHint;

  /// Flight ticket sub-category
  ///
  /// In en, this message translates to:
  /// **'Flight Ticket'**
  String get flightTicket;

  /// Bus ticket sub-category
  ///
  /// In en, this message translates to:
  /// **'Bus Ticket'**
  String get busTicket;

  /// Ferry ticket sub-category
  ///
  /// In en, this message translates to:
  /// **'Ferry / Boat Ticket'**
  String get ferryTicket;

  /// Train ticket sub-category
  ///
  /// In en, this message translates to:
  /// **'Train Ticket'**
  String get trainTicket;

  /// Other transport sub-category
  ///
  /// In en, this message translates to:
  /// **'Other Transport'**
  String get otherTransport;

  /// Default passport document title
  ///
  /// In en, this message translates to:
  /// **'My Passport'**
  String get myPassport;

  /// Default hotel reservation title
  ///
  /// In en, this message translates to:
  /// **'Hotel Reservation'**
  String get hotelBooking;

  /// Main category label
  ///
  /// In en, this message translates to:
  /// **'Main Category'**
  String get mainCategory;

  /// Boarding pass preview title
  ///
  /// In en, this message translates to:
  /// **'Boarding Pass & Transit Pass'**
  String get boardingPassAndTransit;

  /// Boarding pass preview subtitle
  ///
  /// In en, this message translates to:
  /// **'View document or open in device app'**
  String get boardingPassSubtitle;

  /// View document action button
  ///
  /// In en, this message translates to:
  /// **'View Document'**
  String get viewDocumentAction;

  /// File not found snackbar message
  ///
  /// In en, this message translates to:
  /// **'File not found in local storage yet.'**
  String get fileNotFoundLocally;

  /// Open in device app action button
  ///
  /// In en, this message translates to:
  /// **'Open in Device App'**
  String get openInExternalApp;

  /// Secure badge text
  ///
  /// In en, this message translates to:
  /// **'SECURE'**
  String get secureBadge;

  /// Saved document counter label
  ///
  /// In en, this message translates to:
  /// **'Saved Document'**
  String get savedDocument;

  /// Ready badge text
  ///
  /// In en, this message translates to:
  /// **'READY'**
  String get readyBadge;

  /// Pinned badge text
  ///
  /// In en, this message translates to:
  /// **'PINNED'**
  String get pinnedBadge;

  /// Passport slot title
  ///
  /// In en, this message translates to:
  /// **'Passport Slot'**
  String get passportSlot;

  /// Save passport prompt
  ///
  /// In en, this message translates to:
  /// **'+ Save Your Passport'**
  String get saveYourPassport;

  /// Tap to view hint
  ///
  /// In en, this message translates to:
  /// **'Tap to view'**
  String get tapToView;

  /// Quick upload hint
  ///
  /// In en, this message translates to:
  /// **'Quick upload'**
  String get quickUpload;

  /// Empty state for vault filter
  ///
  /// In en, this message translates to:
  /// **'No documents found matching this filter'**
  String get noDocumentsForFilter;

  /// PDF file indicator badge
  ///
  /// In en, this message translates to:
  /// **'PDF FILE'**
  String get pdfFileBadge;

  /// PDF badge text
  ///
  /// In en, this message translates to:
  /// **'PDF'**
  String get pdfBadge;

  /// Image badge text
  ///
  /// In en, this message translates to:
  /// **'IMAGE'**
  String get imageBadge;

  /// Add to wallet button
  ///
  /// In en, this message translates to:
  /// **'+ Wallet'**
  String get addToWallet;

  /// Boarding pass options tooltip
  ///
  /// In en, this message translates to:
  /// **'Boarding Pass Options'**
  String get boardingPassOptions;

  /// Open PDF tooltip
  ///
  /// In en, this message translates to:
  /// **'Open PDF'**
  String get openPdf;

  /// Vault PIN protection title
  ///
  /// In en, this message translates to:
  /// **'Vault PIN Protection'**
  String get vaultPinProtection;

  /// PIN protection active subtitle
  ///
  /// In en, this message translates to:
  /// **'PIN protection active'**
  String get pinProtectionActive;

  /// Unprotected subtitle
  ///
  /// In en, this message translates to:
  /// **'Unprotected (Set a PIN)'**
  String get unprotectedSetPin;

  /// Set up button text
  ///
  /// In en, this message translates to:
  /// **'Set Up'**
  String get setup;

  /// Change PIN dialog description
  ///
  /// In en, this message translates to:
  /// **'Enter a new 4-digit PIN or remove the existing PIN code.'**
  String get changePinDescription;

  /// Set PIN dialog description
  ///
  /// In en, this message translates to:
  /// **'Enter a 4-digit PIN to protect your passports and documents in the vault.'**
  String get setPinDescription;

  /// Remove PIN button label
  ///
  /// In en, this message translates to:
  /// **'Remove PIN'**
  String get removePin;

  /// PackBuddy Pro active status
  ///
  /// In en, this message translates to:
  /// **'PackBuddy Pro Active'**
  String get proActive;

  /// Annual plan label
  ///
  /// In en, this message translates to:
  /// **'Annual Plan (\$39.99/yr)'**
  String get annualPlan;

  /// Monthly plan label
  ///
  /// In en, this message translates to:
  /// **'Monthly Plan (\$4.99/mo)'**
  String get monthlyPlan;

  /// Active subscription plan label
  ///
  /// In en, this message translates to:
  /// **'Subscription Plan'**
  String get activePlanLabel;

  /// Edit item sheet title
  ///
  /// In en, this message translates to:
  /// **'Edit Item'**
  String get editItem;

  /// Add new item sheet title
  ///
  /// In en, this message translates to:
  /// **'Add New Item'**
  String get addNewItem;

  /// Item name field label
  ///
  /// In en, this message translates to:
  /// **'Item Name'**
  String get itemName;

  /// Item name field hint
  ///
  /// In en, this message translates to:
  /// **'e.g. Waterproof Jacket, Headphones...'**
  String get itemNameHint;

  /// Item name validation error
  ///
  /// In en, this message translates to:
  /// **'Please enter an item name'**
  String get pleaseEnterItemName;

  /// Carry type field label
  ///
  /// In en, this message translates to:
  /// **'Carry Type'**
  String get carryType;

  /// Compartment field label
  ///
  /// In en, this message translates to:
  /// **'Compartment / Location'**
  String get compartment;

  /// Pieces / units suffix
  ///
  /// In en, this message translates to:
  /// **'pcs'**
  String get pieces;

  /// Add to baggage button
  ///
  /// In en, this message translates to:
  /// **'Add to Baggage'**
  String get addToBaggage;

  /// Item updated snackbar text
  ///
  /// In en, this message translates to:
  /// **'updated.'**
  String get itemUpdated;

  /// Item added to baggage snackbar text
  ///
  /// In en, this message translates to:
  /// **'added to baggage.'**
  String get itemAddedToBaggage;

  /// Marked as packed accessibility label
  ///
  /// In en, this message translates to:
  /// **'Marked as packed'**
  String get markedAsPacked;

  /// Not packed accessibility label
  ///
  /// In en, this message translates to:
  /// **'Not packed'**
  String get notPacked;

  /// Packed swipe label
  ///
  /// In en, this message translates to:
  /// **'Packed'**
  String get packed;

  /// Smart templates subtitle
  ///
  /// In en, this message translates to:
  /// **'Transfer curated travel packing lists to your baggage in one tap'**
  String get smartTemplatesSubtitle;

  /// Items count label
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get itemsCount;

  /// Curated travel package tag
  ///
  /// In en, this message translates to:
  /// **'Curated Travel Package'**
  String get readyTravelPackage;

  /// Contents list header
  ///
  /// In en, this message translates to:
  /// **'Contents List:'**
  String get contentList;

  /// Template import success message
  ///
  /// In en, this message translates to:
  /// **'items added from template! 🎉'**
  String get templateImportSuccess;

  /// Add template to baggage button
  ///
  /// In en, this message translates to:
  /// **'Add to Baggage'**
  String get addTemplateToBaggage;

  /// Current baggage limit label
  ///
  /// In en, this message translates to:
  /// **'Current Limit'**
  String get currentLimit;

  /// Search airline input hint
  ///
  /// In en, this message translates to:
  /// **'Search airline or code (e.g. THY, PC, LH)...'**
  String get searchAirlineOrCode;

  /// Active limit badge
  ///
  /// In en, this message translates to:
  /// **'Active Limit'**
  String get activeLimit;

  /// Cabin baggage label
  ///
  /// In en, this message translates to:
  /// **'Cabin Baggage'**
  String get cabinBaggage;

  /// Checked baggage label
  ///
  /// In en, this message translates to:
  /// **'Checked Baggage'**
  String get checkedBaggage;

  /// Standard economy baggage note
  ///
  /// In en, this message translates to:
  /// **'Standard Economy'**
  String get standardEconomy;

  /// Limit selected button text
  ///
  /// In en, this message translates to:
  /// **'This Limit Selected'**
  String get limitSelected;

  /// Apply cabin limit button text
  ///
  /// In en, this message translates to:
  /// **'Apply Cabin Limit'**
  String get applyCabinLimit;

  /// Baggage limit set snackbar message
  ///
  /// In en, this message translates to:
  /// **'Baggage limit set to'**
  String get baggageLimitSet;

  /// Lock vault button tooltip
  ///
  /// In en, this message translates to:
  /// **'Lock Vault'**
  String get lockVault;

  /// Bottom nav home label
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// Bottom nav trips label
  ///
  /// In en, this message translates to:
  /// **'Trips'**
  String get navTrips;

  /// Bottom nav baggage label
  ///
  /// In en, this message translates to:
  /// **'Luggage'**
  String get navBaggage;

  /// Bottom nav vault label
  ///
  /// In en, this message translates to:
  /// **'Vault'**
  String get navVault;

  /// Bottom nav settings label
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// Prompt to select an airline and customize limits
  ///
  /// In en, this message translates to:
  /// **'Tap to customize limits for your airline'**
  String get selectAirlineToCustomize;

  /// Button to change current airline limit
  ///
  /// In en, this message translates to:
  /// **'Change Airline'**
  String get changeAirlineLimit;

  /// Header title for country and route selection sheet
  ///
  /// In en, this message translates to:
  /// **'Select Country & Route'**
  String get selectCountryAndRoute;

  /// Label for count of countries
  ///
  /// In en, this message translates to:
  /// **'Countries'**
  String get countriesLabel;

  /// Hint text for country search field
  ///
  /// In en, this message translates to:
  /// **'Search country or city (e.g. Italy, Tokyo, Paris)...'**
  String get searchCountryOrCity;

  /// Empty state text when no country matches search
  ///
  /// In en, this message translates to:
  /// **'No matching country found'**
  String get noMatchingCountry;

  /// Active subscription status badge
  ///
  /// In en, this message translates to:
  /// **'ACTIVE'**
  String get activeStatus;

  /// Subtitle on Auth screen during sign in
  ///
  /// In en, this message translates to:
  /// **'Pick up your trips right where you left off.'**
  String get authSubtitleSignIn;

  /// Subtitle on Auth screen during sign up
  ///
  /// In en, this message translates to:
  /// **'Plan, pack and track every trip in one place.'**
  String get authSubtitleSignUp;

  /// Tab/button label for sign in
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get authSignIn;

  /// Tab/button label for sign up
  ///
  /// In en, this message translates to:
  /// **'Sign Up'**
  String get authSignUp;

  /// Label for email field
  ///
  /// In en, this message translates to:
  /// **'Email Address'**
  String get authEmail;

  /// Hint for email field
  ///
  /// In en, this message translates to:
  /// **'traveler@packbuddy.com'**
  String get authEmailHint;

  /// Validation message when email is empty
  ///
  /// In en, this message translates to:
  /// **'Please enter your email address.'**
  String get authEmailRequired;

  /// Validation message when email is invalid
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address.'**
  String get authEmailInvalid;

  /// Label for password field
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get authPassword;

  /// Button to trigger forgot password dialog
  ///
  /// In en, this message translates to:
  /// **'Forgot Password?'**
  String get authForgotPassword;

  /// Validation message when password is empty
  ///
  /// In en, this message translates to:
  /// **'Please enter your password.'**
  String get authPasswordRequired;

  /// Validation message when password fails rules
  ///
  /// In en, this message translates to:
  /// **'Password does not meet requirements.'**
  String get authPasswordRulesInvalid;

  /// Validation message for sign in password length
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 6 characters.'**
  String get authPasswordMinChars;

  /// Header for password requirements checklist
  ///
  /// In en, this message translates to:
  /// **'Password Requirements:'**
  String get authPasswordRulesTitle;

  /// Rule requirement: min 8 characters
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters'**
  String get authRuleMinChars;

  /// Rule requirement: at least 1 uppercase letter
  ///
  /// In en, this message translates to:
  /// **'At least 1 uppercase letter'**
  String get authRuleUppercase;

  /// Rule requirement: at least 1 lowercase letter
  ///
  /// In en, this message translates to:
  /// **'At least 1 lowercase letter'**
  String get authRuleLowercase;

  /// Rule requirement: at least 1 digit
  ///
  /// In en, this message translates to:
  /// **'At least 1 number'**
  String get authRuleDigit;

  /// Label for password confirmation field
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get authConfirmPassword;

  /// Validation message when confirm password is empty
  ///
  /// In en, this message translates to:
  /// **'Please confirm your password.'**
  String get authConfirmPasswordRequired;

  /// Validation message when passwords do not match
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match.'**
  String get authPasswordsDoNotMatch;

  /// Primary action button to create account
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get authCreateAccount;

  /// Divider text between email and social login
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get authOr;

  /// Button to sign in with Google
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get authContinueWithGoogle;

  /// Terms of service and privacy policy disclaimer
  ///
  /// In en, this message translates to:
  /// **'By signing up, you agree to our Terms of Service & Privacy Policy.'**
  String get authTermsNotice;

  /// Dialog title for password reset
  ///
  /// In en, this message translates to:
  /// **'Reset Password'**
  String get authResetPasswordTitle;

  /// Dialog description for password reset
  ///
  /// In en, this message translates to:
  /// **'Enter your registered email address to receive a password reset link.'**
  String get authResetPasswordDescription;

  /// Button to send password reset link
  ///
  /// In en, this message translates to:
  /// **'Send Link'**
  String get authSendLink;

  /// Snackbar notification after sending password reset link
  ///
  /// In en, this message translates to:
  /// **'Password reset link has been sent to your email.'**
  String get authResetLinkSent;

  /// Placeholder notification for Apple sign in
  ///
  /// In en, this message translates to:
  /// **'Sign in with Apple will be available in the upcoming update!'**
  String get authAppleComingSoon;

  /// Title on email verification screen
  ///
  /// In en, this message translates to:
  /// **'Verify Your Email'**
  String get emailVerifyTitle;

  /// Subtitle on email verification screen
  ///
  /// In en, this message translates to:
  /// **'To protect your travel vault and sync your trips, please verify your email address.'**
  String get emailVerifySubtitle;

  /// Header for email verification steps
  ///
  /// In en, this message translates to:
  /// **'What should you do?'**
  String get emailVerifyInstructionsTitle;

  /// Step 1 of email verification
  ///
  /// In en, this message translates to:
  /// **'Check your inbox and spam folder.'**
  String get emailVerifyStep1;

  /// Step 2 of email verification
  ///
  /// In en, this message translates to:
  /// **'Click the verification link in the email.'**
  String get emailVerifyStep2;

  /// Step 3 of email verification
  ///
  /// In en, this message translates to:
  /// **'Wait a few seconds; this screen will proceed automatically.'**
  String get emailVerifyStep3;

  /// Indicator text while waiting for email verification
  ///
  /// In en, this message translates to:
  /// **'Waiting for verification...'**
  String get emailVerifyWaiting;

  /// Manual check button on email verification screen
  ///
  /// In en, this message translates to:
  /// **'I Verified, Continue'**
  String get emailVerifyCheckNow;

  /// Button to resend email verification link
  ///
  /// In en, this message translates to:
  /// **'Resend Verification Email'**
  String get emailVerifyResendLink;

  /// Cooldown timer text for resending verification email
  ///
  /// In en, this message translates to:
  /// **'Resend in {seconds}s'**
  String emailVerifyResendCooldown(int seconds);

  /// Button to sign out and return to sign in
  ///
  /// In en, this message translates to:
  /// **'Back to Sign In'**
  String get emailVerifyBackToSignIn;

  /// Snackbar message when email is still unverified
  ///
  /// In en, this message translates to:
  /// **'Email is not verified yet. Please check your inbox and click the link.'**
  String get emailVerifyNotVerifiedYet;

  /// Snackbar message when verification email is resent
  ///
  /// In en, this message translates to:
  /// **'Verification email sent! Please check your inbox.'**
  String get emailVerifyLinkSentSuccess;

  /// Fallback name for signed in traveler
  ///
  /// In en, this message translates to:
  /// **'Signed In Traveler'**
  String get signedInTraveler;

  /// Status badge indicating active cloud session
  ///
  /// In en, this message translates to:
  /// **'Cloud Session Active'**
  String get cloudSessionActive;

  /// Dialog title for sign out confirmation
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get signOutConfirmTitle;

  /// Dialog content for sign out confirmation
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to sign out? Your travel data remains safely stored on your device.'**
  String get signOutConfirmMessage;

  /// Header for notifications section in settings
  ///
  /// In en, this message translates to:
  /// **'Notifications & Reminders'**
  String get notificationsAndReminders;

  /// Title for packing reminders setting
  ///
  /// In en, this message translates to:
  /// **'Packing Reminders'**
  String get packingReminders;

  /// Subtitle for packing reminders setting
  ///
  /// In en, this message translates to:
  /// **'Get smart reminders 48h and 24h before departure'**
  String get packingRemindersSubtitle;

  /// Expense category shopping
  ///
  /// In en, this message translates to:
  /// **'Shopping'**
  String get shopping;

  /// Error message when account does not exist
  ///
  /// In en, this message translates to:
  /// **'No account found with this email address.'**
  String get authErrorUserNotFound;

  /// Error message when password is wrong
  ///
  /// In en, this message translates to:
  /// **'Incorrect password entered. Please try again.'**
  String get authErrorWrongPassword;

  /// Error message when credentials are invalid
  ///
  /// In en, this message translates to:
  /// **'Email or password incorrect. Please check your credentials.'**
  String get authErrorInvalidCredential;

  /// Error message when email is already registered
  ///
  /// In en, this message translates to:
  /// **'An account already exists with this email address.'**
  String get authErrorEmailInUse;

  /// Error message when email format is invalid
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address.'**
  String get authErrorInvalidEmail;

  /// Error message when password is too weak
  ///
  /// In en, this message translates to:
  /// **'Password does not meet requirements.'**
  String get authErrorWeakPassword;

  /// Error message when account is disabled
  ///
  /// In en, this message translates to:
  /// **'This account has been disabled.'**
  String get authErrorUserDisabled;

  /// Error message when rate limited
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please try again later.'**
  String get authErrorTooManyRequests;

  /// Error message on network failure
  ///
  /// In en, this message translates to:
  /// **'Network connection error. Please check your internet.'**
  String get authErrorNetworkFailed;

  /// Error message on Google sign in failure
  ///
  /// In en, this message translates to:
  /// **'Could not sign in with Google. Please try again.'**
  String get authErrorGoogleFailed;

  /// Error message on email verification send failure
  ///
  /// In en, this message translates to:
  /// **'Could not send verification email. Please try again later.'**
  String get authErrorVerificationFailed;

  /// Generic authentication error message
  ///
  /// In en, this message translates to:
  /// **'Authentication failed. Please try again.'**
  String get authErrorGeneric;

  /// Button to continue with Apple ID
  ///
  /// In en, this message translates to:
  /// **'Continue with Apple'**
  String get authContinueWithApple;

  /// Prompt asking if traveler needs to register
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account? '**
  String get authNoAccount;

  /// Prompt asking if traveler already has an account
  ///
  /// In en, this message translates to:
  /// **'Already have an account? '**
  String get authAlreadyHaveAccount;

  /// Header for account and session section in settings
  ///
  /// In en, this message translates to:
  /// **'Account & Session'**
  String get accountAndSession;

  /// Title for category expense breakdown analytics card
  ///
  /// In en, this message translates to:
  /// **'Category Spending Breakdown'**
  String get categorySpendingAnalysis;

  /// Highlight showing highest spending category and percentage
  ///
  /// In en, this message translates to:
  /// **'Top: {category} ({percentage}%)'**
  String topSpendingCategory(String category, String percentage);

  /// Badge showing total count of expenses
  ///
  /// In en, this message translates to:
  /// **'{count} Expenses'**
  String expenseCount(int count);

  /// Passenger label on boarding pass simulation
  ///
  /// In en, this message translates to:
  /// **'PASSENGER'**
  String get boardingPassPassenger;

  /// Gate label on boarding pass simulation
  ///
  /// In en, this message translates to:
  /// **'GATE'**
  String get boardingPassGate;

  /// Sample traveler name on boarding pass simulation
  ///
  /// In en, this message translates to:
  /// **'PACKBUDDY TRAVELER'**
  String get boardingPassSampleTraveler;

  /// Notification title sent 48 hours before trip departure
  ///
  /// In en, this message translates to:
  /// **'PackBuddy: Trip to {destination} in 2 days! 🧳'**
  String notification48hTitle(String destination);

  /// Notification body sent 48 hours before trip departure
  ///
  /// In en, this message translates to:
  /// **'Only 48 hours left until your trip to {destination}! Have you started packing your travel essentials?'**
  String notification48hBody(String destination);

  /// Notification title sent 24 hours before trip departure
  ///
  /// In en, this message translates to:
  /// **'PackBuddy: You\'re Leaving Tomorrow! ✈️'**
  String get notification24hTitle;

  /// Notification body sent 24 hours before trip departure
  ///
  /// In en, this message translates to:
  /// **'Final packing check! Double-check your passport, tickets, and travel essentials for {destination}.'**
  String notification24hBody(String destination);

  /// Admin dashboard string: adminDashboard
  ///
  /// In en, this message translates to:
  /// **'Admin Dashboard'**
  String get adminDashboard;

  /// Admin dashboard string: adminDashboardDesc
  ///
  /// In en, this message translates to:
  /// **'Global platform metrics and user management'**
  String get adminDashboardDesc;

  /// Admin dashboard string: adminAccessRestricted
  ///
  /// In en, this message translates to:
  /// **'Access Restricted'**
  String get adminAccessRestricted;

  /// Admin dashboard string: adminAccessRestrictedDesc
  ///
  /// In en, this message translates to:
  /// **'This area is strictly reserved for authorized administrators.'**
  String get adminAccessRestrictedDesc;

  /// Admin dashboard string: adminMetrics
  ///
  /// In en, this message translates to:
  /// **'Platform Metrics'**
  String get adminMetrics;

  /// Admin dashboard string: adminTotalUsers
  ///
  /// In en, this message translates to:
  /// **'Total Users'**
  String get adminTotalUsers;

  /// Admin dashboard string: adminVerifiedUsers
  ///
  /// In en, this message translates to:
  /// **'Verified Users'**
  String get adminVerifiedUsers;

  /// Admin dashboard string: adminProUsers
  ///
  /// In en, this message translates to:
  /// **'Pro Members'**
  String get adminProUsers;

  /// Admin dashboard string: adminTotalTrips
  ///
  /// In en, this message translates to:
  /// **'Total Trips'**
  String get adminTotalTrips;

  /// Admin dashboard string: adminTotalExpenses
  ///
  /// In en, this message translates to:
  /// **'Total Expenses'**
  String get adminTotalExpenses;

  /// Admin dashboard string: adminTotalDocs
  ///
  /// In en, this message translates to:
  /// **'Vault Documents'**
  String get adminTotalDocs;

  /// Admin dashboard string: adminTotalItems
  ///
  /// In en, this message translates to:
  /// **'Checklist Items'**
  String get adminTotalItems;

  /// Admin dashboard string: adminUserManagement
  ///
  /// In en, this message translates to:
  /// **'User Management'**
  String get adminUserManagement;

  /// Admin dashboard string: adminSearchUsers
  ///
  /// In en, this message translates to:
  /// **'Search users by email, name or UID...'**
  String get adminSearchUsers;

  /// Admin dashboard string: adminGrantPro
  ///
  /// In en, this message translates to:
  /// **'Grant Pro'**
  String get adminGrantPro;

  /// Admin dashboard string: adminRevokePro
  ///
  /// In en, this message translates to:
  /// **'Revoke Pro'**
  String get adminRevokePro;

  /// Admin dashboard string: adminProStatusUpdated
  ///
  /// In en, this message translates to:
  /// **'Pro status successfully updated'**
  String get adminProStatusUpdated;

  /// Admin dashboard string: adminNoUsersFound
  ///
  /// In en, this message translates to:
  /// **'No users found'**
  String get adminNoUsersFound;

  /// Admin dashboard string: adminTotalStorage
  ///
  /// In en, this message translates to:
  /// **'Vault Storage'**
  String get adminTotalStorage;

  /// Admin moderation string: adminDefaultBanReason
  ///
  /// In en, this message translates to:
  /// **'Violation of platform terms of service.'**
  String get adminDefaultBanReason;

  /// Admin moderation string: adminPermanentBanTitle
  ///
  /// In en, this message translates to:
  /// **'Account Permanently Suspended'**
  String get adminPermanentBanTitle;

  /// Admin moderation string: adminTemporaryBanTitle
  ///
  /// In en, this message translates to:
  /// **'Account Temporarily Suspended'**
  String get adminTemporaryBanTitle;

  /// Admin moderation string: adminAccountSuspendedNotice
  ///
  /// In en, this message translates to:
  /// **'Access to PackBuddy services has been restricted by an administrator.'**
  String get adminAccountSuspendedNotice;

  /// Admin moderation string: adminPermanentBan
  ///
  /// In en, this message translates to:
  /// **'Permanent Ban'**
  String get adminPermanentBan;

  /// Admin moderation string: adminTemporaryBan
  ///
  /// In en, this message translates to:
  /// **'Temporary Ban'**
  String get adminTemporaryBan;

  /// Admin moderation string: adminBanReasonLabel
  ///
  /// In en, this message translates to:
  /// **'Suspension Reason'**
  String get adminBanReasonLabel;

  /// Admin moderation string: adminBanExpiresAtLabel
  ///
  /// In en, this message translates to:
  /// **'Suspension Expires At'**
  String get adminBanExpiresAtLabel;

  /// Admin moderation string: adminFeatureRestrictedNotice
  ///
  /// In en, this message translates to:
  /// **'This action is restricted by an administrator.'**
  String get adminFeatureRestrictedNotice;

  /// Admin moderation string: adminGeoAnalytics
  ///
  /// In en, this message translates to:
  /// **'Geographic & Activity Analytics'**
  String get adminGeoAnalytics;

  /// Admin moderation string: adminPeriodLive
  ///
  /// In en, this message translates to:
  /// **'Live (15m)'**
  String get adminPeriodLive;

  /// Admin moderation string: adminPeriodDaily
  ///
  /// In en, this message translates to:
  /// **'Daily (24h)'**
  String get adminPeriodDaily;

  /// Admin moderation string: adminPeriodWeekly
  ///
  /// In en, this message translates to:
  /// **'Weekly (7d)'**
  String get adminPeriodWeekly;

  /// Admin moderation string: adminPeriodMonthly
  ///
  /// In en, this message translates to:
  /// **'Monthly (30d)'**
  String get adminPeriodMonthly;

  /// Admin moderation string: adminPeriodYearly
  ///
  /// In en, this message translates to:
  /// **'Yearly (365d)'**
  String get adminPeriodYearly;

  /// Admin moderation string: adminNoActiveUsers
  ///
  /// In en, this message translates to:
  /// **'No active users in this period'**
  String get adminNoActiveUsers;

  /// Admin moderation string: adminFilterAll
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get adminFilterAll;

  /// Admin moderation string: adminFilterPro
  ///
  /// In en, this message translates to:
  /// **'Pro'**
  String get adminFilterPro;

  /// Admin moderation string: adminFilterBanned
  ///
  /// In en, this message translates to:
  /// **'Banned'**
  String get adminFilterBanned;

  /// Admin moderation string: adminFilterRestricted
  ///
  /// In en, this message translates to:
  /// **'Restricted'**
  String get adminFilterRestricted;

  /// Admin moderation string: adminModerateUser
  ///
  /// In en, this message translates to:
  /// **'Moderate User'**
  String get adminModerateUser;

  /// Admin moderation string: adminBanStatusLabel
  ///
  /// In en, this message translates to:
  /// **'Account Suspension / Ban'**
  String get adminBanStatusLabel;

  /// Admin moderation string: adminUnbanned
  ///
  /// In en, this message translates to:
  /// **'Unbanned'**
  String get adminUnbanned;

  /// Admin moderation string: adminBan24h
  ///
  /// In en, this message translates to:
  /// **'24 Hours'**
  String get adminBan24h;

  /// Admin moderation string: adminBan7d
  ///
  /// In en, this message translates to:
  /// **'7 Days'**
  String get adminBan7d;

  /// Admin moderation string: adminBan30d
  ///
  /// In en, this message translates to:
  /// **'30 Days'**
  String get adminBan30d;

  /// Admin moderation string: adminBanReasonHint
  ///
  /// In en, this message translates to:
  /// **'Reason for suspension (optional)...'**
  String get adminBanReasonHint;

  /// Admin moderation string: adminFeatureRestrictionsLabel
  ///
  /// In en, this message translates to:
  /// **'Granular Feature Restrictions'**
  String get adminFeatureRestrictionsLabel;

  /// Admin moderation string: adminRestrictTripCreate
  ///
  /// In en, this message translates to:
  /// **'Restrict Trip Creation'**
  String get adminRestrictTripCreate;

  /// Admin moderation string: adminRestrictExpenseAdd
  ///
  /// In en, this message translates to:
  /// **'Restrict Expense Logging'**
  String get adminRestrictExpenseAdd;

  /// Admin moderation string: adminRestrictVaultUpload
  ///
  /// In en, this message translates to:
  /// **'Restrict Vault Uploads'**
  String get adminRestrictVaultUpload;

  /// Admin moderation string: adminRestrictCloudSync
  ///
  /// In en, this message translates to:
  /// **'Restrict Cloud Sync'**
  String get adminRestrictCloudSync;

  /// Admin moderation string: adminSaveChanges
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get adminSaveChanges;

  /// Admin moderation string: adminChangesSaved
  ///
  /// In en, this message translates to:
  /// **'Moderation changes saved successfully'**
  String get adminChangesSaved;

  /// Admin moderation string: adminSignOut
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get adminSignOut;

  /// Localization key for perMonth
  ///
  /// In en, this message translates to:
  /// **'/ mo'**
  String get perMonth;

  /// Localization key for perYear
  ///
  /// In en, this message translates to:
  /// **'/ yr'**
  String get perYear;

  /// Localization key for storeBillingRequiredTitle
  ///
  /// In en, this message translates to:
  /// **'Store Billing Required'**
  String get storeBillingRequiredTitle;

  /// Localization key for storeBillingRequiredMessage
  ///
  /// In en, this message translates to:
  /// **'Official Google Play & App Store billing is currently being activated for this production build. Subscription transactions cannot be bypassed for free.'**
  String get storeBillingRequiredMessage;

  /// Localization key for adminTestPurchaseTitle
  ///
  /// In en, this message translates to:
  /// **'Admin / Sandbox Test Purchase'**
  String get adminTestPurchaseTitle;

  /// Localization key for adminTestPurchaseMessage
  ///
  /// In en, this message translates to:
  /// **'You are signed in as Super Admin. Would you like to confirm and activate PackBuddy Pro test subscription?'**
  String get adminTestPurchaseMessage;

  /// Localization key for activateTestPro
  ///
  /// In en, this message translates to:
  /// **'Activate Pro (Test)'**
  String get activateTestPro;

  /// Localization key for templateSummerTitle
  ///
  /// In en, this message translates to:
  /// **'Beach & Summer Vacation'**
  String get templateSummerTitle;

  /// Localization key for templateSummerDesc
  ///
  /// In en, this message translates to:
  /// **'Essential packing list for sea, sand, sun, and warm weather getaways'**
  String get templateSummerDesc;

  /// Localization key for templateWinterTitle
  ///
  /// In en, this message translates to:
  /// **'Winter & Ski Trip'**
  String get templateWinterTitle;

  /// Localization key for templateWinterDesc
  ///
  /// In en, this message translates to:
  /// **'Protective gear and warm layers for cold climates and ski resorts'**
  String get templateWinterDesc;

  /// Localization key for templateBusinessTitle
  ///
  /// In en, this message translates to:
  /// **'Business & Conference'**
  String get templateBusinessTitle;

  /// Localization key for templateBusinessDesc
  ///
  /// In en, this message translates to:
  /// **'Tailored packing list for meetings, conferences, and corporate trips'**
  String get templateBusinessDesc;

  /// Localization key for templateCampingTitle
  ///
  /// In en, this message translates to:
  /// **'Nature & Camping Expedition'**
  String get templateCampingTitle;

  /// Localization key for templateCampingDesc
  ///
  /// In en, this message translates to:
  /// **'Durable outdoor gear for tent camping, trekking, and hiking'**
  String get templateCampingDesc;

  /// Localization key for templateCityTitle
  ///
  /// In en, this message translates to:
  /// **'Weekend City Break'**
  String get templateCityTitle;

  /// Localization key for templateCityDesc
  ///
  /// In en, this message translates to:
  /// **'Lightweight and compact essentials for a 2-3 day city getaway'**
  String get templateCityDesc;

  /// Compliance notice for vault cloud backup
  ///
  /// In en, this message translates to:
  /// **'Documents are stored with AES-256 encryption and backed up to the cloud for cross-device sync and recovery. If technical support or troubleshooting requires it, an authorized system administrator can access them; every access is recorded in an audit log.'**
  String get vaultCloudBackupNotice;

  /// Delete account button title
  ///
  /// In en, this message translates to:
  /// **'Delete Account'**
  String get deleteAccountTitle;

  /// Notice when account is auto-recovered upon login
  ///
  /// In en, this message translates to:
  /// **'Welcome back! Your account deletion was cancelled and all your data has been restored.'**
  String get accountRestoredNotice;

  /// Admin badge for pending deletion
  ///
  /// In en, this message translates to:
  /// **'Scheduled for deletion ({days}d remaining)'**
  String adminPendingDeletionBadge(int days);

  /// Admin button to cancel account deletion
  ///
  /// In en, this message translates to:
  /// **'Cancel Deletion'**
  String get adminCancelDeletion;

  /// Admin button to purge user data immediately
  ///
  /// In en, this message translates to:
  /// **'Purge Data Now'**
  String get adminPurgeNow;

  /// Purge confirmation dialog title
  ///
  /// In en, this message translates to:
  /// **'Permanently Purge User Data?'**
  String get adminPurgeConfirmTitle;

  /// Purge confirmation dialog message
  ///
  /// In en, this message translates to:
  /// **'This will immediately and irrevocably delete all cloud trips, expenses, checklists, and vault documents for this user.'**
  String get adminPurgeConfirmMessage;

  /// Admin deletion cancelled notification
  ///
  /// In en, this message translates to:
  /// **'Account deletion successfully cancelled'**
  String get adminDeletionCancelled;

  /// Admin data purged notification
  ///
  /// In en, this message translates to:
  /// **'All user data was permanently purged'**
  String get adminDataPurged;

  /// Title for uploaded vault documents section in admin
  ///
  /// In en, this message translates to:
  /// **'Uploaded Vault Documents (Inspect / Moderate)'**
  String get adminVaultDocumentsTitle;

  /// Empty state for user documents in admin
  ///
  /// In en, this message translates to:
  /// **'No vault documents uploaded yet'**
  String get adminNoDocumentsUploaded;

  /// Inspect document button
  ///
  /// In en, this message translates to:
  /// **'Inspect'**
  String get adminInspectDocument;

  /// Admin delete document button
  ///
  /// In en, this message translates to:
  /// **'Delete Document'**
  String get adminDeleteDocument;

  /// Confirmation message for admin deleting document
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to permanently delete this document from the cloud vault?'**
  String get adminDeleteDocumentConfirm;

  /// Notification when admin deletes document
  ///
  /// In en, this message translates to:
  /// **'Document successfully deleted by admin'**
  String get adminDocumentDeleted;

  /// Title for admin document preview dialog
  ///
  /// In en, this message translates to:
  /// **'Document Inspector'**
  String get adminDocumentPreviewTitle;

  /// Document type image label
  ///
  /// In en, this message translates to:
  /// **'IMAGE'**
  String get adminDocumentTypeImage;

  /// Document type PDF label
  ///
  /// In en, this message translates to:
  /// **'PDF'**
  String get adminDocumentTypePdf;

  /// Title for spam folder guidance
  ///
  /// In en, this message translates to:
  /// **'Check Spam / Promotions Folder'**
  String get emailVerifySpamFolderTip;

  /// Description for spam folder guidance
  ///
  /// In en, this message translates to:
  /// **'If you haven\'t received the link, check your spam or promotions folder for an email from PackBuddy. Verifying your email keeps your cloud vault secure.'**
  String get emailVerifySpamFolderDesc;

  /// Polling indicator text
  ///
  /// In en, this message translates to:
  /// **'Waiting for verification link... (auto-checking)'**
  String get emailVerifyAutoChecking;

  /// No description provided for @currencyConverter.
  ///
  /// In en, this message translates to:
  /// **'Currency Converter'**
  String get currencyConverter;

  /// No description provided for @fromCurrency.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get fromCurrency;

  /// No description provided for @toCurrency.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get toCurrency;

  /// No description provided for @exchangeRate.
  ///
  /// In en, this message translates to:
  /// **'Exchange Rate'**
  String get exchangeRate;

  /// No description provided for @liveRates.
  ///
  /// In en, this message translates to:
  /// **'Live Rates'**
  String get liveRates;

  /// No description provided for @offlineRates.
  ///
  /// In en, this message translates to:
  /// **'Offline Rates'**
  String get offlineRates;

  /// No description provided for @quickConvert.
  ///
  /// In en, this message translates to:
  /// **'Quick Currency Converter'**
  String get quickConvert;

  /// No description provided for @refreshRates.
  ///
  /// In en, this message translates to:
  /// **'Refresh Rates'**
  String get refreshRates;

  /// No description provided for @budgetAnalytics.
  ///
  /// In en, this message translates to:
  /// **'Budget Analytics'**
  String get budgetAnalytics;

  /// No description provided for @categoryDistribution.
  ///
  /// In en, this message translates to:
  /// **'Category Distribution'**
  String get categoryDistribution;

  /// No description provided for @spendingTrends.
  ///
  /// In en, this message translates to:
  /// **'Spending Trends'**
  String get spendingTrends;

  /// No description provided for @dailyBurnRate.
  ///
  /// In en, this message translates to:
  /// **'Daily Spend Rate'**
  String get dailyBurnRate;

  /// No description provided for @projectedTotal.
  ///
  /// In en, this message translates to:
  /// **'Projected Total'**
  String get projectedTotal;

  /// No description provided for @budgetStatusOnTrack.
  ///
  /// In en, this message translates to:
  /// **'On Track'**
  String get budgetStatusOnTrack;

  /// No description provided for @budgetStatusOver.
  ///
  /// In en, this message translates to:
  /// **'Over Budget'**
  String get budgetStatusOver;

  /// No description provided for @budgetStatusWarning.
  ///
  /// In en, this message translates to:
  /// **'Pacing High'**
  String get budgetStatusWarning;

  /// No description provided for @compareTrips.
  ///
  /// In en, this message translates to:
  /// **'Compare Trips'**
  String get compareTrips;

  /// No description provided for @selectTripsToCompare.
  ///
  /// In en, this message translates to:
  /// **'Select Trips to Compare'**
  String get selectTripsToCompare;

  /// No description provided for @selectAtLeastTwoTrips.
  ///
  /// In en, this message translates to:
  /// **'Select at least 2 trips to compare'**
  String get selectAtLeastTwoTrips;

  /// No description provided for @comparisonSummary.
  ///
  /// In en, this message translates to:
  /// **'Comparison Summary'**
  String get comparisonSummary;

  /// No description provided for @budgetEfficiency.
  ///
  /// In en, this message translates to:
  /// **'Pacing Status'**
  String get budgetEfficiency;

  /// No description provided for @packingReadiness.
  ///
  /// In en, this message translates to:
  /// **'Packing Readiness'**
  String get packingReadiness;

  /// No description provided for @lowestDailyCost.
  ///
  /// In en, this message translates to:
  /// **'Most Economical'**
  String get lowestDailyCost;

  /// No description provided for @highestSpending.
  ///
  /// In en, this message translates to:
  /// **'Highest Spend'**
  String get highestSpending;

  /// No description provided for @sharedTrip.
  ///
  /// In en, this message translates to:
  /// **'Shared Trip'**
  String get sharedTrip;

  /// No description provided for @shareTripInvite.
  ///
  /// In en, this message translates to:
  /// **'Invite Collaborators'**
  String get shareTripInvite;

  /// No description provided for @joinSharedTrip.
  ///
  /// In en, this message translates to:
  /// **'Join Shared Trip'**
  String get joinSharedTrip;

  /// No description provided for @inviteCode.
  ///
  /// In en, this message translates to:
  /// **'Invite Code'**
  String get inviteCode;

  /// No description provided for @enterInviteCode.
  ///
  /// In en, this message translates to:
  /// **'Enter 6-character code'**
  String get enterInviteCode;

  /// No description provided for @collaborators.
  ///
  /// In en, this message translates to:
  /// **'Collaborators'**
  String get collaborators;

  /// No description provided for @copyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy Code'**
  String get copyCode;

  /// No description provided for @codeCopied.
  ///
  /// In en, this message translates to:
  /// **'Invite code copied to clipboard'**
  String get codeCopied;

  /// No description provided for @invalidInviteCode.
  ///
  /// In en, this message translates to:
  /// **'Invalid or expired invite code'**
  String get invalidInviteCode;

  /// No description provided for @joinSuccess.
  ///
  /// In en, this message translates to:
  /// **'Successfully joined trip!'**
  String get joinSuccess;

  /// No description provided for @shareTrip.
  ///
  /// In en, this message translates to:
  /// **'Share Trip'**
  String get shareTrip;

  /// No description provided for @shareChecklist.
  ///
  /// In en, this message translates to:
  /// **'Share Checklist'**
  String get shareChecklist;

  /// No description provided for @shareBudget.
  ///
  /// In en, this message translates to:
  /// **'Share Budget'**
  String get shareBudget;

  /// No description provided for @shareTripSummary.
  ///
  /// In en, this message translates to:
  /// **'Check out my travel plan on PackBuddy!'**
  String get shareTripSummary;

  /// No description provided for @shareCopied.
  ///
  /// In en, this message translates to:
  /// **'Trip details copied to clipboard'**
  String get shareCopied;

  /// No description provided for @tripMap.
  ///
  /// In en, this message translates to:
  /// **'Travel Map & Route'**
  String get tripMap;

  /// No description provided for @openInMaps.
  ///
  /// In en, this message translates to:
  /// **'Open in Maps'**
  String get openInMaps;

  /// No description provided for @openInGoogleMaps.
  ///
  /// In en, this message translates to:
  /// **'Open in Google Maps'**
  String get openInGoogleMaps;

  /// No description provided for @openInAppleMaps.
  ///
  /// In en, this message translates to:
  /// **'Open in Apple Maps'**
  String get openInAppleMaps;

  /// No description provided for @waypoints.
  ///
  /// In en, this message translates to:
  /// **'Route Waypoints'**
  String get waypoints;

  /// No description provided for @addWaypoint.
  ///
  /// In en, this message translates to:
  /// **'Add Waypoint'**
  String get addWaypoint;

  /// No description provided for @waypointName.
  ///
  /// In en, this message translates to:
  /// **'Place / Hotel / Landmark'**
  String get waypointName;

  /// No description provided for @noWaypoints.
  ///
  /// In en, this message translates to:
  /// **'No waypoints added yet'**
  String get noWaypoints;

  /// No description provided for @widgetSettings.
  ///
  /// In en, this message translates to:
  /// **'Home Screen Widget'**
  String get widgetSettings;

  /// No description provided for @widgetPreview.
  ///
  /// In en, this message translates to:
  /// **'Widget Preview'**
  String get widgetPreview;

  /// No description provided for @showCountdown.
  ///
  /// In en, this message translates to:
  /// **'Show Countdown'**
  String get showCountdown;

  /// No description provided for @showPackingProgress.
  ///
  /// In en, this message translates to:
  /// **'Show Packing Progress'**
  String get showPackingProgress;

  /// No description provided for @showBudgetData.
  ///
  /// In en, this message translates to:
  /// **'Show Budget Summary'**
  String get showBudgetData;

  /// No description provided for @widgetSizeSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get widgetSizeSmall;

  /// No description provided for @widgetSizeMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get widgetSizeMedium;

  /// No description provided for @widgetSizeLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get widgetSizeLarge;

  /// No description provided for @onboardingTitle1.
  ///
  /// In en, this message translates to:
  /// **'Plan Trips Effortlessly'**
  String get onboardingTitle1;

  /// No description provided for @onboardingDesc1.
  ///
  /// In en, this message translates to:
  /// **'Organize multi-currency budgets and track daily expenses anywhere in the world.'**
  String get onboardingDesc1;

  /// No description provided for @onboardingTitle2.
  ///
  /// In en, this message translates to:
  /// **'Smart Packing Checklists'**
  String get onboardingTitle2;

  /// No description provided for @onboardingDesc2.
  ///
  /// In en, this message translates to:
  /// **'Airline baggage guidelines and smart category templates ensure you never forget essentials.'**
  String get onboardingDesc2;

  /// No description provided for @onboardingTitle3.
  ///
  /// In en, this message translates to:
  /// **'Collaborate in Real-Time'**
  String get onboardingTitle3;

  /// No description provided for @onboardingDesc3.
  ///
  /// In en, this message translates to:
  /// **'Share your trip plans and checklists with friends and family with simple invite codes.'**
  String get onboardingDesc3;

  /// No description provided for @onboardingTitle4.
  ///
  /// In en, this message translates to:
  /// **'Offline Travel Vault'**
  String get onboardingTitle4;

  /// No description provided for @onboardingDesc4.
  ///
  /// In en, this message translates to:
  /// **'Keep passports, boarding passes, and vouchers encrypted and accessible without internet.'**
  String get onboardingDesc4;

  /// No description provided for @getStarted.
  ///
  /// In en, this message translates to:
  /// **'Get Started'**
  String get getStarted;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @replayTour.
  ///
  /// In en, this message translates to:
  /// **'Replay App Tour'**
  String get replayTour;

  /// No description provided for @signInWithApple.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Apple'**
  String get signInWithApple;

  /// No description provided for @appleSignInFailed.
  ///
  /// In en, this message translates to:
  /// **'Apple Sign-In failed'**
  String get appleSignInFailed;

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @totalSpent.
  ///
  /// In en, this message translates to:
  /// **'Total Spent'**
  String get totalSpent;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @vaultBiometricReason.
  ///
  /// In en, this message translates to:
  /// **'Verify your fingerprint or face to unlock your travel vault'**
  String get vaultBiometricReason;

  /// No description provided for @biometricsFailed.
  ///
  /// In en, this message translates to:
  /// **'Biometric verification failed or was cancelled.'**
  String get biometricsFailed;

  /// No description provided for @customBaggageLimitPrompt.
  ///
  /// In en, this message translates to:
  /// **'Set custom limit (kg)'**
  String get customBaggageLimitPrompt;

  /// No description provided for @testNotificationSent.
  ///
  /// In en, this message translates to:
  /// **'Test notification sent to your device.'**
  String get testNotificationSent;

  /// No description provided for @pinWidgetSuccess.
  ///
  /// In en, this message translates to:
  /// **'Widget added to home screen.'**
  String get pinWidgetSuccess;

  /// No description provided for @pinWidgetGuide.
  ///
  /// In en, this message translates to:
  /// **'Long-press your home screen and choose Widgets > PackBuddy to add.'**
  String get pinWidgetGuide;

  /// Number of scheduled trip reminders
  ///
  /// In en, this message translates to:
  /// **'{count} scheduled trip reminders'**
  String scheduledRemindersCount(int count);

  /// No description provided for @packingRemindersScheduled48h.
  ///
  /// In en, this message translates to:
  /// **'48 hours before: Smart packing reminder scheduled'**
  String get packingRemindersScheduled48h;

  /// No description provided for @packingRemindersScheduled24h.
  ///
  /// In en, this message translates to:
  /// **'24 hours before: Final checklist check reminder scheduled'**
  String get packingRemindersScheduled24h;

  /// No description provided for @testNotificationAction.
  ///
  /// In en, this message translates to:
  /// **'Test Notifications'**
  String get testNotificationAction;

  /// No description provided for @noUpcomingRemindersDesc.
  ///
  /// In en, this message translates to:
  /// **'When you plan a trip, departure reminders and packing preparation alerts will appear here.'**
  String get noUpcomingRemindersDesc;

  /// No description provided for @clearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear All'**
  String get clearAll;

  /// No description provided for @notificationHistory.
  ///
  /// In en, this message translates to:
  /// **'Notification History'**
  String get notificationHistory;

  /// No description provided for @upcomingReminders.
  ///
  /// In en, this message translates to:
  /// **'Upcoming Reminders'**
  String get upcomingReminders;

  /// Days remaining until trip
  ///
  /// In en, this message translates to:
  /// **'{days} days left'**
  String daysRemaining(int days);

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @biometricUnlock.
  ///
  /// In en, this message translates to:
  /// **'Biometric Unlock'**
  String get biometricUnlock;

  /// No description provided for @biometricUnlockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock vault with fingerprint or Face ID'**
  String get biometricUnlockSubtitle;

  /// No description provided for @setPinFirstToEnableBiometrics.
  ///
  /// In en, this message translates to:
  /// **'Set a PIN first to enable biometrics'**
  String get setPinFirstToEnableBiometrics;

  /// Toast notification when passport summary is shared
  ///
  /// In en, this message translates to:
  /// **'Passport summary ready to share!'**
  String get passportSummaryShared;

  /// Tooltip for passport sharing action button
  ///
  /// In en, this message translates to:
  /// **'Share Passport'**
  String get sharePassportTooltip;

  /// Status indicating user has visited this country
  ///
  /// In en, this message translates to:
  /// **'You visited this country'**
  String get visitedCountryStatus;

  /// Header title for World Travel Map
  ///
  /// In en, this message translates to:
  /// **'World Travel Map'**
  String get worldTravelMapTitle;

  /// Subtitle explaining map colorization
  ///
  /// In en, this message translates to:
  /// **'Colorize visited & wishlist countries'**
  String get worldTravelMapSubtitle;

  /// Formatted summary stats on travel map showcase
  ///
  /// In en, this message translates to:
  /// **'{visited} Visited • {wishlist} Wishlist • {percentage}% Explored'**
  String worldTravelMapStats(int visited, int wishlist, String percentage);

  /// Legend label for visited countries
  ///
  /// In en, this message translates to:
  /// **'Visited'**
  String get mapLegendBeen;

  /// Legend label for wishlist countries
  ///
  /// In en, this message translates to:
  /// **'Wishlist'**
  String get mapLegendWant;

  /// Legend label for unvisited countries
  ///
  /// In en, this message translates to:
  /// **'Unvisited'**
  String get mapLegendUnvisited;

  /// Legend label for visited cities
  ///
  /// In en, this message translates to:
  /// **'Visited City'**
  String get mapLegendVisitedCity;

  /// Legend label for wishlist cities
  ///
  /// In en, this message translates to:
  /// **'Wishlist City'**
  String get mapLegendWishlistCity;

  /// Legend label for capital cities
  ///
  /// In en, this message translates to:
  /// **'Capital'**
  String get mapLegendCapital;

  /// Zoom in button tooltip
  ///
  /// In en, this message translates to:
  /// **'Zoom In'**
  String get zoomIn;

  /// Zoom out button tooltip
  ///
  /// In en, this message translates to:
  /// **'Zoom Out'**
  String get zoomOut;

  /// Reset zoom button tooltip
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get resetZoom;

  /// Tab title for countries view
  ///
  /// In en, this message translates to:
  /// **'Countries'**
  String get countriesTab;

  /// Tab title for cities view
  ///
  /// In en, this message translates to:
  /// **'Cities'**
  String get citiesTab;

  /// Hint text in travel map search box
  ///
  /// In en, this message translates to:
  /// **'Search country or capital (e.g. Italy, Japan)...'**
  String get searchCountryOrCapital;

  /// Footnote indicating 195 UN countries baseline
  ///
  /// In en, this message translates to:
  /// **'Based on 195 UN countries'**
  String get basedOnUnCountries;

  /// Card header for countries and territories list
  ///
  /// In en, this message translates to:
  /// **'Countries & Territories'**
  String get countriesAndTerritories;

  /// Short label for visited status
  ///
  /// In en, this message translates to:
  /// **'visited'**
  String get visitedStat;

  /// Unit label for countries
  ///
  /// In en, this message translates to:
  /// **'countries'**
  String get countryUnit;

  /// Badge text for additional visited countries count
  ///
  /// In en, this message translates to:
  /// **'+ {count} more countries'**
  String moreCountries(int count);

  /// Unit label for trips
  ///
  /// In en, this message translates to:
  /// **'trips'**
  String get tripsUnit;

  /// Unit label for cities
  ///
  /// In en, this message translates to:
  /// **'cities'**
  String get citiesUnit;

  /// Unit label for continents
  ///
  /// In en, this message translates to:
  /// **'continents'**
  String get continentsUnit;

  /// Label for percentage of the world explored
  ///
  /// In en, this message translates to:
  /// **'of the world'**
  String get ofTheWorld;

  /// Unit label for travel days
  ///
  /// In en, this message translates to:
  /// **'days'**
  String get daysUnit;

  /// Filter chip label for all items
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allFilter;

  /// Filter chip label for visited items
  ///
  /// In en, this message translates to:
  /// **'Visited'**
  String get visitedFilter;

  /// Filter chip label for wishlist items
  ///
  /// In en, this message translates to:
  /// **'Wishlist'**
  String get wishlistFilter;

  /// Continent name Europe
  ///
  /// In en, this message translates to:
  /// **'Europe'**
  String get continentEurope;

  /// Continent name Asia
  ///
  /// In en, this message translates to:
  /// **'Asia'**
  String get continentAsia;

  /// Continent name Americas
  ///
  /// In en, this message translates to:
  /// **'Americas'**
  String get continentAmericas;

  /// Continent name Africa
  ///
  /// In en, this message translates to:
  /// **'Africa'**
  String get continentAfrica;

  /// Continent name Oceania
  ///
  /// In en, this message translates to:
  /// **'Oceania'**
  String get continentOceania;

  /// Tooltip to mark country as visited
  ///
  /// In en, this message translates to:
  /// **'Mark as Visited'**
  String get markAsVisitedTooltip;

  /// Tooltip to mark country as wishlist
  ///
  /// In en, this message translates to:
  /// **'Mark as Wishlist'**
  String get markAsWishlistTooltip;

  /// Label for visit date
  ///
  /// In en, this message translates to:
  /// **'Visit Date'**
  String get visitDateLabel;

  /// Label for geographical coordinates
  ///
  /// In en, this message translates to:
  /// **'Coordinates'**
  String get coordinatesLabel;

  /// Toast notification when airline baggage policy is selected
  ///
  /// In en, this message translates to:
  /// **'{airline} ({limit} kg) selected.'**
  String airlineSelectedMessage(String airline, String limit);

  /// Toast notification when converted amount is copied
  ///
  /// In en, this message translates to:
  /// **'{amount} copied!'**
  String amountCopied(String amount);

  /// Informational notice message
  ///
  /// In en, this message translates to:
  /// **'Notice: {error}'**
  String noticeMessage(String error);

  /// Hint text for inviting trip collaborator
  ///
  /// In en, this message translates to:
  /// **'e.g. alex@example.com / Name'**
  String get collaboratorEmailOrNameHint;

  /// Hint text for entering trip invite code
  ///
  /// In en, this message translates to:
  /// **'e.g. PB-A1B2C'**
  String get tripCodePlaceholder;

  /// Notice explaining Apple Sign In is coming soon
  ///
  /// In en, this message translates to:
  /// **'Sign in with Apple is currently not active. It will be available very soon.'**
  String get authAppleSignInComingSoon;

  /// Dialog title for upcoming store in-app purchase release
  ///
  /// In en, this message translates to:
  /// **'PackBuddy Pro Coming Soon'**
  String get proStoreComingSoonTitle;

  /// Dialog description for upcoming store in-app purchase release
  ///
  /// In en, this message translates to:
  /// **'PackBuddy Pro store subscriptions are currently not active. They will be available in the Google Play Store and App Store very soon.'**
  String get proStoreComingSoonDesc;

  /// Button label to plan a trip to selected country
  ///
  /// In en, this message translates to:
  /// **'Plan Trip to {country}'**
  String planTripToCountry(String country);

  /// Empty state message when no countries have been visited
  ///
  /// In en, this message translates to:
  /// **'No visited countries marked yet. Tap countries on the map or list below to fill them with color!'**
  String get noVisitedCountriesYet;

  /// Bottom navigation bar label for travel map
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get navMap;

  /// Legend label for lived in country status
  ///
  /// In en, this message translates to:
  /// **'Lived'**
  String get mapLegendLived;

  /// Filter chip label for lived in countries
  ///
  /// In en, this message translates to:
  /// **'Lived'**
  String get livedFilter;

  /// Tooltip for marking a country as lived in
  ///
  /// In en, this message translates to:
  /// **'Mark as lived country'**
  String get markAsLivedTooltip;

  /// Detail status message when a country was lived in
  ///
  /// In en, this message translates to:
  /// **'You lived in this country'**
  String get livedCountryStatus;

  /// Button label to share travel map as social story
  ///
  /// In en, this message translates to:
  /// **'Share to Story'**
  String get shareStory;

  /// Subtitle explaining story sharing to Instagram/Snapchat
  ///
  /// In en, this message translates to:
  /// **'Share on Instagram, Snapchat or with friends'**
  String get shareStorySubtitle;

  /// Title for story card preview dialog
  ///
  /// In en, this message translates to:
  /// **'Story Preview'**
  String get shareStoryPreview;

  /// Loading message while rendering story image
  ///
  /// In en, this message translates to:
  /// **'Generating story image...'**
  String get generatingStoryImage;

  /// Tagline on the story card
  ///
  /// In en, this message translates to:
  /// **'My World Travel Map'**
  String get storyCardTagline;

  /// App watermark text on story card
  ///
  /// In en, this message translates to:
  /// **'Explored with PackBuddy'**
  String get storyWatermark;

  /// Button to trigger image story share
  ///
  /// In en, this message translates to:
  /// **'Share as Story'**
  String get shareImageButton;

  /// Button to trigger text summary share
  ///
  /// In en, this message translates to:
  /// **'Share as Text'**
  String get shareTextButton;

  /// 3D Globe mode button label
  ///
  /// In en, this message translates to:
  /// **'3D Globe'**
  String get globe3D;

  /// Interactive hint label for 3D Globe gesture rotation
  ///
  /// In en, this message translates to:
  /// **'Drag to rotate • Tap'**
  String get globeRotateHint;

  /// Cyprus island disambiguation header
  ///
  /// In en, this message translates to:
  /// **'Cyprus Region'**
  String get cyprusRegion;

  /// Theme palette name for Midnight
  ///
  /// In en, this message translates to:
  /// **'Midnight'**
  String get storyThemeMidnight;

  /// Theme palette name for Sunset
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get storyThemeSunset;

  /// Theme palette name for Atlas
  ///
  /// In en, this message translates to:
  /// **'Atlas'**
  String get storyThemeAtlas;

  /// Theme palette name for Minimal
  ///
  /// In en, this message translates to:
  /// **'Minimal'**
  String get storyThemeMinimal;

  /// Theme palette name for Dune/Sand
  ///
  /// In en, this message translates to:
  /// **'Dune'**
  String get storyThemeDune;

  /// Theme palette name for Ocean
  ///
  /// In en, this message translates to:
  /// **'Ocean'**
  String get storyThemeOcean;

  /// Button label to pin/add widget to user home screen
  ///
  /// In en, this message translates to:
  /// **'Add Widget to Home Screen'**
  String get addWidgetToHomeScreen;

  /// Label displayed when PDF fails to render
  ///
  /// In en, this message translates to:
  /// **'PDF Error'**
  String get pdfError;

  /// storyLayoutShowcase label
  ///
  /// In en, this message translates to:
  /// **'Showcase'**
  String get storyLayoutShowcase;

  /// passportEntryVisas label
  ///
  /// In en, this message translates to:
  /// **'Entry Visas & Stamps'**
  String get passportEntryVisas;

  /// passportOfficialDocument label
  ///
  /// In en, this message translates to:
  /// **'Official Travel Passport'**
  String get passportOfficialDocument;

  /// storyLayoutMinimal label
  ///
  /// In en, this message translates to:
  /// **'Minimal'**
  String get storyLayoutMinimal;

  /// passportWorldCitizen label
  ///
  /// In en, this message translates to:
  /// **'World Citizen'**
  String get passportWorldCitizen;

  /// storyLayoutPassport label
  ///
  /// In en, this message translates to:
  /// **'Passport'**
  String get storyLayoutPassport;

  /// storyLayoutClassic label
  ///
  /// In en, this message translates to:
  /// **'Classic'**
  String get storyLayoutClassic;

  /// storyLayoutJourney label
  ///
  /// In en, this message translates to:
  /// **'Journey'**
  String get storyLayoutJourney;

  /// storyLayoutPolaroid label
  ///
  /// In en, this message translates to:
  /// **'Postcard'**
  String get storyLayoutPolaroid;

  /// storyLayoutInfographic label
  ///
  /// In en, this message translates to:
  /// **'Infographic'**
  String get storyLayoutInfographic;

  /// No description provided for @storeUnavailableMessage.
  ///
  /// In en, this message translates to:
  /// **'Store connection is currently unavailable. Please check your internet connection and try again.'**
  String get storeUnavailableMessage;

  /// No description provided for @emergencyGuideTitle.
  ///
  /// In en, this message translates to:
  /// **'Emergency & Local Guide (SOS)'**
  String get emergencyGuideTitle;

  /// No description provided for @emergencyPolice.
  ///
  /// In en, this message translates to:
  /// **'Police'**
  String get emergencyPolice;

  /// No description provided for @emergencyAmbulance.
  ///
  /// In en, this message translates to:
  /// **'Ambulance'**
  String get emergencyAmbulance;

  /// No description provided for @emergencyFire.
  ///
  /// In en, this message translates to:
  /// **'Fire Service'**
  String get emergencyFire;

  /// No description provided for @emergencyGeneralSos.
  ///
  /// In en, this message translates to:
  /// **'General Emergency (SOS)'**
  String get emergencyGeneralSos;

  /// No description provided for @emergencyPowerPlugs.
  ///
  /// In en, this message translates to:
  /// **'Power Plugs & Standard Voltage'**
  String get emergencyPowerPlugs;

  /// No description provided for @emergencyPhrases.
  ///
  /// In en, this message translates to:
  /// **'Essential Local Phrases'**
  String get emergencyPhrases;

  /// No description provided for @emergencyCopyTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy emergency number'**
  String get emergencyCopyTooltip;

  /// No description provided for @emergencyCopied.
  ///
  /// In en, this message translates to:
  /// **'Emergency number copied to clipboard'**
  String get emergencyCopied;

  /// No description provided for @phraseHello.
  ///
  /// In en, this message translates to:
  /// **'Hello'**
  String get phraseHello;

  /// No description provided for @phraseThankYou.
  ///
  /// In en, this message translates to:
  /// **'Thank you'**
  String get phraseThankYou;

  /// No description provided for @phraseHowMuch.
  ///
  /// In en, this message translates to:
  /// **'How much is this?'**
  String get phraseHowMuch;

  /// No description provided for @phraseHelp.
  ///
  /// In en, this message translates to:
  /// **'Help / Emergency'**
  String get phraseHelp;

  /// No description provided for @phraseHospital.
  ///
  /// In en, this message translates to:
  /// **'Where is the hospital?'**
  String get phraseHospital;

  /// No description provided for @phraseEnglish.
  ///
  /// In en, this message translates to:
  /// **'Do you speak English?'**
  String get phraseEnglish;

  /// No description provided for @budgetAlert85.
  ///
  /// In en, this message translates to:
  /// **'Approaching limit (85%)'**
  String get budgetAlert85;

  /// No description provided for @budgetAlert100.
  ///
  /// In en, this message translates to:
  /// **'Budget limit exceeded!'**
  String get budgetAlert100;

  /// No description provided for @addCustomLocation.
  ///
  /// In en, this message translates to:
  /// **'Add Custom Location'**
  String get addCustomLocation;

  /// No description provided for @customLocation.
  ///
  /// In en, this message translates to:
  /// **'Custom Location'**
  String get customLocation;

  /// No description provided for @customLocationHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. My Village, Country House, Camp Site...'**
  String get customLocationHint;

  /// No description provided for @customLocationDescription.
  ///
  /// In en, this message translates to:
  /// **'Add a village, countryside, camp site, or off-map spot.'**
  String get customLocationDescription;

  /// No description provided for @addAsCustomLocation.
  ///
  /// In en, this message translates to:
  /// **'Add as custom location'**
  String get addAsCustomLocation;

  /// No description provided for @customLocationTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add custom location (e.g. My Village)'**
  String get customLocationTooltip;

  /// Prompt shown when a typed destination is not in the country/city catalog
  ///
  /// In en, this message translates to:
  /// **'\"{query}\" was not found in the verified country or city catalog. Would you like to add it as a custom location?'**
  String notACountryOrCityPrompt(String query);

  /// No description provided for @cityLabel.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get cityLabel;

  /// No description provided for @countryLabel.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get countryLabel;

  /// No description provided for @privatePhotos.
  ///
  /// In en, this message translates to:
  /// **'Private Photos'**
  String get privatePhotos;

  /// No description provided for @privatePhotosSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Protected by PIN & Biometrics'**
  String get privatePhotosSubtitle;

  /// No description provided for @privatePhotosReason.
  ///
  /// In en, this message translates to:
  /// **'Verify fingerprint or Face ID to view private photos'**
  String get privatePhotosReason;

  /// No description provided for @addPrivatePhoto.
  ///
  /// In en, this message translates to:
  /// **'Add Private Photo'**
  String get addPrivatePhoto;

  /// No description provided for @noPrivatePhotosYet.
  ///
  /// In en, this message translates to:
  /// **'No private photos yet'**
  String get noPrivatePhotosYet;

  /// No description provided for @noPrivatePhotosDesc.
  ///
  /// In en, this message translates to:
  /// **'Photos added here are hidden from the main vault and stored encrypted, like your other vault documents.'**
  String get noPrivatePhotosDesc;

  /// No description provided for @lockAndExit.
  ///
  /// In en, this message translates to:
  /// **'Lock & Exit'**
  String get lockAndExit;

  /// No description provided for @setPinFirstForPrivatePhotos.
  ///
  /// In en, this message translates to:
  /// **'Please set a PIN first to protect your private photos'**
  String get setPinFirstForPrivatePhotos;

  /// No description provided for @secureVaultBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Secure Vault Unprotected'**
  String get secureVaultBannerTitle;

  /// No description provided for @secureVaultBannerDesc.
  ///
  /// In en, this message translates to:
  /// **'Set a 4-digit PIN to protect your safe and private photos.'**
  String get secureVaultBannerDesc;

  /// Title for the private vault hero card
  ///
  /// In en, this message translates to:
  /// **'Private Vault'**
  String get privateVault;

  /// Badge indicating that private vault is locked
  ///
  /// In en, this message translates to:
  /// **'LOCKED'**
  String get lockedBadge;

  /// Badge indicating that private vault is unlocked
  ///
  /// In en, this message translates to:
  /// **'UNLOCKED'**
  String get unlockedBadge;

  /// Forgot PIN button text
  ///
  /// In en, this message translates to:
  /// **'Forgot PIN?'**
  String get forgotPin;

  /// Title for vault PIN reset
  ///
  /// In en, this message translates to:
  /// **'Reset Vault PIN'**
  String get resetVaultPinTitle;

  /// Description for vault PIN reset email
  ///
  /// In en, this message translates to:
  /// **'A 6-digit verification code will be sent to your account email to reset your vault PIN:'**
  String get resetVaultPinEmailDesc;

  /// Send verification code button
  ///
  /// In en, this message translates to:
  /// **'Send Verification Code'**
  String get sendVerificationCode;

  /// Enter verification code header
  ///
  /// In en, this message translates to:
  /// **'Enter Verification Code'**
  String get enterVerificationCode;

  /// Verification code input prompt
  ///
  /// In en, this message translates to:
  /// **'Please enter the 6-digit verification code sent to your email:'**
  String get enterVerificationCodeDesc;

  /// Verification code label
  ///
  /// In en, this message translates to:
  /// **'Verification Code'**
  String get verificationCode;

  /// Verify code button
  ///
  /// In en, this message translates to:
  /// **'Verify & Continue'**
  String get verifyAndContinue;

  /// Invalid code error message
  ///
  /// In en, this message translates to:
  /// **'Invalid verification code. Please check and try again.'**
  String get invalidVerificationCode;

  /// Resend code button
  ///
  /// In en, this message translates to:
  /// **'Resend Code'**
  String get resendCode;

  /// Code resent snackbar
  ///
  /// In en, this message translates to:
  /// **'Verification code has been resent.'**
  String get codeResent;

  /// Set new vault PIN header
  ///
  /// In en, this message translates to:
  /// **'Set New Vault PIN'**
  String get setNewVaultPin;

  /// New PIN input label
  ///
  /// In en, this message translates to:
  /// **'New 4-Digit PIN'**
  String get newPin;

  /// Confirm PIN input label
  ///
  /// In en, this message translates to:
  /// **'Confirm New PIN'**
  String get confirmNewPin;

  /// PIN mismatch error
  ///
  /// In en, this message translates to:
  /// **'PIN codes do not match.'**
  String get pinsDoNotMatch;

  /// Save PIN and unlock button
  ///
  /// In en, this message translates to:
  /// **'Save PIN & Unlock'**
  String get saveNewPinAndUnlock;

  /// PIN reset success snackbar
  ///
  /// In en, this message translates to:
  /// **'Vault PIN successfully reset and vault unlocked.'**
  String get vaultPinResetSuccess;

  /// Mandatory PIN screen title
  ///
  /// In en, this message translates to:
  /// **'Vault PIN Required'**
  String get vaultPinRequiredTitle;

  /// Mandatory PIN screen description
  ///
  /// In en, this message translates to:
  /// **'A 4-digit PIN is required to protect your travel documents and private photos.'**
  String get vaultPinRequiredDesc;

  /// Email input label
  ///
  /// In en, this message translates to:
  /// **'Enter Your Email'**
  String get enterYourEmail;

  /// Invalid email error
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address.'**
  String get invalidEmail;

  /// Button label to switch back to the trip original base currency in budget analytics
  ///
  /// In en, this message translates to:
  /// **'Switch back to {currency}'**
  String revertToCurrency(String currency);

  /// Pro paywall and entitlement string for proFeature4
  ///
  /// In en, this message translates to:
  /// **'All 16 Home Screen Widget Themes'**
  String get proFeature4;

  /// Pro paywall and entitlement string for proFeature5
  ///
  /// In en, this message translates to:
  /// **'Unlimited Daily Itinerary Activities'**
  String get proFeature5;

  /// Pro paywall and entitlement string for proFeature6
  ///
  /// In en, this message translates to:
  /// **'Export Travel Budget & Expense Reports'**
  String get proFeature6;

  /// Pro paywall and entitlement string for proTripLimitTitle
  ///
  /// In en, this message translates to:
  /// **'Plan Unlimited Trips'**
  String get proTripLimitTitle;

  /// Pro paywall and entitlement string for proTripLimitSubtitle
  ///
  /// In en, this message translates to:
  /// **'Free tier includes 1 active trip. Upgrade to manage all your journeys simultaneously.'**
  String get proTripLimitSubtitle;

  /// Pro paywall and entitlement string for proVaultLimitTitle
  ///
  /// In en, this message translates to:
  /// **'Unlimited Vault & 5 GB Cloud'**
  String get proVaultLimitTitle;

  /// Pro paywall and entitlement string for proVaultLimitSubtitle
  ///
  /// In en, this message translates to:
  /// **'Safeguard unlimited travel documents with 5 GB secure cloud storage.'**
  String get proVaultLimitSubtitle;

  /// Pro paywall and entitlement string for proItineraryLimitTitle
  ///
  /// In en, this message translates to:
  /// **'Unlimited Daily Activities'**
  String get proItineraryLimitTitle;

  /// Pro paywall and entitlement string for proItineraryLimitSubtitle
  ///
  /// In en, this message translates to:
  /// **'Plan your whole day freely. Free tier includes 3 activities per day.'**
  String get proItineraryLimitSubtitle;

  /// Pro paywall and entitlement string for proThemeLockedTitle
  ///
  /// In en, this message translates to:
  /// **'16 Themes & 7 Story Layouts'**
  String get proThemeLockedTitle;

  /// Pro paywall and entitlement string for proThemeLockedSubtitle
  ///
  /// In en, this message translates to:
  /// **'Unlock all premium palettes, passport edition, and widget styles.'**
  String get proThemeLockedSubtitle;

  /// Pro paywall and entitlement string for proExportLockedTitle
  ///
  /// In en, this message translates to:
  /// **'Export Budget & Reports'**
  String get proExportLockedTitle;

  /// Pro paywall and entitlement string for proExportLockedSubtitle
  ///
  /// In en, this message translates to:
  /// **'Export and share complete travel expense reports with your travel buddies.'**
  String get proExportLockedSubtitle;

  /// Pro paywall and entitlement string for proFeatureHighlightedBadge
  ///
  /// In en, this message translates to:
  /// **'Included in Pro'**
  String get proFeatureHighlightedBadge;

  /// Title of the immediate account deletion dialog
  ///
  /// In en, this message translates to:
  /// **'Delete Account Permanently'**
  String get deleteAccountNowTitle;

  /// Body of the immediate account deletion dialog
  ///
  /// In en, this message translates to:
  /// **'Your account and all of your data (trips, expenses, packing lists, itinerary, travel map, vault documents and friends) will be deleted immediately and permanently. This cannot be undone.\n\nAn active Google Play subscription is not cancelled automatically. Please cancel it in Google Play.'**
  String get deleteAccountNowMessage;

  /// Confirm button of the immediate account deletion dialog
  ///
  /// In en, this message translates to:
  /// **'Delete Permanently'**
  String get deleteAccountNowButton;

  /// Password field label used to re-authenticate before account deletion
  ///
  /// In en, this message translates to:
  /// **'Confirm with your password'**
  String get deleteAccountPasswordLabel;

  /// Hint shown to Google users before re-authentication for account deletion
  ///
  /// In en, this message translates to:
  /// **'To confirm, you will be asked to sign in with Google again.'**
  String get deleteAccountGoogleReauthHint;

  /// Snackbar after successful account deletion
  ///
  /// In en, this message translates to:
  /// **'Your account and all of your data have been permanently deleted.'**
  String get deleteAccountDoneNotice;

  /// Snackbar when account deletion fails
  ///
  /// In en, this message translates to:
  /// **'Your account could not be deleted. Check your password and connection, then try again.'**
  String get deleteAccountFailedNotice;

  /// Pre-purchase auto-renewal and cancellation disclosure on the paywall
  ///
  /// In en, this message translates to:
  /// **'Your subscription renews automatically at the end of each billing period unless cancelled at least 24 hours before renewal. Payment is charged to your Google Play account. You can cancel anytime in Google Play › Subscriptions.'**
  String get subscriptionAutoRenewNotice;

  /// Paywall button that restores previous Google Play purchases
  ///
  /// In en, this message translates to:
  /// **'Restore Purchases'**
  String get restorePurchases;

  /// Snackbar shown after purchases were restored
  ///
  /// In en, this message translates to:
  /// **'Your purchases were restored successfully!'**
  String get restorePurchasesSuccess;

  /// Snackbar shown when no active subscription can be restored
  ///
  /// In en, this message translates to:
  /// **'No active subscription found to restore.'**
  String get restoreNoPurchasesFound;

  /// Shown when a Google Play purchase fails
  ///
  /// In en, this message translates to:
  /// **'The purchase could not be completed. Please try again.'**
  String get errorPurchaseFailed;

  /// Generic user-facing error used instead of raw exception text
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorGenericRetry;

  /// Shown when the packing checklist cannot be loaded
  ///
  /// In en, this message translates to:
  /// **'Your packing list could not be loaded.'**
  String get errorChecklistLoadFailed;

  /// Shown when an itinerary activity cannot be saved
  ///
  /// In en, this message translates to:
  /// **'Could not save activity'**
  String get activitySaveFailed;

  /// Subtitle of the world map card on the user's own profile
  ///
  /// In en, this message translates to:
  /// **'Live Exploration & Coverage'**
  String get worldMapLiveCoverage;

  /// Subtitle of a friend's world map card
  ///
  /// In en, this message translates to:
  /// **'{name}\'s Map'**
  String worldMapFriendMap(String name);

  /// Title of the zoomable dialog for a friend's world map
  ///
  /// In en, this message translates to:
  /// **'{name}\'s World Map'**
  String worldMapFriendWorldMap(String name);

  /// Used in place of a friend's name when it is unknown
  ///
  /// In en, this message translates to:
  /// **'Friend'**
  String get worldMapFriendFallbackName;

  /// Button on the profile world map card that opens the full map
  ///
  /// In en, this message translates to:
  /// **'Open Map'**
  String get worldMapOpenMap;

  /// Button on a friend's world map card that opens a zoomable preview
  ///
  /// In en, this message translates to:
  /// **'Inspect'**
  String get worldMapInspect;

  /// Overlay hint on the own-profile map preview
  ///
  /// In en, this message translates to:
  /// **'Go to Map'**
  String get worldMapGoToMap;

  /// Overlay hint on a friend's map preview
  ///
  /// In en, this message translates to:
  /// **'Zoom & Inspect'**
  String get worldMapZoomInspect;

  /// Highlight metric title on the world map card
  ///
  /// In en, this message translates to:
  /// **'World Explored'**
  String get worldMapExplored;

  /// Visited countries out of total on the world map card
  ///
  /// In en, this message translates to:
  /// **'{visited} / {total} Visited'**
  String worldMapVisitedOfTotal(int visited, int total);

  /// Short chip label for explored continents count
  ///
  /// In en, this message translates to:
  /// **'Continents'**
  String get worldMapContinentsChip;

  /// Countries both users visited, shown on a friend's map card
  ///
  /// In en, this message translates to:
  /// **'{count} Mutual Visited Countries: {countries}'**
  String worldMapMutualCountries(int count, String countries);

  /// Hint in the zoomable world map dialog
  ///
  /// In en, this message translates to:
  /// **'Pinch or double-tap to explore'**
  String get worldMapPinchToExplore;

  /// Profile travel status preset chip
  ///
  /// In en, this message translates to:
  /// **'🧳 Packing my bags'**
  String get statusPresetPacking;

  /// Profile travel status preset chip
  ///
  /// In en, this message translates to:
  /// **'✈️ On the road / In the air'**
  String get statusPresetOnTheRoad;

  /// Profile travel status preset chip
  ///
  /// In en, this message translates to:
  /// **'🏖️ In vacation mode'**
  String get statusPresetVacation;

  /// Profile travel status preset chip
  ///
  /// In en, this message translates to:
  /// **'🗺️ Planning a new route'**
  String get statusPresetPlanning;

  /// Profile travel status preset chip
  ///
  /// In en, this message translates to:
  /// **'🏡 Resting at home'**
  String get statusPresetResting;

  /// Email greeting line
  ///
  /// In en, this message translates to:
  /// **'Hello {name},'**
  String emailGreeting(String name);

  /// Fallback recipient name in emails
  ///
  /// In en, this message translates to:
  /// **'Traveler'**
  String get emailDefaultName;

  /// Email footer inviting the user to reach out through the app
  ///
  /// In en, this message translates to:
  /// **'If you have any questions or feedback, please contact us through the PackBuddy app.'**
  String get emailContactFooter;

  /// Email sign-off line
  ///
  /// In en, this message translates to:
  /// **'Safe travels,'**
  String get emailSignoff;

  /// Email signature
  ///
  /// In en, this message translates to:
  /// **'The PackBuddy Team'**
  String get emailTeamSignature;

  /// Subject of an administrator notice email
  ///
  /// In en, this message translates to:
  /// **'⚠️ PackBuddy Notice: {title}'**
  String emailAdminNoticeSubject(String title);

  /// HTML heading of an administrator notice email
  ///
  /// In en, this message translates to:
  /// **'PackBuddy Administrator Notice'**
  String get emailAdminNoticeHeading;

  /// HTML footer of an administrator notice email
  ///
  /// In en, this message translates to:
  /// **'This notice was sent by the PackBuddy administration team.'**
  String get emailAdminNoticeFooter;

  /// Subject of the inactivity deletion warning email
  ///
  /// In en, this message translates to:
  /// **'⚠️ Your PackBuddy account will be deleted in {days} days (Notice #{count})'**
  String emailInactivitySubject(int days, int count);

  /// HTML heading of the inactivity warning email
  ///
  /// In en, this message translates to:
  /// **'PackBuddy Account Inactivity Notice'**
  String get emailInactivityHeading;

  /// Inactivity email: opening sentence
  ///
  /// In en, this message translates to:
  /// **'We noticed that you haven\'t signed in to your PackBuddy account for about 5 months.'**
  String get emailInactivityIntro;

  /// Inactivity email: retention policy explanation
  ///
  /// In en, this message translates to:
  /// **'Under our data retention and privacy policy, accounts with no sign-in for 6 months (180 days) are permanently deleted, together with their trips, expenses, packing lists and vault documents.'**
  String get emailInactivityPolicy;

  /// Inactivity email: days left before deletion
  ///
  /// In en, this message translates to:
  /// **'About {days} days remain before your account and all your data are permanently deleted.'**
  String emailInactivityRemaining(int days);

  /// Inactivity email: what the user must do
  ///
  /// In en, this message translates to:
  /// **'To keep your account and all your travel data, simply sign in to the PackBuddy mobile app. Your account stays active the moment you sign in.'**
  String get emailInactivityAction;

  /// Inactivity email: weekly reminder counter
  ///
  /// In en, this message translates to:
  /// **'(Automatic weekly reminder sent during the 5th month: #{count})'**
  String emailInactivityNoticeCount(int count);

  /// Inactivity email: highlighted call to action
  ///
  /// In en, this message translates to:
  /// **'All you need to do to keep your account: sign in to the app!'**
  String get emailInactivityCta;

  /// Inactivity email: HTML footer
  ///
  /// In en, this message translates to:
  /// **'This email was sent by the PackBuddy automatic account protection service.'**
  String get emailInactivityFooter;

  /// Subject of the email sent after an inactive account is deleted
  ///
  /// In en, this message translates to:
  /// **'Your PackBuddy account was deleted after 6 months of inactivity'**
  String get emailPurgedSubject;

  /// Body of the email sent after an inactive account is deleted
  ///
  /// In en, this message translates to:
  /// **'Because your PackBuddy account was not signed in to for 6 months (180 days), your account and all its data have been permanently deleted in line with our security and data protection policy.'**
  String get emailPurgedBody;

  /// Title saved for an expense logged from the home screen widget
  ///
  /// In en, this message translates to:
  /// **'Quick Expense'**
  String get widgetQuickExpenseTitle;

  /// Short prefix on the widget for the last quick expense, e.g. 'Quick: +$10'
  ///
  /// In en, this message translates to:
  /// **'Quick'**
  String get widgetQuickExpensePrefix;

  /// Subtitle in the currency picker
  ///
  /// In en, this message translates to:
  /// **'{count} world currencies'**
  String currencyPickerWorldCount(int count);

  /// Search field hint in the currency picker
  ///
  /// In en, this message translates to:
  /// **'Search currency (e.g. USD, EUR, TRY, JPY)...'**
  String get currencyPickerSearchHint;

  /// Button that resets the selection to the default currency
  ///
  /// In en, this message translates to:
  /// **'Reset to {currency}'**
  String currencyPickerResetTo(String currency);

  /// Empty state in the currency picker
  ///
  /// In en, this message translates to:
  /// **'No currencies found'**
  String get currencyPickerNoResults;

  /// Snackbar when a search result's trip no longer exists
  ///
  /// In en, this message translates to:
  /// **'Trip details could not be found'**
  String get searchTripNotFound;

  /// App bar title of a friend's profile when the name is unknown
  ///
  /// In en, this message translates to:
  /// **'Traveler Profile'**
  String get friendProfileFallbackTitle;

  /// Small label above the legal consent title
  ///
  /// In en, this message translates to:
  /// **'PackBuddy Legal & Privacy'**
  String get legalPrivacyHubTitle;

  /// Shows when the user accepted the legal terms
  ///
  /// In en, this message translates to:
  /// **'Accepted at: {date}'**
  String consentAcceptedAt(String date);

  /// Compliance badge for the EU General Data Protection Regulation
  ///
  /// In en, this message translates to:
  /// **'GDPR (EU 2016/679)'**
  String get consentBadgeGdpr;

  /// Compliance badge for the Turkish Personal Data Protection Law No. 6698
  ///
  /// In en, this message translates to:
  /// **'KVKK (Law No. 6698)'**
  String get consentBadgeKvkk;

  /// Compliance badge for AES-256 encryption
  ///
  /// In en, this message translates to:
  /// **'AES-256 Encryption'**
  String get consentBadgeEncryption;

  /// Compliance badge: analytics without personally identifiable information
  ///
  /// In en, this message translates to:
  /// **'Zero-PII Telemetry'**
  String get consentBadgeZeroPii;

  /// Label of a numbered article in the legal consent screen
  ///
  /// In en, this message translates to:
  /// **'Article {number}'**
  String consentArticleNumber(String number);

  /// Shown in shared trip text when no budget is set
  ///
  /// In en, this message translates to:
  /// **'Not specified'**
  String get shareNotSpecified;

  /// Footer appended to a shared trip summary
  ///
  /// In en, this message translates to:
  /// **'Shared via PackBuddy — your minimalist travel companion.'**
  String get shareFooterTagline;

  /// Short footer appended to a shared packing list
  ///
  /// In en, this message translates to:
  /// **'Shared via PackBuddy'**
  String get shareFooterShort;

  /// Share sheet subject for a trip summary
  ///
  /// In en, this message translates to:
  /// **'PackBuddy Trip: {title}'**
  String shareTripSubject(String title);

  /// Share sheet subject for a packing list
  ///
  /// In en, this message translates to:
  /// **'Packing list: {title}'**
  String shareChecklistSubject(String title);

  /// First line of a shared trip invite
  ///
  /// In en, this message translates to:
  /// **'✈️ Join my trip \"{title}\" on PackBuddy!'**
  String shareInviteText(String title);

  /// Navigation hint in a shared trip invite
  ///
  /// In en, this message translates to:
  /// **'PackBuddy → Trips → Join Trip'**
  String get shareInviteHowTo;

  /// Share sheet subject for a trip invite
  ///
  /// In en, this message translates to:
  /// **'PackBuddy trip invite: {title}'**
  String shareInviteSubject(String title);

  /// Android notification channel name for packing reminders
  ///
  /// In en, this message translates to:
  /// **'Trip Packing Reminders'**
  String get notificationChannelRemindersName;

  /// Android notification channel description for packing reminders
  ///
  /// In en, this message translates to:
  /// **'Smart notifications and packing reminders before trip departure'**
  String get notificationChannelRemindersDescription;

  /// Android notification channel name for urgent system alerts
  ///
  /// In en, this message translates to:
  /// **'System & Admin Alerts'**
  String get notificationChannelAlertsName;

  /// Android notification channel description for urgent system alerts
  ///
  /// In en, this message translates to:
  /// **'Important account, security, and administrative alerts'**
  String get notificationChannelAlertsDescription;

  /// Fallback notification title and ticker text
  ///
  /// In en, this message translates to:
  /// **'PackBuddy Notification'**
  String get notificationDefaultTitle;

  /// Neutral title of the world map card (used on own and friends' profiles)
  ///
  /// In en, this message translates to:
  /// **'World Travel Map'**
  String get worldMapCardTitle;

  /// Neutral chip label for countries lived in (own and friends' profiles)
  ///
  /// In en, this message translates to:
  /// **'Lived'**
  String get worldMapChipLived;

  /// Title of the Vault banner shown when cloud storage quota is exceeded
  ///
  /// In en, this message translates to:
  /// **'Cloud storage is full'**
  String get vaultCloudQuotaTitle;

  /// Vault quota banner body; count = documents skipped during cloud backup
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{New documents are kept on this device until cloud space is available.} =1{1 document wasn\'t backed up and is kept on this device only.} other{{count} documents weren\'t backed up and are kept on this device only.}}'**
  String vaultCloudQuotaBody(int count);

  /// Title of the trip crew row and members sheet
  ///
  /// In en, this message translates to:
  /// **'Trip Crew'**
  String get tripCrew;

  /// Button for a collaborator to leave a shared trip
  ///
  /// In en, this message translates to:
  /// **'Leave Trip'**
  String get leaveTrip;

  /// Confirmation body before leaving a shared trip
  ///
  /// In en, this message translates to:
  /// **'Leave this trip? It will be removed from this device. Expenses already recorded stay in the trip budget.'**
  String get leaveTripConfirm;

  /// Snackbar after leaving a shared trip
  ///
  /// In en, this message translates to:
  /// **'You left the trip'**
  String get leftTripSuccess;

  /// Owner action to remove a member from the trip
  ///
  /// In en, this message translates to:
  /// **'Remove Member'**
  String get removeMember;

  /// Confirmation body before removing a member
  ///
  /// In en, this message translates to:
  /// **'Remove this member from the trip? Expenses they recorded stay in the budget.'**
  String get removeMemberConfirm;

  /// Snackbar after a member was removed
  ///
  /// In en, this message translates to:
  /// **'Member removed'**
  String get memberRemoved;

  /// Label of the payer selector in the expense sheet
  ///
  /// In en, this message translates to:
  /// **'Paid by'**
  String get paidByLabel;

  /// Expense attribution when payer and creator are the same
  ///
  /// In en, this message translates to:
  /// **'Paid by {name}'**
  String paidByName(String name);

  /// Expense attribution when someone else recorded the expense
  ///
  /// In en, this message translates to:
  /// **'Paid by {payer} • Added by {creator}'**
  String paidByAndAddedBy(String payer, String creator);

  /// Analytics tab: spending grouped by payer
  ///
  /// In en, this message translates to:
  /// **'Payer Breakdown'**
  String get payerBreakdown;

  /// Tooltip: exchange rate frozen when the expense was entered
  ///
  /// In en, this message translates to:
  /// **'Entry-time rate: 1 {from} = {rate} {to}'**
  String lockedExchangeRate(String from, String rate, String to);

  /// Large headline on the auth screen in sign-in mode
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get authHeadlineSignIn;

  /// Large headline on the auth screen in sign-up mode
  ///
  /// In en, this message translates to:
  /// **'Create your account'**
  String get authHeadlineSignUp;

  /// Placeholder of the password fields on the auth screen
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get authPasswordHint;

  /// Accessibility label/tooltip of the language chip on the auth screen
  ///
  /// In en, this message translates to:
  /// **'Change language'**
  String get authChangeLanguage;

  /// Settings switch: opt-in to marketing push notifications
  ///
  /// In en, this message translates to:
  /// **'Offers & campaign notifications'**
  String get marketingNotificationsTitle;

  /// Subtitle of the marketing push opt-in switch
  ///
  /// In en, this message translates to:
  /// **'Optional. Get discounts and promotions. You can turn this off at any time.'**
  String get marketingNotificationsSubtitle;

  /// Vault PIN reset: re-authenticate with account password
  ///
  /// In en, this message translates to:
  /// **'For your security, confirm it\'s you with your account password before setting a new vault PIN.'**
  String get vaultPinResetPasswordDesc;

  /// Vault PIN reset: re-authenticate with Google sign-in
  ///
  /// In en, this message translates to:
  /// **'For your security, sign in with Google again to confirm it\'s you before setting a new vault PIN.'**
  String get vaultPinResetGoogleDesc;

  /// Vault PIN reset: account could not be verified
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t verify your account. Sign in again and retry resetting your vault PIN.'**
  String get vaultPinResetSignInRequired;

  /// Title/button for the in-app buddy QR scanner
  ///
  /// In en, this message translates to:
  /// **'Scan QR Code'**
  String get buddyQrScanTitle;

  /// Subtitle of the scan tile in the add-friend sheet
  ///
  /// In en, this message translates to:
  /// **'Add a buddy by scanning their PackBuddy QR'**
  String get buddyQrScanSubtitle;

  /// Hint shown over the camera preview
  ///
  /// In en, this message translates to:
  /// **'Point your camera at a PackBuddy QR code'**
  String get buddyQrScanHint;

  /// Scanned code is not a PackBuddy buddy QR
  ///
  /// In en, this message translates to:
  /// **'This isn\'t a valid PackBuddy QR code.'**
  String get buddyQrInvalid;

  /// Camera permission denied for the QR scanner
  ///
  /// In en, this message translates to:
  /// **'Camera access is off. Allow camera permission for PackBuddy in your device settings to scan QR codes.'**
  String get buddyQrCameraDenied;

  /// Camera could not be started for the QR scanner
  ///
  /// In en, this message translates to:
  /// **'The camera couldn\'t be started on this device.'**
  String get buddyQrCameraUnavailable;

  /// Shown instead of the QR when the user has no username
  ///
  /// In en, this message translates to:
  /// **'Choose a username in your profile to get your personal QR code.'**
  String get buddyQrNoUsername;

  /// Share sheet button that exports the trip expenses as a .csv report (Pro)
  ///
  /// In en, this message translates to:
  /// **'Expense report (CSV)'**
  String get csvExportButton;

  /// Share subject for the CSV expense report
  ///
  /// In en, this message translates to:
  /// **'PackBuddy expense report: {title}'**
  String csvExportSubject(String title);

  /// SnackBar when writing or sharing the CSV report fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t create the expense report. Please try again.'**
  String get csvExportFailed;

  /// CSV column header: expense title/description
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get csvColumnDescription;

  /// CSV column header: original currency code
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get csvColumnCurrency;

  /// CSV column header: amount converted to the trip currency
  ///
  /// In en, this message translates to:
  /// **'Amount ({currency})'**
  String csvColumnAmountIn(String currency);

  /// CSV summary row label: subtotal of one category
  ///
  /// In en, this message translates to:
  /// **'Category subtotal'**
  String get csvCategorySubtotal;

  /// CSV summary row label: subtotal paid by one person
  ///
  /// In en, this message translates to:
  /// **'Payer subtotal'**
  String get csvPayerSubtotal;

  /// Vault PIN reset: a one-time code was e-mailed to the masked address
  ///
  /// In en, this message translates to:
  /// **'We e-mailed a 6-digit code to {email}. Enter it below; it expires in 10 minutes.'**
  String vaultPinResetEmailDesc(String email);

  /// No description provided for @vaultPinResetCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get vaultPinResetCodeLabel;

  /// No description provided for @vaultPinResetResendCode.
  ///
  /// In en, this message translates to:
  /// **'Send a new code'**
  String get vaultPinResetResendCode;

  /// No description provided for @vaultPinResetCodeInvalid.
  ///
  /// In en, this message translates to:
  /// **'That code is not correct. Check the e-mail and try again.'**
  String get vaultPinResetCodeInvalid;

  /// No description provided for @vaultPinResetCodeExpired.
  ///
  /// In en, this message translates to:
  /// **'This code has expired or was tried too many times. Send a new code.'**
  String get vaultPinResetCodeExpired;

  /// Shared-trip role that can add and edit content
  ///
  /// In en, this message translates to:
  /// **'Editor'**
  String get roleEditor;

  /// Shared-trip role that can only read
  ///
  /// In en, this message translates to:
  /// **'Viewer'**
  String get roleViewer;

  /// Badge shown on a shared trip the user can only view
  ///
  /// In en, this message translates to:
  /// **'Read-only'**
  String get readOnlyBadge;

  /// Owner action / tooltip to switch a member between editor and viewer
  ///
  /// In en, this message translates to:
  /// **'Change role'**
  String get changeRole;

  /// Snackbar after the owner changed a member role
  ///
  /// In en, this message translates to:
  /// **'Role updated'**
  String get memberRoleUpdated;

  /// Subtitle of the editor option in the role menu
  ///
  /// In en, this message translates to:
  /// **'Can add and edit expenses, plans and packing'**
  String get roleEditorHint;

  /// Subtitle of the viewer option in the role menu
  ///
  /// In en, this message translates to:
  /// **'Can only view the trip'**
  String get roleViewerHint;

  /// Expense sheet: title of the split section
  ///
  /// In en, this message translates to:
  /// **'Split between'**
  String get splitBetween;

  /// Expense sheet: equal split mode
  ///
  /// In en, this message translates to:
  /// **'Equally'**
  String get splitEqually;

  /// Expense sheet: custom amount per person mode
  ///
  /// In en, this message translates to:
  /// **'Custom amounts'**
  String get splitCustom;

  /// Expense sheet: validation when nobody is selected
  ///
  /// In en, this message translates to:
  /// **'Select at least one person'**
  String get splitSelectAtLeastOne;

  /// Expense sheet: amount not yet assigned in custom split
  ///
  /// In en, this message translates to:
  /// **'Left to assign: {amount}'**
  String splitLeftToAssign(String amount);

  /// Expense sheet: validation when custom shares do not add up
  ///
  /// In en, this message translates to:
  /// **'Shares must add up to {amount}'**
  String splitMustTotal(String amount);

  /// Title of the shared-trip debt summary card
  ///
  /// In en, this message translates to:
  /// **'Who owes whom'**
  String get settleUpTitle;

  /// Subtitle of the debt summary card
  ///
  /// In en, this message translates to:
  /// **'Fewest payments to settle up, in {currency}'**
  String settleUpSubtitle(String currency);

  /// Debt summary when nobody owes anything
  ///
  /// In en, this message translates to:
  /// **'All settled up'**
  String get settleUpAllSettled;

  /// Button that records a debt transfer as paid
  ///
  /// In en, this message translates to:
  /// **'Mark paid'**
  String get settleUpMarkPaid;

  /// Snackbar after marking a transfer as paid
  ///
  /// In en, this message translates to:
  /// **'Payment recorded'**
  String get settleUpRecorded;

  /// Screen-reader label of one debt transfer row
  ///
  /// In en, this message translates to:
  /// **'{from} owes {to} {amount}'**
  String settleUpTransferSemantics(String from, String to, String amount);

  /// Global search filter chip for itinerary activities
  ///
  /// In en, this message translates to:
  /// **'Activities'**
  String get searchFilterActivities;

  /// Global search result badge for an itinerary activity
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get searchTypeActivity;

  /// Tooltip of the map icon that opens an activity location in a maps app
  ///
  /// In en, this message translates to:
  /// **'Open in Maps'**
  String get itineraryOpenInMaps;

  /// Snackbar when no maps app or browser could open the location
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open a maps app'**
  String get itineraryMapOpenFailed;

  /// Activity sheet: label of the start-time reminder choice
  ///
  /// In en, this message translates to:
  /// **'Reminder'**
  String get activityReminderLabel;

  /// Activity sheet: reminder choice that disables the reminder
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get activityReminderOff;

  /// Activity sheet: remind N minutes before start
  ///
  /// In en, this message translates to:
  /// **'{minutes} min before'**
  String activityReminderMinutes(int minutes);

  /// Activity sheet: remind one hour before start
  ///
  /// In en, this message translates to:
  /// **'1 hour before'**
  String get activityReminderOneHour;

  /// Notification title: a vault document expires soon
  ///
  /// In en, this message translates to:
  /// **'{title} expires soon'**
  String notificationDocumentExpiryTitle(String title);

  /// Notification body: days until expiry and the expiry date
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{Expires tomorrow ({date})} other{Expires in {days} days ({date})}}'**
  String notificationDocumentExpiryBody(int days, String date);

  /// Notification title: a planned activity starts soon
  ///
  /// In en, this message translates to:
  /// **'Coming up: {title}'**
  String notificationActivityTitle(String title);

  /// Notification body: activity start time
  ///
  /// In en, this message translates to:
  /// **'Starts at {time}'**
  String notificationActivityBody(String time);

  /// Notification body: activity start time and place
  ///
  /// In en, this message translates to:
  /// **'Starts at {time} · {place}'**
  String notificationActivityBodyWithPlace(String time, String place);

  /// Notification title: 80 percent of a trip budget spent
  ///
  /// In en, this message translates to:
  /// **'{trip}: 80% of budget used'**
  String notificationBudget80Title(String trip);

  /// Notification title: a trip budget was exceeded
  ///
  /// In en, this message translates to:
  /// **'{trip}: budget exceeded'**
  String notificationBudgetExceededTitle(String trip);

  /// Notification body: amount spent of the budget (formatted money)
  ///
  /// In en, this message translates to:
  /// **'Spent {spent} of {budget}'**
  String notificationBudgetBody(String spent, String budget);

  /// Settings switch title: document expiry reminders
  ///
  /// In en, this message translates to:
  /// **'Document Expiry Reminders'**
  String get reminderSettingsDocumentExpiry;

  /// Settings switch subtitle: document expiry reminders
  ///
  /// In en, this message translates to:
  /// **'Before passports, visas and insurance expire'**
  String get reminderSettingsDocumentExpirySubtitle;

  /// Settings switch title: activity start reminders
  ///
  /// In en, this message translates to:
  /// **'Activity Reminders'**
  String get reminderSettingsActivity;

  /// Settings switch subtitle: activity start reminders
  ///
  /// In en, this message translates to:
  /// **'Before planned activities start'**
  String get reminderSettingsActivitySubtitle;

  /// Settings switch title: budget threshold alerts
  ///
  /// In en, this message translates to:
  /// **'Budget Alerts'**
  String get reminderSettingsBudget;

  /// Settings switch subtitle: budget threshold alerts
  ///
  /// In en, this message translates to:
  /// **'When spending reaches 80% and 100%'**
  String get reminderSettingsBudgetSubtitle;

  /// Vault: label of the optional document expiry date field
  ///
  /// In en, this message translates to:
  /// **'Expiry date'**
  String get documentExpiryDateLabel;

  /// Vault: placeholder of the empty expiry date field
  ///
  /// In en, this message translates to:
  /// **'Add expiry date'**
  String get documentExpiryDateAdd;

  /// Vault: tooltip of the button that clears the expiry date
  ///
  /// In en, this message translates to:
  /// **'Remove expiry date'**
  String get documentExpiryDateClear;

  /// Vault: badge of an expired document
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get documentExpired;

  /// Vault: badge of a document expiring within 30 days
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =0{Expires today} =1{Expires tomorrow} other{Expires in {days} days}}'**
  String documentExpiresIn(int days);

  /// Vault: badge of a valid document with its expiry date
  ///
  /// In en, this message translates to:
  /// **'Valid until {date}'**
  String documentValidUntil(String date);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'ar',
    'de',
    'el',
    'en',
    'es',
    'fr',
    'hi',
    'id',
    'it',
    'ja',
    'ko',
    'nl',
    'pl',
    'pt',
    'ru',
    'sv',
    'th',
    'tr',
    'vi',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'de':
      return AppLocalizationsDe();
    case 'el':
      return AppLocalizationsEl();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'hi':
      return AppLocalizationsHi();
    case 'id':
      return AppLocalizationsId();
    case 'it':
      return AppLocalizationsIt();
    case 'ja':
      return AppLocalizationsJa();
    case 'ko':
      return AppLocalizationsKo();
    case 'nl':
      return AppLocalizationsNl();
    case 'pl':
      return AppLocalizationsPl();
    case 'pt':
      return AppLocalizationsPt();
    case 'ru':
      return AppLocalizationsRu();
    case 'sv':
      return AppLocalizationsSv();
    case 'th':
      return AppLocalizationsTh();
    case 'tr':
      return AppLocalizationsTr();
    case 'vi':
      return AppLocalizationsVi();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
