// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get moodPick => 'Leave a reaction';

  @override
  String get moodMore => 'More emoji';

  @override
  String get moodMine => 'Your reaction';

  @override
  String get moodCharacter => 'Character reaction';

  @override
  String get moodRetry => 'Could not save. Double-tap to retry.';

  @override
  String get moodRemove => 'Remove';

  @override
  String get modelRoutingTitle => 'Global model routing';

  @override
  String get modelRoutingHint =>
      'Shared across devices. Characters with a dedicated profile keep using it.';

  @override
  String get modelRoutingRefresh => 'Refresh';

  @override
  String get modelRoutingLoading => 'Loading…';

  @override
  String get modelRoutingSaving => 'Switching…';

  @override
  String get modelRoutingEmpty =>
      'Create a routing profile in the admin panel first.';

  @override
  String get modelRoutingError =>
      'Could not verify the active profile. Check your connection and permissions, then refresh.';

  @override
  String get modelRoutingSelect => 'Select a profile';

  @override
  String get usageTitle => 'Phone usage';

  @override
  String get usageAll => 'All';

  @override
  String get usageAllTitle => 'Enable all phone usage features?';

  @override
  String get usageAllBody =>
      'Record unlocked foreground app categories, changes and duration, with review on return. Keep daily totals locally for 35 days.\n\nAllow this character to check recent, weekly and monthly summaries and initiate contact. Only categories and aliases you chose are shared, not original names, app lists or screen content.\n\nYou can stop this session from its notification.';

  @override
  String get usageAllConfirm => 'Enable all';

  @override
  String get usageCustom => 'Customize';

  @override
  String get usageMonitorOn => 'Observing foreground app changes';

  @override
  String get usageMonitorOff => 'Paused while away. Review on return.';

  @override
  String get usageSession => 'Continue while switching apps';

  @override
  String get usageNeedsNotice =>
      'Allow notifications to continue while switching apps.';

  @override
  String get usageSessionHint =>
      'This session only. Stop from the notification.';

  @override
  String get usageTransitionOpen => 'Opened';

  @override
  String get usageTransitionSwitch => 'Switched to';

  @override
  String get usageTransitionContinue => 'Continued';

  @override
  String get usageTransitionClose => 'Recently used';

  @override
  String get usageLocal => 'Record on this phone';

  @override
  String get usageForeground =>
      'Samples only while open. Paused when you leave.';

  @override
  String get usageReview => 'Review on return';

  @override
  String get usageReviewHint =>
      'Include activity while away when you open the app again.';

  @override
  String get usageStats => 'Weekly and monthly totals';

  @override
  String get usageStatsHint =>
      'Daily totals for up to 35 days. Turning this off clears them.';

  @override
  String get usageRead => 'Allow on-demand queries';

  @override
  String get usageReadHint =>
      'Only summaries from the past minute are available.';

  @override
  String get usageProactive => 'Allow check-ins';

  @override
  String get usageProactiveHint =>
      'Only consider lasting changes, not every switch.';

  @override
  String get usageHistory => 'Share weekly and monthly totals';

  @override
  String get usageMute => 'Mute check-ins';

  @override
  String get usageDetail => 'Sharing detail';

  @override
  String get usageAlias => 'Chosen aliases';

  @override
  String get usageTotals => 'Totals only';

  @override
  String get usageCategory => 'App categories';

  @override
  String get usageChoose => 'Choose apps to share by alias';

  @override
  String get usageNoApps => 'No eligible apps recorded yet.';

  @override
  String get usageAliasHint => '1–24 characters. Leave blank to remove.';

  @override
  String get usageAliasBad =>
      'Use letters, Chinese characters, numbers, spaces, - or _.';

  @override
  String get usageOnlyLocal => 'On this phone';

  @override
  String get usageShared => 'Last synced summary';

  @override
  String get usageClear => 'Clear local totals and turn off';

  @override
  String get usageClearHint =>
      'Remove local totals and aliases for this character and revoke sharing. System records and past chats remain.';

  @override
  String get usageUpgrade => 'Update your server to enable sharing.';

  @override
  String get usagePending =>
      'Sharing paused. Revocation will finish when online.';

  @override
  String get usageChanged => 'Permissions changed. Choose again.';

  @override
  String get usageOffline => 'Cannot sync now. Check the connection.';

  @override
  String get usageUnbound => 'Connect a character to configure this.';

  @override
  String get usageEmpty => 'No readings yet';

  @override
  String get usagePaused => 'Paused';

  @override
  String get usageWeek => 'This week';

  @override
  String get usageMonth => 'This month';

  @override
  String get usageRecently => 'Recent';

  @override
  String get usageGames => 'Games';

  @override
  String get usageMedia => 'Media';

  @override
  String get usageSocial => 'Social';

  @override
  String get usageReading => 'Reading';

  @override
  String get usageWork => 'Work';

  @override
  String get usageOther => 'Other';

  @override
  String get usageUnknown => 'Unclassified';

  @override
  String get usageMixed => 'Multiple time zones';

  @override
  String usageUpdated(String time) {
    return 'Last synced $time';
  }

  @override
  String usageRole(String name) {
    return 'Share with $name';
  }

  @override
  String usageCoverage(int days, int total) {
    return 'Covered $days / $total days';
  }

  @override
  String usageLength(int minutes, int seconds) {
    return '$minutes min $seconds sec';
  }

  @override
  String usageCount(int count) {
    return '$count screen sessions';
  }

  @override
  String get usageScreen => 'Screen time';

  @override
  String get usageContinuous => 'Continuous use';

  @override
  String get usageOld => 'Previous';

  @override
  String get usageOfflineLocal => 'On device only';

  @override
  String usageWhen(String time) {
    return 'As of $time';
  }

  @override
  String get usageGranted => 'Usage access granted';

  @override
  String get usageAliasWarning => 'Only the aliases you choose are shared.';

  @override
  String get usageLocalOnlyHint => 'Totals stay on this phone unless shared.';

  @override
  String get chatDeleteRound => 'Delete this round';

  @override
  String get chatDeleteRoundHint =>
      'Delete this question and answer on all devices. You can restore it on desktop later.';

  @override
  String get chatControlCancel => 'Cancel';

  @override
  String get chatControlFailed =>
      'Could not complete this. Try again shortly. Stop the current reply first if needed.';

  @override
  String get chatStopGeneration => 'Stop generating';

  @override
  String get phoneAmbientTitle => 'Phone environment and proactive activity';

  @override
  String get phoneAmbientHint =>
      'Off by default, separate from uploads and Usage Access. Reports device changes only; DND, speech budgets and cooldown still apply.';

  @override
  String get phoneAmbientReady =>
      'Active; only sustained changes may lead to a conversation';

  @override
  String get phoneAmbientPending =>
      'Waiting for foreground readings. Allow the corresponding environment upload first.';

  @override
  String get phoneAmbientAutonomyOff =>
      'Not active yet. Enable the character\'s autonomous activity first.';

  @override
  String get phoneAmbientLoadFailed =>
      'Unable to read or save right now. Please retry.';

  @override
  String get chatCancelSend => 'Cancel sending';

  @override
  String get chatQueueExpired => 'Waited too long. Not sent.';

  @override
  String get chatSendCancelled => 'Sending cancelled';

  @override
  String get chatReplyDelayed =>
      'Still waiting for a reply. You can keep chatting.';

  @override
  String get chatJobLabel => 'Background task';

  @override
  String get chatJobQueued => 'Accepted';

  @override
  String get chatJobRunning => 'In progress';

  @override
  String get chatJobWaiting => 'Waiting for your confirmation';

  @override
  String get chatJobDone => 'Completed';

  @override
  String get chatJobFailed => 'Task failed';

  @override
  String get chatJobCancelled => 'Cancelled';

  @override
  String get chatJobUnknown => 'Progress unavailable';

  @override
  String get chatJobRefresh => 'Check progress';

  @override
  String get chatCheckReply => 'Check for a reply';

  @override
  String get chatDeliveryActions => 'View options';

  @override
  String get chatOutboxSkipped => 'Kept for checking · later messages may send';

  @override
  String get chatOutboxSkip => 'Keep this and continue';

  @override
  String get chatOutboxLocalOnly =>
      'This only changes messages saved on this phone. It does not cancel a request on the server. A reply may still arrive later. Continue?';

  @override
  String get chatAuthRequired =>
      'Update your access token in settings, then retry.';

  @override
  String get chatPermissionRequired =>
      'This token cannot send messages. Check its permissions before retrying.';

  @override
  String get chatAttachmentTooLarge =>
      'This attachment is too large. Remove this pending item and send a smaller file.';

  @override
  String get chatPayloadNeedsChange =>
      'This message needs changing. Remove this pending item and edit it before sending again.';

  @override
  String get chatConnectionDetails => 'Connection and pending messages';

  @override
  String get chatConnectionUnstable => 'Connection needs checking';

  @override
  String get chatRequestEvidenceUnavailable =>
      'Pending messages are saved on this phone. This server cannot confirm whether a pending request is still running. Checking reads replies without sending again.';

  @override
  String chatRealtimeDetails(String state) {
    return 'Foreground reception: $state';
  }

  @override
  String chatPendingCount(int count) {
    return 'Pending messages · $count';
  }

  @override
  String get chatQueuePaused =>
      'Some messages need attention. You can keep chatting.';

  @override
  String get chatCopyDeliveryDetails => 'Copy delivery details';

  @override
  String get fcmCompatibilityTitle => 'Compatibility reception';

  @override
  String get fcmCompatibilityDescription =>
      'Keeps a persistent notification while receiving messages.';

  @override
  String get fcmTitle => 'System push (requires service setup)';

  @override
  String get fcmUnconfigured =>
      'System alerts are unavailable in this build. You can turn on compatibility reception below.';

  @override
  String get fcmUnavailable =>
      'Google Play services is unavailable. You can turn on compatibility reception below.';

  @override
  String get fcmPermissionRequired =>
      'Allow notifications in your phone settings to receive alerts.';

  @override
  String get fcmRegistered =>
      'Ready to receive message alerts in the background.';

  @override
  String get fcmOff => 'Turn on to get alerts without keeping the app running.';

  @override
  String get fcmWaiting => 'System alerts haven’t connected yet.';

  @override
  String fcmLastDelay(int seconds) {
    return 'Last alert arrived in about $seconds seconds.';
  }

  @override
  String get ambientLightTitle => 'Light around my phone';

  @override
  String get ambientLightDescription =>
      'Share how bright it is while the app is open.';

  @override
  String get ambientMotionTitle => 'How my phone is resting';

  @override
  String get ambientMotionDescription =>
      'Share whether the phone faces up, faces down, or stands upright.';

  @override
  String get ambientUsageTitle => 'Recent screen activity';

  @override
  String get ambientUsageDescription =>
      'Share screen time and supported games or media totals from the last hour.';

  @override
  String get ambientUnsupported => 'Unavailable on this phone.';

  @override
  String get ambientOpenUsageAccess => 'Allow usage access in system settings';

  @override
  String get ambientSettingFailed => 'This setting could not be updated.';

  @override
  String get settingsDeviceSensingTitle => 'Device sensing and permissions';

  @override
  String get settingsDeviceSensingSubtitle =>
      'Review sensing, permissions, and background delivery.';

  @override
  String get ambientLocalPermissionHint =>
      'These controls manage phone consent and sharing. Server settings decide what is accepted. Enabling does not confirm a successful upload.';

  @override
  String get ambientReadFailed =>
      'Could not read sensing settings. Please retry.';

  @override
  String get ambientPlatformUnavailable =>
      'These sensing settings are unavailable on this device.';

  @override
  String get ambientStateUnknown => 'Status is currently unavailable.';

  @override
  String get ambientBatteryTitle => 'Phone battery';

  @override
  String ambientBatteryReading(int percent) {
    return 'Battery at $percent%. No additional permission needed.';
  }

  @override
  String get ambientUsagePermissionMissing =>
      'Usage access has not been granted. Allow it in system settings.';

  @override
  String get artifactUnsupported =>
      'This file type cannot be saved on this device';

  @override
  String get artifactDownloadOriginal => 'Download original';

  @override
  String get artifactSaveUnavailable =>
      'File saving is unavailable on this platform';

  @override
  String get artifactSaved => 'Saved';

  @override
  String get artifactSaveCancelled =>
      'Not saved (cancelled or denied by system)';

  @override
  String get artifactImageRetry => 'Load image / retry';

  @override
  String get screenObservationTitle => 'Allow character-requested screenshots';

  @override
  String get screenObservationHint =>
      'When this phone is active and unlocked, allow a requested screenshot to be sent to your configured vision service for a privacy-filtered summary. Requires the backend screen observation switch. Separate from screen text sharing.';

  @override
  String get screenObservationRequirements =>
      'Requires Android 11 or later and Accessibility permission. Locked screens are never captured.';

  @override
  String get screenObservationFailed =>
      'Could not read or save screenshot permission. Reopen this page to retry.';

  @override
  String get settingsShowChatTimeTitle => 'Show chat timestamps';

  @override
  String get settingsShowChatTimeSubtitle =>
      'Show timestamps for character and your messages';

  @override
  String get settingsSystemModule => 'System';

  @override
  String get settingsDreamMemory => 'Memory access';

  @override
  String get settingsDreamCardOnly => 'Character card only';

  @override
  String get settingsDreamRelationship => 'Relationship summary';

  @override
  String get settingsDreamSnapshot => 'Full snapshot';

  @override
  String get settingsDreamBoundary => 'Perception boundary';

  @override
  String get settingsDreamVague => 'Vague';

  @override
  String get settingsDreamBody => 'Body perceptible';

  @override
  String get settingsDreamNumbers => 'Numbers visible';

  @override
  String get settingsDreamThreshold => 'Threshold break';

  @override
  String get settingsDreamLucidity => 'Lucidity';

  @override
  String get settingsDreamLucid => 'Shared lucid';

  @override
  String get settingsDreamNonLucid => 'Non-lucid';

  @override
  String get settingsDreamModule => 'Dream';

  @override
  String get settingsPermissionsTitle => 'Permissions & features';

  @override
  String get settingsSetupComplete => 'Configured';

  @override
  String get settingsSetupHelp =>
      'This app is a frontend. Deploy the backend on your own computer or server, initialize authentication, then obtain a mobile access token and enter your server address and user ID.';

  @override
  String get settingsDreamBackgroundTitle => 'Dream background';

  @override
  String get settingsDreamNextEntry =>
      'Applies on next entry; locked during a dream';

  @override
  String get settingsDreamUnavailable =>
      'Dream settings have not loaded. Set up your connection and retry.';

  @override
  String get lifeTitle => 'Life records';

  @override
  String get lifeStaleEditor =>
      'This record changed while you were editing. Copy your changes, close this editor, then reopen the latest record to correct it.';

  @override
  String get lifeForegroundOnly =>
      'The computer only permits foreground sync. Open this page and tap Sync now.';

  @override
  String get lifeSubtitle => 'Diet · Bills · Shopping cart';

  @override
  String get lifeIntro =>
      'Capture a photo for your computer to organize. Browse by date and correct extracted details.';

  @override
  String get lifeDiet => 'Diet';

  @override
  String get lifeBill => 'Bills';

  @override
  String get lifeCart => 'Cart';

  @override
  String get lifeAll => 'All';

  @override
  String get lifeCamera => 'Take photo';

  @override
  String get lifeGallery => 'Choose image';

  @override
  String get lifeSync => 'Sync now';

  @override
  String get lifeQueue => 'Sync and queue';

  @override
  String get lifeSearch => 'Search names, notes and items';

  @override
  String get lifeDateRange => 'Choose date range';

  @override
  String get lifeClearDates => 'All dates';

  @override
  String get lifeEmpty =>
      'No matching records. Take a photo or choose a screenshot to begin.';

  @override
  String get lifeCacheOnly =>
      'Showing local cache. Search online to see records on your computer.';

  @override
  String get lifeServerResults =>
      'Showing computer results alongside pending local changes.';

  @override
  String get lifeCartHelp =>
      'Upload cart screenshots from apps such as Taobao. This does not access accounts or place orders.';

  @override
  String get lifeBackgroundHelp =>
      'Uploads resume when connected. Android schedules background work; battery saving or force stop may delay it. Reopen the app to continue.';

  @override
  String lifePendingCount(int count) {
    return '$count pending';
  }

  @override
  String lifeLastAck(String time) {
    return 'Last successful sync: $time';
  }

  @override
  String get lifeConnected => 'Computer connected';

  @override
  String get lifeWaiting => 'Waiting for computer';

  @override
  String get lifeAuth =>
      'Invalid credential. Update it in settings; your records are retained.';

  @override
  String get lifeForbidden =>
      'Insufficient permission. Check authorization on your computer; records are retained.';

  @override
  String get lifeNotIntegrated =>
      'Life records are not integrated on your computer yet. Images and edits remain queued locally.';

  @override
  String get lifeDisabled =>
      'Life records are disabled on your computer. Local content is retained.';

  @override
  String get lifeSetup =>
      'Configure a trusted backend, user ID and credential in settings first.';

  @override
  String get lifeAccountChanged =>
      'Backend or user changed. Return to the original backend and user before saving.';

  @override
  String get lifeConflict =>
      'The computer record changed. Resolve the version conflict.';

  @override
  String get lifeQueueFull =>
      'Upload queue is full (max 200 pending operations or 100 MiB of pending images; synced images do not count). Open the queue page to sync, clear rejected items or delete pending records.';

  @override
  String get lifeImageTooLarge =>
      'Image exceeds 10 MiB. Crop or compress it and try again.';

  @override
  String get lifeImageFormat => 'Please use a JPEG, PNG or WebP image.';

  @override
  String get lifeAndroidOnly =>
      'Capture, offline storage and sync currently support Android only.';

  @override
  String get lifeRejected =>
      'Sync was rejected or returned invalid data. Content is retained; check and retry.';

  @override
  String get lifeRateLimited =>
      'The computer is rate limiting requests. Retrying later.';

  @override
  String get lifeStorageError =>
      'Could not read or save. Check available storage and retry.';

  @override
  String get lifeOffline =>
      'Cannot reach the computer. Saved content will retry when connected.';

  @override
  String get lifeCaptureFailed =>
      'Could not obtain the image. Check camera or photo permissions and retry.';

  @override
  String get lifeUntitled => 'Untitled record';

  @override
  String get lifeQueued => 'Saved locally · Pending sync';

  @override
  String get lifeDeleting => 'Deletion pending sync';

  @override
  String get lifeRecognized => 'Extracted · Review details';

  @override
  String get lifeRecognitionFailed => 'Computer recognition failed';

  @override
  String get lifeRecognizing => 'Uploaded · Awaiting recognition';

  @override
  String get lifeEdit => 'View / correct';

  @override
  String get lifeAdd => 'Add life record';

  @override
  String get lifeDelete => 'Delete';

  @override
  String get lifeDeleteHelp =>
      'Delete this record? Unsent records are removed locally. Uploaded records are queued for deletion on the computer.';

  @override
  String get lifeAcceptServer => 'Use computer version';

  @override
  String get lifeConflictHelp =>
      'Discard pending local changes for this record and use the computer version. Copy any details you want to keep before continuing, then edit again.';

  @override
  String get lifeConfirm => 'Confirm';

  @override
  String get lifeCancel => 'Cancel';

  @override
  String get lifeClose => 'Close';

  @override
  String get lifeMore => 'Load more';

  @override
  String get lifeConsent =>
      'Saving authorizes uploading this image and record to the computer below for extraction, storage and queries by authorized characters. Offline content is saved locally first.';

  @override
  String get lifeCategory => 'Category';

  @override
  String get lifeDate => 'Record date';

  @override
  String get lifeRecordTitle => 'Title';

  @override
  String get lifeNote => 'Notes';

  @override
  String get lifeItems => 'Items';

  @override
  String get lifeItemName => 'Name';

  @override
  String get lifeQuantity => 'Quantity';

  @override
  String get lifeUnit => 'Unit';

  @override
  String get lifeAmount => 'Amount';

  @override
  String get lifeCurrency => 'Currency';

  @override
  String get lifeRequired => 'Enter a name';

  @override
  String get lifeCurrencyRequired =>
      'Amounts require a three-letter currency code';

  @override
  String get lifeNumberInvalid =>
      'Enter a valid number; quantity must be positive';

  @override
  String get lifeRemoveItem => 'Remove item';

  @override
  String get lifeAddItem => 'Add item';

  @override
  String get lifeSaving => 'Saving…';

  @override
  String get lifeSave => 'Save';

  @override
  String get appTitle => 'Companion';

  @override
  String get appErrorTitle => 'Something went wrong';

  @override
  String get backHome => 'Back to home';

  @override
  String get retry => 'Retry';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsGeneralSection => 'General';

  @override
  String get settingsLanguageTitle => 'Language';

  @override
  String get settingsLanguageSubtitle =>
      'Changes apply immediately and are saved on this device';

  @override
  String get languageSystem => 'System default';

  @override
  String get languageSimplifiedChinese => '简体中文';

  @override
  String get languageEnglish => 'English';

  @override
  String get settingsConnectionAccountSection => 'Connection & account';

  @override
  String get settingsAccessTokenTitle => 'Access token';

  @override
  String get settingsAccessTokenConfigured =>
      'Configured · Stored in Android private storage';

  @override
  String get settingsAccessTokenMissing =>
      'Not configured · Required before connecting';

  @override
  String get settingsReplaceAction => 'Replace';

  @override
  String get settingsSetAction => 'Set';

  @override
  String get drawerClientSubtitle => 'Mobile thin client · Local display';

  @override
  String get drawerPagesSection => 'Pages';

  @override
  String get drawerChatTitle => 'Chat';

  @override
  String get drawerChatSubtitle => 'Main conversation';

  @override
  String get drawerDreamTitle => 'Dream';

  @override
  String get drawerDreamSubtitle => 'A separate Dream conversation';

  @override
  String get drawerProfileTitle => 'Profile';

  @override
  String get drawerProfileSubtitle => 'Local name and avatar';

  @override
  String drawerDiaryTitle(String name) {
    return '$name\'s diary';
  }

  @override
  String get drawerDiarySubtitle => 'What he writes for himself';

  @override
  String get drawerActivityTitle => 'Activities';

  @override
  String get drawerActivitySubtitle => 'Reading / Gomoku / Chess / Dream setup';

  @override
  String get drawerGroupTitle => 'Group chat';

  @override
  String get drawerGroupSubtitle => 'Chat with multiple characters';

  @override
  String get drawerGrowthSection => 'Growth';

  @override
  String get drawerGardenTitle => 'State garden';

  @override
  String get drawerGardenSubtitle => 'His state of mind today';

  @override
  String get drawerSettingsTitle => 'Settings';

  @override
  String get drawerSettingsSubtitle =>
      'Connection, notifications, appearance and chat';

  @override
  String drawerVersionLabel(String version) {
    return 'Version $version';
  }

  @override
  String get drawerCurrent => 'Current';

  @override
  String get presenceOnline => 'Present';

  @override
  String get presenceMobileOnline => 'Mobile online';

  @override
  String get presenceReady => 'Ready';

  @override
  String get presenceChatting => 'Chatting';

  @override
  String get presenceNow => 'Now';

  @override
  String get backTooltip => 'Back';

  @override
  String get chatLoadingOlder => 'Loading earlier conversations…';

  @override
  String chatHiddenOlder(int count) {
    return '$count earlier messages collapsed · Swipe up to expand';
  }

  @override
  String get chatLoadingHistory => 'Loading chat history from the backend';

  @override
  String get chatEmptyHistory => 'Backend connected · No chat history yet';

  @override
  String chatHistoryError(String error) {
    return 'Could not load history · $error';
  }

  @override
  String get chatWaitingReply => 'Sent to backend · Waiting for his reply';

  @override
  String chatBackendError(String error) {
    return 'Backend connection error · $error';
  }

  @override
  String chatBackendStatus(String emotion) {
    return 'Backend connected · $emotion';
  }

  @override
  String chatMobileReceived(int count) {
    return 'Received $count proactive messages';
  }

  @override
  String get chatTyping => 'Typing';

  @override
  String get chatRoleHim => 'Him';

  @override
  String get chatRoleYou => 'Me';

  @override
  String get chatFlowEmptyHint =>
      'No messages yet. Type below to start the conversation.';

  @override
  String get chatQuoteReplyAction => 'Quote reply';

  @override
  String get reasoningFoldTitle => 'Reasoning';

  @override
  String get chatTodayDivider => 'Today';

  @override
  String get chatYesterdayDivider => 'Yesterday';

  @override
  String chatReplyTo(Object name) {
    return 'Reply to $name';
  }

  @override
  String get chatRetry => 'Retry';

  @override
  String get chatConfirming => 'Confirming...';

  @override
  String get chatOutboxQueued => 'Queued on this device';

  @override
  String get chatOutboxSending => 'Sending…';

  @override
  String get chatOutboxUnknown => 'Delivery unknown';

  @override
  String get chatOutboxBlocked => 'Delivery blocked';

  @override
  String get chatOutboxCheck => 'Check delivery';

  @override
  String get chatHideLocal => 'Remove from this device';

  @override
  String get chatHideLocalHint =>
      'Hide this message on this device? The server record will remain.';

  @override
  String get chatUnanswered => 'No reply yet';

  @override
  String get chatOutboxRemove => 'Remove from queue';

  @override
  String get chatOutboxRemoveDetail =>
      'This removes the local item and lets later messages proceed. A message the server already received may still appear in history.';

  @override
  String get chatOutboxStorageError =>
      'Could not update the local delivery queue. Check local storage and refresh.';

  @override
  String get chatOutboxCorrupt =>
      'Some local delivery records could not be read.';

  @override
  String get chatSendFailed => 'Send failed';

  @override
  String get chatSendFailedRetry => 'Send failed. Tap to resend';

  @override
  String chatUnreadCount(Object count) {
    return '$count unread';
  }

  @override
  String get chatVoiceHint => 'Hold to talk, release to fill';

  @override
  String get chatVoiceCancelled => 'Cancelled';

  @override
  String get voiceRecordingActive => 'Recording is already in progress';

  @override
  String get voicePermissionDenied => 'Microphone permission is not enabled';

  @override
  String get voiceStartFailed => 'Could not start recording';

  @override
  String get voiceNotActive => 'No recording is currently active';

  @override
  String get voiceRecordingFailed => 'Recording failed';

  @override
  String get voiceCredentialRequired =>
      'An access credential is required for transcription';

  @override
  String get voiceTranscriptionFailed => 'Transcription failed';

  @override
  String get voiceSessionChanged =>
      'This conversation has changed. Please record again.';

  @override
  String get drawerTooltip => 'Drawer';

  @override
  String get preferencesTooltip => 'Preferences';

  @override
  String get switchToLightTooltip => 'Switch to light mode';

  @override
  String get switchToDarkTooltip => 'Switch to dark mode';

  @override
  String get copyAction => 'Copy';

  @override
  String get selectAllAction => 'Select all';

  @override
  String get replyAction => 'Reply';

  @override
  String get cancelReplyTooltip => 'Cancel reply';

  @override
  String get imageAttachment => 'Image attachment';

  @override
  String get imageUnavailable => 'Image unavailable';

  @override
  String get stickerLoadFailed => 'Sticker failed to load';

  @override
  String get fileAttachment => 'File attachment';

  @override
  String get composerPlaceholder => 'Say something to him…';

  @override
  String composerPlaceholderNamed(String name) {
    return 'Say something to $name…';
  }

  @override
  String get attachmentTooltip => 'Attachments';

  @override
  String get releaseToSendTooltip => 'Release to send';

  @override
  String get holdToTalkTooltip => 'Hold to talk';

  @override
  String get waitAction => 'Wait';

  @override
  String get sendAction => 'Send';

  @override
  String characterCount(int count) {
    return '$count characters';
  }

  @override
  String get settingsBackendNodeTitle => 'Backend node & user ID';

  @override
  String settingsBackendNodeSubtitle(String baseUrl, String userId) {
    return '$baseUrl · User $userId';
  }

  @override
  String get settingsEditBackendTooltip => 'Edit backend address';

  @override
  String get settingsRelayTitle => 'ntfy push relay';

  @override
  String get settingsRelaySubtitle => 'Set up background push delivery';

  @override
  String get settingsEditRelayTooltip => 'Edit relay address';

  @override
  String get settingsNotificationsSection => 'Notifications & proactivity';

  @override
  String get settingsBackgroundNotificationsTitle => 'Compatibility reception';

  @override
  String get settingsBackgroundNotificationsSubtitle =>
      'Uses a persistent notification for background reception';

  @override
  String get settingsAppearanceSection => 'Appearance & display';

  @override
  String get settingsProfileTitle => 'Character profile';

  @override
  String get settingsProfileSubtitle =>
      'Local name and avatar · Full details on the profile page';

  @override
  String get settingsOpenProfileTooltip => 'Open character profile';

  @override
  String get settingsEditProfileNameTooltip => 'Edit local display name';

  @override
  String get settingsImportAvatarTooltip => 'Import and crop avatar';

  @override
  String get settingsResetAvatarTooltip => 'Restore default avatar';

  @override
  String get settingsThemeTitle => 'Appearance theme';

  @override
  String settingsThemeBuiltInSubtitle(int count) {
    return 'Paper · Night · $count color presets';
  }

  @override
  String settingsThemePresetSubtitle(String name, int count) {
    return 'Current: $name · $count presets total';
  }

  @override
  String get themePaper => 'Paper';

  @override
  String get themeNight => 'Night';

  @override
  String settingsColorPresets(int count) {
    return 'Color presets ($count)';
  }

  @override
  String get settingsInfoStripTitle => 'Conversation info bar';

  @override
  String get settingsInfoStripSubtitle =>
      'Controls the dark green status area on the home screen';

  @override
  String get settingsFontSizeTitle => 'Text size';

  @override
  String settingsFontSizeSubtitle(int size) {
    return '${size}px · Affects bubbles and body text';
  }

  @override
  String get settingsShowAvatarTitle => 'Show my avatar';

  @override
  String get settingsShowAvatarSubtitle =>
      'Display a small avatar beside my chat bubbles';

  @override
  String get settingsProactiveRateTitle => 'Proactive message frequency';

  @override
  String get settingsProactiveRateSubtitle =>
      'Controls the approximate density of proactive reminders';

  @override
  String get rateLow => 'Low';

  @override
  String get rateMedium => 'Medium';

  @override
  String get rateHigh => 'High';

  @override
  String get settingsNightSilentTitle => 'Quiet hours at night';

  @override
  String get settingsNightSilentSubtitle =>
      'He will not proactively contact you from 23:30 to 06:30';

  @override
  String get settingsChatContentSection => 'Conversation content';

  @override
  String get settingsChatLorebookTitle => 'Chat lorebook';

  @override
  String get settingsChatLorebookSubtitle =>
      'Current Reality selections · Select and enable/disable only; no editor';

  @override
  String get settingsChatJailbreakTitle => 'Chat jailbreak';

  @override
  String get settingsChatJailbreakSubtitle =>
      'Current Reality selections · Select and enable/disable only; no editor';

  @override
  String get settingsDreamLorebookTitle => 'Dream lorebook';

  @override
  String get settingsDreamLorebookSubtitle =>
      'Independent Dream lorebook switch';

  @override
  String get settingsDreamWorldTitle => 'Dream world layer';

  @override
  String get settingsDreamWorldSubtitle =>
      'Used the next time you enter a dream';

  @override
  String get dreamWorldRealityDerived => 'Derived from reality';

  @override
  String get dreamWorldAbo => 'ABO';

  @override
  String get dreamWorldVampire => 'Vampire';

  @override
  String get dreamWorldCat => 'Cat';

  @override
  String get dreamWorldFlowerBud => 'Flower bud';

  @override
  String get customOption => 'Custom';

  @override
  String get settingsDreamJailbreakTitle => 'Dream jailbreak';

  @override
  String get settingsDreamJailbreakSubtitle => 'Independent Dream D0 preset';

  @override
  String get defaultOption => 'Default';

  @override
  String settingsBackendSaveError(String error) {
    return 'Could not load/save backend settings: $error';
  }

  @override
  String get settingsDiagnosticsSection => 'Diagnostics';

  @override
  String get settingsCapabilitiesTitle => 'Capability check';

  @override
  String get settingsCapabilitiesSubtitle =>
      'Permissions, backend, relay and sync status';

  @override
  String get openAction => 'Open';

  @override
  String get settingsThinClientNotice =>
      'The mobile client handles chat, notifications, overlays and local display; personality, memory and scheduling remain on the backend.';

  @override
  String get localDeviceLabel => 'Local';

  @override
  String get refreshAction => 'Refresh';

  @override
  String get loadingAction => 'Loading…';

  @override
  String get profileTitle => 'Character profile';

  @override
  String profileEyebrow(String name) {
    return '$name · Local display';
  }

  @override
  String get profileAvatarConfigured => 'Local avatar configured';

  @override
  String get profileAvatarDefault => 'Using the default letter avatar';

  @override
  String get profileNameAction => 'Display name';

  @override
  String get profileAvatarAction => 'Avatar';

  @override
  String get profileDefaultAction => 'Default';

  @override
  String get profileNowSection => 'Right now';

  @override
  String get profileNoActivity => 'Nothing in particular right now';

  @override
  String get profileStatusUpdating => 'Refreshing status…';

  @override
  String profileStatusLastUpdated(String time) {
    return 'Last successful update: $time';
  }

  @override
  String profileStatusLoadError(String error) {
    return 'Could not refresh status; showing the last successful values: $error';
  }

  @override
  String profileMoodStatus(String label, int percent) {
    return 'Mood: $label ($percent%)';
  }

  @override
  String get profileLocalNameTitle => 'Local display name';

  @override
  String get profileDefaultCharacterName => 'Default character name';

  @override
  String get profileLocalNameBody =>
      'Only affects display on this phone: top bar, drawer, preferences and HIM chat bubbles. It is not written to the backend or the core personality configuration.';

  @override
  String get profileAvatarScopeTitle => 'Avatar scope';

  @override
  String get profileDefaultAvatar => 'Default avatar';

  @override
  String get profileAvatarScopeBody =>
      'The avatar is stored in the app\'s private directory and used only as a local mobile avatar. It is not uploaded to the backend or synced to other clients.';

  @override
  String get profileRealityCardTitle => 'Reality character card';

  @override
  String get profileRealityCardBody =>
      'This device\'s session character is isolated by backend node and owner. Switching only affects this phone; it does not change other devices or the admin active character. Chat, uploads, history and media use a server-issued frozen session.';

  @override
  String get sessionOwnerUnavailable =>
      'Ask the admin to set the server owner.';

  @override
  String get sessionScopeUnsupported =>
      'This backend does not support a frozen session character, so this phone cannot send as the locally selected role.';

  @override
  String get sessionCharacterUnavailable =>
      'The selected character is currently unavailable.';

  @override
  String get sessionCharacterRevoked =>
      'Authorization for the selected character has been revoked.';

  @override
  String get sessionExpired =>
      'The frozen session expired. Choose the character again before sending.';

  @override
  String get sessionRequestInFlight =>
      'The same request is still in flight. Wait instead of sending a new turn.';

  @override
  String get sessionRequestUnknown =>
      'The previous request outcome is unknown. Check history before retrying with a new ID.';

  @override
  String get profileCurrentCardLabel => 'This-device session character';

  @override
  String get profileLoadCards => 'Load character cards';

  @override
  String get profileSyncBoundaryTitle => 'Sync boundary';

  @override
  String get profileSyncBoundaryValue => 'Mobile display override';

  @override
  String get profileSyncBoundaryBody =>
      'If local names are synced to the backend later, that should use a separate confirmation action. This profile remains a thin-client setting to avoid changing core configuration by mistake.';

  @override
  String get profileDisplayLocationTitle => 'Display locations';

  @override
  String get profileDisplayLocationValue => 'UI updated';

  @override
  String profileDisplayLocationBody(String name) {
    return 'The top bar, drawer, preferences and $name\'s message avatar all use this local profile. Your own avatar remains separate.';
  }

  @override
  String profileFooterNotice(String name) {
    return 'This page only manages the mobile thin client\'s visual identity. $name\'s core personality, memory and scheduling remain on the backend.';
  }

  @override
  String get activityTitle => 'Activities';

  @override
  String get activityEyebrow => 'Do something together';

  @override
  String get activityReadingTitle => 'Read together';

  @override
  String get activityReadingSubtitle =>
      'Upload a PDF and chat while turning pages';

  @override
  String get activityGomokuTitle => 'Gomoku';

  @override
  String get activityGomokuSubtitle =>
      'Play against the character AI by tapping the board';

  @override
  String get activityChessTitle => 'Chess';

  @override
  String get activityChessSubtitle => 'Play against the character AI';

  @override
  String get activityDreamBuildTitle => 'Dream setup';

  @override
  String get activityDreamBuildSubtitle =>
      'Talk about tonight\'s dream before you leave';

  @override
  String get activityChatPrompt => 'Say something about how it\'s going';

  @override
  String get saySomethingHint => 'Say something…';

  @override
  String sendFailedMessage(String error) {
    return '(Send failed: $error)';
  }

  @override
  String get endAction => 'End';

  @override
  String get dreamBuildIntro =>
      'Dream setup has not started yet. Once started, you can talk about what you want to dream tonight. The conversation becomes a seed when you finish.';

  @override
  String get dreamBuildStart => 'Start setup';

  @override
  String get dreamBuildChatTitle => 'Setup chat';

  @override
  String get openChatAction => 'Open chat';

  @override
  String get diaryAllFilter => 'All';

  @override
  String get diaryTitle => 'Diary';

  @override
  String diaryEyebrow(String name) {
    return '$name · Private writing';
  }

  @override
  String get syncingStatus => 'Syncing';

  @override
  String get syncedStatus => 'Synced';

  @override
  String get diarySearchHint => 'Search · Keyword / date / mood';

  @override
  String get retryAction => 'Retry';

  @override
  String get diaryLoadingList => 'Loading diary entries from the backend…';

  @override
  String get diaryEmpty => 'He has not started writing a diary yet.';

  @override
  String get diaryNoResults => 'No matching diary entries.';

  @override
  String diaryRecentRefreshError(String error) {
    return 'Most recent refresh failed: $error';
  }

  @override
  String get diaryOpenToLoad => 'Open an entry to load its content.';

  @override
  String get diaryTapToLoad => 'Tap to load content';

  @override
  String get loadingStatus => 'Loading…';

  @override
  String get noData => 'No data';

  @override
  String loadFailedMessage(String error) {
    return 'Load failed: $error';
  }

  @override
  String get gardenTitle => 'Companion garden';

  @override
  String gardenEyebrow(String name) {
    return '$name · State garden';
  }

  @override
  String get gardenShortTitle => 'Garden';

  @override
  String get gardenLoadingDescription =>
      'Loading garden state from the backend.';

  @override
  String get gardenErrorDescription =>
      'Garden sync failed. You can refresh again later.';

  @override
  String get gardenLoadedDescription =>
      'Garden state loaded. It keeps growing while you are away.';

  @override
  String get gardenNotLoadedDescription =>
      'No garden state has been loaded yet.';

  @override
  String get gardenDominantMood => 'Right now · Dominant mood';

  @override
  String get waitingStatus => 'Waiting';

  @override
  String get gardenWaitingData => 'Waiting for garden data';

  @override
  String get gardenSyncing => 'Syncing garden';

  @override
  String get syncFailedStatus => 'Sync failed';

  @override
  String get gardenAutoRefresh => 'Backend · Refreshes every 30 seconds';

  @override
  String get notSyncedStatus => 'Not synced';

  @override
  String get gardenRefreshTooltip => 'Refresh garden';

  @override
  String get gardenSyncingMessage => 'Syncing garden…';

  @override
  String get gardenEmpty => 'No garden data';

  @override
  String get gardenWaitingSlot =>
      'Waiting for the backend to return a garden slot.';

  @override
  String gardenStageSummary(
    String mood,
    int percent,
    String harvest,
    String vase,
  ) {
    return '$mood is closest to the next stage · $percent% · Harvest $harvest · Vase $vase';
  }

  @override
  String dreamHeaderTitle(String name) {
    return 'Dream · $name';
  }

  @override
  String get dreamInProgress => 'In progress';

  @override
  String get dreamBook => 'Dream book';

  @override
  String get dreamBookEmpty => 'No dreams yet';

  @override
  String get dreamBookFailed => 'Could not open this page';

  @override
  String get dreamBookPartial => 'Only part of this dream is available.';

  @override
  String get dreamBookMore => 'Earlier dreams';

  @override
  String get dreamClosing => 'Finishing this dream before the next one.';

  @override
  String get dreamNotSaved => 'The dream ended but could not be archived.';

  @override
  String get dreamNetworkRetry => 'Could not connect. Try again.';

  @override
  String get dreamReturn => 'Back';

  @override
  String get dreamStory => 'A dream';

  @override
  String get dreamFreeEntry => 'Free dream';

  @override
  String get dreamBookMe => 'Me';

  @override
  String get dreamBookOther => 'Dreamer';

  @override
  String get dreamLastPage => 'This dream has ended';

  @override
  String get dreamReady => 'DREAM · READY';

  @override
  String get dreamWakeAction => 'Wake up';

  @override
  String dreamConnectionError(String error) {
    return 'Dream connection error · $error';
  }

  @override
  String get dreamResponding => 'The dream is responding';

  @override
  String get dreamStability => 'Stability';

  @override
  String get dreamDepth => 'Depth';

  @override
  String get dreamFindingEntrance => 'Finding the dream entrance';

  @override
  String get dreamEntranceOpen => 'The dream entrance is open';

  @override
  String get dreamEntranceDescription =>
      'Inside, the conversation pauses somewhere lighter and slower. This message flow is separate from the main chat.';

  @override
  String dreamValidCount(int count) {
    return '$count valid dreams so far';
  }

  @override
  String get dreamEntering => 'Falling in…';

  @override
  String get dreamEnterAction => 'Enter dream';

  @override
  String get dreamComposerHint => 'Write something here…';

  @override
  String get dreamWaitingBehindDoor => 'The dream is waiting behind the door';

  @override
  String get cancelAction => 'Cancel';

  @override
  String get deleteAction => 'Delete';

  @override
  String get saveAction => 'Save';

  @override
  String get savingAction => 'Saving…';

  @override
  String get closeAction => 'Close';

  @override
  String get startGameAction => 'Start game';

  @override
  String groupDeleteTitle(String title) {
    return 'Delete “$title”?';
  }

  @override
  String get groupDeleteWarning =>
      'The chat history will also be deleted and cannot be recovered.';

  @override
  String get groupTitle => 'Group chat';

  @override
  String get groupEyebrow => 'Chat with multiple characters';

  @override
  String get groupCreateAction => 'New group';

  @override
  String get groupEmpty => 'No group chats yet';

  @override
  String groupRosterDeleteHint(String members) {
    return '$members · Hold to delete';
  }

  @override
  String get groupSelectAtLeastOne => 'Select at least one character';

  @override
  String groupSelectedCount(int count) {
    return 'Select members ($count selected)';
  }

  @override
  String get groupNoCharacters => 'No characters available';

  @override
  String groupMinResponders(int count) {
    return 'N minimum responders: $count';
  }

  @override
  String groupMaxResponders(int count) {
    return 'M maximum responders: $count';
  }

  @override
  String get groupCreating => 'Creating…';

  @override
  String get groupConfirmCreate => 'Create group';

  @override
  String get groupSendToStart => 'Send a message to start the group chat';

  @override
  String get groupMembersResponding => 'Members are responding…';

  @override
  String get groupSendHint => 'Send a message…';

  @override
  String get groupKeepAtLeastOne => 'Keep at least one member';

  @override
  String get groupSettingsTitle => 'Group settings';

  @override
  String groupManagingCount(int count) {
    return 'Manage members ($count selected)';
  }

  @override
  String get groupDreamEnterAction => 'Dream';

  @override
  String get groupDreamTitle => 'Group Dream';

  @override
  String get groupDreamEntering => 'Falling asleep…';

  @override
  String get groupDreamEnterFailed =>
      'The backend did not allow entering the dream';

  @override
  String get groupDreamSendToStart => 'Send a message to start the group dream';

  @override
  String get groupDreamMembersResponding => 'The others are responding…';

  @override
  String get groupDreamSendHint => 'Say something in the dream…';

  @override
  String get groupDreamExitAction => 'Wake up';

  @override
  String get groupDreamExitConfirmTitle => 'Wake up now?';

  @override
  String get groupDreamExitConfirmBody =>
      'This ends the group dream immediately and it can\'t be resumed.';

  @override
  String get groupDreamBlockedHint =>
      'Group dream in progress — reality chat is locked';

  @override
  String readingDeleteTitle(String title) {
    return 'Delete “$title”?';
  }

  @override
  String get irreversibleWarning => 'This action cannot be undone.';

  @override
  String get readingInProgress => 'Reading';

  @override
  String get readingTogetherTitle => 'Read together';

  @override
  String get readingChatTitle => 'Reading chat';

  @override
  String get readingLibrary => 'Library';

  @override
  String get readingAdding => 'Adding…';

  @override
  String get readingAddPdf => 'Add PDF';

  @override
  String get readingEmptyLibrary => 'The library is empty. Add a PDF to begin.';

  @override
  String readingBookPages(String pages) {
    return '$pages pages · Hold to delete';
  }

  @override
  String readingPageStatus(String current, String total) {
    return 'Page $current of $total';
  }

  @override
  String get readingLoadingPage => 'Loading page content…';

  @override
  String get readingPreviousPage => '← Previous';

  @override
  String get readingNextPage => 'Next →';

  @override
  String get chessTitle => 'Chess';

  @override
  String get chessIntro =>
      'Play a game of chess with him. You play White and move first: tap a piece, then its destination.';

  @override
  String chessGameOver(String result) {
    return 'Game over: $result';
  }

  @override
  String chessTurn(String side) {
    return 'Turn: $side';
  }

  @override
  String get whiteSide => 'White';

  @override
  String get blackSide => 'Black';

  @override
  String get gameChatTitle => 'Game chat';

  @override
  String get gomokuTitle => 'Gomoku';

  @override
  String get gomokuIntro =>
      'Play a game of Gomoku with him. You move first by tapping the board.';

  @override
  String get drawResult => 'Draw';

  @override
  String gomokuWinner(String stone) {
    return '$stone wins';
  }

  @override
  String gomokuTurn(String stone) {
    return 'Turn: $stone';
  }

  @override
  String get blackStone => 'Black';

  @override
  String get whiteStone => 'White';

  @override
  String get boardLoading => 'Loading board…';

  @override
  String get themePresetsTitle => 'Color presets';

  @override
  String get themePresetsDescription =>
      'Choose day and night palettes. Import or export them as JSON.';

  @override
  String get newAction => 'New';

  @override
  String get themeNoCustomPresets => 'No custom presets yet';

  @override
  String get themeBundledReadOnly => 'Built into mods/ · Read-only';

  @override
  String themeLocalPreset(String base) {
    return '$base base · Local preset';
  }

  @override
  String get themeCopyEdit => 'Copy and edit';

  @override
  String get editAction => 'Edit';

  @override
  String get themeResetColors => 'Reset colors';

  @override
  String get themeExportMod => 'Export mod';

  @override
  String get themeDeleteTitle => 'Delete color preset?';

  @override
  String themeDeleteWarning(String name) {
    return '“$name” will be deleted from this device. This cannot be undone.';
  }

  @override
  String get themeExportSuccess => 'Theme JSON exported';

  @override
  String get exportFailed => 'Export failed';

  @override
  String get themeEditTitle => 'Edit color preset';

  @override
  String get themePresetNameLabel => 'Preset name';

  @override
  String get themeComponentColors => 'Component colors';

  @override
  String get themeFreeColor => 'Custom color';

  @override
  String themeHue(int value) {
    return 'Hue $value°';
  }

  @override
  String themeOpacity(int value) {
    return 'Opacity $value%';
  }

  @override
  String get themeApplyRgbTooltip => 'Apply RGB';

  @override
  String get previewLabel => 'Preview';

  @override
  String get themeCharacterPreview => 'Character message and body colors';

  @override
  String get themeUserPreview => 'User message color';

  @override
  String get themeDefaultName => 'My palette';

  @override
  String get themeNewTitle => 'New color preset';

  @override
  String get nameLabel => 'Name';

  @override
  String get themeLightBase => 'Paper base';

  @override
  String get themeDarkBase => 'Night base';

  @override
  String get createAction => 'Create';

  @override
  String get avatarCropTitle => 'Crop avatar';

  @override
  String get chatBackgroundEditorTitle => 'Chat background';

  @override
  String get chatBackgroundCropHelp =>
      'Drag to reposition and pinch or gesture to zoom. The background stays on this device.';

  @override
  String get chatBackgroundBlurLabel => 'Background blur';

  @override
  String get chatBubbleOpacityLabel => 'Chat box opacity';

  @override
  String get settingsChatBackgroundTitle => 'Chat background';

  @override
  String get settingsChatBackgroundSubtitle =>
      'Import, crop, blur, and tune chat box opacity';

  @override
  String get settingsImportChatBackgroundTooltip => 'Import chat background';

  @override
  String get settingsResetChatBackgroundTooltip => 'Reset chat background';

  @override
  String get chatBackgroundSaveFailed => 'Could not save chat background';

  @override
  String get avatarCropHelp =>
      'Drag to reposition and pinch or gesture to zoom. The saved avatar remains local to mobile.';

  @override
  String get resetAction => 'Reset';

  @override
  String get closeTooltip => 'Close';

  @override
  String get themeCustomPaletteTitle => 'Custom palette';

  @override
  String themeEditingRole(String role) {
    return 'Editing: $role';
  }

  @override
  String get themePreviewBody =>
      'These colors apply to chat, drawer and settings components.';

  @override
  String get themeSidebarPreview =>
      'Sidebar background / text and icons / selection';

  @override
  String get themeUserBubblePreview => 'User bubbles update too.';

  @override
  String get noOptions => 'No options available';

  @override
  String get attachmentSheetTitle => 'Attach content';

  @override
  String get attachmentDocument => 'Document';

  @override
  String get attachmentDocumentSubtitle =>
      'PDF, Word, Excel, CSV, PPT, text & code · Up to 5 MB';

  @override
  String get attachmentImage => 'Images';

  @override
  String get attachmentImageSubtitle => 'Multiple selection · Backend vision';

  @override
  String get themeRoleSurface => 'Page background';

  @override
  String get themeRoleSurfaceSoft => 'Input background';

  @override
  String get themeRoleSurfaceDeep => 'Deep background';

  @override
  String get themeRoleSurfaceEdge => 'Borders';

  @override
  String get themeRoleInk1 => 'Primary text';

  @override
  String get themeRoleInk2 => 'Secondary text';

  @override
  String get themeRoleInk3 => 'Muted text';

  @override
  String get themeRoleInk4 => 'Faint lines';

  @override
  String get themeRoleCharacter => 'Character accent/focus';

  @override
  String get themeRoleCharacterDeep => 'Top bar/sidebar';

  @override
  String get themeRoleCharacterSoft => 'Selection/soft background';

  @override
  String get themeRoleCharacterOn => 'Sidebar text';

  @override
  String get themeRoleDanger => 'Danger';

  @override
  String get themeRoleWarn => 'Warning';

  @override
  String get themeRoleOk => 'Success';

  @override
  String get themeRoleSend => 'Send button';

  @override
  String get themeRoleUserBubble => 'User bubble';

  @override
  String get themeRoleUserBubbleText => 'User bubble text';

  @override
  String get themeRoleScrim => 'Scrim';

  @override
  String get backendInvalidAddress => 'Invalid backend address';

  @override
  String get tokenSetTitle => 'Set access token';

  @override
  String get tokenFirstUseHelp =>
      'First-time setup: PresenceKit mobile requires a running backend. Deploy and run the backend on a server or computer, then enter the mobile token issued by that backend here. After saving, set a backend address your phone can reach in Backend node settings.';

  @override
  String get tokenReplaceTitle => 'Set / replace token';

  @override
  String get tokenHelp =>
      'Enter a mobile token issued by the backend (starts with emt_). Legacy admin secrets still work but are not recommended. The token stays in Android private storage and is never bundled with the app.';

  @override
  String get tokenRequiredError => 'Enter an access token';

  @override
  String saveFailedMessage(String error) {
    return 'Save failed: $error';
  }

  @override
  String get deviceAdminRequired =>
      'Enable device administrator permission for Companion lock confirmation first';

  @override
  String get accessibilityAuthorized => 'Companion assistant is authorized';

  @override
  String shoppingAppMissing(String label) {
    return 'Could not find $label. Install it manually or verify the package name.';
  }

  @override
  String orderBubbleShown(String label) {
    return 'Opened the $label cart confirmation overlay';
  }

  @override
  String get overlayPermissionRequired =>
      'Allow display over other apps, then return and try again';

  @override
  String get profileNameHint => 'Leave blank to use the backend character name';

  @override
  String get restoreDefaultAction => 'Restore default';

  @override
  String get avatarSaveFailed => 'Could not save avatar';

  @override
  String get backendNodeTitle => 'Backend node';

  @override
  String get userIdLabel => 'User ID';

  @override
  String get userIdHint =>
      'QQ number or backend uid; letters, numbers, underscores and hyphens only';

  @override
  String get invalidAddressError => 'Enter a valid address';

  @override
  String get userIdInvalidError =>
      'Only letters, numbers, underscores and hyphens are supported';

  @override
  String get saveReconnectAction => 'Save and reconnect';

  @override
  String get relayDialogTitle => 'Push relay (ntfy)';

  @override
  String get relayAddressLabel => 'Relay address';

  @override
  String get relayTopicHint =>
      'Example: mychar-wake-a1b2c3 (treat as a password; use random text)';

  @override
  String get relayTokenLabel => 'Token (optional)';

  @override
  String get relayTokenHint =>
      'Leave blank when the relay has no authentication';

  @override
  String get relayHelp =>
      'Must match relay_base_url, relay_topic and relay_token in the backend config.yaml. An empty topic disables live relay wakeups and falls back to periodic polling.';

  @override
  String get relayTopicInvalidError =>
      'Use lowercase letters, numbers, / _ - only, up to 128 characters';

  @override
  String get untrustedAddressError => 'This address is not trusted';

  @override
  String get dreamLeaveTitle => 'Leaving?';

  @override
  String get dreamStayFallback => 'Stay a little longer.';

  @override
  String get dreamLeaveAction => 'Leave anyway';

  @override
  String get dreamStayAction => 'Stay';

  @override
  String get fileTypeUnsupported =>
      'Choose PDF, DOCX, XLSX, CSV, PPTX, text or code files. Convert legacy Office files first.';

  @override
  String get fileTooLarge => 'The backend file limit is 5 MB';

  @override
  String get fileFailureLabel => 'File';

  @override
  String get imageTypeUnsupported =>
      'The backend currently supports jpg / png / gif / webp / heic / bmp only';

  @override
  String get imageTooLarge => 'The backend image limit is 10 MB per image';

  @override
  String imageCountPreview(int count, String names, String suffix) {
    return '📎 $count images: $names$suffix';
  }

  @override
  String get imageFailureLabel => 'Image';

  @override
  String get meituanName => 'Meituan';

  @override
  String get taobaoName => 'Taobao';

  @override
  String get capabilityTitle => 'Capability check';

  @override
  String get capabilityRefreshTooltip => 'Run checks again';

  @override
  String get capabilityLoading => 'Reading system status…';

  @override
  String get capabilityUnavailable => 'Status is unavailable. Try again later.';

  @override
  String get capabilityNotificationTitle => 'Notification permission';

  @override
  String get capabilityNotificationSubtitle =>
      'System notifications are required for proactive background messages.';

  @override
  String get enabledStatus => 'Enabled';

  @override
  String get disabledStatus => 'Disabled';

  @override
  String get enableAction => 'Enable';

  @override
  String get configureAction => 'Configure';

  @override
  String get authorizeAction => 'Authorize';

  @override
  String get authorizedStatus => 'Exempt';

  @override
  String get capabilityBatteryTitle => 'Battery optimization exemption';

  @override
  String get capabilityBatteryEnabled =>
      'Background operation is allowed. Also check the vendor\'s auto-start and background allowlists.';

  @override
  String get capabilityBatteryDisabled =>
      'Not exempt: background polling may pause while the screen is off or in Doze.';

  @override
  String get capabilityOverlayTitle => 'Overlay permission';

  @override
  String get capabilityOverlaySubtitle =>
      'Allow buttons and alerts over other apps.';

  @override
  String get capabilityAccessibilityTitle => 'Accessibility service';

  @override
  String get capabilityAccessibilitySubtitle =>
      'Reads the current app, window title and visible text summary; screenshots are not uploaded.';

  @override
  String get capabilityActivityRecognitionTitle =>
      'Activity and steps permission';

  @override
  String get capabilityActivityRecognitionEnabled =>
      'Granted: periodic sensor uploads may include today\'s step count. Declining will not auto-prompt again.';

  @override
  String get capabilityActivityRecognitionDisabled =>
      'Not granted: battery can still upload; steps are skipped. Authorize explicitly under Permissions & features — timers never prompt.';

  @override
  String get capabilityScreenContextTitle => 'Share visible screen text';

  @override
  String get capabilityScreenContextEnabled =>
      'Filtered visible text is sent to your server.';

  @override
  String get capabilityScreenContextDisabled =>
      'Only sends filtered visible text to your server if enabled.';

  @override
  String get capabilityDeviceAdminTitle => 'Device administrator lock';

  @override
  String get capabilityDeviceAdminSubtitle =>
      'Required for lockNow; every action still needs UI confirmation.';

  @override
  String get capabilityBackgroundServiceTitle =>
      'Compatibility reception status';

  @override
  String get switchEnabledStatus => 'Switch on';

  @override
  String get capabilityRelayTitle => 'Relay connection';

  @override
  String capabilityPendingDelivery(int count, int limit) {
    return 'Messages awaiting display: $count/$limit';
  }

  @override
  String get capabilityNotificationDeliveryPolicy =>
      'Notify for each new message without a fixed cooldown';

  @override
  String get testingStatus => 'Testing';

  @override
  String get normalStatus => 'Normal';

  @override
  String get capabilityBackendTitle => 'adb reverse / backend';

  @override
  String get detectingStatus => 'Checking';

  @override
  String get connectedStatus => 'Connected';

  @override
  String get detectAction => 'Check';

  @override
  String get notConnectedStatus => 'Disconnected';

  @override
  String get capabilityDetectBackendTooltip => 'Check backend connection';

  @override
  String capabilityBackendLastError(String error) {
    return 'Latest connection error: $error';
  }

  @override
  String get relayConnected => 'Connected';

  @override
  String get relayConnecting => 'Connecting';

  @override
  String get relayStopped => 'Stopped';

  @override
  String get relayError => 'Error';

  @override
  String get relayUnconfigured => 'Not configured';

  @override
  String get syncStatusTitle => 'Sync status';

  @override
  String get readingStatus => 'Reading';

  @override
  String failedStatus(String error) {
    return 'Failed: $error';
  }

  @override
  String get pendingSyncStatus => 'Pending';

  @override
  String get pollingStatus => 'Polling';

  @override
  String get activatedStatus => 'Active';

  @override
  String get pendingActivationStatus => 'Pending activation';

  @override
  String syncChatStatus(String status) {
    return 'Chat history: $status';
  }

  @override
  String syncGardenStatus(String status) {
    return 'Garden state: $status';
  }

  @override
  String syncMobileStatus(String status, String received) {
    return 'Proactive messages: $status$received';
  }

  @override
  String syncReceivedSuffix(int count) {
    return ' · $count received';
  }

  @override
  String syncLatestMessage(String content) {
    return 'Latest: $content';
  }

  @override
  String get readAction => 'Read';

  @override
  String get pushAction => 'Push';

  @override
  String get behaviorOverlayTestMessage =>
      '(Test) I\'ll wait by the edge of your screen for a moment.';

  @override
  String get behaviorLockTestMessage =>
      '(Test) Would you like me to lock the screen? It only happens after confirmation.';

  @override
  String get behaviorTakeoutTestMessage =>
      '(Test) Want me to open the takeout page? No order will be placed automatically.';

  @override
  String get behaviorNotificationTestMessage =>
      '(Test) This is a regular proactive message.';

  @override
  String get notificationLabel => 'Notification';

  @override
  String get overlayLabel => 'Overlay';

  @override
  String get lockConfirmLabel => 'Lock confirmation';

  @override
  String get takeoutConfirmLabel => 'Takeout confirmation';

  @override
  String get normalNotificationLabel => 'Regular notification';

  @override
  String readFailedMessage(String error) {
    return 'Read failed: $error';
  }

  @override
  String get fieldTime => 'Time';

  @override
  String get fieldReason => 'Reason';

  @override
  String get fieldEvent => 'Event';

  @override
  String get fieldApp => 'App';

  @override
  String get fieldNarrative => 'Narrative';

  @override
  String get fieldScreen => 'Screen';

  @override
  String get fieldReply => 'Reply';

  @override
  String get backendDiagnosticsTitle => 'Backend / asset diagnostics';

  @override
  String get backendDiagnosticsEmpty =>
      'Tap Read to fetch the backend node, data path, model, character card, lorebook, jailbreak and Dream configuration.';

  @override
  String get diagnosticBackendNode => 'Backend node';

  @override
  String get diagnosticDataPath => 'Data path';

  @override
  String get diagnosticNoPermission =>
      'No permission (expected with a mobile token)';

  @override
  String get diagnosticMetaMode => 'Meta mode';

  @override
  String get diagnosticModel => 'Model';

  @override
  String get diagnosticShortTermRounds => 'Short-term rounds';

  @override
  String get diagnosticCharacterCard => 'Character card';

  @override
  String get diagnosticLorebook => 'Lorebook';

  @override
  String get diagnosticJailbreak => 'Jailbreak';

  @override
  String diagnosticEntries(int count) {
    return '$count entries';
  }

  @override
  String get diagnosticDream => 'Dream';

  @override
  String get diagnosticDreamLorebook => 'Dream lorebook';

  @override
  String get enabledShortStatus => 'Enabled';

  @override
  String get disabledShortStatus => 'Disabled';

  @override
  String get diagnosticDreamLayer => 'Dream layer';

  @override
  String get diagnosticDreamJailbreak => 'Dream jailbreak';

  @override
  String get diagnosticPhoneControlTool =>
      'Phone control · character authorized';

  @override
  String get diagnosticPhoneControlVision => 'Phone control · vision model';

  @override
  String get capabilityLastPollNone => 'Latest fallback poll: none';

  @override
  String capabilityLastPoll(String time) {
    return 'Latest fallback poll: $time';
  }

  @override
  String get capabilityLastErrorNone => 'Latest error: none';

  @override
  String capabilityLastError(String error) {
    return 'Latest error: $error';
  }

  @override
  String get capabilityNativeRelayRunning => 'Native relay service is running';

  @override
  String get capabilityNativeRelayStopped =>
      'Native relay service is stopped; Flutter checks proactive messages every 5 seconds in foreground';

  @override
  String get noneStatus => 'None';

  @override
  String capabilityOverlayLastError(String base, String time, String error) {
    return '$base\nPermission is granted, but the latest overlay failed$time: $error';
  }

  @override
  String get capabilitySignalNone => 'Latest signal: none';

  @override
  String capabilitySignalTime(String time) {
    return 'Latest signal: $time';
  }

  @override
  String get capabilityHeartbeatNone => 'Latest relay heartbeat: none';

  @override
  String capabilityHeartbeatTime(String time) {
    return 'Latest relay heartbeat: $time';
  }

  @override
  String capabilityRelayLastError(String error) {
    return '\nLatest relay error: $error';
  }

  @override
  String get capabilityRelayConfigWarning =>
      '\nConnected does not mean the backend is configured; ensure backend relay_base_url and relay_topic match exactly.';

  @override
  String get notEnabledStatus => 'Not enabled';

  @override
  String get sandboxSuffix => '  ⚠ Sandbox';

  @override
  String diagnosticReadError(String label, String message) {
    return '$label: read failed — $message';
  }

  @override
  String get checkingStatus => 'Checking';

  @override
  String get notRunStatus => 'Not run';

  @override
  String chatTodayLine(String date, String time) {
    return 'Today · $date · $time';
  }

  @override
  String get moodNeutral => 'Calm';

  @override
  String get moodGentle => 'Gentle';

  @override
  String get moodThinking => 'Thoughtful';

  @override
  String get moodHappy => 'Happy';

  @override
  String get moodSad => 'A little sad';

  @override
  String get moodSurprised => 'A little surprised';

  @override
  String get moodAngry => 'A little upset';

  @override
  String get moodSleepy => 'Sleepy';

  @override
  String get moodYandere => 'Intense';

  @override
  String oemBackgroundGuide(String appName) {
    return 'Vendor background allowlist reference:\nXiaomi: Settings → Apps → Manage apps → $appName → Battery saver/Autostart → No restrictions and enable autostart\nOPPO: Settings → Apps → Autostart/Power usage → $appName → Allow background activity\nvivo: Settings → Battery → Background power usage → $appName → Allow high background power usage\nHuawei: Settings → Apps & services → App launch → $appName → Manage manually and allow background activity';
  }

  @override
  String get settingsChatSection => 'Chat & Stickers';

  @override
  String get settingsStickerTitle => 'Receive stickers';

  @override
  String get settingsStickerSubtitle =>
      'Disable to stop receiving sticker messages';

  @override
  String get vaultTitle => 'Password vault';

  @override
  String get vaultSettingsSubtitle =>
      'Store sign-in credentials and fill them in when asked';

  @override
  String get vaultAdd => 'Add credential';

  @override
  String get vaultEmpty => 'No credentials saved yet';

  @override
  String get vaultRetry => 'Retry';

  @override
  String get vaultPendingTitle => 'Waiting for you';

  @override
  String get vaultPendingHint => 'A sign-in detail needs your input';

  @override
  String get vaultFillAction => 'Fill in';

  @override
  String get vaultReject => 'Decline';

  @override
  String get vaultFieldLabel => 'Name';

  @override
  String get vaultFieldSecret => 'Password / secret';

  @override
  String get vaultFieldKind => 'Type';

  @override
  String get vaultFieldSite => 'Site';

  @override
  String get vaultFieldUrl => 'URL';

  @override
  String get vaultFieldUsername => 'Username';

  @override
  String get vaultFieldNotes => 'Notes';

  @override
  String get vaultFieldEnabled => 'Enabled';

  @override
  String get vaultSave => 'Save';

  @override
  String get vaultSaveAndEnable => 'Save and enable';

  @override
  String get vaultCancel => 'Cancel';

  @override
  String get vaultDelete => 'Delete';

  @override
  String get vaultDeleteConfirmTitle => 'Delete this credential?';

  @override
  String get vaultDeleteConfirmBody => 'This cannot be undone.';

  @override
  String get vaultEdit => 'Edit';

  @override
  String get vaultView => 'View';

  @override
  String get vaultClose => 'Close';

  @override
  String get vaultNewTitle => 'New credential';

  @override
  String get vaultEditTitle => 'Edit credential';

  @override
  String get vaultRequestTitle => 'Sign-in detail requested';

  @override
  String get vaultSecretUnchangedHint =>
      'Leave blank to keep the current secret';

  @override
  String get vaultRequiredHint => 'Name and secret are required';

  @override
  String get vaultKindPassword => 'Password';

  @override
  String get vaultKindApiKey => 'API key';

  @override
  String get vaultKindToken => 'Token';

  @override
  String get vaultKindCookie => 'Cookie';

  @override
  String get vaultKindSshKey => 'SSH key';

  @override
  String get vaultKindOther => 'Other';

  @override
  String get vaultEnabledLabel => 'Enabled';

  @override
  String get vaultDisabledLabel => 'Disabled';

  @override
  String get settingsAutoPlayVoiceTitle => 'Auto-play voice';

  @override
  String get settingsAutoPlayVoiceSubtitle =>
      'Enable when voice is available on the backend';

  @override
  String get chatPullRefresh => 'Pull to refresh latest history';

  @override
  String get chatReleaseRefresh => 'Release to refresh';

  @override
  String get chatRefreshing => 'Refreshing connection…';

  @override
  String get chatRefreshComplete => 'Latest history refreshed';

  @override
  String get chatRefreshUnavailable =>
      'Unable to connect. Check your backend node and access token.';

  @override
  String get imageDecodeFailed => 'Cannot display this image. Try PNG or JPEG.';

  @override
  String get imageCaptionTitle => 'Image caption';

  @override
  String get imageCaptionHint => 'Optional message to send with the images';

  @override
  String get dreamNarrationSize => 'Dream narration size';

  @override
  String get dreamChatSize => 'Dream dialogue size';

  @override
  String get dreamActionSize => 'Dream action size';

  @override
  String get showReasoning => 'Show thoughts';

  @override
  String get expandReasoning => 'Expand thoughts by default';

  @override
  String get reasoningLocal => 'Local display only';

  @override
  String get reasoningOpen => 'Show thoughts';

  @override
  String get reasoningClose => 'Hide thoughts';

  @override
  String get reasoningUnavailable =>
      'Thoughts are not available yet. Try again.';

  @override
  String reasoningHeading(String name) {
    return '$name’s inner thoughts:';
  }

  @override
  String get userDisplayName => 'Your name';

  @override
  String get userSignature => 'Tap to add a signature';

  @override
  String get themeFontSize => 'Interface text size';

  @override
  String get systemFont => 'System font';

  @override
  String get importFont => 'Import font (TTF / OTF / TTC)';

  @override
  String get fontImportFailed =>
      'Import failed. Choose a valid font up to 20 MB; at most 10 fonts can be stored.';

  @override
  String get themeImportJson => 'Import theme JSON';

  @override
  String get themeImportFailed =>
      'Import failed. Choose a complete mobile theme JSON file up to 256 KB.';

  @override
  String get reasoningOpacity => 'Thought background opacity';

  @override
  String get dayAppearanceTheme => 'Day appearance theme';

  @override
  String get nightAppearanceTheme => 'Night appearance theme';

  @override
  String get dreamUi => 'Dream UI';

  @override
  String get dreamNarrationColorLabel => 'Narration color';

  @override
  String get dreamChatColorLabel => 'Chat color';

  @override
  String get dreamActionColorLabel => 'Action color';

  @override
  String get dreamPreviewNarration => 'Moonlight rests by the window.';

  @override
  String get dreamPreviewChat => 'Where shall we go tonight?';

  @override
  String get dreamPreviewAction => 'Gently holds your hand.';

  @override
  String get settingsDayChatBackgroundTitle => 'Day background';

  @override
  String get settingsNightChatBackgroundTitle => 'Night background';

  @override
  String get dreamDescriptionOpacity => 'Description background opacity';

  @override
  String get lifeImportRecognition => 'Import result';

  @override
  String get lifeRecognitionDescription => 'Recognition result';

  @override
  String get lifeRecognitionHelp =>
      'Food and carts use visual descriptions; bills use OCR. Your category, date and manually edited fields take priority. Image descriptions are stored separately; add corrections in your notes.';

  @override
  String get calendarTitle => 'Conversations';

  @override
  String get calendarSubtitle => 'Every day, in color';

  @override
  String get calendarPalette => 'Conversation colors';

  @override
  String get calendarJade => 'Jade';

  @override
  String get calendarBlue => 'Blue';

  @override
  String get calendarRose => 'Rose';

  @override
  String get calendarAmber => 'Amber';

  @override
  String get calendarDay => 'Day';

  @override
  String get calendarWeek => 'Week';

  @override
  String get calendarMonth => 'Month';

  @override
  String get calendarYear => 'Year';

  @override
  String calendarTogether(String name) {
    return 'Every day with $name';
  }

  @override
  String calendarStreak(String name, String days) {
    return 'You\'ve chatted with $name for $days days in a row';
  }

  @override
  String get calendarStreakHelp =>
      'Consecutive chat days through today or yesterday. Incomplete history shows only confirmed days.';

  @override
  String get calendarLess => 'Less';

  @override
  String get calendarMore => 'More';

  @override
  String get calendarUnknown => '— No data';

  @override
  String get calendarPeriodTotals => 'This period';

  @override
  String get calendarPartial =>
      'Some records or usage are missing. Totals include known data only.';

  @override
  String get calendarFuture => 'This day is still ahead';

  @override
  String get calendarComplete => 'Complete daily records';

  @override
  String get calendarRounds => 'Chat rounds';

  @override
  String get calendarTokens => 'Tokens';

  @override
  String get calendarTools => 'Tool calls';

  @override
  String get calendarImages => 'Image submissions';

  @override
  String get calendarInput => 'Input tokens';

  @override
  String get calendarOutput => 'Output tokens';

  @override
  String get calendarModels => 'Model calls';

  @override
  String get calendarMissing => 'Calls without usage';

  @override
  String get calendarMetricHelp =>
      'Dates follow the server\'s timezone. Chat rounds count reality question–answer pairs, excluding proactive messages and dreams. Tool calls include failed attempts. Images count submissions to vision/OCR, including repeats. Tokens cover tracked model calls for this character, including background and dream usage, rather than a complete bill.';

  @override
  String get showToolActivity => 'Show tool calls';

  @override
  String get toolActivityLocal =>
      'Local display only; receipts update with chat history';

  @override
  String get toolActivitySuccess => 'Call succeeded';

  @override
  String get toolActivityError => 'Call failed';

  @override
  String get toolActivityUnknown => 'Result unknown';

  @override
  String get toolActivityPending => 'Awaiting confirmation';

  @override
  String get toolActivityRunning => 'Running';

  @override
  String toolActivityGroupCount(int count) {
    return '$count tool calls';
  }

  @override
  String get dreamTransitionFailed =>
      'Dream exit or resume was not confirmed. Your dream is preserved; please retry.';

  @override
  String get dailyInterface => 'Daily interface';

  @override
  String get dreamInterface => 'Dream interface';

  @override
  String get layoutClassic => 'Classic';

  @override
  String get layoutLetter => 'Letters';

  @override
  String get layoutReverie => 'Black & pink dreamcore';

  @override
  String get layoutNoir => 'Black & pink dreamcore';

  @override
  String get layoutMessenger => 'Messenger';

  @override
  String get layoutMoonlit => 'Moonlit theatre';

  @override
  String get layoutMenu => 'More';

  @override
  String get referenceChatTab => 'Letters';

  @override
  String get referenceUsageTab => 'Usage';

  @override
  String get referenceUsageTitle => 'A record of our days.';

  @override
  String get referenceDiaryTab => 'Fragments';

  @override
  String get referenceGardenTab => 'Garden';

  @override
  String get referencePaperBrand => 'Between us';

  @override
  String get referencePaperSubtitle => 'Companionship, day by day.';

  @override
  String get referenceDiaryTitle => 'Keep the ordinary.';

  @override
  String get referenceFragmentsTitle => 'The words left unsaid\nbecame stars.';

  @override
  String get referenceGardenTitle => 'Growing together.';

  @override
  String get referenceWindowGardenTitle =>
      'In a quiet corner,\nplant a little longing.';

  @override
  String get referenceGardenGrowing => 'Growing';

  @override
  String get referenceGardenHarvest => 'Harvested';

  @override
  String get referenceGardenVase => 'In vases';

  @override
  String get referenceMoonlitTitle => 'The world grows quiet.\nOnly us remain.';

  @override
  String get referenceMoonlitSubtitle => 'Step into tonight’s story.';

  @override
  String get dreamAppearanceTheme => 'Dream appearance';

  @override
  String get dreamLayoutTheatre => 'Golden theatre';

  @override
  String get dreamLayoutOrbit => 'Indigo orbit';

  @override
  String get dreamTheatreTitle => 'Tonight,\nonly your voice.';

  @override
  String get dreamOrbitTitle => 'No distance\nbetween us';

  @override
  String dreamDefaultPreset(String theme) {
    return '$theme · Default';
  }

  @override
  String dreamCurrentPreset(String name) {
    return 'Currently selected: $name';
  }

  @override
  String get dreamPresetNameRequired => 'Please name your preset';

  @override
  String get dreamAppearanceSaveFailed => 'Could not save. Please try again.';

  @override
  String get dreamAppearanceApplied => 'Dream appearance applied';

  @override
  String get dreamUsePreset => 'Use preset';

  @override
  String get dreamSaveAsNewPreset => 'Save as new preset';

  @override
  String get dreamDayFluidColors => 'Daytime fluid colors';

  @override
  String get dreamNightFluidColors => 'Nighttime fluid colors';

  @override
  String get dreamFluidColorOne => 'Base color';

  @override
  String get dreamFluidColorTwo => 'Flow color';

  @override
  String get dreamFluidColorThree => 'Highlight';

  @override
  String get dreamFluidParameters => 'Fluid and glass';

  @override
  String get dreamFlowSpeed => 'Flow speed';

  @override
  String get dreamFlowScale => 'Fluid size';

  @override
  String get dreamFlowWarp => 'Warp strength';

  @override
  String get dreamFlowSeed => 'Random seed';

  @override
  String get dreamGlassThickness => 'Glass thickness';

  @override
  String get dreamGlassReflection => 'Edge reflection';

  @override
  String get dreamRestoreFlowDefaults =>
      'Restore default colors and parameters';

  @override
  String get dreamImageBackgroundLegacy =>
      'Used by Classic and Moonlit; fluid themes use the colors above';

  @override
  String get dreamAppearancePreview => 'Appearance preview';

  @override
  String get dreamTheatreEyebrow => 'AFTER HOURS';

  @override
  String get dreamOrbitEyebrow => 'BETWEEN STARS';

  @override
  String get dreamPreviewDay => 'Day';

  @override
  String get dreamPreviewNight => 'Night';

  @override
  String get composerEmojiTooltip => 'Emoji';

  @override
  String messengerTimestamp(int month, int day, String time) {
    return '$month/$day $time';
  }

  @override
  String get wujianChatTab => 'Chat';

  @override
  String get wujianStudioTab => 'Spaces';

  @override
  String get wujianLifeTab => 'Life';

  @override
  String get topBarPresent => 'Here with you now';

  @override
  String get topBarAway => 'Away for now';

  @override
  String get topBarReserved => 'Reserved';

  @override
  String get drawerImmersiveSection => 'Immersion & together';

  @override
  String get drawerThemeSection => 'Theme & phone settings';

  @override
  String get drawerDreamEntry => 'Enter dream';

  @override
  String get drawerDreamEntrySubtitle => 'Enter the immersive dream space';

  @override
  String get drawerTogetherEntry => 'Together';

  @override
  String get drawerTogetherEntrySubtitle =>
      'Reading, board games and connected abilities';

  @override
  String get drawerAppearanceEntry => 'Reading appearance & theme presets';

  @override
  String get drawerAppearanceEntrySubtitle =>
      'Fonts, wallpaper, reasoning and display details';

  @override
  String get drawerConnectionEntry => 'Connection, notifications & device';

  @override
  String get drawerConnectionEntrySubtitle =>
      'Node token, relay wake-up, voice and diagnostics';

  @override
  String get drawerConnectionHint =>
      'Strategy and model settings live in the admin panel';

  @override
  String get drawerEditProfileHint => 'Tap to edit your name or emblem';

  @override
  String get lifeMemoryTab => 'Memories';

  @override
  String get lifeCalendarTab => 'Calendar';

  @override
  String get lifeRecordsTab => 'Records';

  @override
  String get lifeDiaryTab => 'Diary';

  @override
  String get lifeGardenTab => 'Garden';

  @override
  String get lifeMemoryEmpty =>
      'Anniversaries and long-term memory summaries are not on mobile yet, so this stays honestly empty.';

  @override
  String get studioTitle => 'Creative spaces';

  @override
  String get studioAllSpaces => 'All spaces';

  @override
  String get studioAllItems => 'All creations';

  @override
  String get studioSearchHint => 'Search spaces or content…';

  @override
  String get studioEmpty =>
      'No spaces yet. Real spaces appear here once the spaces service is live.';

  @override
  String get studioAllContent => 'All content · Original view';

  @override
  String get studioDesignedView => 'Designed view';

  @override
  String get studioItemsEmpty => 'Nothing in this space yet.';

  @override
  String get studioBackToHub => 'Back to all spaces';

  @override
  String get mcpSectionTitle => 'Connected external abilities';

  @override
  String get mcpConnected => 'Connected';

  @override
  String get mcpNotStarted => 'Not started';

  @override
  String get mcpUnavailable =>
      'External ability status is unavailable right now.';

  @override
  String get dreamSettingsEntry => 'Dream settings';

  @override
  String get dreamWake => 'Wake up';

  @override
  String get chatSyncFailed =>
      'Messages could not sync. Please try again later.';

  @override
  String get chatConnectionBannerOffline =>
      'Unable to reach the server right now. Tap for details or retry.';

  @override
  String get chatConnectionBannerAuth =>
      'Access token or permission needs updating. Tap for details.';

  @override
  String get chatConnectionBannerRetry => 'Retry';

  @override
  String get studioTypeNote => 'Note';

  @override
  String get studioTypeWidget => 'Widget';

  @override
  String get studioTypeArtifact => 'Artifact';

  @override
  String get studioTypeSelf => 'Self file';

  @override
  String get studioTypeDiary => 'Diary';

  @override
  String get studioTypeFile => 'File';

  @override
  String get studioOpenContent => 'Open content';

  @override
  String get studioPreviewUnavailable => 'Unable to read this item right now.';

  @override
  String get studioLoadFailed => 'Unable to load creative spaces right now.';

  @override
  String studioItemCount(int count) {
    return '$count items';
  }

  @override
  String get lifeMemoryNoteTitle => 'Recent note';

  @override
  String get lifeMemoryNoteEmpty => 'No recent diary excerpt yet.';

  @override
  String get lifeMemoryTodayCount => 'Today\'s memories';

  @override
  String get lifeMemoryDiaryCount => 'Diaries';

  @override
  String get lifeMomentsTodayTitle => 'Today\'s moments';

  @override
  String get lifeMemoryRecentTitle => 'Shared memories';

  @override
  String get lifeMemoryLoadFailed =>
      'Unable to load memory summaries right now.';

  @override
  String get lifeMemoryNone => 'No memory summaries to show yet.';

  @override
  String get lifeMemoryShowMore => 'Show more';

  @override
  String get lifeMemoryShowLess => 'Show less';

  @override
  String get lifeMemorySourceMidTerm => 'Recent';

  @override
  String get lifeMemorySourceEpisodic => 'Long-term';

  @override
  String get notificationBackgroundHelp => 'Missing background alerts?';

  @override
  String get notificationEdgeTitle => 'Floating inbox';

  @override
  String get notificationEdgeOff => 'Tap the edge button to open new messages.';

  @override
  String get notificationEdgePermission =>
      'Allow display over other apps, then turn this on.';

  @override
  String get notificationEdgeRunning => 'Visible. Drag to either edge.';

  @override
  String get notificationEdgeStopped =>
      'Stopped. Check notification permissions and retry.';

  @override
  String get notificationEdgeHuaweiTitle => 'Missing alerts on Huawei?';

  @override
  String get notificationEdgeHuaweiSteps =>
      'Search Settings for App launch. Select PresenceKit, choose manual management, allow Run in background, then return here to check the button.';

  @override
  String get notificationBubbleTitle => 'System chat bubble';

  @override
  String get notificationBubbleHint =>
      'Show as an Android conversation bubble.';

  @override
  String get notificationBubbleQuiet => 'Quiet bubble updates';

  @override
  String get notificationBubbleSystem => 'Android notification settings';

  @override
  String get notificationSettingsTitle => 'Message notifications';

  @override
  String get notificationSettingsUnknown =>
      'Notification settings could not be read. Try again.';

  @override
  String get notificationSettingsOff => 'Off';

  @override
  String get notificationSettingsCredential =>
      'Set your server address and access token first.';

  @override
  String get notificationSettingsPermission =>
      'Allow message notifications in system settings.';

  @override
  String get notificationSettingsSystem => 'System push';

  @override
  String get notificationSettingsCompatibility => 'Background delivery';

  @override
  String get notificationSettingsFailed =>
      'Could not read or save notification settings. Try again.';

  @override
  String get notificationSettingsAdvanced => 'Advanced: delivery options';

  @override
  String get notificationSettingsRelay =>
      'Checks periodically when no relay is set.';

  @override
  String get notificationBarTitle => 'Notification bar';

  @override
  String get notificationBarOptionalEdge => 'Floating alerts (optional)';

  @override
  String get notificationBarOptionalBubble => 'Chat bubbles (optional)';

  @override
  String get notificationBarSignIn => 'Sign in first';

  @override
  String get notificationBarGrantAccess =>
      'Allow notifications in system settings';

  @override
  String get notificationBarRestart => 'Not running. Tap to retry.';

  @override
  String get notificationBarEdgeActive => 'Visible';

  @override
  String get notificationBarPowerHint =>
      'Android stopped the service. Check battery restrictions.';

  @override
  String get notificationBarCancel => 'Cancel activation';

  @override
  String get notificationBarRoute => 'Delivery mode';

  @override
  String get notificationBarLiveRelay => 'In app · background signal';

  @override
  String get notificationBarLivePoll => 'In app · periodic background checks';

  @override
  String get notificationBarRelay => 'Signal';

  @override
  String get notificationBarConnecting => 'Connecting';

  @override
  String get notificationBarPoll => 'Periodic checks';

  @override
  String get notificationBarRunning => 'Service running';

  @override
  String get notificationBarStopped => 'Service stopped';

  @override
  String get notificationBarChoice => 'Notification bar preference';

  @override
  String get dreamModeSandboxTitle => 'Free';

  @override
  String get dreamModeSandboxHint =>
      'Enter freely with your current setting and no fixed script.';

  @override
  String get dreamModeScenarioTitle => 'Story';

  @override
  String get dreamModeScenarioHint =>
      'Pick a prepared story and follow its chapters.';

  @override
  String get dreamModeRpgTitle => 'RPG';

  @override
  String get dreamModeRpgHint =>
      'A two-lane tabletop dream guided by both character and host.';

  @override
  String get dreamModeMirrorTitle => 'Mirror';

  @override
  String get dreamModeMirrorHint =>
      'A dream shaped from recent conversations. Coming soon.';

  @override
  String get dreamModeComingSoon => 'Coming soon';

  @override
  String get dreamModeUnavailable => 'Unavailable';

  @override
  String get dreamScenarioPickTitle => 'Choose a story';

  @override
  String get dreamScenarioLoading => 'Looking for stories…';

  @override
  String get dreamScenarioEmpty =>
      'No stories available yet. Try Free mode for now.';

  @override
  String get dreamScenarioLoadFailed => 'Could not load stories. Try again.';

  @override
  String get dreamRpgNeedsScript =>
      'Pick a story before starting an RPG dream.';

  @override
  String get dreamRpgUnsupported =>
      'RPG mode is not available on this server yet.';

  @override
  String get dreamScenarioNeedsScript => 'Pick a story first.';

  @override
  String get dreamEntryPrefsTitle => 'Next dream preferences';

  @override
  String get dreamEntryPrefsSubtitle => 'Applies to the next dream only';

  @override
  String get modelRoutingReadOnlyHint =>
      'Read-only here. Switch routing profiles in the admin panel.';

  @override
  String get dreamSceneSave => 'Bookmark';

  @override
  String get dreamSceneSaved => 'Moment bookmarked.';

  @override
  String get dreamSyncNeeded => 'Refresh to load the latest progress.';

  @override
  String get dreamDeliveryCheck =>
      'Delivery uncertain. Check the latest messages before resending your saved draft.';

  @override
  String get dreamSceneChoiceExpired =>
      'Options updated. Check the latest scene.';

  @override
  String get dreamPaceLabel => 'Story pace';

  @override
  String get dreamPaceFree => 'Free';

  @override
  String get dreamPaceGuided => 'Guided';

  @override
  String get dreamPaceStrict => 'Strict';

  @override
  String get dreamPacePaused => 'Main story paused';

  @override
  String get dreamPaceResume => 'Resume story';

  @override
  String get dreamPacePause => 'Pause story';

  @override
  String get dreamPaceUpdatedFailed =>
      'Could not update pace. State refreshed.';

  @override
  String get dreamScenarioCompleted => 'This story has concluded';

  @override
  String dreamGallerySummary(int count) {
    return '$count endings collected';
  }

  @override
  String get dreamRpgLaneCharacter => 'Character';

  @override
  String get dreamRpgLaneHost => 'Host';

  @override
  String get dreamRpgLaneShared => 'Shared';

  @override
  String get dreamRpgLoadEarlier => 'Load earlier';

  @override
  String get dreamRpgEmptyLane => 'Nothing here yet.';

  @override
  String get dreamRpgCharacterInputHint => 'Speak or act with your character…';

  @override
  String get dreamRpgHostInputHint => 'Ask the host or clarify intent…';

  @override
  String get dreamRpgCorrectionTitle => 'Revise this round';

  @override
  String get dreamRpgCorrectionHint => 'Add a detail or describe the change';

  @override
  String get dreamRpgOpClarify => 'Clarify';

  @override
  String get dreamRpgOpRetcon => 'Retcon';

  @override
  String get dreamRpgOpBranch => 'Branch';

  @override
  String get dreamRpgReadOnlyNotice =>
      'This session needs recovery and is currently read-only.';

  @override
  String get dreamRpgPartialRead =>
      'Some entries could not be read. Showing readable ones.';

  @override
  String get dreamRpgPartialTurn =>
      'World result recorded, but the character did not reply.';

  @override
  String get dreamRpgRevisionConflict =>
      'The scene changed and was refreshed. Please confirm before sending again.';

  @override
  String get dreamRpgRetryConflict =>
      'This request conflicted with a previous submission.';

  @override
  String get dreamRpgSessionReloaded => 'Dream session changed. Reloading.';

  @override
  String get dreamRpgHostUnavailable =>
      'The host did not respond. Your draft is preserved.';

  @override
  String get dreamRpgNotActive => 'No active RPG dream session.';
}
