import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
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
    Locale('zh'),
  ];

  /// The name of the application
  ///
  /// In en, this message translates to:
  /// **'HINATA Go'**
  String get appTitle;

  /// Title for the settings page
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// Setting for how long a scanned card remains visible
  ///
  /// In en, this message translates to:
  /// **'Card Display Duration'**
  String get cardExpiration;

  /// Description of the card display duration setting
  ///
  /// In en, this message translates to:
  /// **'Duration in seconds before a scanned card is automatically cleared'**
  String get cardExpirationDescription;

  /// Display value for the duration
  ///
  /// In en, this message translates to:
  /// **'{seconds} seconds'**
  String cardExpirationValue(String seconds);

  /// Setting to enable a confirmation dialog before sending
  ///
  /// In en, this message translates to:
  /// **'Secondary Confirmation'**
  String get secondaryConfirmation;

  /// Description of the secondary confirmation setting
  ///
  /// In en, this message translates to:
  /// **'Ask for confirmation before sending card data'**
  String get secondaryConfirmationDescription;

  /// Entry for the about page
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// Settings entry for the project GitHub repository
  ///
  /// In en, this message translates to:
  /// **'GitHub'**
  String get github;

  /// Settings entry for the PRiSM website
  ///
  /// In en, this message translates to:
  /// **'PRiSM'**
  String get prism;

  /// Button text to initiate a firmware/software update
  ///
  /// In en, this message translates to:
  /// **'UPDATE TO {version}'**
  String updateToVersion(String version);

  /// Button to navigate to GitHub release page
  ///
  /// In en, this message translates to:
  /// **'GitHub Release'**
  String get updateViaGithub;

  /// Button to navigate to Google Play store page
  ///
  /// In en, this message translates to:
  /// **'Google Play'**
  String get updateViaGooglePlay;

  /// Button to navigate to Apple App Store page
  ///
  /// In en, this message translates to:
  /// **'App Store'**
  String get updateViaAppStore;

  /// Language selection setting
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// Description for the language setting
  ///
  /// In en, this message translates to:
  /// **'Choose app display language'**
  String get languageDescription;

  /// Option to follow system language
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get languageSystem;

  /// Native name for English
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglishNative;

  /// Native name for Simplified Chinese
  ///
  /// In en, this message translates to:
  /// **'简体中文'**
  String get languageChineseNative;

  /// Navigation label for scanning
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get scan;

  /// Navigation label for card library
  ///
  /// In en, this message translates to:
  /// **'Cards'**
  String get cards;

  /// Feature to scan QR codes
  ///
  /// In en, this message translates to:
  /// **'Scan QR Code'**
  String get scanQrCode;

  /// Status message while scanning
  ///
  /// In en, this message translates to:
  /// **'Scanning...'**
  String get scanning;

  /// Instruction to start scanning
  ///
  /// In en, this message translates to:
  /// **'Tap to Scan'**
  String get tapToScan;

  /// Status indicating the scanner is ready
  ///
  /// In en, this message translates to:
  /// **'Ready to Scan'**
  String get readyToScan;

  /// Status when no scanning device is available
  ///
  /// In en, this message translates to:
  /// **'No Scanning Device Available'**
  String get nfcInactive;

  /// iOS-specific instruction for NFC scanning
  ///
  /// In en, this message translates to:
  /// **'Hold your card near the top of your iPhone.'**
  String get holdCardNearTop;

  /// Prompt to manually start NFC
  ///
  /// In en, this message translates to:
  /// **'Tap this area to activate the NFC reader.'**
  String get tapToActivateNfc;

  /// General NFC instruction
  ///
  /// In en, this message translates to:
  /// **'Hold your card near the NFC reader area of your device.'**
  String get holdCardNearReader;

  /// Error message for NFC state
  ///
  /// In en, this message translates to:
  /// **'NFC service is currently unavailable or disabled.'**
  String get nfcUnavailable;

  /// Prompt to choose a target server
  ///
  /// In en, this message translates to:
  /// **'No active instance selected.\nTap to select.'**
  String get noActiveInstanceSelectedTap;

  /// Empty state message for recent scans
  ///
  /// In en, this message translates to:
  /// **'No recent scans.'**
  String get noRecentScans;

  /// Title for the recent scans list
  ///
  /// In en, this message translates to:
  /// **'Recent Scans'**
  String get recentScans;

  /// Button to see full scan history
  ///
  /// In en, this message translates to:
  /// **'View All Logs'**
  String get viewAllLogs;

  /// Button to retry sending data
  ///
  /// In en, this message translates to:
  /// **'Resend to active instance'**
  String get resendToActiveInstance;

  /// Title for the history logs page
  ///
  /// In en, this message translates to:
  /// **'Scan History Logs'**
  String get scanHistoryLogs;

  /// Button to delete all history
  ///
  /// In en, this message translates to:
  /// **'Clear History'**
  String get clearHistory;

  /// Empty state for history logs
  ///
  /// In en, this message translates to:
  /// **'No scan history yet.'**
  String get noScanHistoryYet;

  /// Identifier for the source of a card
  ///
  /// In en, this message translates to:
  /// **'Saved Cards'**
  String get savedCardsSource;

  /// Detail line for card source
  ///
  /// In en, this message translates to:
  /// **'Source: {source}'**
  String sourceLine(String source);

  /// Detail line for scan time
  ///
  /// In en, this message translates to:
  /// **'Time: {time}'**
  String timeLine(String time);

  /// Action to save a card record
  ///
  /// In en, this message translates to:
  /// **'Save to Saved Cards'**
  String get saveToSavedCards;

  /// Title for the saved cards page
  ///
  /// In en, this message translates to:
  /// **'Saved Cards'**
  String get savedCards;

  /// Button to create a new folder
  ///
  /// In en, this message translates to:
  /// **'New Folder'**
  String get newFolder;

  /// Empty state for a folder
  ///
  /// In en, this message translates to:
  /// **'No cards in this folder.'**
  String get noCardsInFolder;

  /// Button to manually add a card
  ///
  /// In en, this message translates to:
  /// **'Add Card'**
  String get addCard;

  /// Error message for folder restrictions
  ///
  /// In en, this message translates to:
  /// **'Cannot delete default folders.'**
  String get cannotDeleteDefaultFolders;

  /// Title for delete confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'Delete Folder?'**
  String get deleteFolder;

  /// Message for folder deletion warning
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete \"{folderName}\" and all cards inside it?'**
  String deleteFolderMessage(String folderName);

  /// Standard cancel button
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// Standard delete button
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// Shortcut action for sending
  ///
  /// In en, this message translates to:
  /// **'Quick Send'**
  String get quickSend;

  /// Title for the manual card entry form
  ///
  /// In en, this message translates to:
  /// **'Add Card Manually'**
  String get addCardManually;

  /// Label for the card name input
  ///
  /// In en, this message translates to:
  /// **'Name / Description'**
  String get nameDescription;

  /// Label for folder selection
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get folder;

  /// Dropdown option to create a folder
  ///
  /// In en, this message translates to:
  /// **'+ New Folder'**
  String get newFolderOption;

  /// Field for the card's 20-digit access code
  ///
  /// In en, this message translates to:
  /// **'Access Code'**
  String get accessCode;

  /// Save action button
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// Label for folder name input
  ///
  /// In en, this message translates to:
  /// **'Folder Name'**
  String get folderName;

  /// Confirmation to create
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// Title for the send confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'Confirm Send'**
  String get confirmSend;

  /// Message showing the value being sent
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to send this card?\nValue: {value}'**
  String confirmSendWithValue(String value);

  /// Title for the instance management page
  ///
  /// In en, this message translates to:
  /// **'Remote Instances'**
  String get remoteInstances;

  /// Empty state for instances
  ///
  /// In en, this message translates to:
  /// **'No instances configured.'**
  String get noInstancesConfigured;

  /// Button to add a new server instance
  ///
  /// In en, this message translates to:
  /// **'Add Instance'**
  String get addInstance;

  /// Feedback when an instance is set as active
  ///
  /// In en, this message translates to:
  /// **'{name} is now active'**
  String instanceNowActive(String name);

  /// URL validation error
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid URL (http/https)'**
  String get invalidUrl;

  /// Endpoint validation error
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid address'**
  String get invalidEndpoint;

  /// Title for editing an instance
  ///
  /// In en, this message translates to:
  /// **'Edit Instance'**
  String get editInstance;

  /// Input placeholder for instance name
  ///
  /// In en, this message translates to:
  /// **'Name (e.g. maimaiDX)'**
  String get nameExample;

  /// Input placeholder for URL
  ///
  /// In en, this message translates to:
  /// **'Webhook URL (http://...)'**
  String get webhookUrl;

  /// Label for the address field
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get endpointLabel;

  /// Selection for server protocol type
  ///
  /// In en, this message translates to:
  /// **'Instance Type'**
  String get instanceType;

  /// HINATA IO instance type
  ///
  /// In en, this message translates to:
  /// **'HINATA IO'**
  String get instanceTypeHinataIo;

  /// SpiceAPI via TCP type
  ///
  /// In en, this message translates to:
  /// **'SpiceAPI (TcpSocket)'**
  String get instanceTypeSpiceApi;

  /// SpiceAPI via WebSocket type
  ///
  /// In en, this message translates to:
  /// **'SpiceAPI (WebSocket)'**
  String get instanceTypeSpiceApiWebSocket;

  /// Specific unit number for SpiceAPI
  ///
  /// In en, this message translates to:
  /// **'SpiceAPI Unit'**
  String get spiceApiUnit;

  /// Password field for SpiceAPI
  ///
  /// In en, this message translates to:
  /// **'Password (Optional)'**
  String get spiceApiPassword;

  /// Optional password for encrypted Remote messages
  ///
  /// In en, this message translates to:
  /// **'Password (Optional)'**
  String get remotePassword;

  /// Minimum IO version required for encrypted Remote card messages
  ///
  /// In en, this message translates to:
  /// **'When a password is enabled, only IO version {version} or later can receive cards.'**
  String remotePasswordIoVersionRequirement(String version);

  /// Label for icon picker
  ///
  /// In en, this message translates to:
  /// **'Select Icon:'**
  String get selectIcon;

  /// Specific send confirmation
  ///
  /// In en, this message translates to:
  /// **'Send this {cardName} card to the active instance?'**
  String confirmSendToActiveInstance(String cardName);

  /// Header for card details page
  ///
  /// In en, this message translates to:
  /// **'{cardName} Details'**
  String cardDetails(String cardName);

  /// Success feedback for copy action
  ///
  /// In en, this message translates to:
  /// **'Value copied to clipboard'**
  String get valueCopiedToClipboard;

  /// Action to copy card ID/Access Code
  ///
  /// In en, this message translates to:
  /// **'Copy Value'**
  String get copyValue;

  /// Category for Amusement IC cards
  ///
  /// In en, this message translates to:
  /// **'Amusement IC Information'**
  String get amusementIcInfo;

  /// Card manufacturer label
  ///
  /// In en, this message translates to:
  /// **'Manufacturer'**
  String get manufacturer;

  /// Category for SEGA Aime cards
  ///
  /// In en, this message translates to:
  /// **'Aime Information'**
  String get aimeInfo;

  /// Details for FeliCa technology
  ///
  /// In en, this message translates to:
  /// **'FeliCa Technical Details'**
  String get felicaDetails;

  /// FeliCa IDm field
  ///
  /// In en, this message translates to:
  /// **'IDm'**
  String get idm;

  /// FeliCa PMm field
  ///
  /// In en, this message translates to:
  /// **'PMm'**
  String get pmm;

  /// FeliCa system code
  ///
  /// In en, this message translates to:
  /// **'System Codes'**
  String get systemCode;

  /// Bandai Namco Banapassport data
  ///
  /// In en, this message translates to:
  /// **'Banapassport Data'**
  String get banapassData;

  /// Technical data block 1
  ///
  /// In en, this message translates to:
  /// **'Block 1'**
  String get block1;

  /// Technical data block 2
  ///
  /// In en, this message translates to:
  /// **'Block 2'**
  String get block2;

  /// Details for ISO14443 technology
  ///
  /// In en, this message translates to:
  /// **'ISO14443 Technical Details'**
  String get iso14443Details;

  /// Unique Identifier
  ///
  /// In en, this message translates to:
  /// **'UID'**
  String get uid;

  /// Select Acknowledge code
  ///
  /// In en, this message translates to:
  /// **'SAK'**
  String get sak;

  /// Answer to Request code
  ///
  /// In en, this message translates to:
  /// **'ATQA'**
  String get atqa;

  /// General technical info category
  ///
  /// In en, this message translates to:
  /// **'Technical Details'**
  String get technicalDetails;

  /// The main data value of the card
  ///
  /// In en, this message translates to:
  /// **'ID / Value'**
  String get idOrValue;

  /// Status text in uppercase
  ///
  /// In en, this message translates to:
  /// **'SAVING...'**
  String get savingUpper;

  /// Button text in uppercase
  ///
  /// In en, this message translates to:
  /// **'SAVE'**
  String get saveUpper;

  /// Status text in uppercase
  ///
  /// In en, this message translates to:
  /// **'SENDING...'**
  String get sendingUpper;

  /// Button text in uppercase
  ///
  /// In en, this message translates to:
  /// **'SEND'**
  String get sendUpper;

  /// Send action
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// Action to archive card
  ///
  /// In en, this message translates to:
  /// **'Save to Folder'**
  String get saveToFolder;

  /// Title for instance selection
  ///
  /// In en, this message translates to:
  /// **'Select Instance'**
  String get selectInstance;

  /// Empty state for instance list
  ///
  /// In en, this message translates to:
  /// **'No instances configured.'**
  String get noInstances;

  /// Success feedback for saving to folder
  ///
  /// In en, this message translates to:
  /// **'Saved \"{name}\" to {folder}.'**
  String savedToFolder(String name, String folder);

  /// Instruction for camera scanner
  ///
  /// In en, this message translates to:
  /// **'Scan QR Code'**
  String get cameraScanInstruction;

  /// Default folder for history
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get historyFolder;

  /// Default folder for favorites
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favoritesFolder;

  /// Source identifier for NFC scans
  ///
  /// In en, this message translates to:
  /// **'NFC ({displayType})'**
  String sourceNfcWithType(String displayType);

  /// Hardware unsupported error
  ///
  /// In en, this message translates to:
  /// **'Your device does not support NFC'**
  String get nfcDeviceNotSupported;

  /// System settings prompt
  ///
  /// In en, this message translates to:
  /// **'Please enable NFC'**
  String get nfcEnablePrompt;

  /// Status indicating scanning is active
  ///
  /// In en, this message translates to:
  /// **'Listening for NFC...'**
  String get nfcListening;

  /// NFC error feedback
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String nfcError(String error);

  /// iOS system-style scanning message
  ///
  /// In en, this message translates to:
  /// **'Hold your card near the top of your iPhone'**
  String get nfcIosAlert;

  /// Help tooltip for starting FeliCa-only scanning on iOS
  ///
  /// In en, this message translates to:
  /// **'Long-press the scan area to read a Japanese transit card or Hong Kong Octopus from another iPhone'**
  String get nfcFelicaOnlyLongPressHint;

  /// In-app prompt while FeliCa-only scanning is active
  ///
  /// In en, this message translates to:
  /// **'FeliCa-only: Hold the top of this iPhone near the other iPhone'**
  String get nfcIosFelicaOnlyPrompt;

  /// iOS system alert for FeliCa-only scanning
  ///
  /// In en, this message translates to:
  /// **'FeliCa-only mode: Hold this iPhone near the other iPhone to scan a Japanese transit card or Hong Kong Octopus'**
  String get nfcIosFelicaOnlyAlert;

  /// Error before sending
  ///
  /// In en, this message translates to:
  /// **'No active instance selected.'**
  String get noActiveInstanceSelected;

  /// Progress message for sending
  ///
  /// In en, this message translates to:
  /// **'Sending to {name}...'**
  String sendingToInstance(String name);

  /// Success feedback for sending
  ///
  /// In en, this message translates to:
  /// **'Success: Sent to {name}'**
  String successSentToInstance(String name);

  /// Failure feedback for sending
  ///
  /// In en, this message translates to:
  /// **'Failed: Could not send to {name}'**
  String failedSentToInstance(String name);

  /// Title for data management page
  ///
  /// In en, this message translates to:
  /// **'Data Management'**
  String get dataManagement;

  /// Description of data management features
  ///
  /// In en, this message translates to:
  /// **'Import or export cards and instances'**
  String get dataManagementDescription;

  /// Button to export data
  ///
  /// In en, this message translates to:
  /// **'Export Data'**
  String get exportData;

  /// Button to import data
  ///
  /// In en, this message translates to:
  /// **'Import Data'**
  String get importData;

  /// Success message for export
  ///
  /// In en, this message translates to:
  /// **'Export successful'**
  String get exportSuccess;

  /// Failure message for export
  ///
  /// In en, this message translates to:
  /// **'Export failed: {error}'**
  String exportFailed(String error);

  /// Success message for import
  ///
  /// In en, this message translates to:
  /// **'Import successful'**
  String get importSuccess;

  /// Failure message for import
  ///
  /// In en, this message translates to:
  /// **'Import failed: {error}'**
  String importFailed(String error);

  /// Method to export data to clipboard
  ///
  /// In en, this message translates to:
  /// **'Copy to Clipboard'**
  String get exportToClipboard;

  /// Method to export data to a file
  ///
  /// In en, this message translates to:
  /// **'Save to File'**
  String get exportToFile;

  /// Method to import from clipboard
  ///
  /// In en, this message translates to:
  /// **'Paste from Clipboard'**
  String get importFromClipboard;

  /// Method to import from a file
  ///
  /// In en, this message translates to:
  /// **'Load from File'**
  String get importFromFile;

  /// Title for export selection menu
  ///
  /// In en, this message translates to:
  /// **'Select Export Method'**
  String get selectExportMethod;

  /// Title for import selection menu
  ///
  /// In en, this message translates to:
  /// **'Select Import Method'**
  String get selectImportMethod;

  /// Error when parsing imported data
  ///
  /// In en, this message translates to:
  /// **'Invalid data format'**
  String get invalidDataFormat;

  /// Title for data import summary
  ///
  /// In en, this message translates to:
  /// **'Import Preview'**
  String get importPreviewTitle;

  /// Guidance text for import preview
  ///
  /// In en, this message translates to:
  /// **'The following data will be imported:'**
  String get importPreviewMessage;

  /// No description provided for @itemCountCards.
  ///
  /// In en, this message translates to:
  /// **'Cards: {count}'**
  String itemCountCards(int count);

  /// No description provided for @itemCountFolders.
  ///
  /// In en, this message translates to:
  /// **'Folders: {count}'**
  String itemCountFolders(int count);

  /// No description provided for @itemCountInstances.
  ///
  /// In en, this message translates to:
  /// **'Instances: {count}'**
  String itemCountInstances(int count);

  /// Final import confirmation button
  ///
  /// In en, this message translates to:
  /// **'Confirm Import'**
  String get confirmImport;

  /// Import mode: keep existing data
  ///
  /// In en, this message translates to:
  /// **'Merge Import'**
  String get importMerge;

  /// Import mode: delete existing data
  ///
  /// In en, this message translates to:
  /// **'Overwrite Import'**
  String get importOverwrite;

  /// Title for overwrite warning dialog
  ///
  /// In en, this message translates to:
  /// **'Confirm Overwrite'**
  String get confirmOverwriteTitle;

  /// Warning message for data loss
  ///
  /// In en, this message translates to:
  /// **'This will overwrite your local data irrecoverably. Are you sure?'**
  String get confirmOverwriteMessage;

  /// Validation rule for Aime codes
  ///
  /// In en, this message translates to:
  /// **'Enter a valid 20-digit Aime or Banapass access code'**
  String get invalidAccessCodeLength;

  /// Title for hardware management
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get hardwareDevice;

  /// OTA firmware feature
  ///
  /// In en, this message translates to:
  /// **'Firmware Update'**
  String get firmwareUpdate;

  /// Windows Web firmware update limitation
  ///
  /// In en, this message translates to:
  /// **'Windows browsers cannot update HINATA reader firmware. Use HINATA Client, or use HINATA Go on macOS, Linux, or Android.'**
  String get windowsFirmwareUpdateUnavailable;

  /// Open HINATA Client download page
  ///
  /// In en, this message translates to:
  /// **'Open HINATA Client'**
  String get openHinataClient;

  /// Hardware lighting configuration
  ///
  /// In en, this message translates to:
  /// **'LED Settings'**
  String get ledSettings;

  /// Main entry for hardware management
  ///
  /// In en, this message translates to:
  /// **'Device Hub'**
  String get deviceHub;

  /// Status when USB reader is not found
  ///
  /// In en, this message translates to:
  /// **'No Device Connected'**
  String get noDeviceConnected;

  /// Action to search for hardware
  ///
  /// In en, this message translates to:
  /// **'Scan for HINATA USB readers'**
  String get scanForDevices;

  /// Button to scan for USB hardware
  ///
  /// In en, this message translates to:
  /// **'Scan USB Device'**
  String get scanUsbDevice;

  /// Hint explaining how to enable the DriverKit USB driver in iPadOS Settings
  ///
  /// In en, this message translates to:
  /// **'First time using a USB reader on iPad? Enable HINATA Go in Settings → Privacy & Security → Drivers, then reconnect the reader.'**
  String get ipadosDriverHint;

  /// Button label to open system settings
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get openSettings;

  /// Commit settings to non-volatile memory
  ///
  /// In en, this message translates to:
  /// **'Save to Flash Storage'**
  String get saveToFlash;

  /// Success feedback for flash writing
  ///
  /// In en, this message translates to:
  /// **'Configuration saved to Flash successfully!'**
  String get configSavedSuccess;

  /// Failure message for flash writing
  ///
  /// In en, this message translates to:
  /// **'Error saving to flash: {error}'**
  String errorSavingFlash(String error);

  /// Status when no firmware updates are found
  ///
  /// In en, this message translates to:
  /// **'Your device is up to date!'**
  String get upToDate;

  /// Alert for a new firmware version
  ///
  /// In en, this message translates to:
  /// **'Update Available'**
  String get updateAvailable;

  /// No description provided for @latestVersion.
  ///
  /// In en, this message translates to:
  /// **'Latest Version: {version}'**
  String latestVersion(String version);

  /// Button to start firmware update
  ///
  /// In en, this message translates to:
  /// **'Start Update'**
  String get startUpdate;

  /// Button to retry a failed update
  ///
  /// In en, this message translates to:
  /// **'Retry Update'**
  String get retryUpdate;

  /// Network or connection error during check
  ///
  /// In en, this message translates to:
  /// **'Failed to check firmware status.'**
  String get failedToCheckFirmware;

  /// Header for device control page
  ///
  /// In en, this message translates to:
  /// **'Settings & Controls'**
  String get settingsAndControls;

  /// Expert-level hardware settings
  ///
  /// In en, this message translates to:
  /// **'Advanced Config'**
  String get advancedConfig;

  /// Description of the firmware check feature
  ///
  /// In en, this message translates to:
  /// **'Check for the latest software version'**
  String get checkLatestSoftware;

  /// No description provided for @newFirmwareAvailable.
  ///
  /// In en, this message translates to:
  /// **'New firmware available'**
  String get newFirmwareAvailable;

  /// No description provided for @firmwareUpdateUnconnectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Device Not Connected'**
  String get firmwareUpdateUnconnectedTitle;

  /// No description provided for @firmwareUpdateUnconnectedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Please connect a device first to check for firmware updates.'**
  String get firmwareUpdateUnconnectedSubtitle;

  /// No description provided for @firmwareUpdateFetchErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Update Check Failed'**
  String get firmwareUpdateFetchErrorTitle;

  /// No description provided for @firmwareUpdateFetchErrorSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Unable to connect to the update server. Please check your network and try again.'**
  String get firmwareUpdateFetchErrorSubtitle;

  /// No description provided for @firmwareUpdateLoadingText.
  ///
  /// In en, this message translates to:
  /// **'Checking for updates...'**
  String get firmwareUpdateLoadingText;

  /// No description provided for @firmwareUpdateVersionHeader.
  ///
  /// In en, this message translates to:
  /// **'Firmware Version'**
  String get firmwareUpdateVersionHeader;

  /// No description provided for @firmwareUpdateChannelStable.
  ///
  /// In en, this message translates to:
  /// **'Stable'**
  String get firmwareUpdateChannelStable;

  /// No description provided for @firmwareUpdateChannelCanary.
  ///
  /// In en, this message translates to:
  /// **'Canary'**
  String get firmwareUpdateChannelCanary;

  /// No description provided for @firmwareUpdateChangelogTitle.
  ///
  /// In en, this message translates to:
  /// **'Changelog'**
  String get firmwareUpdateChangelogTitle;

  /// No description provided for @firmwareUpdateLatestBadge.
  ///
  /// In en, this message translates to:
  /// **'Up to Date'**
  String get firmwareUpdateLatestBadge;

  /// No description provided for @firmwareUpdateInstallButton.
  ///
  /// In en, this message translates to:
  /// **'Install Firmware'**
  String get firmwareUpdateInstallButton;

  /// No description provided for @firmwareUpdateSuccessMessage.
  ///
  /// In en, this message translates to:
  /// **'Update complete! Reconnecting...'**
  String get firmwareUpdateSuccessMessage;

  /// No description provided for @firmwareUpdateBusyWarning.
  ///
  /// In en, this message translates to:
  /// **'Please wait until firmware update is complete.'**
  String get firmwareUpdateBusyWarning;

  /// Description of the lighting feature
  ///
  /// In en, this message translates to:
  /// **'Configure lighting effects'**
  String get configureLighting;

  /// Display of current firmware version
  ///
  /// In en, this message translates to:
  /// **'Firmware: {version}'**
  String firmwareVersion(String version);

  /// Button to initiate connection to reader
  ///
  /// In en, this message translates to:
  /// **'Tap to Connect'**
  String get tapToConnect;

  /// Common hardware configurations
  ///
  /// In en, this message translates to:
  /// **'Global Settings'**
  String get globalSettings;

  /// Low-level protocol parameters
  ///
  /// In en, this message translates to:
  /// **'SEGA Serial Protocol Settings'**
  String get segaSerialSettings;

  /// Parameters for the card reading module
  ///
  /// In en, this message translates to:
  /// **'CardIO Settings'**
  String get cardioSettings;

  /// Reset hardware to factory settings
  ///
  /// In en, this message translates to:
  /// **'Restore Defaults'**
  String get restoreDefaults;

  /// Status while hardware is busy
  ///
  /// In en, this message translates to:
  /// **'Processing'**
  String get processing;

  /// Write settings to hardware to take effect
  ///
  /// In en, this message translates to:
  /// **'Apply Settings'**
  String get applySettings;

  /// Label for the tips section
  ///
  /// In en, this message translates to:
  /// **'Tips:'**
  String get tipsTitle;

  /// Warning about hardware memory durability
  ///
  /// In en, this message translates to:
  /// **'If you don\'t click Apply Settings, the reader will revert to the original settings after power cycling. However, since the flash chip has limited write cycles (hundreds at most), please apply settings only after confirming everything works correctly.'**
  String get flashWarning;

  /// Warning about changing USB identifiers
  ///
  /// In en, this message translates to:
  /// **'USB Descriptor uniqueness takes effect only after applying settings and power cycling the reader. After modification, the OS will treat it as a new device, SEGA games will require reassigning ports, and PC host apps may need to pair again.'**
  String get usbDescriptorNote;

  /// Switch to ignore specific card types
  ///
  /// In en, this message translates to:
  /// **'Disable ISO14443-A Card'**
  String get cardioDisableIso14443a;

  /// Rule for ID modification
  ///
  /// In en, this message translates to:
  /// **'Fill E004 to head when scanned ISO14443-A Card'**
  String get cardioIso14443aE004;

  /// Switch for USB unique identification
  ///
  /// In en, this message translates to:
  /// **'USB Descriptor Unique'**
  String get uniqueDescriptor;

  /// Animated rainbow lighting mode
  ///
  /// In en, this message translates to:
  /// **'Rainbow Light'**
  String get ledRainbow;

  /// Hardware and firmware version strings
  ///
  /// In en, this message translates to:
  /// **'HW/FW'**
  String get segaFwHw;

  /// Performance toggle for card reading
  ///
  /// In en, this message translates to:
  /// **'Rapid Scan'**
  String get segaFastRead;

  /// Slider/Setting for LED intensity
  ///
  /// In en, this message translates to:
  /// **'LED Brightness'**
  String get segaBrightness;

  /// Color when device is waiting
  ///
  /// In en, this message translates to:
  /// **'Idle Light Color'**
  String get idleRGB;

  /// Color when a card is swiped
  ///
  /// In en, this message translates to:
  /// **'Busy Light Color'**
  String get busyRGB;

  /// Color picker guidance
  ///
  /// In en, this message translates to:
  /// **'Pick a favorite color~'**
  String get pickFavoriteColor;

  /// Confirm button for color selection
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirmColorChoice;

  /// Status when scanning is suspended
  ///
  /// In en, this message translates to:
  /// **'Scan Pause'**
  String get scanPaused;

  /// Explanation for paused scan
  ///
  /// In en, this message translates to:
  /// **'App is out of focus, scanning paused'**
  String get scanPausedDescription;

  /// Display name for an unrecognized card type
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknownCardType;

  /// Warning shown when a MIFARE Classic card cannot produce a valid access code
  ///
  /// In en, this message translates to:
  /// **'This card cannot be used in games.'**
  String get unusableMifareCardWarning;

  /// Transit card balance label
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get transitBalance;

  /// Card number label
  ///
  /// In en, this message translates to:
  /// **'Card Number'**
  String get cardNumber;

  /// Expandable transaction history list title
  ///
  /// In en, this message translates to:
  /// **'Transaction History'**
  String get transactionHistory;

  /// Snapshot time label
  ///
  /// In en, this message translates to:
  /// **'Snapshot Time'**
  String get snapshotTime;

  /// Empty state description for transactions
  ///
  /// In en, this message translates to:
  /// **'No transaction history'**
  String get noTransactions;

  /// Transaction type: ride
  ///
  /// In en, this message translates to:
  /// **'Ride'**
  String get transitTypeRide;

  /// Transaction type: top-up
  ///
  /// In en, this message translates to:
  /// **'Top-up'**
  String get transitTypeTopup;

  /// Transaction type: shopping
  ///
  /// In en, this message translates to:
  /// **'Shopping'**
  String get transitTypeShopping;

  /// Transaction type: adjustment
  ///
  /// In en, this message translates to:
  /// **'Adjustment'**
  String get transitTypeAdjustment;

  /// Transaction type: refund
  ///
  /// In en, this message translates to:
  /// **'Refund'**
  String get transitTypeRefund;

  /// Transaction type: issue
  ///
  /// In en, this message translates to:
  /// **'Issue'**
  String get transitTypeIssue;

  /// Transaction type: deduction
  ///
  /// In en, this message translates to:
  /// **'Deduction'**
  String get transitTypeDeduction;

  /// Transaction type: reissue
  ///
  /// In en, this message translates to:
  /// **'Reissue'**
  String get transitTypeReissue;

  /// Transaction type: other
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get transitTypeOther;

  /// Title of the alert dialog when a duplicate card is found
  ///
  /// In en, this message translates to:
  /// **'Card Already Saved'**
  String get duplicateCardTitle;

  /// Prompt message in the duplicate card alert dialog
  ///
  /// In en, this message translates to:
  /// **'Same card already exists. Overwrite?'**
  String get duplicateCardPrompt;

  /// Button text to confirm overwriting a duplicate item
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get overwrite;

  /// Title of the rename card dialog
  ///
  /// In en, this message translates to:
  /// **'Rename Card'**
  String get renameCard;

  /// Label text for card name input
  ///
  /// In en, this message translates to:
  /// **'New Card Name'**
  String get cardNameLabel;

  /// Title of the delete confirmation dialog
  ///
  /// In en, this message translates to:
  /// **'Delete Card'**
  String get deleteCard;

  /// Confirmation message when deleting a card
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this card? This action cannot be undone.'**
  String get confirmDeleteCard;

  /// Toast message for successful card rename
  ///
  /// In en, this message translates to:
  /// **'Renamed successfully'**
  String get renameSuccess;

  /// Toast message for successful card deletion
  ///
  /// In en, this message translates to:
  /// **'Deleted successfully'**
  String get deleteSuccess;

  /// Message shown when a phone NFC read did not complete
  ///
  /// In en, this message translates to:
  /// **'Card reading was interrupted. Please scan it again.'**
  String get nfcReadIncomplete;

  /// Badge tag for China T-Union transit cards
  ///
  /// In en, this message translates to:
  /// **'China T-Union'**
  String get tagTUnion;

  /// Badge tag for Japanese transit IC cards (Suica, Pasmo, etc.)
  ///
  /// In en, this message translates to:
  /// **'Japan Transit IC'**
  String get tagJapanTransit;

  /// Transit card type field label
  ///
  /// In en, this message translates to:
  /// **'Card Type'**
  String get transitCardType;

  /// Transit card expiration date field label
  ///
  /// In en, this message translates to:
  /// **'Valid Until'**
  String get transitExpiryDate;

  /// Transit card issue date field label
  ///
  /// In en, this message translates to:
  /// **'Issue Date'**
  String get transitIssueDate;

  /// Standard transit card type description
  ///
  /// In en, this message translates to:
  /// **'Standard Card'**
  String get transitCardTypeStandard;

  /// Student transit card type description
  ///
  /// In en, this message translates to:
  /// **'Student Card'**
  String get transitCardTypeStudent;

  /// Senior transit card type description
  ///
  /// In en, this message translates to:
  /// **'Senior Card'**
  String get transitCardTypeSenior;

  /// Military transit card type description
  ///
  /// In en, this message translates to:
  /// **'Military Card'**
  String get transitCardTypeMilitary;

  /// Generic/other transit card type description
  ///
  /// In en, this message translates to:
  /// **'Other ({code})'**
  String transitCardTypeOther(String code);

  /// NESiCA card serial number field label
  ///
  /// In en, this message translates to:
  /// **'NESiCA Serial'**
  String get nesicaSerial;

  /// No description provided for @cardWrite.
  ///
  /// In en, this message translates to:
  /// **'Write'**
  String get cardWrite;

  /// No description provided for @cardWriteTitle.
  ///
  /// In en, this message translates to:
  /// **'Write to MIFARE card'**
  String get cardWriteTitle;

  /// No description provided for @cardWriteWarningWritable.
  ///
  /// In en, this message translates to:
  /// **'Not every card can be written. The actual result depends on the target card.'**
  String get cardWriteWarningWritable;

  /// No description provided for @cardWriteWarningUid.
  ///
  /// In en, this message translates to:
  /// **'Writing does not replace the card\'s original UID.'**
  String get cardWriteWarningUid;

  /// No description provided for @cardWriteWarningCompatibility.
  ///
  /// In en, this message translates to:
  /// **'The written card is not guaranteed to work on every machine or server.'**
  String get cardWriteWarningCompatibility;

  /// No description provided for @cardWriteMode.
  ///
  /// In en, this message translates to:
  /// **'Access after writing'**
  String get cardWriteMode;

  /// No description provided for @cardWriteRewritable.
  ///
  /// In en, this message translates to:
  /// **'Rewritable'**
  String get cardWriteRewritable;

  /// No description provided for @cardWriteRewritableDescription.
  ///
  /// In en, this message translates to:
  /// **'The supported key can update the card again.'**
  String get cardWriteRewritableDescription;

  /// No description provided for @cardWritePermanent.
  ///
  /// In en, this message translates to:
  /// **'Read-only'**
  String get cardWritePermanent;

  /// No description provided for @cardWritePermanentDescription.
  ///
  /// In en, this message translates to:
  /// **'Access control is locked and cannot be restored.'**
  String get cardWritePermanentDescription;

  /// No description provided for @cardWritePermanentConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Permanently lock this card?'**
  String get cardWritePermanentConfirmTitle;

  /// No description provided for @cardWritePermanentConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This changes the sector access control irreversibly. The affected blocks and keys cannot be rewritten afterward.'**
  String get cardWritePermanentConfirmBody;

  /// No description provided for @cardWriteStart.
  ///
  /// In en, this message translates to:
  /// **'Start writing'**
  String get cardWriteStart;

  /// No description provided for @cardWriteConfirmPermanent.
  ///
  /// In en, this message translates to:
  /// **'Lock and write'**
  String get cardWriteConfirmPermanent;

  /// No description provided for @cardWriteWaitingForCard.
  ///
  /// In en, this message translates to:
  /// **'Hold the target tag near your phone or reader'**
  String get cardWriteWaitingForCard;

  /// No description provided for @cardWriteCheckingCard.
  ///
  /// In en, this message translates to:
  /// **'Checking card type'**
  String get cardWriteCheckingCard;

  /// No description provided for @cardWriteCheckingPermissions.
  ///
  /// In en, this message translates to:
  /// **'Checking keys and access control'**
  String get cardWriteCheckingPermissions;

  /// No description provided for @cardWriteWritingData.
  ///
  /// In en, this message translates to:
  /// **'Writing card data'**
  String get cardWriteWritingData;

  /// No description provided for @cardWriteLockingCard.
  ///
  /// In en, this message translates to:
  /// **'Writing access control'**
  String get cardWriteLockingCard;

  /// No description provided for @cardWriteVerifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying written data'**
  String get cardWriteVerifying;

  /// No description provided for @cardWriteSuccess.
  ///
  /// In en, this message translates to:
  /// **'Card written and verified'**
  String get cardWriteSuccess;

  /// No description provided for @cardWriteFailed.
  ///
  /// In en, this message translates to:
  /// **'Card writing failed'**
  String get cardWriteFailed;

  /// No description provided for @cardWriteUnsupportedSavedCard.
  ///
  /// In en, this message translates to:
  /// **'Only supported saved Aime and Banapass cards can be written'**
  String get cardWriteUnsupportedSavedCard;

  /// No description provided for @cardWriteNoBackend.
  ///
  /// In en, this message translates to:
  /// **'Card writing requires Android NFC or a connected HINATA reader'**
  String get cardWriteNoBackend;

  /// No description provided for @cardWriteUnsupportedTarget.
  ///
  /// In en, this message translates to:
  /// **'Use a MIFARE Classic 1K card with a 4-byte UID'**
  String get cardWriteUnsupportedTarget;

  /// No description provided for @cardWriteUnknownKey.
  ///
  /// In en, this message translates to:
  /// **'The card could not be authenticated with a supported key'**
  String get cardWriteUnknownKey;

  /// No description provided for @cardWriteInvalidAccessBits.
  ///
  /// In en, this message translates to:
  /// **'The card has invalid MIFARE access bits'**
  String get cardWriteInvalidAccessBits;

  /// No description provided for @cardWritePermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'The current access control does not allow this write'**
  String get cardWritePermissionDenied;

  /// No description provided for @cardWriteCardRemoved.
  ///
  /// In en, this message translates to:
  /// **'The card was removed or no card was detected in time'**
  String get cardWriteCardRemoved;

  /// No description provided for @cardWriteVerificationFailed.
  ///
  /// In en, this message translates to:
  /// **'Written data could not be verified'**
  String get cardWriteVerificationFailed;

  /// No description provided for @cardWriteDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get cardWriteDone;

  /// No description provided for @cardWriteCancelled.
  ///
  /// In en, this message translates to:
  /// **'Card writing was cancelled before any data was changed'**
  String get cardWriteCancelled;

  /// No description provided for @ndefCreate.
  ///
  /// In en, this message translates to:
  /// **'New NDEF dataset'**
  String get ndefCreate;

  /// No description provided for @ndefEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit NDEF dataset'**
  String get ndefEdit;

  /// No description provided for @addAimeBanapass.
  ///
  /// In en, this message translates to:
  /// **'Add Aime/Banapass'**
  String get addAimeBanapass;

  /// No description provided for @addFelicaCard.
  ///
  /// In en, this message translates to:
  /// **'Add FeliCa card'**
  String get addFelicaCard;

  /// No description provided for @felicaBytesHint.
  ///
  /// In en, this message translates to:
  /// **'8 bytes as 16 hex digits'**
  String get felicaBytesHint;

  /// No description provided for @felicaInvalidBytes.
  ///
  /// In en, this message translates to:
  /// **'Enter exactly 16 hex digits'**
  String get felicaInvalidBytes;

  /// No description provided for @felicaSystemCodesHint.
  ///
  /// In en, this message translates to:
  /// **'4 hex digits each, separated by commas, e.g. 0003, FE00'**
  String get felicaSystemCodesHint;

  /// No description provided for @felicaInvalidSystemCodes.
  ///
  /// In en, this message translates to:
  /// **'Each system code needs 4 hex digits; up to {count}, without repeats'**
  String felicaInvalidSystemCodes(int count);

  /// No description provided for @ndefAddRecord.
  ///
  /// In en, this message translates to:
  /// **'Add record'**
  String get ndefAddRecord;

  /// No description provided for @ndefRecord.
  ///
  /// In en, this message translates to:
  /// **'NDEF record'**
  String get ndefRecord;

  /// No description provided for @ndefText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get ndefText;

  /// No description provided for @ndefExternal.
  ///
  /// In en, this message translates to:
  /// **'External type'**
  String get ndefExternal;

  /// No description provided for @ndefRaw.
  ///
  /// In en, this message translates to:
  /// **'Raw record'**
  String get ndefRaw;

  /// No description provided for @ndefTypeHex.
  ///
  /// In en, this message translates to:
  /// **'Type (hex)'**
  String get ndefTypeHex;

  /// No description provided for @ndefPayloadHex.
  ///
  /// In en, this message translates to:
  /// **'Payload (hex)'**
  String get ndefPayloadHex;

  /// No description provided for @ndefIdHex.
  ///
  /// In en, this message translates to:
  /// **'Record ID (hex, optional)'**
  String get ndefIdHex;

  /// No description provided for @ndefLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language code'**
  String get ndefLanguage;

  /// No description provided for @ndefContent.
  ///
  /// In en, this message translates to:
  /// **'Content'**
  String get ndefContent;

  /// No description provided for @ndefEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter a name and add at least one record'**
  String get ndefEmpty;

  /// No description provided for @ndefInvalidRecord.
  ///
  /// In en, this message translates to:
  /// **'Invalid record. Check the type, content and hex fields'**
  String get ndefInvalidRecord;

  /// No description provided for @ndefCapacityExceeded.
  ///
  /// In en, this message translates to:
  /// **'NDEF data exceeds the target tag capacity'**
  String get ndefCapacityExceeded;

  /// No description provided for @ndefWriteWarning.
  ///
  /// In en, this message translates to:
  /// **'This overwrites the target NDEF data. An unformatted MIFARE Classic will be formatted and its existing data erased. Capacity, keys and write permissions are checked before writing. Keep the tag in place until completion. iPhone MIFARE Classic support depends on the system; formatting is unavailable.'**
  String get ndefWriteWarning;

  /// No description provided for @ndefUnsupportedTarget.
  ///
  /// In en, this message translates to:
  /// **'Incompatible target. Use a writable NDEF tag. Formatting MIFARE Classic requires a compatible Android phone or HINATA reader.'**
  String get ndefUnsupportedTarget;

  /// No description provided for @ndefNoBackend.
  ///
  /// In en, this message translates to:
  /// **'NDEF writing requires an NFC phone or connected HINATA reader'**
  String get ndefNoBackend;

  /// No description provided for @ndefName.
  ///
  /// In en, this message translates to:
  /// **'Dataset name'**
  String get ndefName;

  /// No description provided for @ndefFolder.
  ///
  /// In en, this message translates to:
  /// **'Save to'**
  String get ndefFolder;

  /// No description provided for @ndefLink.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get ndefLink;

  /// No description provided for @ndefLinkHint.
  ///
  /// In en, this message translates to:
  /// **'Web addresses can leave out https://; tel:, mailto:, geo: and other links work too'**
  String get ndefLinkHint;

  /// No description provided for @ndefPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get ndefPhone;

  /// No description provided for @ndefEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get ndefEmail;

  /// No description provided for @ndefSms.
  ///
  /// In en, this message translates to:
  /// **'SMS'**
  String get ndefSms;

  /// No description provided for @ndefLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get ndefLocation;

  /// No description provided for @ndefWifi.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi'**
  String get ndefWifi;

  /// No description provided for @ndefContact.
  ///
  /// In en, this message translates to:
  /// **'Contact'**
  String get ndefContact;

  /// No description provided for @ndefAndroidApp.
  ///
  /// In en, this message translates to:
  /// **'Android app'**
  String get ndefAndroidApp;

  /// No description provided for @ndefPhoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get ndefPhoneNumber;

  /// No description provided for @ndefEmailAddress.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get ndefEmailAddress;

  /// No description provided for @ndefEmailSubject.
  ///
  /// In en, this message translates to:
  /// **'Subject'**
  String get ndefEmailSubject;

  /// No description provided for @ndefMessageBody.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get ndefMessageBody;

  /// No description provided for @ndefLatitude.
  ///
  /// In en, this message translates to:
  /// **'Latitude'**
  String get ndefLatitude;

  /// No description provided for @ndefLongitude.
  ///
  /// In en, this message translates to:
  /// **'Longitude'**
  String get ndefLongitude;

  /// No description provided for @ndefWifiSsid.
  ///
  /// In en, this message translates to:
  /// **'Network name (SSID)'**
  String get ndefWifiSsid;

  /// No description provided for @ndefWifiSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get ndefWifiSecurity;

  /// No description provided for @ndefWifiOpen.
  ///
  /// In en, this message translates to:
  /// **'None (open network)'**
  String get ndefWifiOpen;

  /// No description provided for @ndefWifiWpa2.
  ///
  /// In en, this message translates to:
  /// **'WPA/WPA2 Personal'**
  String get ndefWifiWpa2;

  /// No description provided for @ndefWifiWpa3.
  ///
  /// In en, this message translates to:
  /// **'WPA3 Personal'**
  String get ndefWifiWpa3;

  /// No description provided for @ndefWifiPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get ndefWifiPassword;

  /// No description provided for @ndefWifiHint.
  ///
  /// In en, this message translates to:
  /// **'Android can join the network when it scans the tag; iPhone cannot join Wi-Fi over NFC.'**
  String get ndefWifiHint;

  /// No description provided for @ndefContactName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get ndefContactName;

  /// No description provided for @ndefPackageName.
  ///
  /// In en, this message translates to:
  /// **'Package name'**
  String get ndefPackageName;

  /// No description provided for @ndefAndroidAppHint.
  ///
  /// In en, this message translates to:
  /// **'Android opens this app, or its store page when it is not installed. Usually the last record.'**
  String get ndefAndroidAppHint;

  /// No description provided for @ndefAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced options'**
  String get ndefAdvanced;

  /// No description provided for @ndefRecordKind.
  ///
  /// In en, this message translates to:
  /// **'Content type'**
  String get ndefRecordKind;

  /// No description provided for @ndefRecordAdd.
  ///
  /// In en, this message translates to:
  /// **'Add record'**
  String get ndefRecordAdd;

  /// No description provided for @ndefRecordEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit record'**
  String get ndefRecordEdit;

  /// No description provided for @ndefMimeType.
  ///
  /// In en, this message translates to:
  /// **'Media type (MIME)'**
  String get ndefMimeType;

  /// No description provided for @ndefExternalTypeName.
  ///
  /// In en, this message translates to:
  /// **'External type name'**
  String get ndefExternalTypeName;

  /// No description provided for @ndefTnf.
  ///
  /// In en, this message translates to:
  /// **'Type name format (TNF)'**
  String get ndefTnf;

  /// No description provided for @ndefTnfEmpty.
  ///
  /// In en, this message translates to:
  /// **'Empty record'**
  String get ndefTnfEmpty;

  /// No description provided for @ndefTnfWellKnown.
  ///
  /// In en, this message translates to:
  /// **'NFC well-known type'**
  String get ndefTnfWellKnown;

  /// No description provided for @ndefTnfUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown type'**
  String get ndefTnfUnknown;

  /// No description provided for @ndefTnfUnchanged.
  ///
  /// In en, this message translates to:
  /// **'Continuation chunk'**
  String get ndefTnfUnchanged;

  /// No description provided for @ndefDetails.
  ///
  /// In en, this message translates to:
  /// **'Dataset details'**
  String get ndefDetails;

  /// No description provided for @ndefSaveCopy.
  ///
  /// In en, this message translates to:
  /// **'Save a copy'**
  String get ndefSaveCopy;

  /// No description provided for @ndefSaveAsDataset.
  ///
  /// In en, this message translates to:
  /// **'Save as NDEF dataset'**
  String get ndefSaveAsDataset;

  /// No description provided for @ndefWriteTitle.
  ///
  /// In en, this message translates to:
  /// **'Write NDEF tag'**
  String get ndefWriteTitle;

  /// No description provided for @ndefWriteOverwrite.
  ///
  /// In en, this message translates to:
  /// **'Existing NDEF content on the target tag will be replaced.'**
  String get ndefWriteOverwrite;

  /// No description provided for @ndefWriteClassicWarning.
  ///
  /// In en, this message translates to:
  /// **'Android or a HINATA reader may format MIFARE Classic, erasing its existing data.'**
  String get ndefWriteClassicWarning;

  /// No description provided for @ndefWriteKeepTag.
  ///
  /// In en, this message translates to:
  /// **'Keep the tag in place until writing and verification finish.'**
  String get ndefWriteKeepTag;

  /// No description provided for @ndefWriteIosLimit.
  ///
  /// In en, this message translates to:
  /// **'iPhone cannot format MIFARE Classic. Formatted cards also require system support.'**
  String get ndefWriteIosLimit;

  /// No description provided for @ndefWriteSuccess.
  ///
  /// In en, this message translates to:
  /// **'NDEF content written and verified'**
  String get ndefWriteSuccess;

  /// No description provided for @ndefWriteChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking the tag'**
  String get ndefWriteChecking;

  /// No description provided for @ndefWriteData.
  ///
  /// In en, this message translates to:
  /// **'Writing NDEF content'**
  String get ndefWriteData;

  /// No description provided for @ndefWriteVerifying.
  ///
  /// In en, this message translates to:
  /// **'Reading back to verify'**
  String get ndefWriteVerifying;

  /// No description provided for @ndefWriteRewritableDescription.
  ///
  /// In en, this message translates to:
  /// **'The tag can be written again later.'**
  String get ndefWriteRewritableDescription;

  /// No description provided for @ndefWritePermanentDescription.
  ///
  /// In en, this message translates to:
  /// **'The tag is locked read-only after writing. NTAG sets its lock bits and MIFARE Classic locks its sector access control. This cannot be undone.'**
  String get ndefWritePermanentDescription;

  /// No description provided for @ndefWritePermanentConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Permanently lock this tag?'**
  String get ndefWritePermanentConfirmTitle;

  /// No description provided for @ndefWritePermanentConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'After writing, the tag becomes read-only on every device. Its NDEF content can never be changed or erased again.'**
  String get ndefWritePermanentConfirmBody;

  /// No description provided for @ndefWriteLocking.
  ///
  /// In en, this message translates to:
  /// **'Locking the tag'**
  String get ndefWriteLocking;

  /// No description provided for @ndefLockUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This tag cannot be made read-only. Nothing was written.'**
  String get ndefLockUnsupported;

  /// No description provided for @cardEmulate.
  ///
  /// In en, this message translates to:
  /// **'Emulate'**
  String get cardEmulate;

  /// No description provided for @ndefEmulateTitle.
  ///
  /// In en, this message translates to:
  /// **'Emulate NDEF tag'**
  String get ndefEmulateTitle;

  /// No description provided for @cardEmulatePreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing the reader'**
  String get cardEmulatePreparing;

  /// No description provided for @ndefEmulateWaiting.
  ///
  /// In en, this message translates to:
  /// **'Hold a phone to the reader'**
  String get ndefEmulateWaiting;

  /// No description provided for @ndefEmulateConnected.
  ///
  /// In en, this message translates to:
  /// **'Phone connected, reading'**
  String get ndefEmulateConnected;

  /// No description provided for @cardEmulateStopping.
  ///
  /// In en, this message translates to:
  /// **'Stopping'**
  String get cardEmulateStopping;

  /// No description provided for @cardEmulateStopped.
  ///
  /// In en, this message translates to:
  /// **'Emulation stopped'**
  String get cardEmulateStopped;

  /// No description provided for @cardEmulateReadCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Read once} other{Read {count} times}}'**
  String cardEmulateReadCount(int count);

  /// No description provided for @cardEmulateStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get cardEmulateStop;

  /// No description provided for @ndefEmulateReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Phones read it as a read-only tag and cannot write to it.'**
  String get ndefEmulateReadOnly;

  /// No description provided for @cardEmulatePollingPaused.
  ///
  /// In en, this message translates to:
  /// **'The reader stops reading cards while emulating.'**
  String get cardEmulatePollingPaused;

  /// No description provided for @ndefEmulateIosLimit.
  ///
  /// In en, this message translates to:
  /// **'iPhone background reading mainly handles links; other records may need an NFC app.'**
  String get ndefEmulateIosLimit;

  /// No description provided for @cardEmulateFirmware.
  ///
  /// In en, this message translates to:
  /// **'Requires reader firmware with emulation support.'**
  String get cardEmulateFirmware;

  /// No description provided for @cardEmulateFailed.
  ///
  /// In en, this message translates to:
  /// **'Emulation failed. Check that the reader firmware supports emulation.'**
  String get cardEmulateFailed;

  /// No description provided for @cardEmulateNoReader.
  ///
  /// In en, this message translates to:
  /// **'Emulation requires a connected HINATA reader'**
  String get cardEmulateNoReader;

  /// No description provided for @cardEmulateReaderDisconnected.
  ///
  /// In en, this message translates to:
  /// **'The reader was disconnected'**
  String get cardEmulateReaderDisconnected;

  /// No description provided for @ndefEmulateUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This dataset cannot be emulated'**
  String get ndefEmulateUnsupported;

  /// No description provided for @cardEmulateTitle.
  ///
  /// In en, this message translates to:
  /// **'Emulate card'**
  String get cardEmulateTitle;

  /// No description provided for @cardEmulateWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for a reader'**
  String get cardEmulateWaiting;

  /// No description provided for @cardEmulateConnected.
  ///
  /// In en, this message translates to:
  /// **'A reader is reading the card'**
  String get cardEmulateConnected;

  /// No description provided for @cardEmulateOfficialWarning.
  ///
  /// In en, this message translates to:
  /// **'Emulated cards cannot be used with official servers.'**
  String get cardEmulateOfficialWarning;

  /// No description provided for @cardEmulateFelicaData.
  ///
  /// In en, this message translates to:
  /// **'Emulates the saved card data.'**
  String get cardEmulateFelicaData;

  /// No description provided for @cardEmulatePollOnly.
  ///
  /// In en, this message translates to:
  /// **'A reader that only reads the card number is not shown here.'**
  String get cardEmulatePollOnly;

  /// No description provided for @cardEmulateNdef.
  ///
  /// In en, this message translates to:
  /// **'The card\'s NDEF data is emulated too, for phones and other NFC devices to read.'**
  String get cardEmulateNdef;

  /// No description provided for @cardEmulateUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This card cannot be emulated'**
  String get cardEmulateUnsupported;

  /// No description provided for @ndefRecordCount.
  ///
  /// In en, this message translates to:
  /// **'NDEF record count'**
  String get ndefRecordCount;

  /// No description provided for @ndefDataSize.
  ///
  /// In en, this message translates to:
  /// **'NDEF dataset size'**
  String get ndefDataSize;

  /// No description provided for @ndefTagCapacity.
  ///
  /// In en, this message translates to:
  /// **'NDEF capacity'**
  String get ndefTagCapacity;

  /// No description provided for @ndefRecords.
  ///
  /// In en, this message translates to:
  /// **'NDEF dataset'**
  String get ndefRecords;

  /// No description provided for @ndefBytes.
  ///
  /// In en, this message translates to:
  /// **'{bytes} bytes'**
  String ndefBytes(int bytes);

  /// No description provided for @banapassAccessCodeCannotCreate.
  ///
  /// In en, this message translates to:
  /// **'This Banapass access code cannot be used to create a card.'**
  String get banapassAccessCodeCannotCreate;

  /// No description provided for @cardEmulatePartial.
  ///
  /// In en, this message translates to:
  /// **'This card was not fully read. The emulation may be incomplete.'**
  String get cardEmulatePartial;

  /// No description provided for @cardEmulateNoChallenge.
  ///
  /// In en, this message translates to:
  /// **'MAC authentication cannot be emulated.'**
  String get cardEmulateNoChallenge;

  /// No description provided for @cardReadIncomplete.
  ///
  /// In en, this message translates to:
  /// **'This card was not fully read.'**
  String get cardReadIncomplete;

  /// No description provided for @rawData.
  ///
  /// In en, this message translates to:
  /// **'Raw data'**
  String get rawData;

  /// No description provided for @rawDataBlockCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 block} other{{count} blocks}}'**
  String rawDataBlockCount(int count);

  /// No description provided for @rawDataComplete.
  ///
  /// In en, this message translates to:
  /// **'This card was fully read.'**
  String get rawDataComplete;

  /// No description provided for @rawDataNoBlocks.
  ///
  /// In en, this message translates to:
  /// **'No data saved. Scan the card again to save it.'**
  String get rawDataNoBlocks;

  /// No description provided for @rawDataService.
  ///
  /// In en, this message translates to:
  /// **'Service {code}'**
  String rawDataService(String code);

  /// No description provided for @rawDataNoServiceBlocks.
  ///
  /// In en, this message translates to:
  /// **'No blocks'**
  String get rawDataNoServiceBlocks;

  /// No description provided for @rawDataCopyAll.
  ///
  /// In en, this message translates to:
  /// **'Copy all'**
  String get rawDataCopyAll;

  /// No description provided for @rawDataCopied.
  ///
  /// In en, this message translates to:
  /// **'Raw data copied to clipboard'**
  String get rawDataCopied;

  /// No description provided for @cardNotFullyRead.
  ///
  /// In en, this message translates to:
  /// **'Not fully read'**
  String get cardNotFullyRead;

  /// No description provided for @rawDataSystem.
  ///
  /// In en, this message translates to:
  /// **'System {code}'**
  String rawDataSystem(String code);

  /// No description provided for @ndefRecordsTitle.
  ///
  /// In en, this message translates to:
  /// **'Records'**
  String get ndefRecordsTitle;

  /// No description provided for @ndefRecordsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No records yet'**
  String get ndefRecordsEmpty;

  /// No description provided for @ndefRecordsEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Add a link, text, Wi-Fi network or other content.'**
  String get ndefRecordsEmptyHint;

  /// No description provided for @ndefRecordsMissing.
  ///
  /// In en, this message translates to:
  /// **'Add at least one record'**
  String get ndefRecordsMissing;

  /// No description provided for @ndefOrderHint.
  ///
  /// In en, this message translates to:
  /// **'Phones handle records in order and usually act on the first one. Drag the handle to reorder.'**
  String get ndefOrderHint;

  /// No description provided for @ndefChooseKind.
  ///
  /// In en, this message translates to:
  /// **'Choose a record type'**
  String get ndefChooseKind;

  /// No description provided for @ndefKindsCommon.
  ///
  /// In en, this message translates to:
  /// **'Common'**
  String get ndefKindsCommon;

  /// No description provided for @ndefKindsAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get ndefKindsAdvanced;

  /// No description provided for @ndefKindUrlDescription.
  ///
  /// In en, this message translates to:
  /// **'Opens a web page or another link'**
  String get ndefKindUrlDescription;

  /// No description provided for @ndefKindTextDescription.
  ///
  /// In en, this message translates to:
  /// **'Plain text, shown when read'**
  String get ndefKindTextDescription;

  /// No description provided for @ndefKindPhoneDescription.
  ///
  /// In en, this message translates to:
  /// **'Calls a phone number'**
  String get ndefKindPhoneDescription;

  /// No description provided for @ndefKindEmailDescription.
  ///
  /// In en, this message translates to:
  /// **'Drafts an email'**
  String get ndefKindEmailDescription;

  /// No description provided for @ndefKindSmsDescription.
  ///
  /// In en, this message translates to:
  /// **'Drafts a text message'**
  String get ndefKindSmsDescription;

  /// No description provided for @ndefKindLocationDescription.
  ///
  /// In en, this message translates to:
  /// **'Opens a place in maps'**
  String get ndefKindLocationDescription;

  /// No description provided for @ndefKindWifiDescription.
  ///
  /// In en, this message translates to:
  /// **'Joins a Wi-Fi network on Android'**
  String get ndefKindWifiDescription;

  /// No description provided for @ndefKindContactDescription.
  ///
  /// In en, this message translates to:
  /// **'Saves a contact'**
  String get ndefKindContactDescription;

  /// No description provided for @ndefKindAndroidAppDescription.
  ///
  /// In en, this message translates to:
  /// **'Opens an app on Android'**
  String get ndefKindAndroidAppDescription;

  /// No description provided for @ndefKindMimeDescription.
  ///
  /// In en, this message translates to:
  /// **'Text content with a media type'**
  String get ndefKindMimeDescription;

  /// No description provided for @ndefKindExternalDescription.
  ///
  /// In en, this message translates to:
  /// **'A record type an app defines'**
  String get ndefKindExternalDescription;

  /// No description provided for @ndefKindRawDescription.
  ///
  /// In en, this message translates to:
  /// **'The type and payload, byte by byte'**
  String get ndefKindRawDescription;

  /// No description provided for @ndefFieldRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get ndefFieldRequired;

  /// No description provided for @ndefFieldInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid format'**
  String get ndefFieldInvalid;

  /// No description provided for @ndefFieldOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get ndefFieldOptional;

  /// No description provided for @ndefWifiPasswordShort.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters'**
  String get ndefWifiPasswordShort;

  /// No description provided for @ndefLatitudeRange.
  ///
  /// In en, this message translates to:
  /// **'Between -90 and 90'**
  String get ndefLatitudeRange;

  /// No description provided for @ndefLongitudeRange.
  ///
  /// In en, this message translates to:
  /// **'Between -180 and 180'**
  String get ndefLongitudeRange;

  /// No description provided for @ndefTextPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Text to show'**
  String get ndefTextPlaceholder;

  /// No description provided for @ndefLanguageHint.
  ///
  /// In en, this message translates to:
  /// **'A language tag, such as en, zh or ja'**
  String get ndefLanguageHint;

  /// No description provided for @ndefHexHint.
  ///
  /// In en, this message translates to:
  /// **'Hex bytes, such as 0A 1B 2C'**
  String get ndefHexHint;

  /// No description provided for @ndefWifiOpenShort.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get ndefWifiOpenShort;

  /// No description provided for @ndefRecordDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get ndefRecordDone;

  /// No description provided for @ndefRecordDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete record'**
  String get ndefRecordDelete;

  /// No description provided for @ndefDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get ndefDiscardTitle;

  /// No description provided for @ndefDiscardMessage.
  ///
  /// In en, this message translates to:
  /// **'Your unsaved changes will be lost.'**
  String get ndefDiscardMessage;

  /// No description provided for @ndefDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get ndefDiscard;

  /// No description provided for @cardEmulateMifareTimeout.
  ///
  /// In en, this message translates to:
  /// **'Only readers with lenient timeouts can read it; phones usually cannot.'**
  String get cardEmulateMifareTimeout;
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
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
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
