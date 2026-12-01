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

  /// No description provided for @widgetHeaderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Live stats for active trips & world travel map'**
  String get widgetHeaderSubtitle;

  /// No description provided for @widgetAutoModeLabel.
  ///
  /// In en, this message translates to:
  /// **'🌟 Auto (Smart)'**
  String get widgetAutoModeLabel;

  /// No description provided for @widgetTripModeLabel.
  ///
  /// In en, this message translates to:
  /// **'✈️ Active Trip'**
  String get widgetTripModeLabel;

  /// No description provided for @widgetWorldMapModeLabel.
  ///
  /// In en, this message translates to:
  /// **'🌍 World Map'**
  String get widgetWorldMapModeLabel;

  /// No description provided for @widgetCurrencyConverterModeLabel.
  ///
  /// In en, this message translates to:
  /// **'💱 Currency Converter'**
  String get widgetCurrencyConverterModeLabel;

  /// No description provided for @widgetQuickExpenseModeLabel.
  ///
  /// In en, this message translates to:
  /// **'💰 Quick Expense'**
  String get widgetQuickExpenseModeLabel;

  /// No description provided for @widgetCurrencyHeader.
  ///
  /// In en, this message translates to:
  /// **'PackBuddy • Rates'**
  String get widgetCurrencyHeader;

  /// No description provided for @widgetExpenseHeader.
  ///
  /// In en, this message translates to:
  /// **'PackBuddy • Budget'**
  String get widgetExpenseHeader;

  /// No description provided for @widgetShowContinentsLabel.
  ///
  /// In en, this message translates to:
  /// **'Show Continent Stats'**
  String get widgetShowContinentsLabel;

  /// No description provided for @widgetShowWishlistLabel.
  ///
  /// In en, this message translates to:
  /// **'Show Wishlist Countries'**
  String get widgetShowWishlistLabel;

  /// No description provided for @widgetShowLiveRateLabel.
  ///
  /// In en, this message translates to:
  /// **'Show Live / Offline Indicator'**
  String get widgetShowLiveRateLabel;

  /// No description provided for @widgetShowReverseRateLabel.
  ///
  /// In en, this message translates to:
  /// **'Show Inverse Conversion Rate'**
  String get widgetShowReverseRateLabel;

  /// No description provided for @widgetShowRemainingBudgetLabel.
  ///
  /// In en, this message translates to:
  /// **'Show Remaining Budget'**
  String get widgetShowRemainingBudgetLabel;

  /// No description provided for @widgetShowLastExpenseLabel.
  ///
  /// In en, this message translates to:
  /// **'Show Last Expense Summary'**
  String get widgetShowLastExpenseLabel;

  /// No description provided for @widgetWorldHeader.
  ///
  /// In en, this message translates to:
  /// **'PackBuddy • World'**
  String get widgetWorldHeader;

  /// No description provided for @widgetTripHeader.
  ///
  /// In en, this message translates to:
  /// **'PackBuddy • Trip'**
  String get widgetTripHeader;

  /// No description provided for @widgetVisitedTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{World Map} one{{count} Country Visited} other{{count} Countries Visited}}'**
  String widgetVisitedTitle(int count);

  /// No description provided for @widgetContinentsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Mark countries on map} one{{count} Continent Explored} other{{count} Continents Explored}}'**
  String widgetContinentsSubtitle(int count);

  /// No description provided for @widgetExplorationRateLabel.
  ///
  /// In en, this message translates to:
  /// **'Exploration Rate'**
  String get widgetExplorationRateLabel;

  /// No description provided for @widgetVisitedStatLabel.
  ///
  /// In en, this message translates to:
  /// **'✈️ {count} Visited'**
  String widgetVisitedStatLabel(int count);

  /// No description provided for @widgetWishlistStatLabel.
  ///
  /// In en, this message translates to:
  /// **'🌟 {count} Wishlist'**
  String widgetWishlistStatLabel(int count);

  /// No description provided for @widgetContinentsStatLabel.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{🌍 {count} Continent} other{🌍 {count} Continents}}'**
  String widgetContinentsStatLabel(int count);

  /// No description provided for @widgetLegendLived.
  ///
  /// In en, this message translates to:
  /// **'Lived'**
  String get widgetLegendLived;

  /// No description provided for @widgetLegendVisited.
  ///
  /// In en, this message translates to:
  /// **'Visited'**
  String get widgetLegendVisited;

  /// No description provided for @widgetLegendWishlist.
  ///
  /// In en, this message translates to:
  /// **'Wishlist'**
  String get widgetLegendWishlist;

  /// No description provided for @widgetDaysSuffix.
  ///
  /// In en, this message translates to:
  /// **'d'**
  String get widgetDaysSuffix;

  /// No description provided for @widgetFormatDaysUntil.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =0{Today} other{{days} days left}}'**
  String widgetFormatDaysUntil(int days);

  /// No description provided for @widgetDefaultDestination.
  ///
  /// In en, this message translates to:
  /// **'Plan your next trip'**
  String get widgetDefaultDestination;

  /// No description provided for @widgetPackingLabel.
  ///
  /// In en, this message translates to:
  /// **'Packing'**
  String get widgetPackingLabel;

  /// No description provided for @widgetSpentLabel.
  ///
  /// In en, this message translates to:
  /// **'Spent'**
  String get widgetSpentLabel;

  /// No description provided for @widgetBudgetLabel.
  ///
  /// In en, this message translates to:
  /// **'Budget'**
  String get widgetBudgetLabel;

  /// No description provided for @widgetCountdownActive.
  ///
  /// In en, this message translates to:
  /// **'Countdown active'**
  String get widgetCountdownActive;

  /// No description provided for @widgetThemeSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Widget Theme & Colors'**
  String get widgetThemeSectionTitle;

  /// No description provided for @widgetDarkThemesCategory.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get widgetDarkThemesCategory;

  /// No description provided for @widgetLightThemesCategory.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get widgetLightThemesCategory;

  /// No description provided for @widgetThemeName.
  ///
  /// In en, this message translates to:
  /// **'{themeKey, select, cherryBlossom{Sakura} cyberpunk{Cyberpunk} emerald{Aurora} galaxy{Galaxy} goldenHour{Golden Hour} light{Clean Light} matcha{Matcha} minimalLight{Nordic} monochromeDark{Carbon} nordicForest{Fjord} ocean{Deep Ocean} oceanLight{Mediterranean} pastelDream{Pastel Dream} sandLight{Sahara} sunset{Sunset Amber} vintageSepia{Parchment} volcano{Volcano} other{Midnight Navy}}'**
  String widgetThemeName(String themeKey);

  /// No description provided for @widgetSpentBudgetLabel.
  ///
  /// In en, this message translates to:
  /// **'Spent Budget'**
  String get widgetSpentBudgetLabel;

  /// No description provided for @widgetRemainingBudgetTitle.
  ///
  /// In en, this message translates to:
  /// **'Remaining Budget'**
  String get widgetRemainingBudgetTitle;

  /// No description provided for @widgetLastExpenseLabel.
  ///
  /// In en, this message translates to:
  /// **'Last Expense'**
  String get widgetLastExpenseLabel;

  /// No description provided for @widgetNoExpensesLoggedLabel.
  ///
  /// In en, this message translates to:
  /// **'No expenses recorded yet'**
  String get widgetNoExpensesLoggedLabel;

  /// No description provided for @widgetAddExpenseActionLabel.
  ///
  /// In en, this message translates to:
  /// **'+ Add Expense'**
  String get widgetAddExpenseActionLabel;

  /// No description provided for @widgetQuickLogBadge.
  ///
  /// In en, this message translates to:
  /// **'Quick Log'**
  String get widgetQuickLogBadge;

  /// No description provided for @widgetQuickConversionsLabel.
  ///
  /// In en, this message translates to:
  /// **'Quick Conversions'**
  String get widgetQuickConversionsLabel;

  /// No description provided for @widgetLiveRatesLabel.
  ///
  /// In en, this message translates to:
  /// **'Live Rates'**
  String get widgetLiveRatesLabel;

  /// No description provided for @widgetAutoSyncLabel.
  ///
  /// In en, this message translates to:
  /// **'✓ Auto Bidirectional Sync'**
  String get widgetAutoSyncLabel;

  /// No description provided for @widgetOfflineReadyLabel.
  ///
  /// In en, this message translates to:
  /// **'Offline Ready'**
  String get widgetOfflineReadyLabel;

  /// No description provided for @widgetDefaultTripTitle.
  ///
  /// In en, this message translates to:
  /// **'Rome Trip'**
  String get widgetDefaultTripTitle;

  /// No description provided for @widgetAddAction.
  ///
  /// In en, this message translates to:
  /// **'+ Add'**
  String get widgetAddAction;

  /// No description provided for @legalTitle.
  ///
  /// In en, this message translates to:
  /// **'User Agreement & Privacy Consent'**
  String get legalTitle;

  /// No description provided for @legalSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Legal disclosure and explicit consent regarding the collection, encryption, processing, and protection of your personal data.'**
  String get legalSubtitle;

  /// No description provided for @legalTabSummary.
  ///
  /// In en, this message translates to:
  /// **'Summary & Permissions'**
  String get legalTabSummary;

  /// No description provided for @legalTabArticles.
  ///
  /// In en, this message translates to:
  /// **'Full Legal Text (10 Articles)'**
  String get legalTabArticles;

  /// No description provided for @legalReviewButtonLabel.
  ///
  /// In en, this message translates to:
  /// **'Review Agreement'**
  String get legalReviewButtonLabel;

  /// No description provided for @legalMandatoryTermsCheckbox.
  ///
  /// In en, this message translates to:
  /// **'I have read, understood, and accept the User Agreement and Privacy Policy. (Required)'**
  String get legalMandatoryTermsCheckbox;

  /// No description provided for @legalMandatoryDataConsentCheckbox.
  ///
  /// In en, this message translates to:
  /// **'I give explicit consent to the processing and secure storage of my personal, travel, and vault data as detailed above. (Required)'**
  String get legalMandatoryDataConsentCheckbox;

  /// No description provided for @legalOptionalAnalyticsCheckbox.
  ///
  /// In en, this message translates to:
  /// **'I allow the collection of usage statistics and crash reports (PostHog EU) to improve the app. (Optional)'**
  String get legalOptionalAnalyticsCheckbox;

  /// No description provided for @legalMandatoryAnalyticsCheckbox.
  ///
  /// In en, this message translates to:
  /// **'I allow the collection of usage statistics and crash reports (PostHog EU) to improve the app. (Optional)'**
  String get legalMandatoryAnalyticsCheckbox;

  /// No description provided for @legalPrivacyPolicyLink.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get legalPrivacyPolicyLink;

  /// No description provided for @legalTermsLink.
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get legalTermsLink;

  /// No description provided for @legalAcceptButton.
  ///
  /// In en, this message translates to:
  /// **'Accept & Continue'**
  String get legalAcceptButton;

  /// No description provided for @legalDeclineButton.
  ///
  /// In en, this message translates to:
  /// **'Decline & Exit'**
  String get legalDeclineButton;

  /// No description provided for @legalDeclineDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Decline Agreement?'**
  String get legalDeclineDialogTitle;

  /// No description provided for @legalDeclineDialogContent.
  ///
  /// In en, this message translates to:
  /// **'In accordance with GDPR, KVKK, and privacy regulations, PackBuddy cannot be used without accepting the User Agreement and Data Consent. You will be logged out. Are you sure you want to exit?'**
  String get legalDeclineDialogContent;

  /// No description provided for @legalValidationMustAccept.
  ///
  /// In en, this message translates to:
  /// **'Please check the required checkboxes to continue using the application.'**
  String get legalValidationMustAccept;

  /// No description provided for @legalAcceptedStatus.
  ///
  /// In en, this message translates to:
  /// **'Agreement Accepted: Version {version}'**
  String legalAcceptedStatus(String version);

  /// No description provided for @legalCloseButton.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get legalCloseButton;

  /// No description provided for @storyWorldTravelerHeader.
  ///
  /// In en, this message translates to:
  /// **'WORLD TRAVELER'**
  String get storyWorldTravelerHeader;

  /// No description provided for @storyMinimalQuote.
  ///
  /// In en, this message translates to:
  /// **'\"The world is a book and those who do not travel read only one page.\"'**
  String get storyMinimalQuote;

  /// No description provided for @storyShowcaseExploredBadge.
  ///
  /// In en, this message translates to:
  /// **'{count} COUNTRIES EXPLORED'**
  String storyShowcaseExploredBadge(int count);

  /// No description provided for @storyJourneyLogHeader.
  ///
  /// In en, this message translates to:
  /// **'JOURNEY LOG'**
  String get storyJourneyLogHeader;

  /// No description provided for @storyExplorationRateHeader.
  ///
  /// In en, this message translates to:
  /// **'EXPLORATION RATE'**
  String get storyExplorationRateHeader;

  /// No description provided for @storyCountriesCountBadge.
  ///
  /// In en, this message translates to:
  /// **'{count} COUNTRIES'**
  String storyCountriesCountBadge(int count);

  /// No description provided for @storyContinentsCountBadge.
  ///
  /// In en, this message translates to:
  /// **'{count} CONTINENTS'**
  String storyContinentsCountBadge(int count);

  /// No description provided for @storyPostcardHeader.
  ///
  /// In en, this message translates to:
  /// **'POSTCARD'**
  String get storyPostcardHeader;

  /// No description provided for @storyPostcardCaption.
  ///
  /// In en, this message translates to:
  /// **'🌍 World Travel Keepsake • {count} Countries Explored'**
  String storyPostcardCaption(int count);

  /// No description provided for @storyPostcardNote.
  ///
  /// In en, this message translates to:
  /// **'Unforgettable travel memories across {visitedCount} countries and {continentsCount} continents.'**
  String storyPostcardNote(int visitedCount, int continentsCount);

  /// No description provided for @storyInfographicHeader.
  ///
  /// In en, this message translates to:
  /// **'INFOGRAPHIC'**
  String get storyInfographicHeader;

  /// No description provided for @storyVisaPendingBadge.
  ///
  /// In en, this message translates to:
  /// **'★ VISA CLEARANCE PENDING ★'**
  String get storyVisaPendingBadge;

  /// No description provided for @storyTargetDestinationsHeader.
  ///
  /// In en, this message translates to:
  /// **'TARGET DESTINATIONS'**
  String get storyTargetDestinationsHeader;

  /// No description provided for @storyReadyForTakeoffHint.
  ///
  /// In en, this message translates to:
  /// **'Ready for takeoff • Mark your first visited country'**
  String get storyReadyForTakeoffHint;

  /// No description provided for @storyVisaAdmittedStamp.
  ///
  /// In en, this message translates to:
  /// **'★ ADMITTED ★'**
  String get storyVisaAdmittedStamp;

  /// No description provided for @storyNextRadarHeader.
  ///
  /// In en, this message translates to:
  /// **'NEXT ON THE RADAR'**
  String get storyNextRadarHeader;

  /// No description provided for @storyHorizonAwaitsHeader.
  ///
  /// In en, this message translates to:
  /// **'HORIZON AWAITS'**
  String get storyHorizonAwaitsHeader;

  /// No description provided for @storyExplorerEmptyPrompt.
  ///
  /// In en, this message translates to:
  /// **'Every great journey begins with a single step • Start exploring new countries'**
  String get storyExplorerEmptyPrompt;

  /// No description provided for @storyNewAdventuresPrompt.
  ///
  /// In en, this message translates to:
  /// **'New routes, new adventures • Start exploring'**
  String get storyNewAdventuresPrompt;

  /// No description provided for @storyThemeName.
  ///
  /// In en, this message translates to:
  /// **'{themeKey, select, cherryBlossom{Sakura} cyberpunk{Cyberpunk} emerald{Aurora} galaxy{Galaxy} goldenHour{Golden Hour} matcha{Matcha} midnight{Midnight} minimalLight{Nordic} monochromeDark{Carbon} nordicForest{Fjord} oceanLight{Mediterranean} pastelDream{Pastel Dream} sandLight{Sahara} sunset{Sunset} vintageSepia{Parchment} volcano{Volcano} other{Custom}}'**
  String storyThemeName(String themeKey);

  /// No description provided for @storyLayoutName.
  ///
  /// In en, this message translates to:
  /// **'{layout, select, passport{Passport} minimal{Minimal} showcase{Showcase} journey{Journey} polaroid{Postcard} infographic{Infographic} other{Classic}}'**
  String storyLayoutName(String layout);

  /// No description provided for @budgetMakeTripCurrency.
  ///
  /// In en, this message translates to:
  /// **'Make {currency} Trip Currency'**
  String budgetMakeTripCurrency(String currency);

  /// No description provided for @budgetSetAsBaseCurrency.
  ///
  /// In en, this message translates to:
  /// **'Set {currency} as the trip base currency'**
  String budgetSetAsBaseCurrency(String currency);

  /// No description provided for @budgetTripCurrencyUpdated.
  ///
  /// In en, this message translates to:
  /// **'Trip currency updated to {currency}'**
  String budgetTripCurrencyUpdated(String currency);

  /// No description provided for @budgetViewingIn.
  ///
  /// In en, this message translates to:
  /// **'Viewing in {currency}'**
  String budgetViewingIn(String currency);

  /// No description provided for @budgetChartTypeCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get budgetChartTypeCategory;

  /// No description provided for @budgetChartTypePayment.
  ///
  /// In en, this message translates to:
  /// **'Payment Method'**
  String get budgetChartTypePayment;

  /// No description provided for @budgetChartTypeTimeline.
  ///
  /// In en, this message translates to:
  /// **'Daily Trend'**
  String get budgetChartTypeTimeline;

  /// No description provided for @budgetDeepStatsTitle.
  ///
  /// In en, this message translates to:
  /// **'Detailed Analytics & Insights'**
  String get budgetDeepStatsTitle;

  /// No description provided for @budgetAverageTransaction.
  ///
  /// In en, this message translates to:
  /// **'Avg. Transaction'**
  String get budgetAverageTransaction;

  /// No description provided for @budgetHighestExpense.
  ///
  /// In en, this message translates to:
  /// **'Highest Expense'**
  String get budgetHighestExpense;

  /// No description provided for @budgetLowestExpense.
  ///
  /// In en, this message translates to:
  /// **'Lowest Expense'**
  String get budgetLowestExpense;

  /// No description provided for @budgetPeakSpendDay.
  ///
  /// In en, this message translates to:
  /// **'Peak Spend Day'**
  String get budgetPeakSpendDay;

  /// No description provided for @budgetCashVsCard.
  ///
  /// In en, this message translates to:
  /// **'Cash vs. Card'**
  String get budgetCashVsCard;

  /// No description provided for @budgetSafeDailySpend.
  ///
  /// In en, this message translates to:
  /// **'Safe Daily Budget'**
  String get budgetSafeDailySpend;

  /// No description provided for @budgetCategoryDiversity.
  ///
  /// In en, this message translates to:
  /// **'Category Diversity'**
  String get budgetCategoryDiversity;

  /// No description provided for @budgetTimelineDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{({count} day)} other{({count} days)}}'**
  String budgetTimelineDays(int count);

  /// No description provided for @budgetPeakLabel.
  ///
  /// In en, this message translates to:
  /// **'Peak: {formattedAmount}'**
  String budgetPeakLabel(String formattedAmount);

  /// No description provided for @budgetDeepStatsCollapse.
  ///
  /// In en, this message translates to:
  /// **'Tap to collapse'**
  String get budgetDeepStatsCollapse;

  /// No description provided for @budgetDeepStatsExplore.
  ///
  /// In en, this message translates to:
  /// **'Explore detailed analytics'**
  String get budgetDeepStatsExplore;

  /// No description provided for @budgetFormatRatioPercent.
  ///
  /// In en, this message translates to:
  /// **'{cardPct}% / {cashPct}%'**
  String budgetFormatRatioPercent(int cardPct, int cashPct);

  /// No description provided for @budgetCardVsCashSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Card / Cash'**
  String get budgetCardVsCashSubtitle;

  /// No description provided for @budgetFormatCategoryCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} Category} other{{count} Categories}}'**
  String budgetFormatCategoryCount(int count);

  /// No description provided for @budgetFormatTopCategory.
  ///
  /// In en, this message translates to:
  /// **'Top: {categoryName}'**
  String budgetFormatTopCategory(String categoryName);

  /// No description provided for @budgetPerRemainingDay.
  ///
  /// In en, this message translates to:
  /// **'Per remaining day'**
  String get budgetPerRemainingDay;

  /// No description provided for @budgetDailyAverage.
  ///
  /// In en, this message translates to:
  /// **'Daily average'**
  String get budgetDailyAverage;

  /// No description provided for @budgetCountriesCovered.
  ///
  /// In en, this message translates to:
  /// **'{count} Countries Covered'**
  String budgetCountriesCovered(int count);

  /// No description provided for @budgetAllTripDestinations.
  ///
  /// In en, this message translates to:
  /// **'All Trip Destinations ({count})'**
  String budgetAllTripDestinations(int count);

  /// No description provided for @collabYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get collabYou;

  /// No description provided for @collabAddedByYou.
  ///
  /// In en, this message translates to:
  /// **'Added by you'**
  String get collabAddedByYou;

  /// No description provided for @collabLiveSharedTrip.
  ///
  /// In en, this message translates to:
  /// **'Live Shared Trip'**
  String get collabLiveSharedTrip;

  /// No description provided for @collabCollaborator.
  ///
  /// In en, this message translates to:
  /// **'Collaborator'**
  String get collabCollaborator;

  /// No description provided for @collabCollaboratorsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} collaborators'**
  String collabCollaboratorsCount(int count);

  /// No description provided for @collabOwner.
  ///
  /// In en, this message translates to:
  /// **'Trip Owner'**
  String get collabOwner;

  /// No description provided for @continentContinentName.
  ///
  /// In en, this message translates to:
  /// **'{continent, select, Europe{Europe} Asia{Asia} Americas{Americas} Africa{Africa} Oceania{Oceania} Antarctica{Antarctica} other{{continent}}}'**
  String continentContinentName(String continent);

  /// No description provided for @connOfflineBanner.
  ///
  /// In en, this message translates to:
  /// **'You are offline — Changes will sync when reconnected'**
  String get connOfflineBanner;

  /// No description provided for @connSyncingBanner.
  ///
  /// In en, this message translates to:
  /// **'Syncing with cloud...'**
  String get connSyncingBanner;

  /// No description provided for @connSyncFailedBanner.
  ///
  /// In en, this message translates to:
  /// **'Sync failed — Tap to retry'**
  String get connSyncFailedBanner;

  /// No description provided for @connRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get connRetry;

  /// No description provided for @connSyncStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync Status & Log'**
  String get connSyncStatusTitle;

  /// No description provided for @connSyncStatusSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Two-way delta sync & automatic conflict resolution logs'**
  String get connSyncStatusSubtitle;

  /// No description provided for @connOnlineStatus.
  ///
  /// In en, this message translates to:
  /// **'Online (Cloud Connected)'**
  String get connOnlineStatus;

  /// No description provided for @connOfflineStatus.
  ///
  /// In en, this message translates to:
  /// **'Offline (Local Database Active)'**
  String get connOfflineStatus;

  /// No description provided for @connLastSync.
  ///
  /// In en, this message translates to:
  /// **'Last Successful Sync'**
  String get connLastSync;

  /// No description provided for @connPendingChanges.
  ///
  /// In en, this message translates to:
  /// **'Pending Local Changes'**
  String get connPendingChanges;

  /// No description provided for @connSyncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync Now'**
  String get connSyncNow;

  /// No description provided for @connSyncHistory.
  ///
  /// In en, this message translates to:
  /// **'Sync History'**
  String get connSyncHistory;

  /// No description provided for @connNoHistory.
  ///
  /// In en, this message translates to:
  /// **'No sync events recorded yet.'**
  String get connNoHistory;

  /// No description provided for @connClearHistory.
  ///
  /// In en, this message translates to:
  /// **'Clear History'**
  String get connClearHistory;

  /// No description provided for @connPendingChangesSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{All local changes are fully synchronized} one{{count} local change waiting to sync} other{{count} local changes waiting to sync}}'**
  String connPendingChangesSummary(int count);

  /// No description provided for @connTripsCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} Trip} other{{count} Trips}}'**
  String connTripsCountLabel(int count);

  /// No description provided for @connItemsCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} Item} other{{count} Items}}'**
  String connItemsCountLabel(int count);

  /// No description provided for @connExpensesCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} Expense} other{{count} Expenses}}'**
  String connExpensesCountLabel(int count);

  /// No description provided for @connDocumentsCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} Document} other{{count} Documents}}'**
  String connDocumentsCountLabel(int count);

  /// No description provided for @connSyncStatusTitleForStatus.
  ///
  /// In en, this message translates to:
  /// **'{status, select, noInternet{No Internet} upToDate{Sync Succeeded} other{Sync Error}}'**
  String connSyncStatusTitleForStatus(String status);

  /// No description provided for @connItemsSyncedSuccess.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} item synchronized with cloud} other{{count} items synchronized with cloud}}'**
  String connItemsSyncedSuccess(int count);

  /// No description provided for @connNeverSynced.
  ///
  /// In en, this message translates to:
  /// **'Never synced'**
  String get connNeverSynced;

  /// No description provided for @dashTravelerTitle.
  ///
  /// In en, this message translates to:
  /// **'Traveler'**
  String get dashTravelerTitle;

  /// No description provided for @dashSyncStatusBanner.
  ///
  /// In en, this message translates to:
  /// **'{statusKey, select, failed{Sync Failed} noInternet{Offline} syncing{Syncing...} upToDate{Up to date} other{Sync}}'**
  String dashSyncStatusBanner(String statusKey);

  /// No description provided for @dashGoodNight.
  ///
  /// In en, this message translates to:
  /// **'Good night, Traveler 🌙'**
  String get dashGoodNight;

  /// No description provided for @dashGreetingUser.
  ///
  /// In en, this message translates to:
  /// **'Hello, {name}'**
  String dashGreetingUser(String name);

  /// No description provided for @dashCustomizeHome.
  ///
  /// In en, this message translates to:
  /// **'Customize Home'**
  String get dashCustomizeHome;

  /// No description provided for @dashCustomizeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder sections or toggle visibility'**
  String get dashCustomizeSubtitle;

  /// No description provided for @dashResetDefault.
  ///
  /// In en, this message translates to:
  /// **'Reset to Default'**
  String get dashResetDefault;

  /// No description provided for @dashWideCard.
  ///
  /// In en, this message translates to:
  /// **'Wide Card'**
  String get dashWideCard;

  /// No description provided for @dashMiniBox.
  ///
  /// In en, this message translates to:
  /// **'Mini Box'**
  String get dashMiniBox;

  /// No description provided for @dashSectionActiveTrip.
  ///
  /// In en, this message translates to:
  /// **'Active Trip'**
  String get dashSectionActiveTrip;

  /// No description provided for @dashSectionLuggageChecklist.
  ///
  /// In en, this message translates to:
  /// **'Luggage & Checklist'**
  String get dashSectionLuggageChecklist;

  /// No description provided for @dashSectionCurrencyConverter.
  ///
  /// In en, this message translates to:
  /// **'Live Currency Converter'**
  String get dashSectionCurrencyConverter;

  /// No description provided for @dashSectionTravelMap.
  ///
  /// In en, this message translates to:
  /// **'World Travel Map'**
  String get dashSectionTravelMap;

  /// No description provided for @dashSectionVault.
  ///
  /// In en, this message translates to:
  /// **'Document Vault'**
  String get dashSectionVault;

  /// No description provided for @dashSectionTripComparison.
  ///
  /// In en, this message translates to:
  /// **'Compare Trips'**
  String get dashSectionTripComparison;

  /// No description provided for @dashSectionAllTrips.
  ///
  /// In en, this message translates to:
  /// **'My Trips & Budget'**
  String get dashSectionAllTrips;

  /// No description provided for @dashOfflineAndEncrypted.
  ///
  /// In en, this message translates to:
  /// **'Offline & Encrypted'**
  String get dashOfflineAndEncrypted;

  /// No description provided for @dashCountriesVisited.
  ///
  /// In en, this message translates to:
  /// **'Countries Visited'**
  String get dashCountriesVisited;

  /// No description provided for @dashCompareRoutesAndBudget.
  ///
  /// In en, this message translates to:
  /// **'Compare routes & budgets'**
  String get dashCompareRoutesAndBudget;

  /// No description provided for @dashVaultLockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Vault Locked ({time})'**
  String dashVaultLockedTitle(String time);

  /// No description provided for @dashVaultLockedDesc.
  ///
  /// In en, this message translates to:
  /// **'Too many incorrect attempts (5/5). For your security, the vault is temporarily locked for 10 minutes. You can wait or reset it using \"Forgot PIN\".'**
  String get dashVaultLockedDesc;

  /// No description provided for @dashVaultLockedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Too many incorrect attempts (5/5). Vault is locked for 10 minutes.'**
  String get dashVaultLockedSnackbar;

  /// No description provided for @dashVaultRemainingAttempts.
  ///
  /// In en, this message translates to:
  /// **'Attempts remaining: {remaining}/{max}'**
  String dashVaultRemainingAttempts(int remaining, int max);

  /// No description provided for @dashVaultIncorrectPinBanner.
  ///
  /// In en, this message translates to:
  /// **'Incorrect PIN! Attempts remaining: {remaining}/{max}'**
  String dashVaultIncorrectPinBanner(int remaining, int max);

  /// No description provided for @dashAdminBadge.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get dashAdminBadge;

  /// No description provided for @dashDiscountBadge.
  ///
  /// In en, this message translates to:
  /// **'{percent}% OFF'**
  String dashDiscountBadge(int percent);

  /// No description provided for @dashDealBadge.
  ///
  /// In en, this message translates to:
  /// **'Deal'**
  String get dashDealBadge;

  /// No description provided for @dashNoticeBadge.
  ///
  /// In en, this message translates to:
  /// **'Notice'**
  String get dashNoticeBadge;

  /// No description provided for @dashViewOffer.
  ///
  /// In en, this message translates to:
  /// **'View Offer →'**
  String get dashViewOffer;

  /// No description provided for @feedbackTitle.
  ///
  /// In en, this message translates to:
  /// **'Feedback & Suggestions'**
  String get feedbackTitle;

  /// No description provided for @feedbackSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Help us improve PackBuddy. Share your ideas, bug reports, and suggestions.'**
  String get feedbackSubtitle;

  /// No description provided for @feedbackInputHint.
  ///
  /// In en, this message translates to:
  /// **'Type your suggestion or feedback here (max 1000 characters)...'**
  String get feedbackInputHint;

  /// No description provided for @feedbackAttachImage.
  ///
  /// In en, this message translates to:
  /// **'Attach Image (Optional)'**
  String get feedbackAttachImage;

  /// No description provided for @feedbackSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit Feedback'**
  String get feedbackSubmit;

  /// No description provided for @feedbackSuccess.
  ///
  /// In en, this message translates to:
  /// **'Your feedback has been submitted successfully. Thank you for your contribution!'**
  String get feedbackSuccess;

  /// No description provided for @feedbackEmptyError.
  ///
  /// In en, this message translates to:
  /// **'Please enter your feedback text before submitting.'**
  String get feedbackEmptyError;

  /// No description provided for @feedbackAdminTitle.
  ///
  /// In en, this message translates to:
  /// **'User Suggestions & Feedback'**
  String get feedbackAdminTitle;

  /// No description provided for @feedbackAdminNoFeedback.
  ///
  /// In en, this message translates to:
  /// **'No user suggestions have been submitted yet.'**
  String get feedbackAdminNoFeedback;

  /// No description provided for @helpTitle.
  ///
  /// In en, this message translates to:
  /// **'Help & FAQ'**
  String get helpTitle;

  /// No description provided for @helpSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Frequently asked questions, guides and support'**
  String get helpSubtitle;

  /// No description provided for @helpSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search question or keyword...'**
  String get helpSearchHint;

  /// No description provided for @helpAllTopics.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get helpAllTopics;

  /// No description provided for @helpCategoryName.
  ///
  /// In en, this message translates to:
  /// **'{category, select, account{Account & Privacy} budget{Trips & Budget} checklist{Packing & Baggage} general{General} pro{PackBuddy Pro} sync{Cloud Sync} vault{Vault & Security} other{{category}}}'**
  String helpCategoryName(String category);

  /// No description provided for @helpContactUs.
  ///
  /// In en, this message translates to:
  /// **'Still have questions?'**
  String get helpContactUs;

  /// No description provided for @helpContactUsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Our support team is always ready to help you with your journey.'**
  String get helpContactUsSubtitle;

  /// No description provided for @helpSendEmail.
  ///
  /// In en, this message translates to:
  /// **'Contact Support'**
  String get helpSendEmail;

  /// No description provided for @helpReplayWalkthrough.
  ///
  /// In en, this message translates to:
  /// **'Replay Onboarding Tour'**
  String get helpReplayWalkthrough;

  /// No description provided for @helpNoResultsFound.
  ///
  /// In en, this message translates to:
  /// **'No matching questions or guides found.'**
  String get helpNoResultsFound;

  /// No description provided for @helpQuestion.
  ///
  /// In en, this message translates to:
  /// **'{id, select, accountDeletion{How can I request account and data deletion?} airlineBaggage{Where can I find airline baggage allowances and dimensions?} collaborativeTrips{How do shared collaborative trips and invite codes work?} currencyConversion{How does multi-currency expense tracking and conversion work?} dataExportPrivacy{Are my personal documents and data safe and private?} multiDeviceAccess{Can I use the same account across multiple devices?} offlineOperation{Does the app work offline without internet?} packBuddyProBenefits{What features are included in PackBuddy Pro?} restorePurchases{How do I restore my Pro subscription on a new device?} smartTemplates{How do I use smart packing list templates?} twoWaySync{When does two-way cloud sync trigger?} vaultBiometrics{How do I enable biometric lock (Face ID/fingerprint) for the Vault?} vaultPinForgot{What should I do if I forget my Vault PIN?} whatIsPackBuddy{What is PackBuddy and how does it work?} other{{id}}}'**
  String helpQuestion(String id);

  /// No description provided for @helpAnswer.
  ///
  /// In en, this message translates to:
  /// **'{id, select, accountDeletion{Go to Settings > Security & Account and select \"Delete Account\". Your account is placed in a 15-day safety grace period, after which all personal cloud and local records are permanently wiped.} airlineBaggage{Tap \"Airline Baggage Guide\" in the Checklist tab to browse carry-on, personal item, and checked baggage size/weight regulations for over 50 major international airlines.} collaborativeTrips{Open any trip, tap the \"Share\" action, and generate a unique invite code. When your travel companion enters this code in PackBuddy, both of you can view and collaborate on packing lists and expenses in real time.} currencyConversion{PackBuddy supports over 50 global currencies. When recording an expense, simply pick the transaction currency; the app automatically converts it to your trip\'s base currency using live exchange rates cached for offline use.} dataExportPrivacy{Your vault documents are encrypted with AES security and isolated per user via strict Firestore database rules. Your private data is never sold or shared with any third party.} multiDeviceAccess{Yes! Sign in with your registered account on your phone and tablet; your trips, safe documents, and baggage items will seamlessly stay synchronized across all your devices.} offlineOperation{Yes! PackBuddy is built with an offline-first architecture. All your trips, checklists, and expenses are saved locally in SQLite first. You can manage your travel without any internet connection. Once you reconnect, changes automatically sync with the cloud.} packBuddyProBenefits{PackBuddy Pro unlocks unlimited trips, high-capacity cloud document storage, collaborative shared lists, advanced budget analytics, and full access to airline baggage specifications.} restorePurchases{Open Settings > PackBuddy Pro and tap \"Restore Purchases\". Your active subscription linked to your Google Play or Apple account will immediately reactivate on your current device.} smartTemplates{In the Checklist tab, tap \"Smart Templates\" to instantly generate tailored packing lists for Summer Beach, Winter Ski, Business Trip, Camping, Backpacking, or Family Travel.} twoWaySync{Sync triggers automatically whenever the app opens, connectivity is restored, or a record is modified. Two-way delta synchronization reconciles local and remote changes based on timestamps without data loss.} vaultBiometrics{Navigate to Settings > Security or inside the Vault settings, and toggle \"Biometric Unlock\". Once enabled, you can seamlessly open your encrypted vault using Face ID, Touch ID, or fingerprint authentication.} vaultPinForgot{On the Vault unlock screen, tap \"Forgot PIN\" to initiate recovery. If you are signed in via Google or verified email, you can securely reset your PIN through identity confirmation.} whatIsPackBuddy{PackBuddy is a minimalist, offline-first travel companion that helps you organize your journeys from start to finish. It combines multi-currency budget tracking, smart luggage checklists, an encrypted document vault, and an interactive world travel map in one place.} other{}}'**
  String helpAnswer(String id);

  /// No description provided for @itinItineraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Day-by-Day Itinerary'**
  String get itinItineraryTitle;

  /// No description provided for @itinDay.
  ///
  /// In en, this message translates to:
  /// **'Day {dayNumber}'**
  String itinDay(int dayNumber);

  /// No description provided for @itinAddActivity.
  ///
  /// In en, this message translates to:
  /// **'Add Activity'**
  String get itinAddActivity;

  /// No description provided for @itinEditActivity.
  ///
  /// In en, this message translates to:
  /// **'Edit Activity'**
  String get itinEditActivity;

  /// No description provided for @itinActivityTitle.
  ///
  /// In en, this message translates to:
  /// **'Activity Title'**
  String get itinActivityTitle;

  /// No description provided for @itinRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get itinRequired;

  /// No description provided for @itinTitleRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter an activity title'**
  String get itinTitleRequired;

  /// No description provided for @itinTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get itinTime;

  /// No description provided for @itinStartTime.
  ///
  /// In en, this message translates to:
  /// **'Start Time'**
  String get itinStartTime;

  /// No description provided for @itinEndTime.
  ///
  /// In en, this message translates to:
  /// **'End / Return'**
  String get itinEndTime;

  /// No description provided for @itinFlexible.
  ///
  /// In en, this message translates to:
  /// **'Flexible'**
  String get itinFlexible;

  /// No description provided for @itinOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get itinOptional;

  /// No description provided for @itinCost.
  ///
  /// In en, this message translates to:
  /// **'Cost / Budget'**
  String get itinCost;

  /// No description provided for @itinDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Activity'**
  String get itinDeleteConfirmTitle;

  /// No description provided for @itinDeleteConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this activity?'**
  String get itinDeleteConfirmMessage;

  /// No description provided for @itinCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get itinCancel;

  /// No description provided for @itinLocation.
  ///
  /// In en, this message translates to:
  /// **'Location / Venue'**
  String get itinLocation;

  /// No description provided for @itinCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get itinCategory;

  /// No description provided for @itinNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes & Details'**
  String get itinNotes;

  /// No description provided for @itinSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get itinSave;

  /// No description provided for @itinDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get itinDelete;

  /// No description provided for @itinNoActivities.
  ///
  /// In en, this message translates to:
  /// **'No activities planned yet for this day'**
  String get itinNoActivities;

  /// No description provided for @itinNoActivitiesHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the button below to add your first activity.'**
  String get itinNoActivitiesHint;

  /// No description provided for @itinCategoryLabel.
  ///
  /// In en, this message translates to:
  /// **'{category, select, activity{Activity & Adventure} food{Food & Dining} lodging{Lodging & Hotel} shopping{Shopping} transit{Transit & Travel} other{Sightseeing}}'**
  String itinCategoryLabel(String category);

  /// No description provided for @itinActivityTitleHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Visit Eiffel Tower'**
  String get itinActivityTitleHint;

  /// No description provided for @itinLocationHint.
  ///
  /// In en, this message translates to:
  /// **'Venue / Address'**
  String get itinLocationHint;

  /// No description provided for @itinCostHint.
  ///
  /// In en, this message translates to:
  /// **'Estimated amount (e.g. 25)'**
  String get itinCostHint;

  /// No description provided for @itinNotesHint.
  ///
  /// In en, this message translates to:
  /// **'Booking ID, reminder...'**
  String get itinNotesHint;

  /// No description provided for @itinCompletedBadge.
  ///
  /// In en, this message translates to:
  /// **'{completed} / {total} completed'**
  String itinCompletedBadge(int completed, int total);

  /// No description provided for @itinItinerarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Plan activities day by day} other{{count} activities planned ({completed} done)}}'**
  String itinItinerarySubtitle(int count, int completed);

  /// No description provided for @friendFriends.
  ///
  /// In en, this message translates to:
  /// **'Travel Buddies'**
  String get friendFriends;

  /// No description provided for @friendFriendRequests.
  ///
  /// In en, this message translates to:
  /// **'Requests'**
  String get friendFriendRequests;

  /// No description provided for @friendAddFriend.
  ///
  /// In en, this message translates to:
  /// **'Add Buddy'**
  String get friendAddFriend;

  /// No description provided for @friendSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by @username...'**
  String get friendSearchHint;

  /// No description provided for @friendSendRequest.
  ///
  /// In en, this message translates to:
  /// **'Send Request'**
  String get friendSendRequest;

  /// No description provided for @friendRequestSent.
  ///
  /// In en, this message translates to:
  /// **'Request Sent'**
  String get friendRequestSent;

  /// No description provided for @friendAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get friendAccept;

  /// No description provided for @friendDecline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get friendDecline;

  /// No description provided for @friendCancelRequest.
  ///
  /// In en, this message translates to:
  /// **'Cancel Request'**
  String get friendCancelRequest;

  /// No description provided for @friendRemoveFriend.
  ///
  /// In en, this message translates to:
  /// **'Remove Buddy'**
  String get friendRemoveFriend;

  /// No description provided for @friendNoFriendsTitle.
  ///
  /// In en, this message translates to:
  /// **'No Travel Buddies Yet'**
  String get friendNoFriendsTitle;

  /// No description provided for @friendNoFriendsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Search for friends with their @username or share your personal invite QR code.'**
  String get friendNoFriendsSubtitle;

  /// No description provided for @friendNoRequests.
  ///
  /// In en, this message translates to:
  /// **'No pending friend requests'**
  String get friendNoRequests;

  /// No description provided for @friendIncomingRequests.
  ///
  /// In en, this message translates to:
  /// **'Incoming Requests'**
  String get friendIncomingRequests;

  /// No description provided for @friendOutgoingRequests.
  ///
  /// In en, this message translates to:
  /// **'Outgoing Requests'**
  String get friendOutgoingRequests;

  /// No description provided for @friendMyQrCode.
  ///
  /// In en, this message translates to:
  /// **'My QR Code & Invite Link'**
  String get friendMyQrCode;

  /// No description provided for @friendShareInviteLink.
  ///
  /// In en, this message translates to:
  /// **'Share Invite Link'**
  String get friendShareInviteLink;

  /// No description provided for @friendCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get friendCopy;

  /// No description provided for @friendShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get friendShare;

  /// No description provided for @friendCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy Link'**
  String get friendCopyLink;

  /// No description provided for @friendShareLink.
  ///
  /// In en, this message translates to:
  /// **'Share Link'**
  String get friendShareLink;

  /// No description provided for @friendCopiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Link copied to clipboard ✨'**
  String get friendCopiedToClipboard;

  /// No description provided for @friendUserNotFound.
  ///
  /// In en, this message translates to:
  /// **'No traveler found with that @username'**
  String get friendUserNotFound;

  /// No description provided for @friendAlreadyFriends.
  ///
  /// In en, this message translates to:
  /// **'You are already travel buddies ✨'**
  String get friendAlreadyFriends;

  /// No description provided for @friendCannotAddSelf.
  ///
  /// In en, this message translates to:
  /// **'You cannot add yourself as a buddy'**
  String get friendCannotAddSelf;

  /// No description provided for @friendDashboardBuddiesCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Travel Buddies'**
  String get friendDashboardBuddiesCardTitle;

  /// No description provided for @friendMutualCountries.
  ///
  /// In en, this message translates to:
  /// **'{count} Mutual Countries Visited ✨'**
  String friendMutualCountries(int count);

  /// No description provided for @friendNoMutualCountries.
  ///
  /// In en, this message translates to:
  /// **'No mutual countries yet. Plan a journey together! 🗺️'**
  String get friendNoMutualCountries;

  /// No description provided for @friendInviteToTrip.
  ///
  /// In en, this message translates to:
  /// **'Invite to Trip'**
  String get friendInviteToTrip;

  /// No description provided for @friendTravelAffinity.
  ///
  /// In en, this message translates to:
  /// **'Travel Affinity & Mutuals'**
  String get friendTravelAffinity;

  /// No description provided for @friendAddFromFriends.
  ///
  /// In en, this message translates to:
  /// **'Add from Friends'**
  String get friendAddFromFriends;

  /// No description provided for @friendAssignedTo.
  ///
  /// In en, this message translates to:
  /// **'Who brings this?'**
  String get friendAssignedTo;

  /// No description provided for @friendUnassigned.
  ///
  /// In en, this message translates to:
  /// **'Unassigned'**
  String get friendUnassigned;

  /// No description provided for @friendInvitedToTrip.
  ///
  /// In en, this message translates to:
  /// **'Invited to {tripTitle}! ✈️'**
  String friendInvitedToTrip(String tripTitle);

  /// No description provided for @friendYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get friendYou;

  /// No description provided for @friendBuddy.
  ///
  /// In en, this message translates to:
  /// **'Buddy'**
  String get friendBuddy;

  /// No description provided for @friendCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get friendCancel;

  /// No description provided for @friendNoPlannedTrips.
  ///
  /// In en, this message translates to:
  /// **'You have no planned trips yet. Create a trip first! ✈️'**
  String get friendNoPlannedTrips;

  /// No description provided for @friendShareInviteText.
  ///
  /// In en, this message translates to:
  /// **'Become travel buddies on PackBuddy with {name}! 🧳✈️\n{url}'**
  String friendShareInviteText(String name, String url);

  /// No description provided for @friendShareInviteSubject.
  ///
  /// In en, this message translates to:
  /// **'PackBuddy Travel Invitation'**
  String get friendShareInviteSubject;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'My Profile'**
  String get profileTitle;

  /// No description provided for @profileEditProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit Profile'**
  String get profileEditProfile;

  /// No description provided for @profileDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Full Name'**
  String get profileDisplayName;

  /// No description provided for @profileBio.
  ///
  /// In en, this message translates to:
  /// **'Bio'**
  String get profileBio;

  /// No description provided for @profileBioHint.
  ///
  /// In en, this message translates to:
  /// **'Tell us briefly about yourself and your travel passion...'**
  String get profileBioHint;

  /// No description provided for @profileHomeCountry.
  ///
  /// In en, this message translates to:
  /// **'Home Country'**
  String get profileHomeCountry;

  /// No description provided for @profileTravelStats.
  ///
  /// In en, this message translates to:
  /// **'Travel Statistics'**
  String get profileTravelStats;

  /// No description provided for @profileTotalTrips.
  ///
  /// In en, this message translates to:
  /// **'Trips'**
  String get profileTotalTrips;

  /// No description provided for @profileCountriesVisited.
  ///
  /// In en, this message translates to:
  /// **'Countries Visited'**
  String get profileCountriesVisited;

  /// No description provided for @profilePackingItems.
  ///
  /// In en, this message translates to:
  /// **'Packing Items'**
  String get profilePackingItems;

  /// No description provided for @profileVaultDocuments.
  ///
  /// In en, this message translates to:
  /// **'Vault Documents'**
  String get profileVaultDocuments;

  /// No description provided for @profileMemberSince.
  ///
  /// In en, this message translates to:
  /// **'Member Since'**
  String get profileMemberSince;

  /// No description provided for @profileAccountSecurity.
  ///
  /// In en, this message translates to:
  /// **'Account Information'**
  String get profileAccountSecurity;

  /// No description provided for @profileSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get profileSave;

  /// No description provided for @profileProfileUpdated.
  ///
  /// In en, this message translates to:
  /// **'Profile updated successfully ✨'**
  String get profileProfileUpdated;

  /// No description provided for @profileChangePhoto.
  ///
  /// In en, this message translates to:
  /// **'Change Photo'**
  String get profileChangePhoto;

  /// No description provided for @profileChooseFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from Gallery'**
  String get profileChooseFromGallery;

  /// No description provided for @profileRemovePhoto.
  ///
  /// In en, this message translates to:
  /// **'Remove Photo'**
  String get profileRemovePhoto;

  /// No description provided for @profileCuteAnimalAvatars.
  ///
  /// In en, this message translates to:
  /// **'Cute Animal Avatars (20 Characters)'**
  String get profileCuteAnimalAvatars;

  /// No description provided for @profileSelectAvatar.
  ///
  /// In en, this message translates to:
  /// **'Choose Profile Photo'**
  String get profileSelectAvatar;

  /// No description provided for @profilePhotoUpdated.
  ///
  /// In en, this message translates to:
  /// **'Profile photo updated ✨'**
  String get profilePhotoUpdated;

  /// No description provided for @profileAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get profileAll;

  /// No description provided for @profilePets.
  ///
  /// In en, this message translates to:
  /// **'Pets'**
  String get profilePets;

  /// No description provided for @profileForest.
  ///
  /// In en, this message translates to:
  /// **'Forest'**
  String get profileForest;

  /// No description provided for @profileWild.
  ///
  /// In en, this message translates to:
  /// **'Wild'**
  String get profileWild;

  /// No description provided for @profileSpecial.
  ///
  /// In en, this message translates to:
  /// **'Cute & Aquatic'**
  String get profileSpecial;

  /// No description provided for @profileDefaultTravelerName.
  ///
  /// In en, this message translates to:
  /// **'PackBuddy Traveler'**
  String get profileDefaultTravelerName;

  /// No description provided for @profileSelectCountry.
  ///
  /// In en, this message translates to:
  /// **'Select country'**
  String get profileSelectCountry;

  /// No description provided for @profileEmailStatus.
  ///
  /// In en, this message translates to:
  /// **'Email Status'**
  String get profileEmailStatus;

  /// No description provided for @profileVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get profileVerified;

  /// No description provided for @profileUnverified.
  ///
  /// In en, this message translates to:
  /// **'Unverified'**
  String get profileUnverified;

  /// No description provided for @profileSignInMethod.
  ///
  /// In en, this message translates to:
  /// **'Sign-in Method'**
  String get profileSignInMethod;

  /// No description provided for @profileEmailAndPassword.
  ///
  /// In en, this message translates to:
  /// **'Email & Password'**
  String get profileEmailAndPassword;

  /// No description provided for @profilePlannedRoutesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'planned routes'**
  String get profilePlannedRoutesSubtitle;

  /// No description provided for @profileWorldShareSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{percent}% (world)'**
  String profileWorldShareSubtitle(String percent);

  /// No description provided for @profileLuggageItemsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'luggage items'**
  String get profileLuggageItemsSubtitle;

  /// No description provided for @profileEncryptedDocsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'encrypted files'**
  String get profileEncryptedDocsSubtitle;

  /// No description provided for @profileUsername.
  ///
  /// In en, this message translates to:
  /// **'Username (Buddy ID)'**
  String get profileUsername;

  /// No description provided for @profileUsernameHint.
  ///
  /// In en, this message translates to:
  /// **'traveler_name (3-20 characters)'**
  String get profileUsernameHint;

  /// No description provided for @profileUsernameHelper.
  ///
  /// In en, this message translates to:
  /// **'Friends can find and add you with this unique handle'**
  String get profileUsernameHelper;

  /// No description provided for @profileUsernameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Only lowercase letters, numbers, and underscore (3-20 chars)'**
  String get profileUsernameInvalid;

  /// No description provided for @profileTravelStatus.
  ///
  /// In en, this message translates to:
  /// **'Travel Status'**
  String get profileTravelStatus;

  /// No description provided for @profileTravelStatusHint.
  ///
  /// In en, this message translates to:
  /// **'E.g.: Packing for Rome 🧳'**
  String get profileTravelStatusHint;

  /// No description provided for @profileTravelStyles.
  ///
  /// In en, this message translates to:
  /// **'Travel Style'**
  String get profileTravelStyles;

  /// No description provided for @profileTravelStylesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Select up to 3 tags that describe your travel style'**
  String get profileTravelStylesSubtitle;

  /// No description provided for @profileBadgesAndAchievements.
  ///
  /// In en, this message translates to:
  /// **'Travel Badges & Achievements'**
  String get profileBadgesAndAchievements;

  /// No description provided for @profileViewAll.
  ///
  /// In en, this message translates to:
  /// **'View All'**
  String get profileViewAll;

  /// No description provided for @profileAllBadges.
  ///
  /// In en, this message translates to:
  /// **'All Badges & Achievements'**
  String get profileAllBadges;

  /// No description provided for @profileAllTab.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get profileAllTab;

  /// No description provided for @profileEarnedTab.
  ///
  /// In en, this message translates to:
  /// **'Unlocked'**
  String get profileEarnedTab;

  /// No description provided for @profileLockedTab.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get profileLockedTab;

  /// No description provided for @profileTapBadgeHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a badge to view details'**
  String get profileTapBadgeHint;

  /// No description provided for @profileBadgesUnlockedSummary.
  ///
  /// In en, this message translates to:
  /// **'{unlocked} / {total} Badges Unlocked'**
  String profileBadgesUnlockedSummary(int unlocked, int total);

  /// No description provided for @profileProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get profileProgress;

  /// No description provided for @profileRequirement.
  ///
  /// In en, this message translates to:
  /// **'Requirement'**
  String get profileRequirement;

  /// No description provided for @profileLocked.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get profileLocked;

  /// No description provided for @profileUnlocked.
  ///
  /// In en, this message translates to:
  /// **'Unlocked ✨'**
  String get profileUnlocked;

  /// No description provided for @searchSearch.
  ///
  /// In en, this message translates to:
  /// **'Global Search'**
  String get searchSearch;

  /// No description provided for @searchSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search trips, packing items, documents, expenses...'**
  String get searchSearchHint;

  /// No description provided for @searchFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get searchFilterAll;

  /// No description provided for @searchFilterTrips.
  ///
  /// In en, this message translates to:
  /// **'Trips'**
  String get searchFilterTrips;

  /// No description provided for @searchFilterPacking.
  ///
  /// In en, this message translates to:
  /// **'Packing Items'**
  String get searchFilterPacking;

  /// No description provided for @searchFilterDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get searchFilterDocuments;

  /// No description provided for @searchFilterExpenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get searchFilterExpenses;

  /// No description provided for @searchRecentSearches.
  ///
  /// In en, this message translates to:
  /// **'Recent Searches'**
  String get searchRecentSearches;

  /// No description provided for @searchClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get searchClear;

  /// No description provided for @searchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No results found'**
  String get searchNoResults;

  /// No description provided for @searchNoResultsHint.
  ///
  /// In en, this message translates to:
  /// **'Try a different keyword or filter.'**
  String get searchNoResultsHint;

  /// No description provided for @searchStartTyping.
  ///
  /// In en, this message translates to:
  /// **'Start typing to search across all your trips and belongings'**
  String get searchStartTyping;

  /// No description provided for @vaultReloadFromCloud.
  ///
  /// In en, this message translates to:
  /// **'Reload from Cloud'**
  String get vaultReloadFromCloud;

  /// No description provided for @vaultImageLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Image could not be loaded'**
  String get vaultImageLoadFailed;

  /// No description provided for @vaultReloadCloud.
  ///
  /// In en, this message translates to:
  /// **'Reload Cloud'**
  String get vaultReloadCloud;

  /// No description provided for @widgetDaysUntilPast.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get widgetDaysUntilPast;

  /// No description provided for @dashGreetingNight.
  ///
  /// In en, this message translates to:
  /// **'Good night'**
  String get dashGreetingNight;

  /// No description provided for @dashGreetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get dashGreetingMorning;

  /// No description provided for @dashGreetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get dashGreetingAfternoon;

  /// No description provided for @dashGreetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get dashGreetingEvening;

  /// No description provided for @collabAddedBy.
  ///
  /// In en, this message translates to:
  /// **'By {name}'**
  String collabAddedBy(String name);

  /// No description provided for @friendRemoveFriendConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove {name} from your travel buddies?'**
  String friendRemoveFriendConfirm(String name);

  /// No description provided for @friendRemoveFriendConfirmGeneric.
  ///
  /// In en, this message translates to:
  /// **'Remove this traveler from your travel buddies?'**
  String get friendRemoveFriendConfirmGeneric;

  /// No description provided for @friendSelectTripToInvite.
  ///
  /// In en, this message translates to:
  /// **'Which trip would you like to invite {name} to?'**
  String friendSelectTripToInvite(String name);

  /// No description provided for @friendSelectTripToInviteGeneric.
  ///
  /// In en, this message translates to:
  /// **'Which trip would you like to invite your buddy to?'**
  String get friendSelectTripToInviteGeneric;

  /// No description provided for @storyAtlasArchiveHeader.
  ///
  /// In en, this message translates to:
  /// **'ATLAS ARCHIVE • {percent}%'**
  String storyAtlasArchiveHeader(String percent);

  /// No description provided for @presenceOffline.
  ///
  /// In en, this message translates to:
  /// **'⚪ Offline'**
  String get presenceOffline;

  /// No description provided for @presenceActiveNow.
  ///
  /// In en, this message translates to:
  /// **'🟢 Active now'**
  String get presenceActiveNow;

  /// No description provided for @presenceMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'🟡 Active {minutes}m ago'**
  String presenceMinutesAgo(int minutes);

  /// No description provided for @presenceHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'🟡 Active {hours}h ago'**
  String presenceHoursAgo(int hours);

  /// No description provided for @presenceYesterday.
  ///
  /// In en, this message translates to:
  /// **'⚪ Active yesterday'**
  String get presenceYesterday;

  /// No description provided for @presenceDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'⚪ Active {days}d ago'**
  String presenceDaysAgo(int days);

  /// No description provided for @presenceWeeksAgo.
  ///
  /// In en, this message translates to:
  /// **'⚪ Active {weeks}w ago'**
  String presenceWeeksAgo(int weeks);

  /// No description provided for @legalCategory1Title.
  ///
  /// In en, this message translates to:
  /// **'1. Account & Identity Data'**
  String get legalCategory1Title;

  /// No description provided for @legalCategory1Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Registration, session, and profile management'**
  String get legalCategory1Subtitle;

  /// No description provided for @legalCategory1Bullet1.
  ///
  /// In en, this message translates to:
  /// **'Email address, full name / display name, and Firebase UID identifier are collected.'**
  String get legalCategory1Bullet1;

  /// No description provided for @legalCategory1Bullet2.
  ///
  /// In en, this message translates to:
  /// **'Active session duration, last active time, and account creation date are recorded.'**
  String get legalCategory1Bullet2;

  /// No description provided for @legalCategory1Bullet3.
  ///
  /// In en, this message translates to:
  /// **'Passwords are cryptographic hashes (scrypt/PBKDF2); nobody, including platform administrators, can view raw passwords.'**
  String get legalCategory1Bullet3;

  /// No description provided for @legalCategory2Title.
  ///
  /// In en, this message translates to:
  /// **'2. Travel, Luggage & Packing Data'**
  String get legalCategory2Title;

  /// No description provided for @legalCategory2Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Trip organization and checklist cloud synchronization'**
  String get legalCategory2Subtitle;

  /// No description provided for @legalCategory2Bullet1.
  ///
  /// In en, this message translates to:
  /// **'Created trips, destinations, departure/return dates, and trip budgets are stored.'**
  String get legalCategory2Bullet1;

  /// No description provided for @legalCategory2Bullet2.
  ///
  /// In en, this message translates to:
  /// **'Luggage profiles (brand, dimensions, tare weight, airline limits, photos) are synced to cloud.'**
  String get legalCategory2Bullet2;

  /// No description provided for @legalCategory2Bullet3.
  ///
  /// In en, this message translates to:
  /// **'Packing checklists, items, categories, and custom weights are securely stored in Google Cloud Firestore.'**
  String get legalCategory2Bullet3;

  /// No description provided for @legalCategory2Bullet4.
  ///
  /// In en, this message translates to:
  /// **'Visited countries and pins on your travel map are saved to your account.'**
  String get legalCategory2Bullet4;

  /// No description provided for @legalCategory3Title.
  ///
  /// In en, this message translates to:
  /// **'3. Encrypted Document Vault (AES-256)'**
  String get legalCategory3Title;

  /// No description provided for @legalCategory3Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Passports, boarding passes, and bookings'**
  String get legalCategory3Subtitle;

  /// No description provided for @legalCategory3Bullet1.
  ///
  /// In en, this message translates to:
  /// **'Passports, flight tickets, hotel reservations, and private photos added to Vault are stored AES-256 (GCM) encrypted on your device and in the cloud backup.'**
  String get legalCategory3Bullet1;

  /// No description provided for @legalCategory3Bullet2.
  ///
  /// In en, this message translates to:
  /// **'Your encryption key is held in secure escrow so you can recover your documents on a new device. Only you and an authorized PackBuddy administrator (for support and security review, with audit logging) can access your documents.'**
  String get legalCategory3Bullet2;

  /// No description provided for @legalCategory3Bullet3.
  ///
  /// In en, this message translates to:
  /// **'Vault PIN code is stored solely as a salted cryptographic hash.'**
  String get legalCategory3Bullet3;

  /// No description provided for @legalCategory3Bullet4.
  ///
  /// In en, this message translates to:
  /// **'Android FLAG_SECURE prevents screenshots and unauthorized third-party spyware recording while Vault is open.'**
  String get legalCategory3Bullet4;

  /// No description provided for @legalCategory4Title.
  ///
  /// In en, this message translates to:
  /// **'4. Biometric Authentication Guarantee'**
  String get legalCategory4Title;

  /// No description provided for @legalCategory4Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint and Face ID safety guarantee'**
  String get legalCategory4Subtitle;

  /// No description provided for @legalCategory4Bullet1.
  ///
  /// In en, this message translates to:
  /// **'Biometric data (fingerprints, Face ID) is NEVER transmitted to PackBuddy servers, Firebase, or third parties.'**
  String get legalCategory4Bullet1;

  /// No description provided for @legalCategory4Bullet2.
  ///
  /// In en, this message translates to:
  /// **'Biometric authentication is executed entirely on your local device hardware chip (Apple Secure Enclave or Android Hardware Keystore).'**
  String get legalCategory4Bullet2;

  /// No description provided for @legalCategory4Bullet3.
  ///
  /// In en, this message translates to:
  /// **'Our application only receives a boolean pass/fail validation token.'**
  String get legalCategory4Bullet3;

  /// No description provided for @legalCategory5Title.
  ///
  /// In en, this message translates to:
  /// **'5. Hardware & Device Permissions'**
  String get legalCategory5Title;

  /// No description provided for @legalCategory5Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Camera, media, notification, and widget permissions'**
  String get legalCategory5Subtitle;

  /// No description provided for @legalCategory5Bullet1.
  ///
  /// In en, this message translates to:
  /// **'Camera: Used solely for capturing luggage photos or scanning vault documents upon user action. Never runs in background.'**
  String get legalCategory5Bullet1;

  /// No description provided for @legalCategory5Bullet2.
  ///
  /// In en, this message translates to:
  /// **'Photo Library / Storage: Used solely to select tickets and photos you choose to import.'**
  String get legalCategory5Bullet2;

  /// No description provided for @legalCategory5Bullet3.
  ///
  /// In en, this message translates to:
  /// **'Notifications: Used for departure alarms, packing reminders, and critical account security alerts via local/FCM channels.'**
  String get legalCategory5Bullet3;

  /// No description provided for @legalCategory5Bullet4.
  ///
  /// In en, this message translates to:
  /// **'Home Screen Widget: Syncs trip countdowns and exchange rates to lock/home screen widgets via system IPC.'**
  String get legalCategory5Bullet4;

  /// No description provided for @legalCategory6Title.
  ///
  /// In en, this message translates to:
  /// **'6. Network Geolocation & Live Currency'**
  String get legalCategory6Title;

  /// No description provided for @legalCategory6Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Coarse IP lookup for automatic travel currencies'**
  String get legalCategory6Subtitle;

  /// No description provided for @legalCategory6Bullet1.
  ///
  /// In en, this message translates to:
  /// **'PackBuddy DOES NOT continuously track your precise GPS coordinates in the background.'**
  String get legalCategory6Bullet1;

  /// No description provided for @legalCategory6Bullet2.
  ///
  /// In en, this message translates to:
  /// **'Coarse IP lookup (city/country level via HTTPS) and system timezone are used exclusively to determine appropriate local currencies and travel advice.'**
  String get legalCategory6Bullet2;

  /// No description provided for @legalCategory7Title.
  ///
  /// In en, this message translates to:
  /// **'7. Analytics & Telemetry (PostHog EU Cloud)'**
  String get legalCategory7Title;

  /// No description provided for @legalCategory7Subtitle.
  ///
  /// In en, this message translates to:
  /// **'Strict PII masking and application stability monitoring'**
  String get legalCategory7Subtitle;

  /// No description provided for @legalCategory7Bullet1.
  ///
  /// In en, this message translates to:
  /// **'PostHog EU Cloud (Frankfurt, Germany data centers) is used to analyze app stability and prevent crashes.'**
  String get legalCategory7Bullet1;

  /// No description provided for @legalCategory7Bullet2.
  ///
  /// In en, this message translates to:
  /// **'Strict PII Masking: maskAllTexts and maskAllImages flags are active. Private notes, vault documents, and photos are NEVER captured or visible to telemetry.'**
  String get legalCategory7Bullet2;

  /// No description provided for @legalCategory7Bullet3.
  ///
  /// In en, this message translates to:
  /// **'You may opt out of non-essential analytics at any time via the consent toggles.'**
  String get legalCategory7Bullet3;

  /// No description provided for @legalCategory8Title.
  ///
  /// In en, this message translates to:
  /// **'8. User Rights & Data Deletion'**
  String get legalCategory8Title;

  /// No description provided for @legalCategory8Subtitle.
  ///
  /// In en, this message translates to:
  /// **'GDPR Articles 15-22 and KVKK Article 11 compliance'**
  String get legalCategory8Subtitle;

  /// No description provided for @legalCategory8Bullet1.
  ///
  /// In en, this message translates to:
  /// **'You have the legal right to request access, rectification, and portability of your stored personal data.'**
  String get legalCategory8Bullet1;

  /// No description provided for @legalCategory8Bullet2.
  ///
  /// In en, this message translates to:
  /// **'You may permanently erase your account, all trips, luggage, and vault documents at any time via the \"Delete Account\" option (Right to be Forgotten).'**
  String get legalCategory8Bullet2;

  /// No description provided for @legalCategory8Bullet3.
  ///
  /// In en, this message translates to:
  /// **'All communications are secured with TLS 1.3 encryption and Google Cloud enterprise storage.'**
  String get legalCategory8Bullet3;

  /// No description provided for @legalArticle1Title.
  ///
  /// In en, this message translates to:
  /// **'Parties, Scope & Statutory Framework'**
  String get legalArticle1Title;

  /// No description provided for @legalArticle1Content.
  ///
  /// In en, this message translates to:
  /// **'This Master User Agreement and Data Consent Agreement (\"Agreement\") is entered into by and between PackBuddy (\"Application\", \"Platform\", \"Data Controller\") and any individual who downloads, installs, registers with, or accesses the service (\"User\").\n\nThis Agreement is drafted in compliance with the General Data Protection Regulation (GDPR - Regulation EU 2016/679), the Turkish Personal Data Protection Law (KVKK No. 6698), the California Consumer Privacy Act / California Privacy Rights Act (CCPA/CPRA), Apple App Store Review Guideline 5.1 (Data Privacy), and Google Play User Data Policies, governing mutual legal rights and responsibilities.'**
  String get legalArticle1Content;

  /// No description provided for @legalArticle2Title.
  ///
  /// In en, this message translates to:
  /// **'Categories of Personal Data Collected and Processed'**
  String get legalArticle2Title;

  /// No description provided for @legalArticle2Content.
  ///
  /// In en, this message translates to:
  /// **'PackBuddy collects, encrypts, and stores the following categories of data:\n\na) Identity & Authentication Data: Email address, display name, Firebase Authentication UID, avatar URL, registration timestamp, last active timestamp, session duration, and session count.\n\nb) Travel & Itinerary Data: Trip names, destinations, departure/return dates, travel notes, visited countries, and world travel map markings.\n\nc) Luggage & Packing Data: Luggage profiles (brand, dimensions, tare weight, airline allowances, luggage photos), packing checklists, item descriptions, categories, quantities, and custom weights.\n\nd) Budget & Expense Data: Expenses, expenditure categories, currencies, and exchange rates.\n\ne) Sensitive Document Vault: Passport copies, flight tickets, hotel reservations, and private photos. These are stored AES-256 (GCM) encrypted on the device and in the cloud backup; the encryption key is held in escrow for recovery, and only the user and an authorized PackBuddy administrator (for support and security review, with audit logging) can access them.\n\nf) Vault Master PIN: Maintained solely as a salted cryptographic hash; plaintext PIN is never stored.'**
  String get legalArticle2Content;

  /// No description provided for @legalArticle3Title.
  ///
  /// In en, this message translates to:
  /// **'Purposes and Legal Grounds for Processing'**
  String get legalArticle3Title;

  /// No description provided for @legalArticle3Content.
  ///
  /// In en, this message translates to:
  /// **'Data is processed under GDPR Article 6 and applicable privacy laws for the following legitimate purposes:\n\n• User identity verification, authentication, and platform security;\n• Synchronizing itineraries, luggage, and packing checklists across user devices;\n• Computing luggage allowances and overweight warnings;\n• Encrypting and protecting sensitive travel documents locally;\n• Determining applicable local currencies and real-time exchange rates based on network region;\n• Executing our contractual obligations and explicit user consent.'**
  String get legalArticle3Content;

  /// No description provided for @legalArticle4Title.
  ///
  /// In en, this message translates to:
  /// **'Biometric Data Processing & Local Security Guarantee'**
  String get legalArticle4Title;

  /// No description provided for @legalArticle4Content.
  ///
  /// In en, this message translates to:
  /// **'The User may elect to enable Fingerprint (Touch ID) or Facial Recognition (Face ID / Biometric Prompt) to unlock the Document Vault.\n\nSTATUTORY GUARANTEE: Biometric identifiers are NEVER transmitted to, stored on, or processed by PackBuddy servers, Google Firebase, or third parties. Biometric matching is handled exclusively by the local hardware security chip of your device (Apple Secure Enclave or Android Hardware Keystore). PackBuddy receives solely a cryptographic boolean pass/fail status token.'**
  String get legalArticle4Content;

  /// No description provided for @legalArticle5Title.
  ///
  /// In en, this message translates to:
  /// **'Hardware & System Permissions'**
  String get legalArticle5Title;

  /// No description provided for @legalArticle5Content.
  ///
  /// In en, this message translates to:
  /// **'The Application requests system permissions solely when needed for specific user actions:\n\n• Camera (android.permission.CAMERA): Invoked only upon explicit user action to capture luggage photos or scan documents. Never operates in the background.\n\n• Media & Storage (READ_MEDIA_IMAGES / READ_EXTERNAL_STORAGE): Used exclusively to import user-selected tickets or photos. Unrelated personal files are never accessed.\n\n• Notifications (POST_NOTIFICATIONS): Used for departure countdowns, packing reminders, and security alerts via local/FCM channels.\n\n• Network & Internet (INTERNET, ACCESS_NETWORK_STATE): Essential for Firestore cloud sync and live exchange rates.\n\n• Home Screen Widget (home_widget): Transfers active countdown and rate data to lock/home screen widgets via secure OS IPC.'**
  String get legalArticle5Content;

  /// No description provided for @legalArticle6Title.
  ///
  /// In en, this message translates to:
  /// **'Location, IP Geolocation & Timezone'**
  String get legalArticle6Title;

  /// No description provided for @legalArticle6Content.
  ///
  /// In en, this message translates to:
  /// **'PackBuddy DOES NOT continuously track your precise GPS coordinates in the background.\n\nCoarse IP lookup (city/country level via HTTPS) and system timezone are queried solely to determine appropriate local currencies and travel recommendations at the time of use.'**
  String get legalArticle6Content;

  /// No description provided for @legalArticle7Title.
  ///
  /// In en, this message translates to:
  /// **'Analytics, Telemetry & PostHog (EU Cloud) Safeguards'**
  String get legalArticle7Title;

  /// No description provided for @legalArticle7Content.
  ///
  /// In en, this message translates to:
  /// **'To maintain application stability and address crashes, PackBuddy utilizes PostHog EU Cloud (Frankfurt, Germany).\n\nSTRICT PII MASKING SAFEGUARD:\nThe PostHog SDK is configured with maskAllTexts = true and maskAllImages = true by default. Private travel notes, checklist items, vault documents, and photos are completely masked on the client side and are never transmitted to analytics servers.\n\nUsers may opt out of non-essential analytics at any time via the consent toggles.'**
  String get legalArticle7Content;

  /// No description provided for @legalArticle8Title.
  ///
  /// In en, this message translates to:
  /// **'Billing, In-App Purchases & Financial Security'**
  String get legalArticle8Title;

  /// No description provided for @legalArticle8Content.
  ///
  /// In en, this message translates to:
  /// **'PackBuddy Pro subscriptions are processed exclusively through Google Play Billing and Apple App Store in-app purchases.\n\nCredit card numbers, bank account details, and billing information are NEVER collected, stored, or processed by PackBuddy. All financial transactions are managed under PCI-DSS standards by Google LLC and Apple Inc. PackBuddy handles only receipt tokens and entitlement flags.'**
  String get legalArticle8Content;

  /// No description provided for @legalArticle9Title.
  ///
  /// In en, this message translates to:
  /// **'User Rights & Permanent Data Deletion (GDPR & KVKK)'**
  String get legalArticle9Title;

  /// No description provided for @legalArticle9Content.
  ///
  /// In en, this message translates to:
  /// **'Under GDPR Articles 15-22 and KVKK Article 11, users possess the right to:\n\na) Request information and confirmation regarding their processed personal data;\nb) Request data portability and export of checklists and trips;\nc) Rectify incomplete or inaccurate personal data;\nd) Permanently delete their account and all cloud and local records at any time using the \"Delete Account\" feature (Right to be Forgotten).\n\nUpon account deletion, all trips, luggage records, and encrypted vault files are permanently purged from both cloud servers and the local device.'**
  String get legalArticle9Content;

  /// No description provided for @legalArticle10Title.
  ///
  /// In en, this message translates to:
  /// **'Effective Date, Amendments & Legal Contact'**
  String get legalArticle10Title;

  /// No description provided for @legalArticle10Content.
  ///
  /// In en, this message translates to:
  /// **'This Agreement becomes legally binding upon the User checking the mandatory checkboxes and clicking \"Accept & Continue\".\n\nThe timestamp of acceptance, agreement version (v1.0.0), and User UID are securely recorded for compliance auditing. In the event of material revisions, renewed consent will be requested.\n\nFor data privacy inquiries or exercising statutory rights, users may contact the Data Controller via in-app feedback or official support channels.'**
  String get legalArticle10Content;

  /// Global search result badge for a trip
  ///
  /// In en, this message translates to:
  /// **'Trip'**
  String get searchTypeTrip;

  /// Global search result badge for a packing item
  ///
  /// In en, this message translates to:
  /// **'Item'**
  String get searchTypeItem;

  /// Global search result badge for a vault document
  ///
  /// In en, this message translates to:
  /// **'Doc'**
  String get searchTypeDoc;

  /// Global search result badge for an expense
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get searchTypeExpense;

  /// Title of the blocking screen shown when this app version is below the minimum supported build
  ///
  /// In en, this message translates to:
  /// **'Update required'**
  String get updateRequiredTitle;

  /// Body of the blocking update-required screen
  ///
  /// In en, this message translates to:
  /// **'This version of PackBuddy can no longer sync your trips safely. Install the latest version to continue.'**
  String get updateRequiredBody;

  /// Button on the update-required screen: starts the Play update or opens the store listing
  ///
  /// In en, this message translates to:
  /// **'Update now'**
  String get updateNowButton;

  /// Banner text when a background (flexible) update has finished downloading
  ///
  /// In en, this message translates to:
  /// **'A new version of PackBuddy is ready.'**
  String get updateReadyMessage;

  /// Banner button that installs the downloaded update and restarts the app
  ///
  /// In en, this message translates to:
  /// **'Restart'**
  String get updateRestartButton;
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
