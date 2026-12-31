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
/// import 'generated/app_localizations.dart';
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

  /// No description provided for @moodPick.
  ///
  /// In zh, this message translates to:
  /// **'留下心情'**
  String get moodPick;

  /// No description provided for @moodMore.
  ///
  /// In zh, this message translates to:
  /// **'更多表情'**
  String get moodMore;

  /// No description provided for @moodMine.
  ///
  /// In zh, this message translates to:
  /// **'你留下的心情'**
  String get moodMine;

  /// No description provided for @moodCharacter.
  ///
  /// In zh, this message translates to:
  /// **'角色留下的心情'**
  String get moodCharacter;

  /// No description provided for @moodRetry.
  ///
  /// In zh, this message translates to:
  /// **'未保存，请双击气泡重试'**
  String get moodRetry;

  /// No description provided for @moodRemove.
  ///
  /// In zh, this message translates to:
  /// **'撤回'**
  String get moodRemove;

  /// No description provided for @modelRoutingTitle.
  ///
  /// In zh, this message translates to:
  /// **'全局模型路由'**
  String get modelRoutingTitle;

  /// No description provided for @modelRoutingHint.
  ///
  /// In zh, this message translates to:
  /// **'切换后所有设备共用此方案。已单独绑定方案的角色仍使用原方案。'**
  String get modelRoutingHint;

  /// No description provided for @modelRoutingRefresh.
  ///
  /// In zh, this message translates to:
  /// **'刷新'**
  String get modelRoutingRefresh;

  /// No description provided for @modelRoutingLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在读取…'**
  String get modelRoutingLoading;

  /// No description provided for @modelRoutingSaving.
  ///
  /// In zh, this message translates to:
  /// **'正在切换…'**
  String get modelRoutingSaving;

  /// No description provided for @modelRoutingEmpty.
  ///
  /// In zh, this message translates to:
  /// **'请先在管理面板创建路由方案。'**
  String get modelRoutingEmpty;

  /// No description provided for @modelRoutingError.
  ///
  /// In zh, this message translates to:
  /// **'无法确认当前方案，请检查连接和权限后刷新。'**
  String get modelRoutingError;

  /// No description provided for @modelRoutingSelect.
  ///
  /// In zh, this message translates to:
  /// **'请选择方案'**
  String get modelRoutingSelect;

  /// No description provided for @usageTitle.
  ///
  /// In zh, this message translates to:
  /// **'手机使用'**
  String get usageTitle;

  /// No description provided for @usageAll.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get usageAll;

  /// No description provided for @usageAllTitle.
  ///
  /// In zh, this message translates to:
  /// **'开启全部手机使用感知？'**
  String get usageAllTitle;

  /// No description provided for @usageAllBody.
  ///
  /// In zh, this message translates to:
  /// **'记录解锁时的前台应用类别、切换和时长，回来时补记。每天的合计在本机保留 35 天。\n\n允许当前角色查询近期摘要和周月概览，并据此主动联系。只分享类别及你已选的别名，不发原名、应用清单或屏幕内容。\n\n切换应用时，通知栏会显示本次感知，可随时停止。'**
  String get usageAllBody;

  /// No description provided for @usageAllConfirm.
  ///
  /// In zh, this message translates to:
  /// **'开启全部'**
  String get usageAllConfirm;

  /// No description provided for @usageCustom.
  ///
  /// In zh, this message translates to:
  /// **'分项设置'**
  String get usageCustom;

  /// No description provided for @usageMonitorOn.
  ///
  /// In zh, this message translates to:
  /// **'正在感知前台应用切换'**
  String get usageMonitorOn;

  /// No description provided for @usageMonitorOff.
  ///
  /// In zh, this message translates to:
  /// **'切换应用时暂停，回来后补记'**
  String get usageMonitorOff;

  /// No description provided for @usageSession.
  ///
  /// In zh, this message translates to:
  /// **'切换应用时继续感知'**
  String get usageSession;

  /// No description provided for @usageNeedsNotice.
  ///
  /// In zh, this message translates to:
  /// **'请允许感知通知，才能在切换应用时继续。'**
  String get usageNeedsNotice;

  /// No description provided for @usageSessionHint.
  ///
  /// In zh, this message translates to:
  /// **'仅限本次，可从通知栏停止。'**
  String get usageSessionHint;

  /// No description provided for @usageTransitionOpen.
  ///
  /// In zh, this message translates to:
  /// **'刚打开'**
  String get usageTransitionOpen;

  /// No description provided for @usageTransitionSwitch.
  ///
  /// In zh, this message translates to:
  /// **'切换至'**
  String get usageTransitionSwitch;

  /// No description provided for @usageTransitionContinue.
  ///
  /// In zh, this message translates to:
  /// **'持续使用'**
  String get usageTransitionContinue;

  /// No description provided for @usageTransitionClose.
  ///
  /// In zh, this message translates to:
  /// **'最近使用'**
  String get usageTransitionClose;

  /// No description provided for @usageLocal.
  ///
  /// In zh, this message translates to:
  /// **'在本机记录'**
  String get usageLocal;

  /// No description provided for @usageForeground.
  ///
  /// In zh, this message translates to:
  /// **'仅在前台采样，离开后暂停'**
  String get usageForeground;

  /// No description provided for @usageReview.
  ///
  /// In zh, this message translates to:
  /// **'回来时回顾'**
  String get usageReview;

  /// No description provided for @usageReviewHint.
  ///
  /// In zh, this message translates to:
  /// **'再次打开时，补看离开期间的使用情况'**
  String get usageReviewHint;

  /// No description provided for @usageStats.
  ///
  /// In zh, this message translates to:
  /// **'本周和本月统计'**
  String get usageStats;

  /// No description provided for @usageStatsHint.
  ///
  /// In zh, this message translates to:
  /// **'仅保留近 35 天，每天合计。关闭会清除统计。'**
  String get usageStatsHint;

  /// No description provided for @usageRead.
  ///
  /// In zh, this message translates to:
  /// **'允许按需查询'**
  String get usageRead;

  /// No description provided for @usageReadHint.
  ///
  /// In zh, this message translates to:
  /// **'仅能查询最近一分钟内同步的摘要'**
  String get usageReadHint;

  /// No description provided for @usageProactive.
  ///
  /// In zh, this message translates to:
  /// **'允许据此主动联系'**
  String get usageProactive;

  /// No description provided for @usageProactiveHint.
  ///
  /// In zh, this message translates to:
  /// **'仅让稳定变化成为候选，不逐次提醒'**
  String get usageProactiveHint;

  /// No description provided for @usageHistory.
  ///
  /// In zh, this message translates to:
  /// **'允许查看周月概览'**
  String get usageHistory;

  /// No description provided for @usageMute.
  ///
  /// In zh, this message translates to:
  /// **'暂停主动联系'**
  String get usageMute;

  /// No description provided for @usageDetail.
  ///
  /// In zh, this message translates to:
  /// **'分享范围'**
  String get usageDetail;

  /// No description provided for @usageAlias.
  ///
  /// In zh, this message translates to:
  /// **'指定别名'**
  String get usageAlias;

  /// No description provided for @usageTotals.
  ///
  /// In zh, this message translates to:
  /// **'仅总量'**
  String get usageTotals;

  /// No description provided for @usageCategory.
  ///
  /// In zh, this message translates to:
  /// **'应用类别'**
  String get usageCategory;

  /// No description provided for @usageChoose.
  ///
  /// In zh, this message translates to:
  /// **'选择要分享别名的应用'**
  String get usageChoose;

  /// No description provided for @usageNoApps.
  ///
  /// In zh, this message translates to:
  /// **'尚未记录到可选的应用'**
  String get usageNoApps;

  /// No description provided for @usageAliasHint.
  ///
  /// In zh, this message translates to:
  /// **'1 至 24 个字，留空取消分享'**
  String get usageAliasHint;

  /// No description provided for @usageAliasBad.
  ///
  /// In zh, this message translates to:
  /// **'仅限中英文、数字、空格、短横线和下划线'**
  String get usageAliasBad;

  /// No description provided for @usageOnlyLocal.
  ///
  /// In zh, this message translates to:
  /// **'本机预览'**
  String get usageOnlyLocal;

  /// No description provided for @usageShared.
  ///
  /// In zh, this message translates to:
  /// **'最近同步的摘要'**
  String get usageShared;

  /// No description provided for @usageClear.
  ///
  /// In zh, this message translates to:
  /// **'清除本机统计并停用'**
  String get usageClear;

  /// No description provided for @usageClearHint.
  ///
  /// In zh, this message translates to:
  /// **'清除本角色在这部手机上的统计和别名，并撤回分享。系统记录和既有聊天不变。'**
  String get usageClearHint;

  /// No description provided for @usageUpgrade.
  ///
  /// In zh, this message translates to:
  /// **'请更新服务端后再分享'**
  String get usageUpgrade;

  /// No description provided for @usagePending.
  ///
  /// In zh, this message translates to:
  /// **'已暂停分享，联网后完成撤回'**
  String get usagePending;

  /// No description provided for @usageChanged.
  ///
  /// In zh, this message translates to:
  /// **'授权已变化，请重新选择'**
  String get usageChanged;

  /// No description provided for @usageOffline.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法同步，请检查连接'**
  String get usageOffline;

  /// No description provided for @usageUnbound.
  ///
  /// In zh, this message translates to:
  /// **'先连接角色再设置'**
  String get usageUnbound;

  /// No description provided for @usageEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有可用的记录'**
  String get usageEmpty;

  /// No description provided for @usagePaused.
  ///
  /// In zh, this message translates to:
  /// **'已暂停'**
  String get usagePaused;

  /// No description provided for @usageWeek.
  ///
  /// In zh, this message translates to:
  /// **'本周'**
  String get usageWeek;

  /// No description provided for @usageMonth.
  ///
  /// In zh, this message translates to:
  /// **'本月'**
  String get usageMonth;

  /// No description provided for @usageRecently.
  ///
  /// In zh, this message translates to:
  /// **'最近'**
  String get usageRecently;

  /// No description provided for @usageGames.
  ///
  /// In zh, this message translates to:
  /// **'游戏'**
  String get usageGames;

  /// No description provided for @usageMedia.
  ///
  /// In zh, this message translates to:
  /// **'影音'**
  String get usageMedia;

  /// No description provided for @usageSocial.
  ///
  /// In zh, this message translates to:
  /// **'社交'**
  String get usageSocial;

  /// No description provided for @usageReading.
  ///
  /// In zh, this message translates to:
  /// **'阅读'**
  String get usageReading;

  /// No description provided for @usageWork.
  ///
  /// In zh, this message translates to:
  /// **'工作'**
  String get usageWork;

  /// No description provided for @usageOther.
  ///
  /// In zh, this message translates to:
  /// **'其他'**
  String get usageOther;

  /// No description provided for @usageUnknown.
  ///
  /// In zh, this message translates to:
  /// **'未分类'**
  String get usageUnknown;

  /// No description provided for @usageMixed.
  ///
  /// In zh, this message translates to:
  /// **'跨时区'**
  String get usageMixed;

  /// No description provided for @usageUpdated.
  ///
  /// In zh, this message translates to:
  /// **'上次同步 {time}'**
  String usageUpdated(String time);

  /// No description provided for @usageRole.
  ///
  /// In zh, this message translates to:
  /// **'分享给 {name}'**
  String usageRole(String name);

  /// No description provided for @usageCoverage.
  ///
  /// In zh, this message translates to:
  /// **'覆盖 {days} / {total} 天'**
  String usageCoverage(int days, int total);

  /// No description provided for @usageLength.
  ///
  /// In zh, this message translates to:
  /// **'{minutes} 分 {seconds} 秒'**
  String usageLength(int minutes, int seconds);

  /// No description provided for @usageCount.
  ///
  /// In zh, this message translates to:
  /// **'亮屏 {count} 次'**
  String usageCount(int count);

  /// No description provided for @usageScreen.
  ///
  /// In zh, this message translates to:
  /// **'亮屏时长'**
  String get usageScreen;

  /// No description provided for @usageContinuous.
  ///
  /// In zh, this message translates to:
  /// **'连续使用'**
  String get usageContinuous;

  /// No description provided for @usageOld.
  ///
  /// In zh, this message translates to:
  /// **'先前'**
  String get usageOld;

  /// No description provided for @usageOfflineLocal.
  ///
  /// In zh, this message translates to:
  /// **'仅本机'**
  String get usageOfflineLocal;

  /// No description provided for @usageWhen.
  ///
  /// In zh, this message translates to:
  /// **'截至 {time}'**
  String usageWhen(String time);

  /// No description provided for @usageGranted.
  ///
  /// In zh, this message translates to:
  /// **'已允许查看使用情况'**
  String get usageGranted;

  /// No description provided for @usageAliasWarning.
  ///
  /// In zh, this message translates to:
  /// **'仅分享你填写的别名，不上传原名'**
  String get usageAliasWarning;

  /// No description provided for @usageLocalOnlyHint.
  ///
  /// In zh, this message translates to:
  /// **'不开启分享时，统计只留在本机'**
  String get usageLocalOnlyHint;

  /// No description provided for @chatDeleteRound.
  ///
  /// In zh, this message translates to:
  /// **'删除本轮'**
  String get chatDeleteRound;

  /// No description provided for @chatDeleteRoundHint.
  ///
  /// In zh, this message translates to:
  /// **'将删除这一轮的提问与回答，并同步到其他设备。之后可在电脑端恢复。'**
  String get chatDeleteRoundHint;

  /// No description provided for @chatControlCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get chatControlCancel;

  /// No description provided for @chatControlFailed.
  ///
  /// In zh, this message translates to:
  /// **'暂时没能完成，请稍后重试。若正在回复，请先停止。'**
  String get chatControlFailed;

  /// No description provided for @chatStopGeneration.
  ///
  /// In zh, this message translates to:
  /// **'停止生成'**
  String get chatStopGeneration;

  /// No description provided for @phoneAmbientTitle.
  ///
  /// In zh, this message translates to:
  /// **'手机环境触发主动行为'**
  String get phoneAmbientTitle;

  /// No description provided for @phoneAmbientHint.
  ///
  /// In zh, this message translates to:
  /// **'默认关闭，与环境上传和使用情况权限独立。只报告设备变化；仍会遵守免打扰、发言预算和冷却。'**
  String get phoneAmbientHint;

  /// No description provided for @phoneAmbientReady.
  ///
  /// In zh, this message translates to:
  /// **'已生效，仍需持续稳定的变化才会考虑主动交流'**
  String get phoneAmbientReady;

  /// No description provided for @phoneAmbientPending.
  ///
  /// In zh, this message translates to:
  /// **'等待前台的可用设备读数，请先允许相应环境上传'**
  String get phoneAmbientPending;

  /// No description provided for @phoneAmbientAutonomyOff.
  ///
  /// In zh, this message translates to:
  /// **'尚未生效，请先开启角色的自主活动'**
  String get phoneAmbientAutonomyOff;

  /// No description provided for @phoneAmbientLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法读取或保存，请重试。'**
  String get phoneAmbientLoadFailed;

  /// No description provided for @chatCancelSend.
  ///
  /// In zh, this message translates to:
  /// **'取消发送'**
  String get chatCancelSend;

  /// No description provided for @chatQueueExpired.
  ///
  /// In zh, this message translates to:
  /// **'等待太久，未发送'**
  String get chatQueueExpired;

  /// No description provided for @chatSendCancelled.
  ///
  /// In zh, this message translates to:
  /// **'已取消发送'**
  String get chatSendCancelled;

  /// No description provided for @chatReplyDelayed.
  ///
  /// In zh, this message translates to:
  /// **'回复还没收到，可以继续发送'**
  String get chatReplyDelayed;

  /// No description provided for @chatJobLabel.
  ///
  /// In zh, this message translates to:
  /// **'后台任务'**
  String get chatJobLabel;

  /// No description provided for @chatJobQueued.
  ///
  /// In zh, this message translates to:
  /// **'已接收'**
  String get chatJobQueued;

  /// No description provided for @chatJobRunning.
  ///
  /// In zh, this message translates to:
  /// **'进行中'**
  String get chatJobRunning;

  /// No description provided for @chatJobWaiting.
  ///
  /// In zh, this message translates to:
  /// **'等你确认'**
  String get chatJobWaiting;

  /// No description provided for @chatJobDone.
  ///
  /// In zh, this message translates to:
  /// **'已完成'**
  String get chatJobDone;

  /// No description provided for @chatJobFailed.
  ///
  /// In zh, this message translates to:
  /// **'任务失败'**
  String get chatJobFailed;

  /// No description provided for @chatJobCancelled.
  ///
  /// In zh, this message translates to:
  /// **'已取消'**
  String get chatJobCancelled;

  /// No description provided for @chatJobUnknown.
  ///
  /// In zh, this message translates to:
  /// **'暂时查不到进度'**
  String get chatJobUnknown;

  /// No description provided for @chatJobRefresh.
  ///
  /// In zh, this message translates to:
  /// **'查询进度'**
  String get chatJobRefresh;

  /// No description provided for @chatCheckReply.
  ///
  /// In zh, this message translates to:
  /// **'查看回复'**
  String get chatCheckReply;

  /// No description provided for @chatDeliveryActions.
  ///
  /// In zh, this message translates to:
  /// **'查看处理方式'**
  String get chatDeliveryActions;

  /// No description provided for @chatOutboxSkipped.
  ///
  /// In zh, this message translates to:
  /// **'已保留待确认 · 后续消息可继续发送'**
  String get chatOutboxSkipped;

  /// No description provided for @chatOutboxSkip.
  ///
  /// In zh, this message translates to:
  /// **'保留这条，继续后续'**
  String get chatOutboxSkip;

  /// No description provided for @chatOutboxLocalOnly.
  ///
  /// In zh, this message translates to:
  /// **'这只会调整本机保存的待发消息，不会撤回服务器上的请求。这条消息之后仍可能收到回复。要继续吗？'**
  String get chatOutboxLocalOnly;

  /// No description provided for @chatAuthRequired.
  ///
  /// In zh, this message translates to:
  /// **'请先在设置中更新访问凭据，再重试。'**
  String get chatAuthRequired;

  /// No description provided for @chatPermissionRequired.
  ///
  /// In zh, this message translates to:
  /// **'当前凭据没有发送权限，请调整权限后重试。'**
  String get chatPermissionRequired;

  /// No description provided for @chatAttachmentTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'附件太大，请移出这条待发消息，换小一些的文件再发送。'**
  String get chatAttachmentTooLarge;

  /// No description provided for @chatPayloadNeedsChange.
  ///
  /// In zh, this message translates to:
  /// **'这条消息需要调整，请移出待发后修改再发送。'**
  String get chatPayloadNeedsChange;

  /// No description provided for @chatConnectionDetails.
  ///
  /// In zh, this message translates to:
  /// **'连接与待发消息'**
  String get chatConnectionDetails;

  /// No description provided for @chatConnectionUnstable.
  ///
  /// In zh, this message translates to:
  /// **'连接需要检查'**
  String get chatConnectionUnstable;

  /// No description provided for @chatRequestEvidenceUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'待发消息已保存在本机。当前服务器无法确认未决消息是否仍在处理。检查只会读取回复，不会重新发送。'**
  String get chatRequestEvidenceUnavailable;

  /// No description provided for @chatRealtimeDetails.
  ///
  /// In zh, this message translates to:
  /// **'前台接收：{state}'**
  String chatRealtimeDetails(String state);

  /// No description provided for @chatPendingCount.
  ///
  /// In zh, this message translates to:
  /// **'待发消息 · {count}'**
  String chatPendingCount(int count);

  /// No description provided for @chatQueuePaused.
  ///
  /// In zh, this message translates to:
  /// **'有些消息还需要处理，不影响继续发送。'**
  String get chatQueuePaused;

  /// No description provided for @chatCopyDeliveryDetails.
  ///
  /// In zh, this message translates to:
  /// **'复制发送详情'**
  String get chatCopyDeliveryDetails;

  /// No description provided for @fcmCompatibilityTitle.
  ///
  /// In zh, this message translates to:
  /// **'兼容接收'**
  String get fcmCompatibilityTitle;

  /// No description provided for @fcmCompatibilityDescription.
  ///
  /// In zh, this message translates to:
  /// **'开启后，接收消息时会显示一条常驻通知。'**
  String get fcmCompatibilityDescription;

  /// No description provided for @fcmTitle.
  ///
  /// In zh, this message translates to:
  /// **'系统推送（需服务支持）'**
  String get fcmTitle;

  /// No description provided for @fcmUnconfigured.
  ///
  /// In zh, this message translates to:
  /// **'当前版本未配置系统提醒，可以在下方开启兼容接收。'**
  String get fcmUnconfigured;

  /// No description provided for @fcmUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'这部手机的 Google Play 服务不可用，可以在下方开启兼容接收。'**
  String get fcmUnavailable;

  /// No description provided for @fcmPermissionRequired.
  ///
  /// In zh, this message translates to:
  /// **'请在手机设置中允许通知。'**
  String get fcmPermissionRequired;

  /// No description provided for @fcmRegistered.
  ///
  /// In zh, this message translates to:
  /// **'退到后台后也可以接收消息提醒。'**
  String get fcmRegistered;

  /// No description provided for @fcmOff.
  ///
  /// In zh, this message translates to:
  /// **'开启后可以接收消息提醒，无需让应用一直运行。'**
  String get fcmOff;

  /// No description provided for @fcmWaiting.
  ///
  /// In zh, this message translates to:
  /// **'系统消息提醒暂时未连通。'**
  String get fcmWaiting;

  /// No description provided for @fcmLastDelay.
  ///
  /// In zh, this message translates to:
  /// **'上次提醒约用时 {seconds} 秒。'**
  String fcmLastDelay(int seconds);

  /// No description provided for @ambientLightTitle.
  ///
  /// In zh, this message translates to:
  /// **'手机周围的光'**
  String get ambientLightTitle;

  /// No description provided for @ambientLightDescription.
  ///
  /// In zh, this message translates to:
  /// **'打开应用时分享附近的明暗。'**
  String get ambientLightDescription;

  /// No description provided for @ambientMotionTitle.
  ///
  /// In zh, this message translates to:
  /// **'手机的摆放姿势'**
  String get ambientMotionTitle;

  /// No description provided for @ambientMotionDescription.
  ///
  /// In zh, this message translates to:
  /// **'打开应用时分享手机朝上、朝下或竖立。'**
  String get ambientMotionDescription;

  /// No description provided for @ambientUsageTitle.
  ///
  /// In zh, this message translates to:
  /// **'最近的亮屏情况'**
  String get ambientUsageTitle;

  /// No description provided for @ambientUsageDescription.
  ///
  /// In zh, this message translates to:
  /// **'分享过去一小时的亮屏次数、时长和可识别的游戏或影音使用概览。'**
  String get ambientUsageDescription;

  /// No description provided for @ambientUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'这部手机暂时无法读取。'**
  String get ambientUnsupported;

  /// No description provided for @ambientOpenUsageAccess.
  ///
  /// In zh, this message translates to:
  /// **'在手机设置里允许查看使用情况'**
  String get ambientOpenUsageAccess;

  /// No description provided for @ambientSettingFailed.
  ///
  /// In zh, this message translates to:
  /// **'这项设置暂时没能更新。'**
  String get ambientSettingFailed;

  /// No description provided for @settingsDeviceSensingTitle.
  ///
  /// In zh, this message translates to:
  /// **'设备感知与权限'**
  String get settingsDeviceSensingTitle;

  /// No description provided for @settingsDeviceSensingSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'查看感知能力，管理授权与后台接收。'**
  String get settingsDeviceSensingSubtitle;

  /// No description provided for @ambientLocalPermissionHint.
  ///
  /// In zh, this message translates to:
  /// **'这里管理手机授权与分享意愿；是否接收由服务端设置决定。开启不代表已成功上报。'**
  String get ambientLocalPermissionHint;

  /// No description provided for @ambientReadFailed.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法读取感知设置，请重试。'**
  String get ambientReadFailed;

  /// No description provided for @ambientPlatformUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'此设备暂不支持这些感知设置。'**
  String get ambientPlatformUnavailable;

  /// No description provided for @ambientStateUnknown.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法确认状态。'**
  String get ambientStateUnknown;

  /// No description provided for @ambientBatteryTitle.
  ///
  /// In zh, this message translates to:
  /// **'手机电量'**
  String get ambientBatteryTitle;

  /// No description provided for @ambientBatteryReading.
  ///
  /// In zh, this message translates to:
  /// **'当前电量 {percent}%，无需额外授权。'**
  String ambientBatteryReading(int percent);

  /// No description provided for @ambientUsagePermissionMissing.
  ///
  /// In zh, this message translates to:
  /// **'还未允许查看使用情况，可在手机设置中授权。'**
  String get ambientUsagePermissionMissing;

  /// No description provided for @artifactUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'此类型暂不支持保存到手机'**
  String get artifactUnsupported;

  /// No description provided for @artifactDownloadOriginal.
  ///
  /// In zh, this message translates to:
  /// **'下载原件'**
  String get artifactDownloadOriginal;

  /// No description provided for @artifactSaveUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'当前平台不支持保存文件'**
  String get artifactSaveUnavailable;

  /// No description provided for @artifactSaved.
  ///
  /// In zh, this message translates to:
  /// **'已保存'**
  String get artifactSaved;

  /// No description provided for @artifactSaveCancelled.
  ///
  /// In zh, this message translates to:
  /// **'未保存（已取消或被系统拒绝）'**
  String get artifactSaveCancelled;

  /// No description provided for @artifactImageRetry.
  ///
  /// In zh, this message translates to:
  /// **'加载图片 / 重试'**
  String get artifactImageRetry;

  /// No description provided for @screenObservationTitle.
  ///
  /// In zh, this message translates to:
  /// **'允许角色按需截图'**
  String get screenObservationTitle;

  /// No description provided for @screenObservationHint.
  ///
  /// In zh, this message translates to:
  /// **'手机活跃且未锁屏时，允许按请求截图并发送到已配置的视觉服务，返回隐私过滤后的概括。需同时开启后端按需截图，与屏幕文字分享独立。'**
  String get screenObservationHint;

  /// No description provided for @screenObservationRequirements.
  ///
  /// In zh, this message translates to:
  /// **'需要 Android 11 或更新版本及无障碍权限。锁屏时不会截图。'**
  String get screenObservationRequirements;

  /// No description provided for @screenObservationFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法读取或保存截图授权，请重新打开此页面重试。'**
  String get screenObservationFailed;

  /// No description provided for @settingsShowChatTimeTitle.
  ///
  /// In zh, this message translates to:
  /// **'显示聊天时间'**
  String get settingsShowChatTimeTitle;

  /// No description provided for @settingsShowChatTimeSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'显示角色和自己的消息时间'**
  String get settingsShowChatTimeSubtitle;

  /// No description provided for @settingsSystemModule.
  ///
  /// In zh, this message translates to:
  /// **'系统配置'**
  String get settingsSystemModule;

  /// No description provided for @settingsDreamMemory.
  ///
  /// In zh, this message translates to:
  /// **'记忆范围'**
  String get settingsDreamMemory;

  /// No description provided for @settingsDreamCardOnly.
  ///
  /// In zh, this message translates to:
  /// **'仅角色卡'**
  String get settingsDreamCardOnly;

  /// No description provided for @settingsDreamRelationship.
  ///
  /// In zh, this message translates to:
  /// **'关系摘要'**
  String get settingsDreamRelationship;

  /// No description provided for @settingsDreamSnapshot.
  ///
  /// In zh, this message translates to:
  /// **'完整快照'**
  String get settingsDreamSnapshot;

  /// No description provided for @settingsDreamBoundary.
  ///
  /// In zh, this message translates to:
  /// **'感知边界'**
  String get settingsDreamBoundary;

  /// No description provided for @settingsDreamVague.
  ///
  /// In zh, this message translates to:
  /// **'模糊'**
  String get settingsDreamVague;

  /// No description provided for @settingsDreamBody.
  ///
  /// In zh, this message translates to:
  /// **'身体可感知'**
  String get settingsDreamBody;

  /// No description provided for @settingsDreamNumbers.
  ///
  /// In zh, this message translates to:
  /// **'数值可见'**
  String get settingsDreamNumbers;

  /// No description provided for @settingsDreamThreshold.
  ///
  /// In zh, this message translates to:
  /// **'阈值突破'**
  String get settingsDreamThreshold;

  /// No description provided for @settingsDreamLucidity.
  ///
  /// In zh, this message translates to:
  /// **'清明模式'**
  String get settingsDreamLucidity;

  /// No description provided for @settingsDreamLucid.
  ///
  /// In zh, this message translates to:
  /// **'清明共享'**
  String get settingsDreamLucid;

  /// No description provided for @settingsDreamNonLucid.
  ///
  /// In zh, this message translates to:
  /// **'非清明'**
  String get settingsDreamNonLucid;

  /// No description provided for @settingsDreamModule.
  ///
  /// In zh, this message translates to:
  /// **'梦境设置'**
  String get settingsDreamModule;

  /// No description provided for @settingsPermissionsTitle.
  ///
  /// In zh, this message translates to:
  /// **'权限与功能'**
  String get settingsPermissionsTitle;

  /// No description provided for @settingsSetupComplete.
  ///
  /// In zh, this message translates to:
  /// **'已配置'**
  String get settingsSetupComplete;

  /// No description provided for @settingsSetupHelp.
  ///
  /// In zh, this message translates to:
  /// **'本端仅为前端，需在自己的电脑或服务器上部署后端。完成后端鉴权初始化后，获取 mobile 访问 Token，再填写节点和用户 ID。'**
  String get settingsSetupHelp;

  /// No description provided for @settingsDreamBackgroundTitle.
  ///
  /// In zh, this message translates to:
  /// **'梦境背景'**
  String get settingsDreamBackgroundTitle;

  /// No description provided for @settingsDreamNextEntry.
  ///
  /// In zh, this message translates to:
  /// **'下次入梦生效，梦境中不可修改'**
  String get settingsDreamNextEntry;

  /// No description provided for @settingsDreamUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'尚未读取梦境设置，请配置连接后重试'**
  String get settingsDreamUnavailable;

  /// No description provided for @lifeTitle.
  ///
  /// In zh, this message translates to:
  /// **'生活记录'**
  String get lifeTitle;

  /// No description provided for @lifeStaleEditor.
  ///
  /// In zh, this message translates to:
  /// **'记录在编辑期间已更新。请先复制要保留的修改，关闭后重新打开最新记录再校正。'**
  String get lifeStaleEditor;

  /// No description provided for @lifeForegroundOnly.
  ///
  /// In zh, this message translates to:
  /// **'电脑端仅允许前台同步，请打开本页后点击立即同步。'**
  String get lifeForegroundOnly;

  /// No description provided for @lifeSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'饮食 · 账单 · 购物车'**
  String get lifeSubtitle;

  /// No description provided for @lifeIntro.
  ///
  /// In zh, this message translates to:
  /// **'拍照留存，由电脑整理。按日期回看，随时校正识别内容。'**
  String get lifeIntro;

  /// No description provided for @lifeDiet.
  ///
  /// In zh, this message translates to:
  /// **'饮食'**
  String get lifeDiet;

  /// No description provided for @lifeBill.
  ///
  /// In zh, this message translates to:
  /// **'账单'**
  String get lifeBill;

  /// No description provided for @lifeCart.
  ///
  /// In zh, this message translates to:
  /// **'购物车'**
  String get lifeCart;

  /// No description provided for @lifeAll.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get lifeAll;

  /// No description provided for @lifeCamera.
  ///
  /// In zh, this message translates to:
  /// **'拍一张'**
  String get lifeCamera;

  /// No description provided for @lifeGallery.
  ///
  /// In zh, this message translates to:
  /// **'选图片'**
  String get lifeGallery;

  /// No description provided for @lifeSync.
  ///
  /// In zh, this message translates to:
  /// **'立即同步'**
  String get lifeSync;

  /// No description provided for @lifeQueue.
  ///
  /// In zh, this message translates to:
  /// **'同步与队列'**
  String get lifeQueue;

  /// No description provided for @lifeSearch.
  ///
  /// In zh, this message translates to:
  /// **'搜索名称、备注、明细'**
  String get lifeSearch;

  /// No description provided for @lifeDateRange.
  ///
  /// In zh, this message translates to:
  /// **'选择日期范围'**
  String get lifeDateRange;

  /// No description provided for @lifeClearDates.
  ///
  /// In zh, this message translates to:
  /// **'全部日期'**
  String get lifeClearDates;

  /// No description provided for @lifeEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无符合条件的记录。可以先拍照或上传截图。'**
  String get lifeEmpty;

  /// No description provided for @lifeCacheOnly.
  ///
  /// In zh, this message translates to:
  /// **'当前显示本机缓存；联网查询可查看电脑上的历史记录。'**
  String get lifeCacheOnly;

  /// No description provided for @lifeServerResults.
  ///
  /// In zh, this message translates to:
  /// **'已查询电脑记录；未同步的本机修改同时显示。'**
  String get lifeServerResults;

  /// No description provided for @lifeCartHelp.
  ///
  /// In zh, this message translates to:
  /// **'购物车暂支持上传淘宝等 App 的截图，不会自动读取账号或下单。'**
  String get lifeCartHelp;

  /// No description provided for @lifeBackgroundHelp.
  ///
  /// In zh, this message translates to:
  /// **'联网后自动补传。后台由 Android 安排，省电、强行停止等可能延后；重新打开 App 会继续。'**
  String get lifeBackgroundHelp;

  /// No description provided for @lifePendingCount.
  ///
  /// In zh, this message translates to:
  /// **'待同步 {count} 项'**
  String lifePendingCount(int count);

  /// No description provided for @lifeLastAck.
  ///
  /// In zh, this message translates to:
  /// **'最近同步成功：{time}'**
  String lifeLastAck(String time);

  /// No description provided for @lifeConnected.
  ///
  /// In zh, this message translates to:
  /// **'电脑已连接'**
  String get lifeConnected;

  /// No description provided for @lifeWaiting.
  ///
  /// In zh, this message translates to:
  /// **'等待连接电脑'**
  String get lifeWaiting;

  /// No description provided for @lifeAuth.
  ///
  /// In zh, this message translates to:
  /// **'访问凭证无效，请在设置中更新；记录已保留。'**
  String get lifeAuth;

  /// No description provided for @lifeForbidden.
  ///
  /// In zh, this message translates to:
  /// **'凭证权限不足，请在电脑端检查授权；记录已保留。'**
  String get lifeForbidden;

  /// No description provided for @lifeNotIntegrated.
  ///
  /// In zh, this message translates to:
  /// **'电脑尚未接入生活记录；图片和修改保留在本机等待同步。'**
  String get lifeNotIntegrated;

  /// No description provided for @lifeDisabled.
  ///
  /// In zh, this message translates to:
  /// **'电脑端尚未启用生活记录；本机内容已保留。'**
  String get lifeDisabled;

  /// No description provided for @lifeSetup.
  ///
  /// In zh, this message translates to:
  /// **'请先在设置中配置可信后端节点、用户 ID 和访问凭证。'**
  String get lifeSetup;

  /// No description provided for @lifeAccountChanged.
  ///
  /// In zh, this message translates to:
  /// **'节点或用户已切换，请回到原节点与用户后再保存。'**
  String get lifeAccountChanged;

  /// No description provided for @lifeConflict.
  ///
  /// In zh, this message translates to:
  /// **'电脑记录已变更，需要处理版本冲突。'**
  String get lifeConflict;

  /// No description provided for @lifeQueueFull.
  ///
  /// In zh, this message translates to:
  /// **'本机待上传队列已满（待上传最多 200 项或 100 MiB 图片；已同步的图片不占用）。请在队列页同步、清除被拒绝项或删除待上传记录。'**
  String get lifeQueueFull;

  /// No description provided for @lifeImageTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'图片超过 10 MiB，请裁切或压缩后重试。'**
  String get lifeImageTooLarge;

  /// No description provided for @lifeImageFormat.
  ///
  /// In zh, this message translates to:
  /// **'请使用 JPEG、PNG 或 WebP 图片。'**
  String get lifeImageFormat;

  /// No description provided for @lifeAndroidOnly.
  ///
  /// In zh, this message translates to:
  /// **'拍照、离线存储和同步目前仅支持 Android。'**
  String get lifeAndroidOnly;

  /// No description provided for @lifeRejected.
  ///
  /// In zh, this message translates to:
  /// **'同步被拒绝或返回格式不符；内容已保留，可检查后重试。'**
  String get lifeRejected;

  /// No description provided for @lifeRateLimited.
  ///
  /// In zh, this message translates to:
  /// **'电脑暂时限流，稍后自动重试。'**
  String get lifeRateLimited;

  /// No description provided for @lifeStorageError.
  ///
  /// In zh, this message translates to:
  /// **'读取或保存失败，请检查存储空间后重试。'**
  String get lifeStorageError;

  /// No description provided for @lifeOffline.
  ///
  /// In zh, this message translates to:
  /// **'暂时连不上电脑，已保存的内容将在恢复连接后重试。'**
  String get lifeOffline;

  /// No description provided for @lifeCaptureFailed.
  ///
  /// In zh, this message translates to:
  /// **'未能获取图片，请检查相机或相册权限后重试。'**
  String get lifeCaptureFailed;

  /// No description provided for @lifeUntitled.
  ///
  /// In zh, this message translates to:
  /// **'待整理记录'**
  String get lifeUntitled;

  /// No description provided for @lifeQueued.
  ///
  /// In zh, this message translates to:
  /// **'已存本机 · 等待同步'**
  String get lifeQueued;

  /// No description provided for @lifeDeleting.
  ///
  /// In zh, this message translates to:
  /// **'等待同步删除'**
  String get lifeDeleting;

  /// No description provided for @lifeRecognized.
  ///
  /// In zh, this message translates to:
  /// **'已识别 · 可校正'**
  String get lifeRecognized;

  /// No description provided for @lifeRecognitionFailed.
  ///
  /// In zh, this message translates to:
  /// **'电脑识别失败'**
  String get lifeRecognitionFailed;

  /// No description provided for @lifeRecognizing.
  ///
  /// In zh, this message translates to:
  /// **'已上传 · 等待电脑识别'**
  String get lifeRecognizing;

  /// No description provided for @lifeEdit.
  ///
  /// In zh, this message translates to:
  /// **'查看 / 校正'**
  String get lifeEdit;

  /// No description provided for @lifeAdd.
  ///
  /// In zh, this message translates to:
  /// **'新增生活记录'**
  String get lifeAdd;

  /// No description provided for @lifeDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除记录'**
  String get lifeDelete;

  /// No description provided for @lifeDeleteHelp.
  ///
  /// In zh, this message translates to:
  /// **'确认删除这条记录？未上传的记录会从本机移除；已上传的记录会排队请求电脑删除。'**
  String get lifeDeleteHelp;

  /// No description provided for @lifeAcceptServer.
  ///
  /// In zh, this message translates to:
  /// **'采用电脑版本'**
  String get lifeAcceptServer;

  /// No description provided for @lifeConflictHelp.
  ///
  /// In zh, this message translates to:
  /// **'将放弃这条记录尚未同步的本机修改，采用电脑返回的版本。可以先复制要保留的内容，之后再校正。'**
  String get lifeConflictHelp;

  /// No description provided for @lifeConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确认'**
  String get lifeConfirm;

  /// No description provided for @lifeCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get lifeCancel;

  /// No description provided for @lifeClose.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get lifeClose;

  /// No description provided for @lifeMore.
  ///
  /// In zh, this message translates to:
  /// **'加载更多'**
  String get lifeMore;

  /// No description provided for @lifeConsent.
  ///
  /// In zh, this message translates to:
  /// **'保存即同意将本图及记录上传到下方电脑节点，供识别、存储及已获授权的角色查询。离线时先保存在本机。'**
  String get lifeConsent;

  /// No description provided for @lifeCategory.
  ///
  /// In zh, this message translates to:
  /// **'分类'**
  String get lifeCategory;

  /// No description provided for @lifeDate.
  ///
  /// In zh, this message translates to:
  /// **'记录日期'**
  String get lifeDate;

  /// No description provided for @lifeRecordTitle.
  ///
  /// In zh, this message translates to:
  /// **'标题'**
  String get lifeRecordTitle;

  /// No description provided for @lifeNote.
  ///
  /// In zh, this message translates to:
  /// **'备注'**
  String get lifeNote;

  /// No description provided for @lifeItems.
  ///
  /// In zh, this message translates to:
  /// **'明细'**
  String get lifeItems;

  /// No description provided for @lifeItemName.
  ///
  /// In zh, this message translates to:
  /// **'名称'**
  String get lifeItemName;

  /// No description provided for @lifeQuantity.
  ///
  /// In zh, this message translates to:
  /// **'数量'**
  String get lifeQuantity;

  /// No description provided for @lifeUnit.
  ///
  /// In zh, this message translates to:
  /// **'单位'**
  String get lifeUnit;

  /// No description provided for @lifeAmount.
  ///
  /// In zh, this message translates to:
  /// **'金额'**
  String get lifeAmount;

  /// No description provided for @lifeCurrency.
  ///
  /// In zh, this message translates to:
  /// **'币种'**
  String get lifeCurrency;

  /// No description provided for @lifeRequired.
  ///
  /// In zh, this message translates to:
  /// **'请填写名称'**
  String get lifeRequired;

  /// No description provided for @lifeCurrencyRequired.
  ///
  /// In zh, this message translates to:
  /// **'填写金额时必须提供三字母币种'**
  String get lifeCurrencyRequired;

  /// No description provided for @lifeNumberInvalid.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效数字；数量必须大于零'**
  String get lifeNumberInvalid;

  /// No description provided for @lifeRemoveItem.
  ///
  /// In zh, this message translates to:
  /// **'移除此项'**
  String get lifeRemoveItem;

  /// No description provided for @lifeAddItem.
  ///
  /// In zh, this message translates to:
  /// **'添加明细'**
  String get lifeAddItem;

  /// No description provided for @lifeSaving.
  ///
  /// In zh, this message translates to:
  /// **'保存中…'**
  String get lifeSaving;

  /// No description provided for @lifeSave.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get lifeSave;

  /// No description provided for @appTitle.
  ///
  /// In zh, this message translates to:
  /// **'陪伴'**
  String get appTitle;

  /// No description provided for @appErrorTitle.
  ///
  /// In zh, this message translates to:
  /// **'页面出了点问题'**
  String get appErrorTitle;

  /// No description provided for @backHome.
  ///
  /// In zh, this message translates to:
  /// **'回到主界面'**
  String get backHome;

  /// No description provided for @retry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get retry;

  /// No description provided for @settingsTitle.
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get settingsTitle;

  /// No description provided for @settingsGeneralSection.
  ///
  /// In zh, this message translates to:
  /// **'通用'**
  String get settingsGeneralSection;

  /// No description provided for @settingsLanguageTitle.
  ///
  /// In zh, this message translates to:
  /// **'语言'**
  String get settingsLanguageTitle;

  /// No description provided for @settingsLanguageSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'切换后立即生效，并保存到本机'**
  String get settingsLanguageSubtitle;

  /// No description provided for @languageSystem.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get languageSystem;

  /// No description provided for @languageSimplifiedChinese.
  ///
  /// In zh, this message translates to:
  /// **'简体中文'**
  String get languageSimplifiedChinese;

  /// No description provided for @languageEnglish.
  ///
  /// In zh, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @settingsConnectionAccountSection.
  ///
  /// In zh, this message translates to:
  /// **'连接与账户'**
  String get settingsConnectionAccountSection;

  /// No description provided for @settingsAccessTokenTitle.
  ///
  /// In zh, this message translates to:
  /// **'访问 Token'**
  String get settingsAccessTokenTitle;

  /// No description provided for @settingsAccessTokenConfigured.
  ///
  /// In zh, this message translates to:
  /// **'已配置'**
  String get settingsAccessTokenConfigured;

  /// No description provided for @settingsAccessTokenMissing.
  ///
  /// In zh, this message translates to:
  /// **'尚未设置 · 连接后端前必须填写'**
  String get settingsAccessTokenMissing;

  /// No description provided for @settingsReplaceAction.
  ///
  /// In zh, this message translates to:
  /// **'更换'**
  String get settingsReplaceAction;

  /// No description provided for @settingsSetAction.
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get settingsSetAction;

  /// No description provided for @drawerClientSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'手机薄客户端 · 本机显示'**
  String get drawerClientSubtitle;

  /// No description provided for @drawerPagesSection.
  ///
  /// In zh, this message translates to:
  /// **'页面'**
  String get drawerPagesSection;

  /// No description provided for @drawerChatTitle.
  ///
  /// In zh, this message translates to:
  /// **'主对话'**
  String get drawerChatTitle;

  /// No description provided for @drawerChatSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'聊天窗口'**
  String get drawerChatSubtitle;

  /// No description provided for @drawerDreamTitle.
  ///
  /// In zh, this message translates to:
  /// **'梦境'**
  String get drawerDreamTitle;

  /// No description provided for @drawerDreamSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'独立的 Dream 对话'**
  String get drawerDreamSubtitle;

  /// No description provided for @drawerProfileTitle.
  ///
  /// In zh, this message translates to:
  /// **'角色资料'**
  String get drawerProfileTitle;

  /// No description provided for @drawerProfileSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'本机备注和头像'**
  String get drawerProfileSubtitle;

  /// No description provided for @drawerDiaryTitle.
  ///
  /// In zh, this message translates to:
  /// **'{name}的日记'**
  String drawerDiaryTitle(String name);

  /// No description provided for @drawerDiarySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'他写给自己的'**
  String get drawerDiarySubtitle;

  /// No description provided for @drawerActivityTitle.
  ///
  /// In zh, this message translates to:
  /// **'活动'**
  String get drawerActivityTitle;

  /// No description provided for @drawerActivitySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'看书 / 五子棋 / 国际象棋 / 梦境预构'**
  String get drawerActivitySubtitle;

  /// No description provided for @drawerGroupTitle.
  ///
  /// In zh, this message translates to:
  /// **'群聊'**
  String get drawerGroupTitle;

  /// No description provided for @drawerGroupSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'多角色一起聊'**
  String get drawerGroupSubtitle;

  /// No description provided for @drawerGrowthSection.
  ///
  /// In zh, this message translates to:
  /// **'养成'**
  String get drawerGrowthSection;

  /// No description provided for @drawerGardenTitle.
  ///
  /// In zh, this message translates to:
  /// **'状态花园'**
  String get drawerGardenTitle;

  /// No description provided for @drawerGardenSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'他今天的心境'**
  String get drawerGardenSubtitle;

  /// No description provided for @drawerSettingsTitle.
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get drawerSettingsTitle;

  /// No description provided for @drawerSettingsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'连接、通知、外观与对话配置'**
  String get drawerSettingsSubtitle;

  /// No description provided for @drawerVersionLabel.
  ///
  /// In zh, this message translates to:
  /// **'版本号 {version}'**
  String drawerVersionLabel(String version);

  /// No description provided for @drawerCurrent.
  ///
  /// In zh, this message translates to:
  /// **'当前'**
  String get drawerCurrent;

  /// No description provided for @presenceOnline.
  ///
  /// In zh, this message translates to:
  /// **'在场'**
  String get presenceOnline;

  /// No description provided for @presenceMobileOnline.
  ///
  /// In zh, this message translates to:
  /// **'手机端在线'**
  String get presenceMobileOnline;

  /// No description provided for @presenceReady.
  ///
  /// In zh, this message translates to:
  /// **'就绪'**
  String get presenceReady;

  /// No description provided for @presenceChatting.
  ///
  /// In zh, this message translates to:
  /// **'聊天'**
  String get presenceChatting;

  /// No description provided for @presenceNow.
  ///
  /// In zh, this message translates to:
  /// **'现在'**
  String get presenceNow;

  /// No description provided for @backTooltip.
  ///
  /// In zh, this message translates to:
  /// **'返回'**
  String get backTooltip;

  /// No description provided for @chatLoadingOlder.
  ///
  /// In zh, this message translates to:
  /// **'正在加载更早的对话…'**
  String get chatLoadingOlder;

  /// No description provided for @chatHiddenOlder.
  ///
  /// In zh, this message translates to:
  /// **'已折叠 {count} 条更早对话 · 上滑继续展开'**
  String chatHiddenOlder(int count);

  /// No description provided for @chatLoadingHistory.
  ///
  /// In zh, this message translates to:
  /// **'正在从后端读取聊天记录'**
  String get chatLoadingHistory;

  /// No description provided for @chatEmptyHistory.
  ///
  /// In zh, this message translates to:
  /// **'后端已连接 · 暂无聊天记录'**
  String get chatEmptyHistory;

  /// No description provided for @chatHistoryError.
  ///
  /// In zh, this message translates to:
  /// **'历史加载失败 · {error}'**
  String chatHistoryError(String error);

  /// No description provided for @chatWaitingReply.
  ///
  /// In zh, this message translates to:
  /// **'已送到后端 · 正在等他回话'**
  String get chatWaitingReply;

  /// No description provided for @chatBackendError.
  ///
  /// In zh, this message translates to:
  /// **'后端连接异常 · {error}'**
  String chatBackendError(String error);

  /// No description provided for @chatBackendStatus.
  ///
  /// In zh, this message translates to:
  /// **'后端已接入 · {emotion}'**
  String chatBackendStatus(String emotion);

  /// No description provided for @chatMobileReceived.
  ///
  /// In zh, this message translates to:
  /// **'已接收 {count} 条主动消息'**
  String chatMobileReceived(int count);

  /// No description provided for @chatTyping.
  ///
  /// In zh, this message translates to:
  /// **'正在输入'**
  String get chatTyping;

  /// No description provided for @chatRoleHim.
  ///
  /// In zh, this message translates to:
  /// **'他'**
  String get chatRoleHim;

  /// No description provided for @chatRoleYou.
  ///
  /// In zh, this message translates to:
  /// **'我'**
  String get chatRoleYou;

  /// No description provided for @chatFlowEmptyHint.
  ///
  /// In zh, this message translates to:
  /// **'还没有消息记录。在下面输入，开始对话。'**
  String get chatFlowEmptyHint;

  /// No description provided for @chatQuoteReplyAction.
  ///
  /// In zh, this message translates to:
  /// **'引用回复'**
  String get chatQuoteReplyAction;

  /// No description provided for @reasoningFoldTitle.
  ///
  /// In zh, this message translates to:
  /// **'思考过程'**
  String get reasoningFoldTitle;

  /// No description provided for @chatTodayDivider.
  ///
  /// In zh, this message translates to:
  /// **'今天'**
  String get chatTodayDivider;

  /// No description provided for @chatYesterdayDivider.
  ///
  /// In zh, this message translates to:
  /// **'昨天'**
  String get chatYesterdayDivider;

  /// No description provided for @chatReplyTo.
  ///
  /// In zh, this message translates to:
  /// **'回复 {name}'**
  String chatReplyTo(Object name);

  /// No description provided for @chatRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get chatRetry;

  /// No description provided for @chatConfirming.
  ///
  /// In zh, this message translates to:
  /// **'确认中'**
  String get chatConfirming;

  /// No description provided for @chatOutboxQueued.
  ///
  /// In zh, this message translates to:
  /// **'本机排队中'**
  String get chatOutboxQueued;

  /// No description provided for @chatOutboxSending.
  ///
  /// In zh, this message translates to:
  /// **'发送中…'**
  String get chatOutboxSending;

  /// No description provided for @chatOutboxUnknown.
  ///
  /// In zh, this message translates to:
  /// **'投递结果未知'**
  String get chatOutboxUnknown;

  /// No description provided for @chatOutboxBlocked.
  ///
  /// In zh, this message translates to:
  /// **'投递受阻'**
  String get chatOutboxBlocked;

  /// No description provided for @chatOutboxCheck.
  ///
  /// In zh, this message translates to:
  /// **'查询投递结果'**
  String get chatOutboxCheck;

  /// No description provided for @chatHideLocal.
  ///
  /// In zh, this message translates to:
  /// **'从本机移除'**
  String get chatHideLocal;

  /// No description provided for @chatHideLocalHint.
  ///
  /// In zh, this message translates to:
  /// **'这条消息将从本机对话中隐藏，服务器记录会保留。'**
  String get chatHideLocalHint;

  /// No description provided for @chatUnanswered.
  ///
  /// In zh, this message translates to:
  /// **'暂无回复'**
  String get chatUnanswered;

  /// No description provided for @chatOutboxRemove.
  ///
  /// In zh, this message translates to:
  /// **'移出本机队列'**
  String get chatOutboxRemove;

  /// No description provided for @chatOutboxRemoveDetail.
  ///
  /// In zh, this message translates to:
  /// **'移除后会继续发送后续消息。服务器已经收到的消息仍可能出现在历史中。'**
  String get chatOutboxRemoveDetail;

  /// No description provided for @chatOutboxStorageError.
  ///
  /// In zh, this message translates to:
  /// **'无法更新本机投递队列。请检查存储后刷新。'**
  String get chatOutboxStorageError;

  /// No description provided for @chatOutboxCorrupt.
  ///
  /// In zh, this message translates to:
  /// **'部分本机投递记录无法读取。'**
  String get chatOutboxCorrupt;

  /// No description provided for @chatSendFailed.
  ///
  /// In zh, this message translates to:
  /// **'发送失败'**
  String get chatSendFailed;

  /// No description provided for @chatSendFailedRetry.
  ///
  /// In zh, this message translates to:
  /// **'发送失败，点击重新发送'**
  String get chatSendFailedRetry;

  /// No description provided for @chatUnreadCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 条未读'**
  String chatUnreadCount(Object count);

  /// No description provided for @chatVoiceHint.
  ///
  /// In zh, this message translates to:
  /// **'按住说话，松手填入'**
  String get chatVoiceHint;

  /// No description provided for @chatVoiceCancelled.
  ///
  /// In zh, this message translates to:
  /// **'已取消'**
  String get chatVoiceCancelled;

  /// No description provided for @voiceRecordingActive.
  ///
  /// In zh, this message translates to:
  /// **'正在录音，请先松手'**
  String get voiceRecordingActive;

  /// No description provided for @voicePermissionDenied.
  ///
  /// In zh, this message translates to:
  /// **'麦克风权限未开启'**
  String get voicePermissionDenied;

  /// No description provided for @voiceStartFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法开始录音'**
  String get voiceStartFailed;

  /// No description provided for @voiceNotActive.
  ///
  /// In zh, this message translates to:
  /// **'当前没有正在进行的录音'**
  String get voiceNotActive;

  /// No description provided for @voiceRecordingFailed.
  ///
  /// In zh, this message translates to:
  /// **'录音失败'**
  String get voiceRecordingFailed;

  /// No description provided for @voiceCredentialRequired.
  ///
  /// In zh, this message translates to:
  /// **'语音转写需要先配置访问凭证'**
  String get voiceCredentialRequired;

  /// No description provided for @voiceTranscriptionFailed.
  ///
  /// In zh, this message translates to:
  /// **'语音转写失败'**
  String get voiceTranscriptionFailed;

  /// No description provided for @voiceSessionChanged.
  ///
  /// In zh, this message translates to:
  /// **'当前对话已变化，请重新录音'**
  String get voiceSessionChanged;

  /// No description provided for @drawerTooltip.
  ///
  /// In zh, this message translates to:
  /// **'抽屉'**
  String get drawerTooltip;

  /// No description provided for @preferencesTooltip.
  ///
  /// In zh, this message translates to:
  /// **'偏好'**
  String get preferencesTooltip;

  /// No description provided for @switchToLightTooltip.
  ///
  /// In zh, this message translates to:
  /// **'切到白天'**
  String get switchToLightTooltip;

  /// No description provided for @switchToDarkTooltip.
  ///
  /// In zh, this message translates to:
  /// **'切到夜里'**
  String get switchToDarkTooltip;

  /// No description provided for @copyAction.
  ///
  /// In zh, this message translates to:
  /// **'复制'**
  String get copyAction;

  /// No description provided for @selectAllAction.
  ///
  /// In zh, this message translates to:
  /// **'全选'**
  String get selectAllAction;

  /// No description provided for @replyAction.
  ///
  /// In zh, this message translates to:
  /// **'回复'**
  String get replyAction;

  /// No description provided for @cancelReplyTooltip.
  ///
  /// In zh, this message translates to:
  /// **'取消回复'**
  String get cancelReplyTooltip;

  /// No description provided for @imageAttachment.
  ///
  /// In zh, this message translates to:
  /// **'图片附件'**
  String get imageAttachment;

  /// No description provided for @imageUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'图片暂不可用'**
  String get imageUnavailable;

  /// No description provided for @stickerLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'表情包加载失败'**
  String get stickerLoadFailed;

  /// No description provided for @fileAttachment.
  ///
  /// In zh, this message translates to:
  /// **'文件附件'**
  String get fileAttachment;

  /// No description provided for @composerPlaceholder.
  ///
  /// In zh, this message translates to:
  /// **'对他说些什么…'**
  String get composerPlaceholder;

  /// No description provided for @composerPlaceholderNamed.
  ///
  /// In zh, this message translates to:
  /// **'想对{name}说些什么…'**
  String composerPlaceholderNamed(String name);

  /// No description provided for @attachmentTooltip.
  ///
  /// In zh, this message translates to:
  /// **'附件'**
  String get attachmentTooltip;

  /// No description provided for @releaseToSendTooltip.
  ///
  /// In zh, this message translates to:
  /// **'松开发送'**
  String get releaseToSendTooltip;

  /// No description provided for @holdToTalkTooltip.
  ///
  /// In zh, this message translates to:
  /// **'长按说话'**
  String get holdToTalkTooltip;

  /// No description provided for @waitAction.
  ///
  /// In zh, this message translates to:
  /// **'等待'**
  String get waitAction;

  /// No description provided for @sendAction.
  ///
  /// In zh, this message translates to:
  /// **'寄出'**
  String get sendAction;

  /// No description provided for @characterCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 字'**
  String characterCount(int count);

  /// No description provided for @settingsBackendNodeTitle.
  ///
  /// In zh, this message translates to:
  /// **'后端节点与用户 ID'**
  String get settingsBackendNodeTitle;

  /// No description provided for @settingsBackendNodeSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'{baseUrl} · 用户 {userId}'**
  String settingsBackendNodeSubtitle(String baseUrl, String userId);

  /// No description provided for @settingsEditBackendTooltip.
  ///
  /// In zh, this message translates to:
  /// **'修改后端地址'**
  String get settingsEditBackendTooltip;

  /// No description provided for @settingsRelayTitle.
  ///
  /// In zh, this message translates to:
  /// **'推送中继 ntfy'**
  String get settingsRelayTitle;

  /// No description provided for @settingsRelaySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'配置后台推送连接'**
  String get settingsRelaySubtitle;

  /// No description provided for @settingsEditRelayTooltip.
  ///
  /// In zh, this message translates to:
  /// **'修改中继地址'**
  String get settingsEditRelayTooltip;

  /// No description provided for @settingsNotificationsSection.
  ///
  /// In zh, this message translates to:
  /// **'通知与主动性'**
  String get settingsNotificationsSection;

  /// No description provided for @settingsBackgroundNotificationsTitle.
  ///
  /// In zh, this message translates to:
  /// **'兼容接收'**
  String get settingsBackgroundNotificationsTitle;

  /// No description provided for @settingsBackgroundNotificationsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'开启后会显示一条常驻通知'**
  String get settingsBackgroundNotificationsSubtitle;

  /// No description provided for @settingsAppearanceSection.
  ///
  /// In zh, this message translates to:
  /// **'外观与显示'**
  String get settingsAppearanceSection;

  /// No description provided for @settingsProfileTitle.
  ///
  /// In zh, this message translates to:
  /// **'角色资料'**
  String get settingsProfileTitle;

  /// No description provided for @settingsProfileSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'本机备注和头像 · 资料页有完整说明'**
  String get settingsProfileSubtitle;

  /// No description provided for @settingsOpenProfileTooltip.
  ///
  /// In zh, this message translates to:
  /// **'打开角色资料页'**
  String get settingsOpenProfileTooltip;

  /// No description provided for @settingsEditProfileNameTooltip.
  ///
  /// In zh, this message translates to:
  /// **'设置本机备注名'**
  String get settingsEditProfileNameTooltip;

  /// No description provided for @settingsImportAvatarTooltip.
  ///
  /// In zh, this message translates to:
  /// **'导入并裁切头像'**
  String get settingsImportAvatarTooltip;

  /// No description provided for @settingsResetAvatarTooltip.
  ///
  /// In zh, this message translates to:
  /// **'恢复默认头像'**
  String get settingsResetAvatarTooltip;

  /// No description provided for @settingsThemeTitle.
  ///
  /// In zh, this message translates to:
  /// **'外观主题'**
  String get settingsThemeTitle;

  /// No description provided for @settingsThemeBuiltInSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'信纸 · 夜间 · {count} 个颜色预设'**
  String settingsThemeBuiltInSubtitle(int count);

  /// No description provided for @settingsThemePresetSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'当前：{name} · 共 {count} 个预设'**
  String settingsThemePresetSubtitle(String name, int count);

  /// No description provided for @themePaper.
  ///
  /// In zh, this message translates to:
  /// **'信纸'**
  String get themePaper;

  /// No description provided for @themeNight.
  ///
  /// In zh, this message translates to:
  /// **'夜间'**
  String get themeNight;

  /// No description provided for @settingsColorPresets.
  ///
  /// In zh, this message translates to:
  /// **'颜色预设 ({count})'**
  String settingsColorPresets(int count);

  /// No description provided for @settingsInfoStripTitle.
  ///
  /// In zh, this message translates to:
  /// **'对话信息栏'**
  String get settingsInfoStripTitle;

  /// No description provided for @settingsInfoStripSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'控制主页整块深绿色状态区'**
  String get settingsInfoStripSubtitle;

  /// No description provided for @settingsFontSizeTitle.
  ///
  /// In zh, this message translates to:
  /// **'正文字号'**
  String get settingsFontSizeTitle;

  /// No description provided for @settingsFontSizeSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'{size}px · 影响气泡和正文段落'**
  String settingsFontSizeSubtitle(int size);

  /// No description provided for @settingsShowAvatarTitle.
  ///
  /// In zh, this message translates to:
  /// **'显示我的头像'**
  String get settingsShowAvatarTitle;

  /// No description provided for @settingsShowAvatarSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'对话气泡右侧也放小头像'**
  String get settingsShowAvatarSubtitle;

  /// No description provided for @settingsProactiveRateTitle.
  ///
  /// In zh, this message translates to:
  /// **'主动消息频率'**
  String get settingsProactiveRateTitle;

  /// No description provided for @settingsProactiveRateSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'控制后台主动提醒的大致密度'**
  String get settingsProactiveRateSubtitle;

  /// No description provided for @rateLow.
  ///
  /// In zh, this message translates to:
  /// **'少'**
  String get rateLow;

  /// No description provided for @rateMedium.
  ///
  /// In zh, this message translates to:
  /// **'适中'**
  String get rateMedium;

  /// No description provided for @rateHigh.
  ///
  /// In zh, this message translates to:
  /// **'多'**
  String get rateHigh;

  /// No description provided for @settingsNightSilentTitle.
  ///
  /// In zh, this message translates to:
  /// **'夜深时段静音'**
  String get settingsNightSilentTitle;

  /// No description provided for @settingsNightSilentSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'他在 23:30 到 06:30 不主动找你'**
  String get settingsNightSilentSubtitle;

  /// No description provided for @settingsChatContentSection.
  ///
  /// In zh, this message translates to:
  /// **'对话内容配置'**
  String get settingsChatContentSection;

  /// No description provided for @settingsChatLorebookTitle.
  ///
  /// In zh, this message translates to:
  /// **'Chat 世界书'**
  String get settingsChatLorebookTitle;

  /// No description provided for @settingsChatLorebookSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'Reality 对话当前启用项 · 多选与启停，不提供编辑'**
  String get settingsChatLorebookSubtitle;

  /// No description provided for @settingsChatJailbreakTitle.
  ///
  /// In zh, this message translates to:
  /// **'Chat 破限'**
  String get settingsChatJailbreakTitle;

  /// No description provided for @settingsChatJailbreakSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'Reality 当前启用项 · 多选与启停，不提供编辑'**
  String get settingsChatJailbreakSubtitle;

  /// No description provided for @settingsDreamLorebookTitle.
  ///
  /// In zh, this message translates to:
  /// **'Dream 世界书'**
  String get settingsDreamLorebookTitle;

  /// No description provided for @settingsDreamLorebookSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'Dream 独立 Lorebook 开关'**
  String get settingsDreamLorebookSubtitle;

  /// No description provided for @settingsDreamWorldTitle.
  ///
  /// In zh, this message translates to:
  /// **'Dream 世界层'**
  String get settingsDreamWorldTitle;

  /// No description provided for @settingsDreamWorldSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'下一次入梦时使用'**
  String get settingsDreamWorldSubtitle;

  /// No description provided for @dreamWorldRealityDerived.
  ///
  /// In zh, this message translates to:
  /// **'现实派生'**
  String get dreamWorldRealityDerived;

  /// No description provided for @dreamWorldAbo.
  ///
  /// In zh, this message translates to:
  /// **'ABO'**
  String get dreamWorldAbo;

  /// No description provided for @dreamWorldVampire.
  ///
  /// In zh, this message translates to:
  /// **'吸血鬼'**
  String get dreamWorldVampire;

  /// No description provided for @dreamWorldCat.
  ///
  /// In zh, this message translates to:
  /// **'猫'**
  String get dreamWorldCat;

  /// No description provided for @dreamWorldFlowerBud.
  ///
  /// In zh, this message translates to:
  /// **'花苞'**
  String get dreamWorldFlowerBud;

  /// No description provided for @customOption.
  ///
  /// In zh, this message translates to:
  /// **'自定义'**
  String get customOption;

  /// No description provided for @settingsDreamJailbreakTitle.
  ///
  /// In zh, this message translates to:
  /// **'Dream 破限'**
  String get settingsDreamJailbreakTitle;

  /// No description provided for @settingsDreamJailbreakSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'Dream 独立 D0 预设'**
  String get settingsDreamJailbreakSubtitle;

  /// No description provided for @defaultOption.
  ///
  /// In zh, this message translates to:
  /// **'默认'**
  String get defaultOption;

  /// No description provided for @settingsBackendSaveError.
  ///
  /// In zh, this message translates to:
  /// **'后端设置读取/保存失败：{error}'**
  String settingsBackendSaveError(String error);

  /// No description provided for @settingsDiagnosticsSection.
  ///
  /// In zh, this message translates to:
  /// **'诊断'**
  String get settingsDiagnosticsSection;

  /// No description provided for @settingsCapabilitiesTitle.
  ///
  /// In zh, this message translates to:
  /// **'能力检查'**
  String get settingsCapabilitiesTitle;

  /// No description provided for @settingsCapabilitiesSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'权限状态、后端连通、中继与同步状态'**
  String get settingsCapabilitiesSubtitle;

  /// No description provided for @openAction.
  ///
  /// In zh, this message translates to:
  /// **'打开'**
  String get openAction;

  /// No description provided for @settingsThinClientNotice.
  ///
  /// In zh, this message translates to:
  /// **'手机端负责聊天、通知、悬浮窗和本机显示；人格、记忆与调度仍由后端维护。'**
  String get settingsThinClientNotice;

  /// No description provided for @localDeviceLabel.
  ///
  /// In zh, this message translates to:
  /// **'本机'**
  String get localDeviceLabel;

  /// No description provided for @refreshAction.
  ///
  /// In zh, this message translates to:
  /// **'刷新'**
  String get refreshAction;

  /// No description provided for @loadingAction.
  ///
  /// In zh, this message translates to:
  /// **'正在读取…'**
  String get loadingAction;

  /// No description provided for @profileTitle.
  ///
  /// In zh, this message translates to:
  /// **'角色资料'**
  String get profileTitle;

  /// No description provided for @profileEyebrow.
  ///
  /// In zh, this message translates to:
  /// **'{name} · 本机显示'**
  String profileEyebrow(String name);

  /// No description provided for @profileAvatarConfigured.
  ///
  /// In zh, this message translates to:
  /// **'本机头像已设置'**
  String get profileAvatarConfigured;

  /// No description provided for @profileAvatarDefault.
  ///
  /// In zh, this message translates to:
  /// **'使用默认字母头像'**
  String get profileAvatarDefault;

  /// No description provided for @profileNameAction.
  ///
  /// In zh, this message translates to:
  /// **'备注名'**
  String get profileNameAction;

  /// No description provided for @profileAvatarAction.
  ///
  /// In zh, this message translates to:
  /// **'头像'**
  String get profileAvatarAction;

  /// No description provided for @profileDefaultAction.
  ///
  /// In zh, this message translates to:
  /// **'默认'**
  String get profileDefaultAction;

  /// No description provided for @profileNowSection.
  ///
  /// In zh, this message translates to:
  /// **'此刻'**
  String get profileNowSection;

  /// No description provided for @profileNoActivity.
  ///
  /// In zh, this message translates to:
  /// **'暂时没有特别的动向'**
  String get profileNoActivity;

  /// No description provided for @profileStatusUpdating.
  ///
  /// In zh, this message translates to:
  /// **'正在刷新状态…'**
  String get profileStatusUpdating;

  /// No description provided for @profileStatusLastUpdated.
  ///
  /// In zh, this message translates to:
  /// **'最后成功更新：{time}'**
  String profileStatusLastUpdated(String time);

  /// No description provided for @profileStatusLoadError.
  ///
  /// In zh, this message translates to:
  /// **'状态刷新失败，正在显示上次成功值：{error}'**
  String profileStatusLoadError(String error);

  /// No description provided for @profileMoodStatus.
  ///
  /// In zh, this message translates to:
  /// **'心情：{label}（{percent}%）'**
  String profileMoodStatus(String label, int percent);

  /// No description provided for @profileLocalNameTitle.
  ///
  /// In zh, this message translates to:
  /// **'本机备注名'**
  String get profileLocalNameTitle;

  /// No description provided for @profileDefaultCharacterName.
  ///
  /// In zh, this message translates to:
  /// **'默认角色名'**
  String get profileDefaultCharacterName;

  /// No description provided for @profileLocalNameBody.
  ///
  /// In zh, this message translates to:
  /// **'只影响这台手机里的显示：顶部栏、抽屉、偏好页和 HIM 聊天气泡。不会写回后端，也不会改核心人格配置。'**
  String get profileLocalNameBody;

  /// No description provided for @profileAvatarScopeTitle.
  ///
  /// In zh, this message translates to:
  /// **'头像作用域'**
  String get profileAvatarScopeTitle;

  /// No description provided for @profileDefaultAvatar.
  ///
  /// In zh, this message translates to:
  /// **'默认头像'**
  String get profileDefaultAvatar;

  /// No description provided for @profileAvatarScopeBody.
  ///
  /// In zh, this message translates to:
  /// **'头像保存在 App 私有目录，只作为手机端本地头像源。当前不会上传到后端，也不会同步到桌宠或其他客户端。'**
  String get profileAvatarScopeBody;

  /// No description provided for @profileRealityCardTitle.
  ///
  /// In zh, this message translates to:
  /// **'Reality 角色卡'**
  String get profileRealityCardTitle;

  /// No description provided for @profileRealityCardBody.
  ///
  /// In zh, this message translates to:
  /// **'本机会话角色按节点与用户隔离；切换只影响本机，不会改其他设备或管理面的 active 角色。对话、上传、历史和媒体走服务端签发的固定会话。'**
  String get profileRealityCardBody;

  /// No description provided for @sessionOwnerUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'请联系管理员配置服务端主账号。'**
  String get sessionOwnerUnavailable;

  /// No description provided for @sessionScopeUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'当前服务端不支持固定会话角色，无法按本机选择发送。'**
  String get sessionScopeUnsupported;

  /// No description provided for @sessionCharacterUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'所选角色当前不可用。'**
  String get sessionCharacterUnavailable;

  /// No description provided for @sessionCharacterRevoked.
  ///
  /// In zh, this message translates to:
  /// **'所选角色授权已撤销。'**
  String get sessionCharacterRevoked;

  /// No description provided for @sessionExpired.
  ///
  /// In zh, this message translates to:
  /// **'固定会话已过期，请重新选择角色后再发送。'**
  String get sessionExpired;

  /// No description provided for @sessionRequestInFlight.
  ///
  /// In zh, this message translates to:
  /// **'同一请求仍在处理中，请稍候，不要当作新回合重发。'**
  String get sessionRequestInFlight;

  /// No description provided for @sessionRequestUnknown.
  ///
  /// In zh, this message translates to:
  /// **'上次请求结果未知，请先核对历史，不要换 ID 重发。'**
  String get sessionRequestUnknown;

  /// No description provided for @profileCurrentCardLabel.
  ///
  /// In zh, this message translates to:
  /// **'本机会话角色'**
  String get profileCurrentCardLabel;

  /// No description provided for @profileLoadCards.
  ///
  /// In zh, this message translates to:
  /// **'读取角色卡'**
  String get profileLoadCards;

  /// No description provided for @profileSyncBoundaryTitle.
  ///
  /// In zh, this message translates to:
  /// **'同步边界'**
  String get profileSyncBoundaryTitle;

  /// No description provided for @profileSyncBoundaryValue.
  ///
  /// In zh, this message translates to:
  /// **'手机端覆盖显示'**
  String get profileSyncBoundaryValue;

  /// No description provided for @profileSyncBoundaryBody.
  ///
  /// In zh, this message translates to:
  /// **'后续如果要同步备注名到后端，建议单独做确认按钮；现在资料页保持轻客户端边界，避免误改核心配置。'**
  String get profileSyncBoundaryBody;

  /// No description provided for @profileDisplayLocationTitle.
  ///
  /// In zh, this message translates to:
  /// **'显示位置'**
  String get profileDisplayLocationTitle;

  /// No description provided for @profileDisplayLocationValue.
  ///
  /// In zh, this message translates to:
  /// **'UI 已跟随'**
  String get profileDisplayLocationValue;

  /// No description provided for @profileDisplayLocationBody.
  ///
  /// In zh, this message translates to:
  /// **'顶部栏、抽屉、偏好页和{name}消息头像都会读取这份本机资料。用户自己的头像设置仍独立处理。'**
  String profileDisplayLocationBody(String name);

  /// No description provided for @profileFooterNotice.
  ///
  /// In zh, this message translates to:
  /// **'这页只管理手机薄客户端的外观身份。{name}的核心人格、记忆和调度仍然以后端为准。'**
  String profileFooterNotice(String name);

  /// No description provided for @activityTitle.
  ///
  /// In zh, this message translates to:
  /// **'活动'**
  String get activityTitle;

  /// No description provided for @activityEyebrow.
  ///
  /// In zh, this message translates to:
  /// **'和他一起做点什么'**
  String get activityEyebrow;

  /// No description provided for @activityReadingTitle.
  ///
  /// In zh, this message translates to:
  /// **'一起看书'**
  String get activityReadingTitle;

  /// No description provided for @activityReadingSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'上传 PDF，翻页时聊两句'**
  String get activityReadingSubtitle;

  /// No description provided for @activityGomokuTitle.
  ///
  /// In zh, this message translates to:
  /// **'五子棋'**
  String get activityGomokuTitle;

  /// No description provided for @activityGomokuSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'对战角色 AI，触屏落子'**
  String get activityGomokuSubtitle;

  /// No description provided for @activityChessTitle.
  ///
  /// In zh, this message translates to:
  /// **'国际象棋'**
  String get activityChessTitle;

  /// No description provided for @activityChessSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'对战角色 AI'**
  String get activityChessSubtitle;

  /// No description provided for @activityDreamBuildTitle.
  ///
  /// In zh, this message translates to:
  /// **'梦境预构'**
  String get activityDreamBuildTitle;

  /// No description provided for @activityDreamBuildSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'出发前先聊聊今晚想做什么梦'**
  String get activityDreamBuildSubtitle;

  /// No description provided for @activityChatPrompt.
  ///
  /// In zh, this message translates to:
  /// **'说点什么，聊聊现在的进展'**
  String get activityChatPrompt;

  /// No description provided for @saySomethingHint.
  ///
  /// In zh, this message translates to:
  /// **'说点什么…'**
  String get saySomethingHint;

  /// No description provided for @sendFailedMessage.
  ///
  /// In zh, this message translates to:
  /// **'（发送失败：{error}）'**
  String sendFailedMessage(String error);

  /// No description provided for @endAction.
  ///
  /// In zh, this message translates to:
  /// **'结束'**
  String get endAction;

  /// No description provided for @dreamBuildIntro.
  ///
  /// In zh, this message translates to:
  /// **'还没开始预构梦境。开始后可以先跟他聊聊今晚想梦到什么，结束时会把这段对话浓缩成一个种子，供入梦时参考。'**
  String get dreamBuildIntro;

  /// No description provided for @dreamBuildStart.
  ///
  /// In zh, this message translates to:
  /// **'开始预构'**
  String get dreamBuildStart;

  /// No description provided for @dreamBuildChatTitle.
  ///
  /// In zh, this message translates to:
  /// **'预构对话'**
  String get dreamBuildChatTitle;

  /// No description provided for @openChatAction.
  ///
  /// In zh, this message translates to:
  /// **'打开对话'**
  String get openChatAction;

  /// No description provided for @diaryAllFilter.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get diaryAllFilter;

  /// No description provided for @diaryTitle.
  ///
  /// In zh, this message translates to:
  /// **'日记'**
  String get diaryTitle;

  /// No description provided for @diaryEyebrow.
  ///
  /// In zh, this message translates to:
  /// **'{name} · 私写'**
  String diaryEyebrow(String name);

  /// No description provided for @syncingStatus.
  ///
  /// In zh, this message translates to:
  /// **'同步中'**
  String get syncingStatus;

  /// No description provided for @syncedStatus.
  ///
  /// In zh, this message translates to:
  /// **'已同步'**
  String get syncedStatus;

  /// No description provided for @diarySearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索 · 关键词 / 日期 / 心情'**
  String get diarySearchHint;

  /// No description provided for @retryAction.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get retryAction;

  /// No description provided for @diaryLoadingList.
  ///
  /// In zh, this message translates to:
  /// **'正在从后端读取日记列表…'**
  String get diaryLoadingList;

  /// No description provided for @diaryEmpty.
  ///
  /// In zh, this message translates to:
  /// **'他还没开始写日记。'**
  String get diaryEmpty;

  /// No description provided for @diaryNoResults.
  ///
  /// In zh, this message translates to:
  /// **'找不到对应的日记。'**
  String get diaryNoResults;

  /// No description provided for @diaryRecentRefreshError.
  ///
  /// In zh, this message translates to:
  /// **'最近刷新失败：{error}'**
  String diaryRecentRefreshError(String error);

  /// No description provided for @diaryOpenToLoad.
  ///
  /// In zh, this message translates to:
  /// **'点开条目后再读取正文。'**
  String get diaryOpenToLoad;

  /// No description provided for @diaryTapToLoad.
  ///
  /// In zh, this message translates to:
  /// **'点击读取正文'**
  String get diaryTapToLoad;

  /// No description provided for @loadingStatus.
  ///
  /// In zh, this message translates to:
  /// **'加载中…'**
  String get loadingStatus;

  /// No description provided for @noData.
  ///
  /// In zh, this message translates to:
  /// **'无数据'**
  String get noData;

  /// No description provided for @loadFailedMessage.
  ///
  /// In zh, this message translates to:
  /// **'加载失败：{error}'**
  String loadFailedMessage(String error);

  /// No description provided for @gardenTitle.
  ///
  /// In zh, this message translates to:
  /// **'陪伴花园'**
  String get gardenTitle;

  /// No description provided for @gardenEyebrow.
  ///
  /// In zh, this message translates to:
  /// **'{name} · 状态花园'**
  String gardenEyebrow(String name);

  /// No description provided for @gardenShortTitle.
  ///
  /// In zh, this message translates to:
  /// **'花园'**
  String get gardenShortTitle;

  /// No description provided for @gardenLoadingDescription.
  ///
  /// In zh, this message translates to:
  /// **'正在读取后端花园状态。'**
  String get gardenLoadingDescription;

  /// No description provided for @gardenErrorDescription.
  ///
  /// In zh, this message translates to:
  /// **'花园同步失败，稍后可以重新刷新。'**
  String get gardenErrorDescription;

  /// No description provided for @gardenLoadedDescription.
  ///
  /// In zh, this message translates to:
  /// **'已读取后端花园状态。它在你不看的时候，也在生长。'**
  String get gardenLoadedDescription;

  /// No description provided for @gardenNotLoadedDescription.
  ///
  /// In zh, this message translates to:
  /// **'还没有读取到后端花园状态。'**
  String get gardenNotLoadedDescription;

  /// No description provided for @gardenDominantMood.
  ///
  /// In zh, this message translates to:
  /// **'他现在 · 主导心境'**
  String get gardenDominantMood;

  /// No description provided for @waitingStatus.
  ///
  /// In zh, this message translates to:
  /// **'等待'**
  String get waitingStatus;

  /// No description provided for @gardenWaitingData.
  ///
  /// In zh, this message translates to:
  /// **'等待后端花园数据'**
  String get gardenWaitingData;

  /// No description provided for @gardenSyncing.
  ///
  /// In zh, this message translates to:
  /// **'正在同步花园'**
  String get gardenSyncing;

  /// No description provided for @syncFailedStatus.
  ///
  /// In zh, this message translates to:
  /// **'同步失败'**
  String get syncFailedStatus;

  /// No description provided for @gardenAutoRefresh.
  ///
  /// In zh, this message translates to:
  /// **'后端 · 每 30 秒自动刷新'**
  String get gardenAutoRefresh;

  /// No description provided for @notSyncedStatus.
  ///
  /// In zh, this message translates to:
  /// **'尚未同步'**
  String get notSyncedStatus;

  /// No description provided for @gardenRefreshTooltip.
  ///
  /// In zh, this message translates to:
  /// **'刷新花园'**
  String get gardenRefreshTooltip;

  /// No description provided for @gardenSyncingMessage.
  ///
  /// In zh, this message translates to:
  /// **'正在同步花园…'**
  String get gardenSyncingMessage;

  /// No description provided for @gardenEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无花园数据'**
  String get gardenEmpty;

  /// No description provided for @gardenWaitingSlot.
  ///
  /// In zh, this message translates to:
  /// **'等待后端返回花园槽位。'**
  String get gardenWaitingSlot;

  /// No description provided for @gardenStageSummary.
  ///
  /// In zh, this message translates to:
  /// **'{mood} 槽位最接近下一阶段 · {percent}% · 收获 {harvest} · 花瓶 {vase}'**
  String gardenStageSummary(
    String mood,
    int percent,
    String harvest,
    String vase,
  );

  /// No description provided for @dreamHeaderTitle.
  ///
  /// In zh, this message translates to:
  /// **'梦 · {name}'**
  String dreamHeaderTitle(String name);

  /// No description provided for @dreamInProgress.
  ///
  /// In zh, this message translates to:
  /// **'进行中'**
  String get dreamInProgress;

  /// No description provided for @dreamBook.
  ///
  /// In zh, this message translates to:
  /// **'梦册'**
  String get dreamBook;

  /// No description provided for @dreamBookEmpty.
  ///
  /// In zh, this message translates to:
  /// **'梦册还是空的'**
  String get dreamBookEmpty;

  /// No description provided for @dreamBookFailed.
  ///
  /// In zh, this message translates to:
  /// **'没能翻开这一页'**
  String get dreamBookFailed;

  /// No description provided for @dreamBookPartial.
  ///
  /// In zh, this message translates to:
  /// **'这场梦只留下了部分片段。'**
  String get dreamBookPartial;

  /// No description provided for @dreamBookMore.
  ///
  /// In zh, this message translates to:
  /// **'更早的梦'**
  String get dreamBookMore;

  /// No description provided for @dreamClosing.
  ///
  /// In zh, this message translates to:
  /// **'正在收尾，暂时不能开始新梦。'**
  String get dreamClosing;

  /// No description provided for @dreamNotSaved.
  ///
  /// In zh, this message translates to:
  /// **'梦已结束，但没能存进梦册。'**
  String get dreamNotSaved;

  /// No description provided for @dreamNetworkRetry.
  ///
  /// In zh, this message translates to:
  /// **'暂时连不上，请重试。'**
  String get dreamNetworkRetry;

  /// No description provided for @dreamReturn.
  ///
  /// In zh, this message translates to:
  /// **'返回'**
  String get dreamReturn;

  /// No description provided for @dreamStory.
  ///
  /// In zh, this message translates to:
  /// **'一场梦'**
  String get dreamStory;

  /// No description provided for @dreamFreeEntry.
  ///
  /// In zh, this message translates to:
  /// **'自由入梦'**
  String get dreamFreeEntry;

  /// No description provided for @dreamBookMe.
  ///
  /// In zh, this message translates to:
  /// **'我'**
  String get dreamBookMe;

  /// No description provided for @dreamBookOther.
  ///
  /// In zh, this message translates to:
  /// **'梦中人'**
  String get dreamBookOther;

  /// No description provided for @dreamLastPage.
  ///
  /// In zh, this message translates to:
  /// **'这场梦已结束'**
  String get dreamLastPage;

  /// No description provided for @dreamReady.
  ///
  /// In zh, this message translates to:
  /// **'DREAM · READY'**
  String get dreamReady;

  /// No description provided for @dreamWakeAction.
  ///
  /// In zh, this message translates to:
  /// **'醒来'**
  String get dreamWakeAction;

  /// No description provided for @dreamConnectionError.
  ///
  /// In zh, this message translates to:
  /// **'梦境连接异常 · {error}'**
  String dreamConnectionError(String error);

  /// No description provided for @dreamResponding.
  ///
  /// In zh, this message translates to:
  /// **'梦在回应'**
  String get dreamResponding;

  /// No description provided for @dreamStability.
  ///
  /// In zh, this message translates to:
  /// **'稳定度'**
  String get dreamStability;

  /// No description provided for @dreamDepth.
  ///
  /// In zh, this message translates to:
  /// **'深度'**
  String get dreamDepth;

  /// No description provided for @dreamFindingEntrance.
  ///
  /// In zh, this message translates to:
  /// **'正在寻找梦境入口'**
  String get dreamFindingEntrance;

  /// No description provided for @dreamEntranceOpen.
  ///
  /// In zh, this message translates to:
  /// **'梦境入口已经打开'**
  String get dreamEntranceOpen;

  /// No description provided for @dreamEntranceDescription.
  ///
  /// In zh, this message translates to:
  /// **'进入后，对话会暂时停在更轻、更慢的地方。这里与主对话消息流彼此独立。'**
  String get dreamEntranceDescription;

  /// No description provided for @dreamValidCount.
  ///
  /// In zh, this message translates to:
  /// **'已经做过 {count} 次有效的梦'**
  String dreamValidCount(int count);

  /// No description provided for @dreamEntering.
  ///
  /// In zh, this message translates to:
  /// **'坠入中…'**
  String get dreamEntering;

  /// No description provided for @dreamEnterAction.
  ///
  /// In zh, this message translates to:
  /// **'入梦'**
  String get dreamEnterAction;

  /// No description provided for @dreamComposerHint.
  ///
  /// In zh, this message translates to:
  /// **'在这儿写点什么…'**
  String get dreamComposerHint;

  /// No description provided for @dreamWaitingBehindDoor.
  ///
  /// In zh, this message translates to:
  /// **'梦在门后等待'**
  String get dreamWaitingBehindDoor;

  /// No description provided for @cancelAction.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get cancelAction;

  /// No description provided for @deleteAction.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get deleteAction;

  /// No description provided for @saveAction.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get saveAction;

  /// No description provided for @savingAction.
  ///
  /// In zh, this message translates to:
  /// **'保存中…'**
  String get savingAction;

  /// No description provided for @closeAction.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get closeAction;

  /// No description provided for @startGameAction.
  ///
  /// In zh, this message translates to:
  /// **'开局'**
  String get startGameAction;

  /// No description provided for @groupDeleteTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除「{title}」？'**
  String groupDeleteTitle(String title);

  /// No description provided for @groupDeleteWarning.
  ///
  /// In zh, this message translates to:
  /// **'聊天记录一并清除，不可恢复。'**
  String get groupDeleteWarning;

  /// No description provided for @groupTitle.
  ///
  /// In zh, this message translates to:
  /// **'群聊'**
  String get groupTitle;

  /// No description provided for @groupEyebrow.
  ///
  /// In zh, this message translates to:
  /// **'多角色一起聊'**
  String get groupEyebrow;

  /// No description provided for @groupCreateAction.
  ///
  /// In zh, this message translates to:
  /// **'新建群聊'**
  String get groupCreateAction;

  /// No description provided for @groupEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有群聊'**
  String get groupEmpty;

  /// No description provided for @groupRosterDeleteHint.
  ///
  /// In zh, this message translates to:
  /// **'{members} · 长按删除'**
  String groupRosterDeleteHint(String members);

  /// No description provided for @groupSelectAtLeastOne.
  ///
  /// In zh, this message translates to:
  /// **'至少选择 1 位角色'**
  String get groupSelectAtLeastOne;

  /// No description provided for @groupSelectedCount.
  ///
  /// In zh, this message translates to:
  /// **'选择成员（已选 {count} 位）'**
  String groupSelectedCount(int count);

  /// No description provided for @groupNoCharacters.
  ///
  /// In zh, this message translates to:
  /// **'暂无可用角色'**
  String get groupNoCharacters;

  /// No description provided for @groupMinResponders.
  ///
  /// In zh, this message translates to:
  /// **'N 最少回应人数：{count}'**
  String groupMinResponders(int count);

  /// No description provided for @groupMaxResponders.
  ///
  /// In zh, this message translates to:
  /// **'M 最多回应人数：{count}'**
  String groupMaxResponders(int count);

  /// No description provided for @groupCreating.
  ///
  /// In zh, this message translates to:
  /// **'建群中…'**
  String get groupCreating;

  /// No description provided for @groupConfirmCreate.
  ///
  /// In zh, this message translates to:
  /// **'确认建群'**
  String get groupConfirmCreate;

  /// No description provided for @groupSendToStart.
  ///
  /// In zh, this message translates to:
  /// **'发送消息，开始群聊'**
  String get groupSendToStart;

  /// No description provided for @groupMembersResponding.
  ///
  /// In zh, this message translates to:
  /// **'成员陆续回应中…'**
  String get groupMembersResponding;

  /// No description provided for @groupSendHint.
  ///
  /// In zh, this message translates to:
  /// **'发送消息…'**
  String get groupSendHint;

  /// No description provided for @groupKeepAtLeastOne.
  ///
  /// In zh, this message translates to:
  /// **'至少保留 1 位成员'**
  String get groupKeepAtLeastOne;

  /// No description provided for @groupSettingsTitle.
  ///
  /// In zh, this message translates to:
  /// **'群设置'**
  String get groupSettingsTitle;

  /// No description provided for @groupManagingCount.
  ///
  /// In zh, this message translates to:
  /// **'成员管理（已选 {count} 位）'**
  String groupManagingCount(int count);

  /// No description provided for @groupDreamEnterAction.
  ///
  /// In zh, this message translates to:
  /// **'入梦'**
  String get groupDreamEnterAction;

  /// No description provided for @groupDreamTitle.
  ///
  /// In zh, this message translates to:
  /// **'群聊梦境'**
  String get groupDreamTitle;

  /// No description provided for @groupDreamEntering.
  ///
  /// In zh, this message translates to:
  /// **'坠入中…'**
  String get groupDreamEntering;

  /// No description provided for @groupDreamEnterFailed.
  ///
  /// In zh, this message translates to:
  /// **'后端没有允许这次入梦'**
  String get groupDreamEnterFailed;

  /// No description provided for @groupDreamSendToStart.
  ///
  /// In zh, this message translates to:
  /// **'发送消息，开始群聊梦境'**
  String get groupDreamSendToStart;

  /// No description provided for @groupDreamMembersResponding.
  ///
  /// In zh, this message translates to:
  /// **'角色们陆续回应中…'**
  String get groupDreamMembersResponding;

  /// No description provided for @groupDreamSendHint.
  ///
  /// In zh, this message translates to:
  /// **'在梦中说些什么…'**
  String get groupDreamSendHint;

  /// No description provided for @groupDreamExitAction.
  ///
  /// In zh, this message translates to:
  /// **'醒来'**
  String get groupDreamExitAction;

  /// No description provided for @groupDreamExitConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'确定要醒来吗？'**
  String get groupDreamExitConfirmTitle;

  /// No description provided for @groupDreamExitConfirmBody.
  ///
  /// In zh, this message translates to:
  /// **'退出后本轮群聊梦境立即结束，无法继续。'**
  String get groupDreamExitConfirmBody;

  /// No description provided for @groupDreamBlockedHint.
  ///
  /// In zh, this message translates to:
  /// **'群聊梦境进行中，现实对话暂时锁定'**
  String get groupDreamBlockedHint;

  /// No description provided for @readingDeleteTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除《{title}》？'**
  String readingDeleteTitle(String title);

  /// No description provided for @irreversibleWarning.
  ///
  /// In zh, this message translates to:
  /// **'此操作不可撤销。'**
  String get irreversibleWarning;

  /// No description provided for @readingInProgress.
  ///
  /// In zh, this message translates to:
  /// **'阅读中'**
  String get readingInProgress;

  /// No description provided for @readingTogetherTitle.
  ///
  /// In zh, this message translates to:
  /// **'一起看书'**
  String get readingTogetherTitle;

  /// No description provided for @readingChatTitle.
  ///
  /// In zh, this message translates to:
  /// **'看书聊天'**
  String get readingChatTitle;

  /// No description provided for @readingLibrary.
  ///
  /// In zh, this message translates to:
  /// **'书库'**
  String get readingLibrary;

  /// No description provided for @readingAdding.
  ///
  /// In zh, this message translates to:
  /// **'添加中…'**
  String get readingAdding;

  /// No description provided for @readingAddPdf.
  ///
  /// In zh, this message translates to:
  /// **'添加 PDF'**
  String get readingAddPdf;

  /// No description provided for @readingEmptyLibrary.
  ///
  /// In zh, this message translates to:
  /// **'书库还是空的，先添加一本 PDF 吧'**
  String get readingEmptyLibrary;

  /// No description provided for @readingBookPages.
  ///
  /// In zh, this message translates to:
  /// **'{pages} 页 · 长按删除'**
  String readingBookPages(String pages);

  /// No description provided for @readingPageStatus.
  ///
  /// In zh, this message translates to:
  /// **'第 {current} 页 / 共 {total} 页'**
  String readingPageStatus(String current, String total);

  /// No description provided for @readingLoadingPage.
  ///
  /// In zh, this message translates to:
  /// **'加载页面内容…'**
  String get readingLoadingPage;

  /// No description provided for @readingPreviousPage.
  ///
  /// In zh, this message translates to:
  /// **'← 上一页'**
  String get readingPreviousPage;

  /// No description provided for @readingNextPage.
  ///
  /// In zh, this message translates to:
  /// **'下一页 →'**
  String get readingNextPage;

  /// No description provided for @chessTitle.
  ///
  /// In zh, this message translates to:
  /// **'国际象棋'**
  String get chessTitle;

  /// No description provided for @chessIntro.
  ///
  /// In zh, this message translates to:
  /// **'和他下一局国际象棋。你执白先行，点棋子选中，再点目标格落子。'**
  String get chessIntro;

  /// No description provided for @chessGameOver.
  ///
  /// In zh, this message translates to:
  /// **'对局结束：{result}'**
  String chessGameOver(String result);

  /// No description provided for @chessTurn.
  ///
  /// In zh, this message translates to:
  /// **'当前走子方：{side}'**
  String chessTurn(String side);

  /// No description provided for @whiteSide.
  ///
  /// In zh, this message translates to:
  /// **'白方'**
  String get whiteSide;

  /// No description provided for @blackSide.
  ///
  /// In zh, this message translates to:
  /// **'黑方'**
  String get blackSide;

  /// No description provided for @gameChatTitle.
  ///
  /// In zh, this message translates to:
  /// **'棋局闲聊'**
  String get gameChatTitle;

  /// No description provided for @gomokuTitle.
  ///
  /// In zh, this message translates to:
  /// **'五子棋'**
  String get gomokuTitle;

  /// No description provided for @gomokuIntro.
  ///
  /// In zh, this message translates to:
  /// **'和他下一局五子棋。你先手，触屏落子。'**
  String get gomokuIntro;

  /// No description provided for @drawResult.
  ///
  /// In zh, this message translates to:
  /// **'平局'**
  String get drawResult;

  /// No description provided for @gomokuWinner.
  ///
  /// In zh, this message translates to:
  /// **'{stone} 获胜'**
  String gomokuWinner(String stone);

  /// No description provided for @gomokuTurn.
  ///
  /// In zh, this message translates to:
  /// **'当前落子方：{stone}'**
  String gomokuTurn(String stone);

  /// No description provided for @blackStone.
  ///
  /// In zh, this message translates to:
  /// **'黑棋'**
  String get blackStone;

  /// No description provided for @whiteStone.
  ///
  /// In zh, this message translates to:
  /// **'白棋'**
  String get whiteStone;

  /// No description provided for @boardLoading.
  ///
  /// In zh, this message translates to:
  /// **'棋盘加载中…'**
  String get boardLoading;

  /// No description provided for @themePresetsTitle.
  ///
  /// In zh, this message translates to:
  /// **'颜色预设'**
  String get themePresetsTitle;

  /// No description provided for @themePresetsDescription.
  ///
  /// In zh, this message translates to:
  /// **'分别选择日间和夜间配色，可导入或导出 JSON。'**
  String get themePresetsDescription;

  /// No description provided for @newAction.
  ///
  /// In zh, this message translates to:
  /// **'新建'**
  String get newAction;

  /// No description provided for @themeNoCustomPresets.
  ///
  /// In zh, this message translates to:
  /// **'还没有自定义预设'**
  String get themeNoCustomPresets;

  /// No description provided for @themeBundledReadOnly.
  ///
  /// In zh, this message translates to:
  /// **'mods/ 内置 · 只读'**
  String get themeBundledReadOnly;

  /// No description provided for @themeLocalPreset.
  ///
  /// In zh, this message translates to:
  /// **'{base}底色 · 本机预设'**
  String themeLocalPreset(String base);

  /// No description provided for @themeCopyEdit.
  ///
  /// In zh, this message translates to:
  /// **'复制并编辑'**
  String get themeCopyEdit;

  /// No description provided for @editAction.
  ///
  /// In zh, this message translates to:
  /// **'编辑'**
  String get editAction;

  /// No description provided for @themeResetColors.
  ///
  /// In zh, this message translates to:
  /// **'重置颜色'**
  String get themeResetColors;

  /// No description provided for @themeExportMod.
  ///
  /// In zh, this message translates to:
  /// **'导出 mod'**
  String get themeExportMod;

  /// No description provided for @themeDeleteTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除颜色预设？'**
  String get themeDeleteTitle;

  /// No description provided for @themeDeleteWarning.
  ///
  /// In zh, this message translates to:
  /// **'“{name}”会从本机删除，此操作无法撤销。'**
  String themeDeleteWarning(String name);

  /// No description provided for @themeExportSuccess.
  ///
  /// In zh, this message translates to:
  /// **'主题 JSON 已导出'**
  String get themeExportSuccess;

  /// No description provided for @exportFailed.
  ///
  /// In zh, this message translates to:
  /// **'导出失败'**
  String get exportFailed;

  /// No description provided for @themeEditTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑颜色预设'**
  String get themeEditTitle;

  /// No description provided for @themePresetNameLabel.
  ///
  /// In zh, this message translates to:
  /// **'预设名称'**
  String get themePresetNameLabel;

  /// No description provided for @themeComponentColors.
  ///
  /// In zh, this message translates to:
  /// **'组件颜色'**
  String get themeComponentColors;

  /// No description provided for @themeFreeColor.
  ///
  /// In zh, this message translates to:
  /// **'自由选色'**
  String get themeFreeColor;

  /// No description provided for @themeHue.
  ///
  /// In zh, this message translates to:
  /// **'色相 {value}°'**
  String themeHue(int value);

  /// No description provided for @themeOpacity.
  ///
  /// In zh, this message translates to:
  /// **'透明度 {value}%'**
  String themeOpacity(int value);

  /// No description provided for @themeApplyRgbTooltip.
  ///
  /// In zh, this message translates to:
  /// **'应用 RGB'**
  String get themeApplyRgbTooltip;

  /// No description provided for @previewLabel.
  ///
  /// In zh, this message translates to:
  /// **'预览'**
  String get previewLabel;

  /// No description provided for @themeCharacterPreview.
  ///
  /// In zh, this message translates to:
  /// **'角色消息与正文颜色'**
  String get themeCharacterPreview;

  /// No description provided for @themeUserPreview.
  ///
  /// In zh, this message translates to:
  /// **'用户消息颜色'**
  String get themeUserPreview;

  /// No description provided for @themeDefaultName.
  ///
  /// In zh, this message translates to:
  /// **'我的配色'**
  String get themeDefaultName;

  /// No description provided for @themeNewTitle.
  ///
  /// In zh, this message translates to:
  /// **'新建颜色预设'**
  String get themeNewTitle;

  /// No description provided for @nameLabel.
  ///
  /// In zh, this message translates to:
  /// **'名称'**
  String get nameLabel;

  /// No description provided for @themeLightBase.
  ///
  /// In zh, this message translates to:
  /// **'信纸底色'**
  String get themeLightBase;

  /// No description provided for @themeDarkBase.
  ///
  /// In zh, this message translates to:
  /// **'夜间底色'**
  String get themeDarkBase;

  /// No description provided for @createAction.
  ///
  /// In zh, this message translates to:
  /// **'创建'**
  String get createAction;

  /// No description provided for @avatarCropTitle.
  ///
  /// In zh, this message translates to:
  /// **'裁切头像'**
  String get avatarCropTitle;

  /// No description provided for @chatBackgroundEditorTitle.
  ///
  /// In zh, this message translates to:
  /// **'聊天背景'**
  String get chatBackgroundEditorTitle;

  /// No description provided for @chatBackgroundCropHelp.
  ///
  /// In zh, this message translates to:
  /// **'拖动调整位置，双指或手势缩放；背景仅保存在本机。'**
  String get chatBackgroundCropHelp;

  /// No description provided for @chatBackgroundBlurLabel.
  ///
  /// In zh, this message translates to:
  /// **'背景模糊'**
  String get chatBackgroundBlurLabel;

  /// No description provided for @chatBubbleOpacityLabel.
  ///
  /// In zh, this message translates to:
  /// **'聊天框透明度'**
  String get chatBubbleOpacityLabel;

  /// No description provided for @settingsChatBackgroundTitle.
  ///
  /// In zh, this message translates to:
  /// **'聊天背景'**
  String get settingsChatBackgroundTitle;

  /// No description provided for @settingsChatBackgroundSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'导入图片、裁切并调整模糊与聊天框透明度'**
  String get settingsChatBackgroundSubtitle;

  /// No description provided for @settingsImportChatBackgroundTooltip.
  ///
  /// In zh, this message translates to:
  /// **'导入聊天背景'**
  String get settingsImportChatBackgroundTooltip;

  /// No description provided for @settingsResetChatBackgroundTooltip.
  ///
  /// In zh, this message translates to:
  /// **'恢复默认聊天背景'**
  String get settingsResetChatBackgroundTooltip;

  /// No description provided for @chatBackgroundSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'聊天背景保存失败'**
  String get chatBackgroundSaveFailed;

  /// No description provided for @avatarCropHelp.
  ///
  /// In zh, this message translates to:
  /// **'拖动调整位置，双指或手势缩放。保存后只作为手机端本地头像。'**
  String get avatarCropHelp;

  /// No description provided for @resetAction.
  ///
  /// In zh, this message translates to:
  /// **'重置'**
  String get resetAction;

  /// No description provided for @closeTooltip.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get closeTooltip;

  /// No description provided for @themeCustomPaletteTitle.
  ///
  /// In zh, this message translates to:
  /// **'自定义色盘'**
  String get themeCustomPaletteTitle;

  /// No description provided for @themeEditingRole.
  ///
  /// In zh, this message translates to:
  /// **'正在修改：{role}'**
  String themeEditingRole(String role);

  /// No description provided for @themePreviewBody.
  ///
  /// In zh, this message translates to:
  /// **'这套颜色会应用到聊天、抽屉和设置组件。'**
  String get themePreviewBody;

  /// No description provided for @themeSidebarPreview.
  ///
  /// In zh, this message translates to:
  /// **'侧边栏背景 / 文字图标 / 选中态'**
  String get themeSidebarPreview;

  /// No description provided for @themeUserBubblePreview.
  ///
  /// In zh, this message translates to:
  /// **'用户气泡也会跟着变。'**
  String get themeUserBubblePreview;

  /// No description provided for @noOptions.
  ///
  /// In zh, this message translates to:
  /// **'暂无可用项'**
  String get noOptions;

  /// No description provided for @attachmentSheetTitle.
  ///
  /// In zh, this message translates to:
  /// **'附加内容'**
  String get attachmentSheetTitle;

  /// No description provided for @attachmentDocument.
  ///
  /// In zh, this message translates to:
  /// **'文档'**
  String get attachmentDocument;

  /// No description provided for @attachmentDocumentSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'PDF、Word、Excel、CSV、PPT、文本与代码 · 5MB 内'**
  String get attachmentDocumentSubtitle;

  /// No description provided for @attachmentImage.
  ///
  /// In zh, this message translates to:
  /// **'图片'**
  String get attachmentImage;

  /// No description provided for @attachmentImageSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'可多选 · 走后端视觉识别'**
  String get attachmentImageSubtitle;

  /// No description provided for @themeRoleSurface.
  ///
  /// In zh, this message translates to:
  /// **'页面底色'**
  String get themeRoleSurface;

  /// No description provided for @themeRoleSurfaceSoft.
  ///
  /// In zh, this message translates to:
  /// **'输入栏底色'**
  String get themeRoleSurfaceSoft;

  /// No description provided for @themeRoleSurfaceDeep.
  ///
  /// In zh, this message translates to:
  /// **'深层底色'**
  String get themeRoleSurfaceDeep;

  /// No description provided for @themeRoleSurfaceEdge.
  ///
  /// In zh, this message translates to:
  /// **'边框线'**
  String get themeRoleSurfaceEdge;

  /// No description provided for @themeRoleInk1.
  ///
  /// In zh, this message translates to:
  /// **'主文字'**
  String get themeRoleInk1;

  /// No description provided for @themeRoleInk2.
  ///
  /// In zh, this message translates to:
  /// **'次文字'**
  String get themeRoleInk2;

  /// No description provided for @themeRoleInk3.
  ///
  /// In zh, this message translates to:
  /// **'弱文字'**
  String get themeRoleInk3;

  /// No description provided for @themeRoleInk4.
  ///
  /// In zh, this message translates to:
  /// **'淡线条'**
  String get themeRoleInk4;

  /// No description provided for @themeRoleCharacter.
  ///
  /// In zh, this message translates to:
  /// **'角色主色/焦点'**
  String get themeRoleCharacter;

  /// No description provided for @themeRoleCharacterDeep.
  ///
  /// In zh, this message translates to:
  /// **'顶部/侧边栏'**
  String get themeRoleCharacterDeep;

  /// No description provided for @themeRoleCharacterSoft.
  ///
  /// In zh, this message translates to:
  /// **'选中项/柔底'**
  String get themeRoleCharacterSoft;

  /// No description provided for @themeRoleCharacterOn.
  ///
  /// In zh, this message translates to:
  /// **'侧边栏文字'**
  String get themeRoleCharacterOn;

  /// No description provided for @themeRoleDanger.
  ///
  /// In zh, this message translates to:
  /// **'危险提示'**
  String get themeRoleDanger;

  /// No description provided for @themeRoleWarn.
  ///
  /// In zh, this message translates to:
  /// **'提醒提示'**
  String get themeRoleWarn;

  /// No description provided for @themeRoleOk.
  ///
  /// In zh, this message translates to:
  /// **'正常提示'**
  String get themeRoleOk;

  /// No description provided for @themeRoleSend.
  ///
  /// In zh, this message translates to:
  /// **'发送按钮'**
  String get themeRoleSend;

  /// No description provided for @themeRoleUserBubble.
  ///
  /// In zh, this message translates to:
  /// **'用户气泡'**
  String get themeRoleUserBubble;

  /// No description provided for @themeRoleUserBubbleText.
  ///
  /// In zh, this message translates to:
  /// **'用户气泡文字'**
  String get themeRoleUserBubbleText;

  /// No description provided for @themeRoleScrim.
  ///
  /// In zh, this message translates to:
  /// **'遮罩颜色'**
  String get themeRoleScrim;

  /// No description provided for @backendInvalidAddress.
  ///
  /// In zh, this message translates to:
  /// **'后端地址格式不对'**
  String get backendInvalidAddress;

  /// No description provided for @tokenSetTitle.
  ///
  /// In zh, this message translates to:
  /// **'设置访问 Token'**
  String get tokenSetTitle;

  /// No description provided for @tokenFirstUseHelp.
  ///
  /// In zh, this message translates to:
  /// **'首次使用说明：PresenceKit 手机端需要配合后端使用。请先将后端部署并运行在服务器或电脑上，然后在此填写后端签发的 mobile Token。保存后，请在「后端节点」中设置手机可访问的后端地址。'**
  String get tokenFirstUseHelp;

  /// No description provided for @tokenReplaceTitle.
  ///
  /// In zh, this message translates to:
  /// **'设置 / 更换 Token'**
  String get tokenReplaceTitle;

  /// No description provided for @tokenHelp.
  ///
  /// In zh, this message translates to:
  /// **'填后端签发的 mobile token（emt_ 开头）；旧 admin secret 仍可用但不建议。Token 只保存在 Android 本机私有存储中，不会打包进应用。'**
  String get tokenHelp;

  /// No description provided for @tokenRequiredError.
  ///
  /// In zh, this message translates to:
  /// **'请填写访问 Token'**
  String get tokenRequiredError;

  /// No description provided for @saveFailedMessage.
  ///
  /// In zh, this message translates to:
  /// **'保存失败：{error}'**
  String saveFailedMessage(String error);

  /// No description provided for @deviceAdminRequired.
  ///
  /// In zh, this message translates to:
  /// **'请先启用“陪伴锁屏确认”的设备管理器权限'**
  String get deviceAdminRequired;

  /// No description provided for @accessibilityAuthorized.
  ///
  /// In zh, this message translates to:
  /// **'陪伴操作助手已授权'**
  String get accessibilityAuthorized;

  /// No description provided for @shoppingAppMissing.
  ///
  /// In zh, this message translates to:
  /// **'没有找到 {label}，先手动安装或确认包名'**
  String shoppingAppMissing(String label);

  /// No description provided for @orderBubbleShown.
  ///
  /// In zh, this message translates to:
  /// **'已弹出 {label} 购物车确认悬浮窗'**
  String orderBubbleShown(String label);

  /// No description provided for @overlayPermissionRequired.
  ///
  /// In zh, this message translates to:
  /// **'请先允许“显示在其他应用上层”，回来后再点一次'**
  String get overlayPermissionRequired;

  /// No description provided for @profileNameHint.
  ///
  /// In zh, this message translates to:
  /// **'留空则显示后端角色名'**
  String get profileNameHint;

  /// No description provided for @restoreDefaultAction.
  ///
  /// In zh, this message translates to:
  /// **'恢复默认'**
  String get restoreDefaultAction;

  /// No description provided for @avatarSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'头像保存失败'**
  String get avatarSaveFailed;

  /// No description provided for @backendNodeTitle.
  ///
  /// In zh, this message translates to:
  /// **'后端节点'**
  String get backendNodeTitle;

  /// No description provided for @userIdLabel.
  ///
  /// In zh, this message translates to:
  /// **'用户 ID'**
  String get userIdLabel;

  /// No description provided for @userIdHint.
  ///
  /// In zh, this message translates to:
  /// **'QQ 号或后端约定的 uid，仅限字母数字下划线短横线'**
  String get userIdHint;

  /// No description provided for @invalidAddressError.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效地址'**
  String get invalidAddressError;

  /// No description provided for @userIdInvalidError.
  ///
  /// In zh, this message translates to:
  /// **'仅支持字母、数字、下划线、短横线'**
  String get userIdInvalidError;

  /// No description provided for @saveReconnectAction.
  ///
  /// In zh, this message translates to:
  /// **'保存并重连'**
  String get saveReconnectAction;

  /// No description provided for @relayDialogTitle.
  ///
  /// In zh, this message translates to:
  /// **'推送中继（ntfy）'**
  String get relayDialogTitle;

  /// No description provided for @relayAddressLabel.
  ///
  /// In zh, this message translates to:
  /// **'中继地址'**
  String get relayAddressLabel;

  /// No description provided for @relayTopicHint.
  ///
  /// In zh, this message translates to:
  /// **'例：mychar-wake-a1b2c3（当作密码，用随机串）'**
  String get relayTopicHint;

  /// No description provided for @relayTokenLabel.
  ///
  /// In zh, this message translates to:
  /// **'token（可选）'**
  String get relayTokenLabel;

  /// No description provided for @relayTokenHint.
  ///
  /// In zh, this message translates to:
  /// **'中继服务无鉴权时留空'**
  String get relayTokenHint;

  /// No description provided for @relayHelp.
  ///
  /// In zh, this message translates to:
  /// **'需与后端 config.yaml 的 relay_base_url/relay_topic/relay_token 三项一致。留空 topic 会关闭中继实时唤醒，退化为周期补偿轮询。'**
  String get relayHelp;

  /// No description provided for @relayTopicInvalidError.
  ///
  /// In zh, this message translates to:
  /// **'仅支持小写字母、数字、/ _ -，且不超过 128 字符'**
  String get relayTopicInvalidError;

  /// No description provided for @untrustedAddressError.
  ///
  /// In zh, this message translates to:
  /// **'未信任该地址'**
  String get untrustedAddressError;

  /// No description provided for @dreamLeaveTitle.
  ///
  /// In zh, this message translates to:
  /// **'要走了吗'**
  String get dreamLeaveTitle;

  /// No description provided for @dreamStayFallback.
  ///
  /// In zh, this message translates to:
  /// **'再待一会儿吧。'**
  String get dreamStayFallback;

  /// No description provided for @dreamLeaveAction.
  ///
  /// In zh, this message translates to:
  /// **'醒来'**
  String get dreamLeaveAction;

  /// No description provided for @dreamStayAction.
  ///
  /// In zh, this message translates to:
  /// **'再待一会儿'**
  String get dreamStayAction;

  /// No description provided for @fileTypeUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'请选择 PDF、DOCX、XLSX、CSV、PPTX、文本或代码文件；旧版 Office 文件请先转换格式'**
  String get fileTypeUnsupported;

  /// No description provided for @fileTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'后端文件上限是 5MB'**
  String get fileTooLarge;

  /// No description provided for @fileFailureLabel.
  ///
  /// In zh, this message translates to:
  /// **'文件'**
  String get fileFailureLabel;

  /// No description provided for @imageTypeUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'后端当前只支持 jpg / png / gif / webp / heic / bmp'**
  String get imageTypeUnsupported;

  /// No description provided for @imageTooLarge.
  ///
  /// In zh, this message translates to:
  /// **'后端图片上限是单张 10MB'**
  String get imageTooLarge;

  /// No description provided for @imageCountPreview.
  ///
  /// In zh, this message translates to:
  /// **'📎 {count}张图片：{names}{suffix}'**
  String imageCountPreview(int count, String names, String suffix);

  /// No description provided for @imageFailureLabel.
  ///
  /// In zh, this message translates to:
  /// **'图片'**
  String get imageFailureLabel;

  /// No description provided for @meituanName.
  ///
  /// In zh, this message translates to:
  /// **'美团'**
  String get meituanName;

  /// No description provided for @taobaoName.
  ///
  /// In zh, this message translates to:
  /// **'淘宝'**
  String get taobaoName;

  /// No description provided for @capabilityTitle.
  ///
  /// In zh, this message translates to:
  /// **'能力检查'**
  String get capabilityTitle;

  /// No description provided for @capabilityRefreshTooltip.
  ///
  /// In zh, this message translates to:
  /// **'重新检测'**
  String get capabilityRefreshTooltip;

  /// No description provided for @capabilityLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在读取系统状态…'**
  String get capabilityLoading;

  /// No description provided for @capabilityUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'暂时读不到状态，稍后再试。'**
  String get capabilityUnavailable;

  /// No description provided for @capabilityNotificationTitle.
  ///
  /// In zh, this message translates to:
  /// **'通知权限'**
  String get capabilityNotificationTitle;

  /// No description provided for @capabilityNotificationSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'允许系统通知，后台主动消息才能弹出来。'**
  String get capabilityNotificationSubtitle;

  /// No description provided for @enabledStatus.
  ///
  /// In zh, this message translates to:
  /// **'已开启'**
  String get enabledStatus;

  /// No description provided for @disabledStatus.
  ///
  /// In zh, this message translates to:
  /// **'已关闭'**
  String get disabledStatus;

  /// No description provided for @enableAction.
  ///
  /// In zh, this message translates to:
  /// **'去开启'**
  String get enableAction;

  /// No description provided for @configureAction.
  ///
  /// In zh, this message translates to:
  /// **'去设置'**
  String get configureAction;

  /// No description provided for @authorizeAction.
  ///
  /// In zh, this message translates to:
  /// **'去授权'**
  String get authorizeAction;

  /// No description provided for @authorizedStatus.
  ///
  /// In zh, this message translates to:
  /// **'已豁免'**
  String get authorizedStatus;

  /// No description provided for @capabilityBatteryTitle.
  ///
  /// In zh, this message translates to:
  /// **'电池优化豁免'**
  String get capabilityBatteryTitle;

  /// No description provided for @capabilityBatteryEnabled.
  ///
  /// In zh, this message translates to:
  /// **'已允许后台持续运行；仍建议检查厂商自启动与后台白名单。'**
  String get capabilityBatteryEnabled;

  /// No description provided for @capabilityBatteryDisabled.
  ///
  /// In zh, this message translates to:
  /// **'未豁免：息屏或 Doze 时后台轮询可能暂停。'**
  String get capabilityBatteryDisabled;

  /// No description provided for @capabilityOverlayTitle.
  ///
  /// In zh, this message translates to:
  /// **'悬浮窗权限'**
  String get capabilityOverlayTitle;

  /// No description provided for @capabilityOverlaySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'允许在其他应用上方显示悬浮球和提醒。'**
  String get capabilityOverlaySubtitle;

  /// No description provided for @capabilityAccessibilityTitle.
  ///
  /// In zh, this message translates to:
  /// **'无障碍服务'**
  String get capabilityAccessibilityTitle;

  /// No description provided for @capabilityAccessibilitySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'读取当前 App、窗口标题和可见文字摘要；不上传截图。'**
  String get capabilityAccessibilitySubtitle;

  /// No description provided for @capabilityActivityRecognitionTitle.
  ///
  /// In zh, this message translates to:
  /// **'运动与步数权限'**
  String get capabilityActivityRecognitionTitle;

  /// No description provided for @capabilityActivityRecognitionEnabled.
  ///
  /// In zh, this message translates to:
  /// **'已授权：定时传感器上报可附带今日步数；拒绝后不会自动再弹。'**
  String get capabilityActivityRecognitionEnabled;

  /// No description provided for @capabilityActivityRecognitionDisabled.
  ///
  /// In zh, this message translates to:
  /// **'未授权：电量仍可上报，步数跳过。请在「权限与功能」中显式授权，定时任务不会索权。'**
  String get capabilityActivityRecognitionDisabled;

  /// No description provided for @capabilityScreenContextTitle.
  ///
  /// In zh, this message translates to:
  /// **'上传屏幕文字'**
  String get capabilityScreenContextTitle;

  /// No description provided for @capabilityScreenContextEnabled.
  ///
  /// In zh, this message translates to:
  /// **'将过滤后的可见文字发送至后端。'**
  String get capabilityScreenContextEnabled;

  /// No description provided for @capabilityScreenContextDisabled.
  ///
  /// In zh, this message translates to:
  /// **'仅开启后，才会向后端发送过滤后的可见文字。'**
  String get capabilityScreenContextDisabled;

  /// No description provided for @capabilityDeviceAdminTitle.
  ///
  /// In zh, this message translates to:
  /// **'设备管理器锁屏'**
  String get capabilityDeviceAdminTitle;

  /// No description provided for @capabilityDeviceAdminSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'授权后才能执行 lockNow，每次仍由界面确认。'**
  String get capabilityDeviceAdminSubtitle;

  /// No description provided for @capabilityBackgroundServiceTitle.
  ///
  /// In zh, this message translates to:
  /// **'兼容接收状态'**
  String get capabilityBackgroundServiceTitle;

  /// No description provided for @switchEnabledStatus.
  ///
  /// In zh, this message translates to:
  /// **'开关已开'**
  String get switchEnabledStatus;

  /// No description provided for @capabilityRelayTitle.
  ///
  /// In zh, this message translates to:
  /// **'中继连接状态'**
  String get capabilityRelayTitle;

  /// No description provided for @capabilityPendingDelivery.
  ///
  /// In zh, this message translates to:
  /// **'待显示消息：{count}/{limit}'**
  String capabilityPendingDelivery(int count, int limit);

  /// No description provided for @capabilityNotificationDeliveryPolicy.
  ///
  /// In zh, this message translates to:
  /// **'每条新消息正常提醒，不设固定冷却'**
  String get capabilityNotificationDeliveryPolicy;

  /// No description provided for @testingStatus.
  ///
  /// In zh, this message translates to:
  /// **'测试中'**
  String get testingStatus;

  /// No description provided for @normalStatus.
  ///
  /// In zh, this message translates to:
  /// **'正常'**
  String get normalStatus;

  /// No description provided for @capabilityBackendTitle.
  ///
  /// In zh, this message translates to:
  /// **'adb reverse / 后端连通'**
  String get capabilityBackendTitle;

  /// No description provided for @detectingStatus.
  ///
  /// In zh, this message translates to:
  /// **'检测中'**
  String get detectingStatus;

  /// No description provided for @connectedStatus.
  ///
  /// In zh, this message translates to:
  /// **'已接入'**
  String get connectedStatus;

  /// No description provided for @detectAction.
  ///
  /// In zh, this message translates to:
  /// **'检测'**
  String get detectAction;

  /// No description provided for @notConnectedStatus.
  ///
  /// In zh, this message translates to:
  /// **'未接通'**
  String get notConnectedStatus;

  /// No description provided for @capabilityDetectBackendTooltip.
  ///
  /// In zh, this message translates to:
  /// **'检测后端连通'**
  String get capabilityDetectBackendTooltip;

  /// No description provided for @capabilityBackendLastError.
  ///
  /// In zh, this message translates to:
  /// **'最近连接错误：{error}'**
  String capabilityBackendLastError(String error);

  /// No description provided for @relayConnected.
  ///
  /// In zh, this message translates to:
  /// **'已连接'**
  String get relayConnected;

  /// No description provided for @relayConnecting.
  ///
  /// In zh, this message translates to:
  /// **'连接中'**
  String get relayConnecting;

  /// No description provided for @relayStopped.
  ///
  /// In zh, this message translates to:
  /// **'已停止'**
  String get relayStopped;

  /// No description provided for @relayError.
  ///
  /// In zh, this message translates to:
  /// **'错误'**
  String get relayError;

  /// No description provided for @relayUnconfigured.
  ///
  /// In zh, this message translates to:
  /// **'未配置'**
  String get relayUnconfigured;

  /// No description provided for @syncStatusTitle.
  ///
  /// In zh, this message translates to:
  /// **'同步状态'**
  String get syncStatusTitle;

  /// No description provided for @readingStatus.
  ///
  /// In zh, this message translates to:
  /// **'读取中'**
  String get readingStatus;

  /// No description provided for @failedStatus.
  ///
  /// In zh, this message translates to:
  /// **'失败：{error}'**
  String failedStatus(String error);

  /// No description provided for @pendingSyncStatus.
  ///
  /// In zh, this message translates to:
  /// **'待同步'**
  String get pendingSyncStatus;

  /// No description provided for @pollingStatus.
  ///
  /// In zh, this message translates to:
  /// **'轮询中'**
  String get pollingStatus;

  /// No description provided for @activatedStatus.
  ///
  /// In zh, this message translates to:
  /// **'已激活'**
  String get activatedStatus;

  /// No description provided for @pendingActivationStatus.
  ///
  /// In zh, this message translates to:
  /// **'待激活'**
  String get pendingActivationStatus;

  /// No description provided for @syncChatStatus.
  ///
  /// In zh, this message translates to:
  /// **'聊天记录：{status}'**
  String syncChatStatus(String status);

  /// No description provided for @syncGardenStatus.
  ///
  /// In zh, this message translates to:
  /// **'花园状态：{status}'**
  String syncGardenStatus(String status);

  /// No description provided for @syncMobileStatus.
  ///
  /// In zh, this message translates to:
  /// **'主动消息：{status}{received}'**
  String syncMobileStatus(String status, String received);

  /// No description provided for @syncReceivedSuffix.
  ///
  /// In zh, this message translates to:
  /// **' · 已接收 {count} 条'**
  String syncReceivedSuffix(int count);

  /// No description provided for @syncLatestMessage.
  ///
  /// In zh, this message translates to:
  /// **'最近一条：{content}'**
  String syncLatestMessage(String content);

  /// No description provided for @readAction.
  ///
  /// In zh, this message translates to:
  /// **'读取'**
  String get readAction;

  /// No description provided for @pushAction.
  ///
  /// In zh, this message translates to:
  /// **'推送'**
  String get pushAction;

  /// No description provided for @behaviorOverlayTestMessage.
  ///
  /// In zh, this message translates to:
  /// **'（测试）我在屏幕边等你一下。'**
  String get behaviorOverlayTestMessage;

  /// No description provided for @behaviorLockTestMessage.
  ///
  /// In zh, this message translates to:
  /// **'（测试）要我替你锁屏吗？点确认才会执行。'**
  String get behaviorLockTestMessage;

  /// No description provided for @behaviorTakeoutTestMessage.
  ///
  /// In zh, this message translates to:
  /// **'（测试）要不要打开外卖页看一眼？不会自动下单。'**
  String get behaviorTakeoutTestMessage;

  /// No description provided for @behaviorNotificationTestMessage.
  ///
  /// In zh, this message translates to:
  /// **'（测试）这是一条普通主动消息。'**
  String get behaviorNotificationTestMessage;

  /// No description provided for @notificationLabel.
  ///
  /// In zh, this message translates to:
  /// **'通知'**
  String get notificationLabel;

  /// No description provided for @overlayLabel.
  ///
  /// In zh, this message translates to:
  /// **'悬浮'**
  String get overlayLabel;

  /// No description provided for @lockConfirmLabel.
  ///
  /// In zh, this message translates to:
  /// **'锁屏确认'**
  String get lockConfirmLabel;

  /// No description provided for @takeoutConfirmLabel.
  ///
  /// In zh, this message translates to:
  /// **'外卖确认'**
  String get takeoutConfirmLabel;

  /// No description provided for @normalNotificationLabel.
  ///
  /// In zh, this message translates to:
  /// **'普通通知'**
  String get normalNotificationLabel;

  /// No description provided for @readFailedMessage.
  ///
  /// In zh, this message translates to:
  /// **'读取失败：{error}'**
  String readFailedMessage(String error);

  /// No description provided for @fieldTime.
  ///
  /// In zh, this message translates to:
  /// **'时间'**
  String get fieldTime;

  /// No description provided for @fieldReason.
  ///
  /// In zh, this message translates to:
  /// **'原因'**
  String get fieldReason;

  /// No description provided for @fieldEvent.
  ///
  /// In zh, this message translates to:
  /// **'事件'**
  String get fieldEvent;

  /// No description provided for @fieldApp.
  ///
  /// In zh, this message translates to:
  /// **'应用'**
  String get fieldApp;

  /// No description provided for @fieldNarrative.
  ///
  /// In zh, this message translates to:
  /// **'叙事'**
  String get fieldNarrative;

  /// No description provided for @fieldScreen.
  ///
  /// In zh, this message translates to:
  /// **'屏幕'**
  String get fieldScreen;

  /// No description provided for @fieldReply.
  ///
  /// In zh, this message translates to:
  /// **'回复'**
  String get fieldReply;

  /// No description provided for @backendDiagnosticsTitle.
  ///
  /// In zh, this message translates to:
  /// **'后端 / 资产诊断'**
  String get backendDiagnosticsTitle;

  /// No description provided for @backendDiagnosticsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'点击“读取”拉取后端节点、数据目录、模型、角色卡、世界书、破限和梦境配置。'**
  String get backendDiagnosticsEmpty;

  /// No description provided for @diagnosticBackendNode.
  ///
  /// In zh, this message translates to:
  /// **'后端节点'**
  String get diagnosticBackendNode;

  /// No description provided for @diagnosticDataPath.
  ///
  /// In zh, this message translates to:
  /// **'数据目录'**
  String get diagnosticDataPath;

  /// No description provided for @diagnosticNoPermission.
  ///
  /// In zh, this message translates to:
  /// **'无权限（mobile token 预期行为）'**
  String get diagnosticNoPermission;

  /// No description provided for @diagnosticMetaMode.
  ///
  /// In zh, this message translates to:
  /// **'元模式'**
  String get diagnosticMetaMode;

  /// No description provided for @diagnosticModel.
  ///
  /// In zh, this message translates to:
  /// **'模型'**
  String get diagnosticModel;

  /// No description provided for @diagnosticShortTermRounds.
  ///
  /// In zh, this message translates to:
  /// **'短期轮数'**
  String get diagnosticShortTermRounds;

  /// No description provided for @diagnosticCharacterCard.
  ///
  /// In zh, this message translates to:
  /// **'角色卡'**
  String get diagnosticCharacterCard;

  /// No description provided for @diagnosticLorebook.
  ///
  /// In zh, this message translates to:
  /// **'世界书'**
  String get diagnosticLorebook;

  /// No description provided for @diagnosticJailbreak.
  ///
  /// In zh, this message translates to:
  /// **'破限'**
  String get diagnosticJailbreak;

  /// No description provided for @diagnosticEntries.
  ///
  /// In zh, this message translates to:
  /// **'{count} 条'**
  String diagnosticEntries(int count);

  /// No description provided for @diagnosticDream.
  ///
  /// In zh, this message translates to:
  /// **'梦境'**
  String get diagnosticDream;

  /// No description provided for @diagnosticDreamLorebook.
  ///
  /// In zh, this message translates to:
  /// **'梦境世界书'**
  String get diagnosticDreamLorebook;

  /// No description provided for @enabledShortStatus.
  ///
  /// In zh, this message translates to:
  /// **'已启用'**
  String get enabledShortStatus;

  /// No description provided for @disabledShortStatus.
  ///
  /// In zh, this message translates to:
  /// **'未启用'**
  String get disabledShortStatus;

  /// No description provided for @diagnosticDreamLayer.
  ///
  /// In zh, this message translates to:
  /// **'梦境层'**
  String get diagnosticDreamLayer;

  /// No description provided for @diagnosticDreamJailbreak.
  ///
  /// In zh, this message translates to:
  /// **'梦境破限'**
  String get diagnosticDreamJailbreak;

  /// No description provided for @diagnosticPhoneControlTool.
  ///
  /// In zh, this message translates to:
  /// **'手机自动化 · 角色授权'**
  String get diagnosticPhoneControlTool;

  /// No description provided for @diagnosticPhoneControlVision.
  ///
  /// In zh, this message translates to:
  /// **'手机自动化 · 视觉模型'**
  String get diagnosticPhoneControlVision;

  /// No description provided for @capabilityLastPollNone.
  ///
  /// In zh, this message translates to:
  /// **'最近周期补偿：暂无'**
  String get capabilityLastPollNone;

  /// No description provided for @capabilityLastPoll.
  ///
  /// In zh, this message translates to:
  /// **'最近周期补偿：{time}'**
  String capabilityLastPoll(String time);

  /// No description provided for @capabilityLastErrorNone.
  ///
  /// In zh, this message translates to:
  /// **'最近错误原因：无'**
  String get capabilityLastErrorNone;

  /// No description provided for @capabilityLastError.
  ///
  /// In zh, this message translates to:
  /// **'最近错误原因：{error}'**
  String capabilityLastError(String error);

  /// No description provided for @capabilityNativeRelayRunning.
  ///
  /// In zh, this message translates to:
  /// **'原生中继服务正在运行'**
  String get capabilityNativeRelayRunning;

  /// No description provided for @capabilityNativeRelayStopped.
  ///
  /// In zh, this message translates to:
  /// **'原生中继服务未运行；前台由 Flutter 每 5 秒读取主动消息'**
  String get capabilityNativeRelayStopped;

  /// No description provided for @noneStatus.
  ///
  /// In zh, this message translates to:
  /// **'无'**
  String get noneStatus;

  /// No description provided for @capabilityOverlayLastError.
  ///
  /// In zh, this message translates to:
  /// **'{base}\n权限已授予，但最近一次弹窗失败{time}：{error}'**
  String capabilityOverlayLastError(String base, String time, String error);

  /// No description provided for @capabilitySignalNone.
  ///
  /// In zh, this message translates to:
  /// **'最近信号时间：暂无'**
  String get capabilitySignalNone;

  /// No description provided for @capabilitySignalTime.
  ///
  /// In zh, this message translates to:
  /// **'最近信号时间：{time}'**
  String capabilitySignalTime(String time);

  /// No description provided for @capabilityHeartbeatNone.
  ///
  /// In zh, this message translates to:
  /// **'最近中继心跳：暂无'**
  String get capabilityHeartbeatNone;

  /// No description provided for @capabilityHeartbeatTime.
  ///
  /// In zh, this message translates to:
  /// **'最近中继心跳：{time}'**
  String capabilityHeartbeatTime(String time);

  /// No description provided for @capabilityRelayLastError.
  ///
  /// In zh, this message translates to:
  /// **'\n最近中继错误：{error}'**
  String capabilityRelayLastError(String error);

  /// No description provided for @capabilityRelayConfigWarning.
  ///
  /// In zh, this message translates to:
  /// **'\n已连接不等于后端已配置；请检查后端 relay_base_url / relay_topic 与此处完全一致。'**
  String get capabilityRelayConfigWarning;

  /// No description provided for @notEnabledStatus.
  ///
  /// In zh, this message translates to:
  /// **'未开启'**
  String get notEnabledStatus;

  /// No description provided for @sandboxSuffix.
  ///
  /// In zh, this message translates to:
  /// **'  ⚠ 沙盒'**
  String get sandboxSuffix;

  /// No description provided for @diagnosticReadError.
  ///
  /// In zh, this message translates to:
  /// **'{label}：读取失败 — {message}'**
  String diagnosticReadError(String label, String message);

  /// No description provided for @checkingStatus.
  ///
  /// In zh, this message translates to:
  /// **'检测中'**
  String get checkingStatus;

  /// No description provided for @notRunStatus.
  ///
  /// In zh, this message translates to:
  /// **'未运行'**
  String get notRunStatus;

  /// No description provided for @chatTodayLine.
  ///
  /// In zh, this message translates to:
  /// **'今日 · {date} · {time}'**
  String chatTodayLine(String date, String time);

  /// No description provided for @moodNeutral.
  ///
  /// In zh, this message translates to:
  /// **'平静'**
  String get moodNeutral;

  /// No description provided for @moodGentle.
  ///
  /// In zh, this message translates to:
  /// **'温柔'**
  String get moodGentle;

  /// No description provided for @moodThinking.
  ///
  /// In zh, this message translates to:
  /// **'在想事情'**
  String get moodThinking;

  /// No description provided for @moodHappy.
  ///
  /// In zh, this message translates to:
  /// **'开心'**
  String get moodHappy;

  /// No description provided for @moodSad.
  ///
  /// In zh, this message translates to:
  /// **'有点难过'**
  String get moodSad;

  /// No description provided for @moodSurprised.
  ///
  /// In zh, this message translates to:
  /// **'有点惊讶'**
  String get moodSurprised;

  /// No description provided for @moodAngry.
  ///
  /// In zh, this message translates to:
  /// **'有点生气'**
  String get moodAngry;

  /// No description provided for @moodSleepy.
  ///
  /// In zh, this message translates to:
  /// **'困困的'**
  String get moodSleepy;

  /// No description provided for @moodYandere.
  ///
  /// In zh, this message translates to:
  /// **'情绪很浓'**
  String get moodYandere;

  /// No description provided for @oemBackgroundGuide.
  ///
  /// In zh, this message translates to:
  /// **'厂商后台白名单参考：\n小米：设置 → 应用设置 → 应用管理 → {appName} → 省电策略/自启动 → 无限制并开启自启动\nOPPO：设置 → 应用 → 自启动/耗电管理 → {appName} → 允许后台运行\nvivo：设置 → 电池 → 后台耗电管理 → {appName} → 允许后台高耗电\n华为：设置 → 应用和服务 → 应用启动管理 → {appName} → 手动管理并允许后台活动'**
  String oemBackgroundGuide(String appName);

  /// No description provided for @settingsChatSection.
  ///
  /// In zh, this message translates to:
  /// **'聊天与表情'**
  String get settingsChatSection;

  /// No description provided for @settingsStickerTitle.
  ///
  /// In zh, this message translates to:
  /// **'接收表情包'**
  String get settingsStickerTitle;

  /// No description provided for @settingsStickerSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'关闭时不接收表情包消息'**
  String get settingsStickerSubtitle;

  /// No description provided for @vaultTitle.
  ///
  /// In zh, this message translates to:
  /// **'密码保险箱'**
  String get vaultTitle;

  /// No description provided for @vaultSettingsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'保管登录凭据，需要时填写'**
  String get vaultSettingsSubtitle;

  /// No description provided for @vaultAdd.
  ///
  /// In zh, this message translates to:
  /// **'新增凭据'**
  String get vaultAdd;

  /// No description provided for @vaultEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有保存的凭据'**
  String get vaultEmpty;

  /// No description provided for @vaultRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get vaultRetry;

  /// No description provided for @vaultPendingTitle.
  ///
  /// In zh, this message translates to:
  /// **'待填写'**
  String get vaultPendingTitle;

  /// No description provided for @vaultPendingHint.
  ///
  /// In zh, this message translates to:
  /// **'有登录信息需要你填写'**
  String get vaultPendingHint;

  /// No description provided for @vaultFillAction.
  ///
  /// In zh, this message translates to:
  /// **'填写'**
  String get vaultFillAction;

  /// No description provided for @vaultReject.
  ///
  /// In zh, this message translates to:
  /// **'拒绝填写'**
  String get vaultReject;

  /// No description provided for @vaultFieldLabel.
  ///
  /// In zh, this message translates to:
  /// **'名称'**
  String get vaultFieldLabel;

  /// No description provided for @vaultFieldSecret.
  ///
  /// In zh, this message translates to:
  /// **'密码 / 密钥'**
  String get vaultFieldSecret;

  /// No description provided for @vaultFieldKind.
  ///
  /// In zh, this message translates to:
  /// **'类型'**
  String get vaultFieldKind;

  /// No description provided for @vaultFieldSite.
  ///
  /// In zh, this message translates to:
  /// **'站点'**
  String get vaultFieldSite;

  /// No description provided for @vaultFieldUrl.
  ///
  /// In zh, this message translates to:
  /// **'网址'**
  String get vaultFieldUrl;

  /// No description provided for @vaultFieldUsername.
  ///
  /// In zh, this message translates to:
  /// **'账号'**
  String get vaultFieldUsername;

  /// No description provided for @vaultFieldNotes.
  ///
  /// In zh, this message translates to:
  /// **'备注'**
  String get vaultFieldNotes;

  /// No description provided for @vaultFieldEnabled.
  ///
  /// In zh, this message translates to:
  /// **'启用'**
  String get vaultFieldEnabled;

  /// No description provided for @vaultSave.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get vaultSave;

  /// No description provided for @vaultSaveAndEnable.
  ///
  /// In zh, this message translates to:
  /// **'保存并启用'**
  String get vaultSaveAndEnable;

  /// No description provided for @vaultCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get vaultCancel;

  /// No description provided for @vaultDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get vaultDelete;

  /// No description provided for @vaultDeleteConfirmTitle.
  ///
  /// In zh, this message translates to:
  /// **'删除这条凭据？'**
  String get vaultDeleteConfirmTitle;

  /// No description provided for @vaultDeleteConfirmBody.
  ///
  /// In zh, this message translates to:
  /// **'删除后无法恢复。'**
  String get vaultDeleteConfirmBody;

  /// No description provided for @vaultEdit.
  ///
  /// In zh, this message translates to:
  /// **'编辑'**
  String get vaultEdit;

  /// No description provided for @vaultView.
  ///
  /// In zh, this message translates to:
  /// **'查看'**
  String get vaultView;

  /// No description provided for @vaultClose.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get vaultClose;

  /// No description provided for @vaultNewTitle.
  ///
  /// In zh, this message translates to:
  /// **'新增凭据'**
  String get vaultNewTitle;

  /// No description provided for @vaultEditTitle.
  ///
  /// In zh, this message translates to:
  /// **'编辑凭据'**
  String get vaultEditTitle;

  /// No description provided for @vaultRequestTitle.
  ///
  /// In zh, this message translates to:
  /// **'需要你填写登录信息'**
  String get vaultRequestTitle;

  /// No description provided for @vaultSecretUnchangedHint.
  ///
  /// In zh, this message translates to:
  /// **'留空则不修改原来的密钥'**
  String get vaultSecretUnchangedHint;

  /// No description provided for @vaultRequiredHint.
  ///
  /// In zh, this message translates to:
  /// **'名称和密钥不能为空'**
  String get vaultRequiredHint;

  /// No description provided for @vaultKindPassword.
  ///
  /// In zh, this message translates to:
  /// **'密码'**
  String get vaultKindPassword;

  /// No description provided for @vaultKindApiKey.
  ///
  /// In zh, this message translates to:
  /// **'API 密钥'**
  String get vaultKindApiKey;

  /// No description provided for @vaultKindToken.
  ///
  /// In zh, this message translates to:
  /// **'令牌'**
  String get vaultKindToken;

  /// No description provided for @vaultKindCookie.
  ///
  /// In zh, this message translates to:
  /// **'Cookie'**
  String get vaultKindCookie;

  /// No description provided for @vaultKindSshKey.
  ///
  /// In zh, this message translates to:
  /// **'SSH 密钥'**
  String get vaultKindSshKey;

  /// No description provided for @vaultKindOther.
  ///
  /// In zh, this message translates to:
  /// **'其他'**
  String get vaultKindOther;

  /// No description provided for @vaultEnabledLabel.
  ///
  /// In zh, this message translates to:
  /// **'已启用'**
  String get vaultEnabledLabel;

  /// No description provided for @vaultDisabledLabel.
  ///
  /// In zh, this message translates to:
  /// **'已停用'**
  String get vaultDisabledLabel;

  /// No description provided for @settingsAutoPlayVoiceTitle.
  ///
  /// In zh, this message translates to:
  /// **'自动播放语音'**
  String get settingsAutoPlayVoiceTitle;

  /// No description provided for @settingsAutoPlayVoiceSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'需在后端已启用语音功能时开启'**
  String get settingsAutoPlayVoiceSubtitle;

  /// No description provided for @chatPullRefresh.
  ///
  /// In zh, this message translates to:
  /// **'下拉刷新最新历史'**
  String get chatPullRefresh;

  /// No description provided for @chatReleaseRefresh.
  ///
  /// In zh, this message translates to:
  /// **'松手刷新'**
  String get chatReleaseRefresh;

  /// No description provided for @chatRefreshing.
  ///
  /// In zh, this message translates to:
  /// **'正在刷新连接…'**
  String get chatRefreshing;

  /// No description provided for @chatRefreshComplete.
  ///
  /// In zh, this message translates to:
  /// **'历史记录已刷新'**
  String get chatRefreshComplete;

  /// No description provided for @chatRefreshUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法连接，请检查后端节点和访问 Token。'**
  String get chatRefreshUnavailable;

  /// No description provided for @imageDecodeFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法显示此图片，请尝试 PNG 或 JPEG 格式。'**
  String get imageDecodeFailed;

  /// No description provided for @imageCaptionTitle.
  ///
  /// In zh, this message translates to:
  /// **'图片说明'**
  String get imageCaptionTitle;

  /// No description provided for @imageCaptionHint.
  ///
  /// In zh, this message translates to:
  /// **'可选：和图片一起发送的文字'**
  String get imageCaptionHint;

  /// No description provided for @dreamNarrationSize.
  ///
  /// In zh, this message translates to:
  /// **'梦境旁白字号'**
  String get dreamNarrationSize;

  /// No description provided for @dreamChatSize.
  ///
  /// In zh, this message translates to:
  /// **'梦境聊天字号'**
  String get dreamChatSize;

  /// No description provided for @dreamActionSize.
  ///
  /// In zh, this message translates to:
  /// **'梦境动作字号'**
  String get dreamActionSize;

  /// No description provided for @showReasoning.
  ///
  /// In zh, this message translates to:
  /// **'显示思考入口'**
  String get showReasoning;

  /// No description provided for @expandReasoning.
  ///
  /// In zh, this message translates to:
  /// **'默认展开思考'**
  String get expandReasoning;

  /// No description provided for @reasoningLocal.
  ///
  /// In zh, this message translates to:
  /// **'仅影响本机显示'**
  String get reasoningLocal;

  /// No description provided for @reasoningOpen.
  ///
  /// In zh, this message translates to:
  /// **'展开思考'**
  String get reasoningOpen;

  /// No description provided for @reasoningClose.
  ///
  /// In zh, this message translates to:
  /// **'关闭思考'**
  String get reasoningClose;

  /// No description provided for @reasoningUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'思考暂未就绪，可重试'**
  String get reasoningUnavailable;

  /// No description provided for @reasoningHeading.
  ///
  /// In zh, this message translates to:
  /// **'{name}的内心活动：'**
  String reasoningHeading(String name);

  /// No description provided for @userDisplayName.
  ///
  /// In zh, this message translates to:
  /// **'用户昵称'**
  String get userDisplayName;

  /// No description provided for @userSignature.
  ///
  /// In zh, this message translates to:
  /// **'点击编辑签名'**
  String get userSignature;

  /// No description provided for @themeFontSize.
  ///
  /// In zh, this message translates to:
  /// **'界面字号'**
  String get themeFontSize;

  /// No description provided for @systemFont.
  ///
  /// In zh, this message translates to:
  /// **'系统字体'**
  String get systemFont;

  /// No description provided for @importFont.
  ///
  /// In zh, this message translates to:
  /// **'导入字体（TTF / OTF / TTC）'**
  String get importFont;

  /// No description provided for @fontImportFailed.
  ///
  /// In zh, this message translates to:
  /// **'字体导入失败：最多 10 个字体，每个不超过 20 MB，请选择有效字体文件'**
  String get fontImportFailed;

  /// No description provided for @themeImportJson.
  ///
  /// In zh, this message translates to:
  /// **'导入主题 JSON'**
  String get themeImportJson;

  /// No description provided for @themeImportFailed.
  ///
  /// In zh, this message translates to:
  /// **'主题导入失败：请选择完整的手机主题 JSON（256 KB 以内）'**
  String get themeImportFailed;

  /// No description provided for @reasoningOpacity.
  ///
  /// In zh, this message translates to:
  /// **'思考底面不透明度'**
  String get reasoningOpacity;

  /// No description provided for @dayAppearanceTheme.
  ///
  /// In zh, this message translates to:
  /// **'日间外观主题'**
  String get dayAppearanceTheme;

  /// No description provided for @nightAppearanceTheme.
  ///
  /// In zh, this message translates to:
  /// **'夜间外观主题'**
  String get nightAppearanceTheme;

  /// No description provided for @dreamUi.
  ///
  /// In zh, this message translates to:
  /// **'梦境 UI'**
  String get dreamUi;

  /// No description provided for @dreamNarrationColorLabel.
  ///
  /// In zh, this message translates to:
  /// **'旁白颜色'**
  String get dreamNarrationColorLabel;

  /// No description provided for @dreamChatColorLabel.
  ///
  /// In zh, this message translates to:
  /// **'聊天颜色'**
  String get dreamChatColorLabel;

  /// No description provided for @dreamActionColorLabel.
  ///
  /// In zh, this message translates to:
  /// **'动作颜色'**
  String get dreamActionColorLabel;

  /// No description provided for @dreamPreviewNarration.
  ///
  /// In zh, this message translates to:
  /// **'月光轻轻落在窗边。'**
  String get dreamPreviewNarration;

  /// No description provided for @dreamPreviewChat.
  ///
  /// In zh, this message translates to:
  /// **'今晚，想去哪里看看？'**
  String get dreamPreviewChat;

  /// No description provided for @dreamPreviewAction.
  ///
  /// In zh, this message translates to:
  /// **'轻轻握住你的手。'**
  String get dreamPreviewAction;

  /// No description provided for @settingsDayChatBackgroundTitle.
  ///
  /// In zh, this message translates to:
  /// **'日间背景'**
  String get settingsDayChatBackgroundTitle;

  /// No description provided for @settingsNightChatBackgroundTitle.
  ///
  /// In zh, this message translates to:
  /// **'夜间背景'**
  String get settingsNightChatBackgroundTitle;

  /// No description provided for @dreamDescriptionOpacity.
  ///
  /// In zh, this message translates to:
  /// **'描写底色不透明度'**
  String get dreamDescriptionOpacity;

  /// No description provided for @lifeImportRecognition.
  ///
  /// In zh, this message translates to:
  /// **'导入识别'**
  String get lifeImportRecognition;

  /// No description provided for @lifeRecognitionDescription.
  ///
  /// In zh, this message translates to:
  /// **'识别结果'**
  String get lifeRecognitionDescription;

  /// No description provided for @lifeRecognitionHelp.
  ///
  /// In zh, this message translates to:
  /// **'饮食、购物车用视觉描述，账单用 OCR 提取文字。分类和日期以你选择的为准；手填标题、备注与明细不会被识别覆盖。识别描述单独保存，可在备注中补充或纠正。'**
  String get lifeRecognitionHelp;

  /// No description provided for @calendarTitle.
  ///
  /// In zh, this message translates to:
  /// **'聊天情况'**
  String get calendarTitle;

  /// No description provided for @calendarSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'把每一天，留在色彩里'**
  String get calendarSubtitle;

  /// No description provided for @calendarPalette.
  ///
  /// In zh, this message translates to:
  /// **'聊天情况配色'**
  String get calendarPalette;

  /// No description provided for @calendarJade.
  ///
  /// In zh, this message translates to:
  /// **'苔绿'**
  String get calendarJade;

  /// No description provided for @calendarBlue.
  ///
  /// In zh, this message translates to:
  /// **'雾蓝'**
  String get calendarBlue;

  /// No description provided for @calendarRose.
  ///
  /// In zh, this message translates to:
  /// **'蔷薇'**
  String get calendarRose;

  /// No description provided for @calendarAmber.
  ///
  /// In zh, this message translates to:
  /// **'暖杏'**
  String get calendarAmber;

  /// No description provided for @calendarDay.
  ///
  /// In zh, this message translates to:
  /// **'日'**
  String get calendarDay;

  /// No description provided for @calendarWeek.
  ///
  /// In zh, this message translates to:
  /// **'周'**
  String get calendarWeek;

  /// No description provided for @calendarMonth.
  ///
  /// In zh, this message translates to:
  /// **'月'**
  String get calendarMonth;

  /// No description provided for @calendarYear.
  ///
  /// In zh, this message translates to:
  /// **'年'**
  String get calendarYear;

  /// No description provided for @calendarTogether.
  ///
  /// In zh, this message translates to:
  /// **'和 {name} 的每一天'**
  String calendarTogether(String name);

  /// No description provided for @calendarStreak.
  ///
  /// In zh, this message translates to:
  /// **'你已经持续和 {name} 聊了 {days} 天了'**
  String calendarStreak(String name, String days);

  /// No description provided for @calendarStreakHelp.
  ///
  /// In zh, this message translates to:
  /// **'连续有对话的日子，从今天或昨天算起；历史缺失时仅显示已确认的天数。'**
  String get calendarStreakHelp;

  /// No description provided for @calendarLess.
  ///
  /// In zh, this message translates to:
  /// **'少'**
  String get calendarLess;

  /// No description provided for @calendarMore.
  ///
  /// In zh, this message translates to:
  /// **'多'**
  String get calendarMore;

  /// No description provided for @calendarUnknown.
  ///
  /// In zh, this message translates to:
  /// **'— 暂无数据'**
  String get calendarUnknown;

  /// No description provided for @calendarPeriodTotals.
  ///
  /// In zh, this message translates to:
  /// **'这段时光'**
  String get calendarPeriodTotals;

  /// No description provided for @calendarPartial.
  ///
  /// In zh, this message translates to:
  /// **'部分记录或用量缺失，仅汇总已知数据。'**
  String get calendarPartial;

  /// No description provided for @calendarFuture.
  ///
  /// In zh, this message translates to:
  /// **'这一天还没有到来'**
  String get calendarFuture;

  /// No description provided for @calendarComplete.
  ///
  /// In zh, this message translates to:
  /// **'当日记录完整'**
  String get calendarComplete;

  /// No description provided for @calendarRounds.
  ///
  /// In zh, this message translates to:
  /// **'聊天轮数'**
  String get calendarRounds;

  /// No description provided for @calendarTokens.
  ///
  /// In zh, this message translates to:
  /// **'Token 用量'**
  String get calendarTokens;

  /// No description provided for @calendarTools.
  ///
  /// In zh, this message translates to:
  /// **'工具调用'**
  String get calendarTools;

  /// No description provided for @calendarImages.
  ///
  /// In zh, this message translates to:
  /// **'图片识别张次'**
  String get calendarImages;

  /// No description provided for @calendarInput.
  ///
  /// In zh, this message translates to:
  /// **'输入 Token'**
  String get calendarInput;

  /// No description provided for @calendarOutput.
  ///
  /// In zh, this message translates to:
  /// **'输出 Token'**
  String get calendarOutput;

  /// No description provided for @calendarModels.
  ///
  /// In zh, this message translates to:
  /// **'模型调用'**
  String get calendarModels;

  /// No description provided for @calendarMissing.
  ///
  /// In zh, this message translates to:
  /// **'缺失用量的调用'**
  String get calendarMissing;

  /// No description provided for @calendarMetricHelp.
  ///
  /// In zh, this message translates to:
  /// **'日期按服务器时区统计。聊天轮数为现实对话的一问一答，不含主动消息和梦境。工具调用含执行失败；图片按提交给视觉／OCR 的张次计，重复识别重复计。Token 为当前角色已覆盖模型出口的用量，可含后台与梦境，不等同于完整账单。'**
  String get calendarMetricHelp;

  /// No description provided for @showToolActivity.
  ///
  /// In zh, this message translates to:
  /// **'显示工具调用'**
  String get showToolActivity;

  /// No description provided for @toolActivityLocal.
  ///
  /// In zh, this message translates to:
  /// **'只影响本机显示，回执随聊天历史刷新'**
  String get toolActivityLocal;

  /// No description provided for @toolActivitySuccess.
  ///
  /// In zh, this message translates to:
  /// **'调用成功'**
  String get toolActivitySuccess;

  /// No description provided for @toolActivityError.
  ///
  /// In zh, this message translates to:
  /// **'调用失败'**
  String get toolActivityError;

  /// No description provided for @toolActivityUnknown.
  ///
  /// In zh, this message translates to:
  /// **'结果未知'**
  String get toolActivityUnknown;

  /// No description provided for @toolActivityPending.
  ///
  /// In zh, this message translates to:
  /// **'等待确认'**
  String get toolActivityPending;

  /// No description provided for @toolActivityRunning.
  ///
  /// In zh, this message translates to:
  /// **'调用中'**
  String get toolActivityRunning;

  /// No description provided for @toolActivityGroupCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 项调用'**
  String toolActivityGroupCount(int count);

  /// No description provided for @dreamTransitionFailed.
  ///
  /// In zh, this message translates to:
  /// **'梦境退出或恢复尚未确认成功，请重试。'**
  String get dreamTransitionFailed;

  /// No description provided for @dailyInterface.
  ///
  /// In zh, this message translates to:
  /// **'日常界面'**
  String get dailyInterface;

  /// No description provided for @dreamInterface.
  ///
  /// In zh, this message translates to:
  /// **'梦境界面'**
  String get dreamInterface;

  /// No description provided for @layoutClassic.
  ///
  /// In zh, this message translates to:
  /// **'经典版'**
  String get layoutClassic;

  /// No description provided for @layoutLetter.
  ///
  /// In zh, this message translates to:
  /// **'书信阅读'**
  String get layoutLetter;

  /// No description provided for @layoutReverie.
  ///
  /// In zh, this message translates to:
  /// **'黑粉梦核'**
  String get layoutReverie;

  /// No description provided for @layoutNoir.
  ///
  /// In zh, this message translates to:
  /// **'黑粉梦核'**
  String get layoutNoir;

  /// No description provided for @layoutMessenger.
  ///
  /// In zh, this message translates to:
  /// **'微信风格'**
  String get layoutMessenger;

  /// No description provided for @layoutMoonlit.
  ///
  /// In zh, this message translates to:
  /// **'月夜剧场'**
  String get layoutMoonlit;

  /// No description provided for @layoutMenu.
  ///
  /// In zh, this message translates to:
  /// **'更多'**
  String get layoutMenu;

  /// No description provided for @referenceChatTab.
  ///
  /// In zh, this message translates to:
  /// **'来信'**
  String get referenceChatTab;

  /// No description provided for @referenceUsageTab.
  ///
  /// In zh, this message translates to:
  /// **'使用情况'**
  String get referenceUsageTab;

  /// No description provided for @referenceUsageTitle.
  ///
  /// In zh, this message translates to:
  /// **'时光，有迹可循。'**
  String get referenceUsageTitle;

  /// No description provided for @referenceDiaryTab.
  ///
  /// In zh, this message translates to:
  /// **'碎片'**
  String get referenceDiaryTab;

  /// No description provided for @referenceGardenTab.
  ///
  /// In zh, this message translates to:
  /// **'花园'**
  String get referenceGardenTab;

  /// No description provided for @referencePaperBrand.
  ///
  /// In zh, this message translates to:
  /// **'我们之间'**
  String get referencePaperBrand;

  /// No description provided for @referencePaperSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'把陪伴，写进日常。'**
  String get referencePaperSubtitle;

  /// No description provided for @referenceDiaryTitle.
  ///
  /// In zh, this message translates to:
  /// **'把平凡，留住。'**
  String get referenceDiaryTitle;

  /// No description provided for @referenceFragmentsTitle.
  ///
  /// In zh, this message translates to:
  /// **'那些没有说出口的，\n都变成了星星。'**
  String get referenceFragmentsTitle;

  /// No description provided for @referenceGardenTitle.
  ///
  /// In zh, this message translates to:
  /// **'一起慢慢长大。'**
  String get referenceGardenTitle;

  /// No description provided for @referenceWindowGardenTitle.
  ///
  /// In zh, this message translates to:
  /// **'在世界的缝隙里，\n种一朵想念。'**
  String get referenceWindowGardenTitle;

  /// No description provided for @referenceGardenGrowing.
  ///
  /// In zh, this message translates to:
  /// **'花槽'**
  String get referenceGardenGrowing;

  /// No description provided for @referenceGardenHarvest.
  ///
  /// In zh, this message translates to:
  /// **'已采收'**
  String get referenceGardenHarvest;

  /// No description provided for @referenceGardenVase.
  ///
  /// In zh, this message translates to:
  /// **'花瓶'**
  String get referenceGardenVase;

  /// No description provided for @referenceMoonlitTitle.
  ///
  /// In zh, this message translates to:
  /// **'世界安静下来，\n只剩下我们。'**
  String get referenceMoonlitTitle;

  /// No description provided for @referenceMoonlitSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'向下走进今晚的故事'**
  String get referenceMoonlitSubtitle;

  /// No description provided for @dreamAppearanceTheme.
  ///
  /// In zh, this message translates to:
  /// **'梦境外观主题'**
  String get dreamAppearanceTheme;

  /// No description provided for @dreamLayoutTheatre.
  ///
  /// In zh, this message translates to:
  /// **'金色剧场'**
  String get dreamLayoutTheatre;

  /// No description provided for @dreamLayoutOrbit.
  ///
  /// In zh, this message translates to:
  /// **'靛蓝轨道'**
  String get dreamLayoutOrbit;

  /// No description provided for @dreamTheatreTitle.
  ///
  /// In zh, this message translates to:
  /// **'今夜，\n只听见你。'**
  String get dreamTheatreTitle;

  /// No description provided for @dreamOrbitTitle.
  ///
  /// In zh, this message translates to:
  /// **'我们之间\n没有距离'**
  String get dreamOrbitTitle;

  /// No description provided for @dreamDefaultPreset.
  ///
  /// In zh, this message translates to:
  /// **'{theme} · 默认'**
  String dreamDefaultPreset(String theme);

  /// No description provided for @dreamCurrentPreset.
  ///
  /// In zh, this message translates to:
  /// **'当前选用：{name}'**
  String dreamCurrentPreset(String name);

  /// No description provided for @dreamPresetNameRequired.
  ///
  /// In zh, this message translates to:
  /// **'请为预设填写名称'**
  String get dreamPresetNameRequired;

  /// No description provided for @dreamAppearanceSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'保存未完成，请重试'**
  String get dreamAppearanceSaveFailed;

  /// No description provided for @dreamAppearanceApplied.
  ///
  /// In zh, this message translates to:
  /// **'已选用此梦境外观'**
  String get dreamAppearanceApplied;

  /// No description provided for @dreamUsePreset.
  ///
  /// In zh, this message translates to:
  /// **'选用预设'**
  String get dreamUsePreset;

  /// No description provided for @dreamSaveAsNewPreset.
  ///
  /// In zh, this message translates to:
  /// **'另存为新预设'**
  String get dreamSaveAsNewPreset;

  /// No description provided for @dreamDayFluidColors.
  ///
  /// In zh, this message translates to:
  /// **'日间流体颜色'**
  String get dreamDayFluidColors;

  /// No description provided for @dreamNightFluidColors.
  ///
  /// In zh, this message translates to:
  /// **'夜间流体颜色'**
  String get dreamNightFluidColors;

  /// No description provided for @dreamFluidColorOne.
  ///
  /// In zh, this message translates to:
  /// **'底色'**
  String get dreamFluidColorOne;

  /// No description provided for @dreamFluidColorTwo.
  ///
  /// In zh, this message translates to:
  /// **'流光'**
  String get dreamFluidColorTwo;

  /// No description provided for @dreamFluidColorThree.
  ///
  /// In zh, this message translates to:
  /// **'高光'**
  String get dreamFluidColorThree;

  /// No description provided for @dreamFluidParameters.
  ///
  /// In zh, this message translates to:
  /// **'流体与玻璃'**
  String get dreamFluidParameters;

  /// No description provided for @dreamFlowSpeed.
  ///
  /// In zh, this message translates to:
  /// **'流动速度'**
  String get dreamFlowSpeed;

  /// No description provided for @dreamFlowScale.
  ///
  /// In zh, this message translates to:
  /// **'流体尺寸'**
  String get dreamFlowScale;

  /// No description provided for @dreamFlowWarp.
  ///
  /// In zh, this message translates to:
  /// **'扭曲幅度'**
  String get dreamFlowWarp;

  /// No description provided for @dreamFlowSeed.
  ///
  /// In zh, this message translates to:
  /// **'随机种子'**
  String get dreamFlowSeed;

  /// No description provided for @dreamGlassThickness.
  ///
  /// In zh, this message translates to:
  /// **'玻璃厚度'**
  String get dreamGlassThickness;

  /// No description provided for @dreamGlassReflection.
  ///
  /// In zh, this message translates to:
  /// **'边缘反射'**
  String get dreamGlassReflection;

  /// No description provided for @dreamRestoreFlowDefaults.
  ///
  /// In zh, this message translates to:
  /// **'恢复默认颜色与参数'**
  String get dreamRestoreFlowDefaults;

  /// No description provided for @dreamImageBackgroundLegacy.
  ///
  /// In zh, this message translates to:
  /// **'用于经典与月夜主题，流体主题使用上方配色'**
  String get dreamImageBackgroundLegacy;

  /// No description provided for @dreamAppearancePreview.
  ///
  /// In zh, this message translates to:
  /// **'外观预览'**
  String get dreamAppearancePreview;

  /// No description provided for @dreamTheatreEyebrow.
  ///
  /// In zh, this message translates to:
  /// **'AFTER HOURS'**
  String get dreamTheatreEyebrow;

  /// No description provided for @dreamOrbitEyebrow.
  ///
  /// In zh, this message translates to:
  /// **'BETWEEN STARS'**
  String get dreamOrbitEyebrow;

  /// No description provided for @dreamPreviewDay.
  ///
  /// In zh, this message translates to:
  /// **'日间'**
  String get dreamPreviewDay;

  /// No description provided for @dreamPreviewNight.
  ///
  /// In zh, this message translates to:
  /// **'夜间'**
  String get dreamPreviewNight;

  /// No description provided for @composerEmojiTooltip.
  ///
  /// In zh, this message translates to:
  /// **'表情'**
  String get composerEmojiTooltip;

  /// No description provided for @messengerTimestamp.
  ///
  /// In zh, this message translates to:
  /// **'{month}月{day}日 {time}'**
  String messengerTimestamp(int month, int day, String time);

  /// No description provided for @wujianChatTab.
  ///
  /// In zh, this message translates to:
  /// **'对话'**
  String get wujianChatTab;

  /// No description provided for @wujianStudioTab.
  ///
  /// In zh, this message translates to:
  /// **'空间'**
  String get wujianStudioTab;

  /// No description provided for @wujianLifeTab.
  ///
  /// In zh, this message translates to:
  /// **'生活'**
  String get wujianLifeTab;

  /// No description provided for @topBarPresent.
  ///
  /// In zh, this message translates to:
  /// **'此刻与你同在'**
  String get topBarPresent;

  /// No description provided for @topBarAway.
  ///
  /// In zh, this message translates to:
  /// **'暂时不在'**
  String get topBarAway;

  /// No description provided for @topBarReserved.
  ///
  /// In zh, this message translates to:
  /// **'预留入口'**
  String get topBarReserved;

  /// No description provided for @drawerImmersiveSection.
  ///
  /// In zh, this message translates to:
  /// **'沉浸与共玩'**
  String get drawerImmersiveSection;

  /// No description provided for @drawerThemeSection.
  ///
  /// In zh, this message translates to:
  /// **'主题与手机端设置'**
  String get drawerThemeSection;

  /// No description provided for @drawerDreamEntry.
  ///
  /// In zh, this message translates to:
  /// **'入梦'**
  String get drawerDreamEntry;

  /// No description provided for @drawerDreamEntrySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'进入独立沉浸梦境空间'**
  String get drawerDreamEntrySubtitle;

  /// No description provided for @drawerTogetherEntry.
  ///
  /// In zh, this message translates to:
  /// **'一起做事'**
  String get drawerTogetherEntry;

  /// No description provided for @drawerTogetherEntrySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'共读、棋类与外部能力连接'**
  String get drawerTogetherEntrySubtitle;

  /// No description provided for @drawerAppearanceEntry.
  ///
  /// In zh, this message translates to:
  /// **'阅读外观与主题预设'**
  String get drawerAppearanceEntry;

  /// No description provided for @drawerAppearanceEntrySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'字体、背景墙、思考与显示细节'**
  String get drawerAppearanceEntrySubtitle;

  /// No description provided for @drawerConnectionEntry.
  ///
  /// In zh, this message translates to:
  /// **'连接、通知与本机能力'**
  String get drawerConnectionEntry;

  /// No description provided for @drawerConnectionEntrySubtitle.
  ///
  /// In zh, this message translates to:
  /// **'节点令牌、中继唤醒、语音与诊断'**
  String get drawerConnectionEntrySubtitle;

  /// No description provided for @drawerConnectionHint.
  ///
  /// In zh, this message translates to:
  /// **'策略与模型配置请在管理面板调整'**
  String get drawerConnectionHint;

  /// No description provided for @drawerEditProfileHint.
  ///
  /// In zh, this message translates to:
  /// **'点击修改称呼或个人徽标'**
  String get drawerEditProfileHint;

  /// No description provided for @lifeMemoryTab.
  ///
  /// In zh, this message translates to:
  /// **'记忆'**
  String get lifeMemoryTab;

  /// No description provided for @lifeCalendarTab.
  ///
  /// In zh, this message translates to:
  /// **'日历'**
  String get lifeCalendarTab;

  /// No description provided for @lifeRecordsTab.
  ///
  /// In zh, this message translates to:
  /// **'记录'**
  String get lifeRecordsTab;

  /// No description provided for @lifeDiaryTab.
  ///
  /// In zh, this message translates to:
  /// **'日记'**
  String get lifeDiaryTab;

  /// No description provided for @lifeGardenTab.
  ///
  /// In zh, this message translates to:
  /// **'花园'**
  String get lifeGardenTab;

  /// No description provided for @lifeMemoryEmpty.
  ///
  /// In zh, this message translates to:
  /// **'纪念日与长期记忆摘要还没有接入手机端，这里先诚实留空。'**
  String get lifeMemoryEmpty;

  /// No description provided for @studioTitle.
  ///
  /// In zh, this message translates to:
  /// **'创作空间'**
  String get studioTitle;

  /// No description provided for @studioAllSpaces.
  ///
  /// In zh, this message translates to:
  /// **'全部空间'**
  String get studioAllSpaces;

  /// No description provided for @studioAllItems.
  ///
  /// In zh, this message translates to:
  /// **'全部产物'**
  String get studioAllItems;

  /// No description provided for @studioSearchHint.
  ///
  /// In zh, this message translates to:
  /// **'搜索空间或内容…'**
  String get studioSearchHint;

  /// No description provided for @studioEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有取回任何空间。后端空间接口上线后，这里会显示真实空间。'**
  String get studioEmpty;

  /// No description provided for @studioAllContent.
  ///
  /// In zh, this message translates to:
  /// **'全部内容 · 原版'**
  String get studioAllContent;

  /// No description provided for @studioDesignedView.
  ///
  /// In zh, this message translates to:
  /// **'空间设计'**
  String get studioDesignedView;

  /// No description provided for @studioItemsEmpty.
  ///
  /// In zh, this message translates to:
  /// **'这个空间里还没有产物。'**
  String get studioItemsEmpty;

  /// No description provided for @studioBackToHub.
  ///
  /// In zh, this message translates to:
  /// **'返回全部空间'**
  String get studioBackToHub;

  /// No description provided for @mcpSectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'已连接的外部能力'**
  String get mcpSectionTitle;

  /// No description provided for @mcpConnected.
  ///
  /// In zh, this message translates to:
  /// **'已连接'**
  String get mcpConnected;

  /// No description provided for @mcpNotStarted.
  ///
  /// In zh, this message translates to:
  /// **'未启动'**
  String get mcpNotStarted;

  /// No description provided for @mcpUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'外部能力状态暂时取不到，稍后再看。'**
  String get mcpUnavailable;

  /// No description provided for @dreamSettingsEntry.
  ///
  /// In zh, this message translates to:
  /// **'梦境设置'**
  String get dreamSettingsEntry;

  /// No description provided for @dreamWake.
  ///
  /// In zh, this message translates to:
  /// **'醒来'**
  String get dreamWake;

  /// No description provided for @chatSyncFailed.
  ///
  /// In zh, this message translates to:
  /// **'消息暂时未能同步，请稍后重试。'**
  String get chatSyncFailed;

  /// No description provided for @chatConnectionBannerOffline.
  ///
  /// In zh, this message translates to:
  /// **'当前连不上服务器，轻触查看或重试'**
  String get chatConnectionBannerOffline;

  /// No description provided for @chatConnectionBannerAuth.
  ///
  /// In zh, this message translates to:
  /// **'访问密钥或权限需要更新，轻触查看'**
  String get chatConnectionBannerAuth;

  /// No description provided for @chatConnectionBannerRetry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get chatConnectionBannerRetry;

  /// No description provided for @studioTypeNote.
  ///
  /// In zh, this message translates to:
  /// **'便签'**
  String get studioTypeNote;

  /// No description provided for @studioTypeWidget.
  ///
  /// In zh, this message translates to:
  /// **'组件'**
  String get studioTypeWidget;

  /// No description provided for @studioTypeArtifact.
  ///
  /// In zh, this message translates to:
  /// **'产物'**
  String get studioTypeArtifact;

  /// No description provided for @studioTypeSelf.
  ///
  /// In zh, this message translates to:
  /// **'自存文件'**
  String get studioTypeSelf;

  /// No description provided for @studioTypeDiary.
  ///
  /// In zh, this message translates to:
  /// **'日记'**
  String get studioTypeDiary;

  /// No description provided for @studioTypeFile.
  ///
  /// In zh, this message translates to:
  /// **'文件'**
  String get studioTypeFile;

  /// No description provided for @studioOpenContent.
  ///
  /// In zh, this message translates to:
  /// **'查看内容'**
  String get studioOpenContent;

  /// No description provided for @studioPreviewUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法读取这个条目的内容。'**
  String get studioPreviewUnavailable;

  /// No description provided for @studioLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'创作空间暂时加载失败，请稍后重试。'**
  String get studioLoadFailed;

  /// No description provided for @studioItemCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 个条目'**
  String studioItemCount(int count);

  /// No description provided for @lifeMemoryNoteTitle.
  ///
  /// In zh, this message translates to:
  /// **'最近记下'**
  String get lifeMemoryNoteTitle;

  /// No description provided for @lifeMemoryNoteEmpty.
  ///
  /// In zh, this message translates to:
  /// **'最近还没有写下新的日记摘记。'**
  String get lifeMemoryNoteEmpty;

  /// No description provided for @lifeMemoryTodayCount.
  ///
  /// In zh, this message translates to:
  /// **'今日记忆'**
  String get lifeMemoryTodayCount;

  /// No description provided for @lifeMemoryDiaryCount.
  ///
  /// In zh, this message translates to:
  /// **'日记'**
  String get lifeMemoryDiaryCount;

  /// No description provided for @lifeMomentsTodayTitle.
  ///
  /// In zh, this message translates to:
  /// **'今日动向'**
  String get lifeMomentsTodayTitle;

  /// No description provided for @lifeMemoryRecentTitle.
  ///
  /// In zh, this message translates to:
  /// **'共同记忆'**
  String get lifeMemoryRecentTitle;

  /// No description provided for @lifeMemoryLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'记忆摘要暂时取不到，请稍后再试。'**
  String get lifeMemoryLoadFailed;

  /// No description provided for @lifeMemoryNone.
  ///
  /// In zh, this message translates to:
  /// **'暂时还没有可显示的记忆摘要。'**
  String get lifeMemoryNone;

  /// No description provided for @lifeMemoryShowMore.
  ///
  /// In zh, this message translates to:
  /// **'展开更多'**
  String get lifeMemoryShowMore;

  /// No description provided for @lifeMemoryShowLess.
  ///
  /// In zh, this message translates to:
  /// **'收起'**
  String get lifeMemoryShowLess;

  /// No description provided for @lifeMemorySourceMidTerm.
  ///
  /// In zh, this message translates to:
  /// **'近期事件'**
  String get lifeMemorySourceMidTerm;

  /// No description provided for @lifeMemorySourceEpisodic.
  ///
  /// In zh, this message translates to:
  /// **'长期记忆'**
  String get lifeMemorySourceEpisodic;

  /// No description provided for @notificationBackgroundHelp.
  ///
  /// In zh, this message translates to:
  /// **'后台收不到消息？'**
  String get notificationBackgroundHelp;

  /// No description provided for @notificationEdgeTitle.
  ///
  /// In zh, this message translates to:
  /// **'消息悬浮球'**
  String get notificationEdgeTitle;

  /// No description provided for @notificationEdgeOff.
  ///
  /// In zh, this message translates to:
  /// **'在屏幕边缘提醒新消息，点按打开聊天。'**
  String get notificationEdgeOff;

  /// No description provided for @notificationEdgePermission.
  ///
  /// In zh, this message translates to:
  /// **'允许显示悬浮窗后，回来开启。'**
  String get notificationEdgePermission;

  /// No description provided for @notificationEdgeRunning.
  ///
  /// In zh, this message translates to:
  /// **'已显示，可拖到屏幕另一侧。'**
  String get notificationEdgeRunning;

  /// No description provided for @notificationEdgeStopped.
  ///
  /// In zh, this message translates to:
  /// **'未运行，请检查通知权限后重试。'**
  String get notificationEdgeStopped;

  /// No description provided for @notificationEdgeHuaweiTitle.
  ///
  /// In zh, this message translates to:
  /// **'华为手机收不到提醒？'**
  String get notificationEdgeHuaweiTitle;

  /// No description provided for @notificationEdgeHuaweiSteps.
  ///
  /// In zh, this message translates to:
  /// **'在系统设置中搜索「应用启动管理」，找到 PresenceKit，选择手动管理，允许后台活动。然后回到这里检查悬浮球。'**
  String get notificationEdgeHuaweiSteps;

  /// No description provided for @notificationBubbleTitle.
  ///
  /// In zh, this message translates to:
  /// **'系统聊天气泡'**
  String get notificationBubbleTitle;

  /// No description provided for @notificationBubbleHint.
  ///
  /// In zh, this message translates to:
  /// **'由 Android 显示为会话气泡。'**
  String get notificationBubbleHint;

  /// No description provided for @notificationBubbleQuiet.
  ///
  /// In zh, this message translates to:
  /// **'气泡更新不重复提示'**
  String get notificationBubbleQuiet;

  /// No description provided for @notificationBubbleSystem.
  ///
  /// In zh, this message translates to:
  /// **'安卓通知设置'**
  String get notificationBubbleSystem;

  /// No description provided for @notificationSettingsTitle.
  ///
  /// In zh, this message translates to:
  /// **'消息通知'**
  String get notificationSettingsTitle;

  /// No description provided for @notificationSettingsUnknown.
  ///
  /// In zh, this message translates to:
  /// **'暂时无法读取通知设置，请重试。'**
  String get notificationSettingsUnknown;

  /// No description provided for @notificationSettingsOff.
  ///
  /// In zh, this message translates to:
  /// **'已关闭'**
  String get notificationSettingsOff;

  /// No description provided for @notificationSettingsCredential.
  ///
  /// In zh, this message translates to:
  /// **'请先设置后端地址和访问凭据。'**
  String get notificationSettingsCredential;

  /// No description provided for @notificationSettingsPermission.
  ///
  /// In zh, this message translates to:
  /// **'还需要在系统设置中允许消息通知。'**
  String get notificationSettingsPermission;

  /// No description provided for @notificationSettingsSystem.
  ///
  /// In zh, this message translates to:
  /// **'系统推送'**
  String get notificationSettingsSystem;

  /// No description provided for @notificationSettingsCompatibility.
  ///
  /// In zh, this message translates to:
  /// **'后台接收'**
  String get notificationSettingsCompatibility;

  /// No description provided for @notificationSettingsFailed.
  ///
  /// In zh, this message translates to:
  /// **'未能读取或保存通知设置，请重试。'**
  String get notificationSettingsFailed;

  /// No description provided for @notificationSettingsAdvanced.
  ///
  /// In zh, this message translates to:
  /// **'高级：接收方式'**
  String get notificationSettingsAdvanced;

  /// No description provided for @notificationSettingsRelay.
  ///
  /// In zh, this message translates to:
  /// **'未配置时定期收取消息。'**
  String get notificationSettingsRelay;

  /// No description provided for @notificationBarTitle.
  ///
  /// In zh, this message translates to:
  /// **'通知栏'**
  String get notificationBarTitle;

  /// No description provided for @notificationBarOptionalEdge.
  ///
  /// In zh, this message translates to:
  /// **'消息悬浮球（可选）'**
  String get notificationBarOptionalEdge;

  /// No description provided for @notificationBarOptionalBubble.
  ///
  /// In zh, this message translates to:
  /// **'系统聊天气泡（可选）'**
  String get notificationBarOptionalBubble;

  /// No description provided for @notificationBarSignIn.
  ///
  /// In zh, this message translates to:
  /// **'请先登录'**
  String get notificationBarSignIn;

  /// No description provided for @notificationBarGrantAccess.
  ///
  /// In zh, this message translates to:
  /// **'请在系统设置中允许通知'**
  String get notificationBarGrantAccess;

  /// No description provided for @notificationBarRestart.
  ///
  /// In zh, this message translates to:
  /// **'未运行，点开关重试'**
  String get notificationBarRestart;

  /// No description provided for @notificationBarEdgeActive.
  ///
  /// In zh, this message translates to:
  /// **'已显示'**
  String get notificationBarEdgeActive;

  /// No description provided for @notificationBarPowerHint.
  ///
  /// In zh, this message translates to:
  /// **'系统停止了服务，请检查后台耗电限制。'**
  String get notificationBarPowerHint;

  /// No description provided for @notificationBarCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消开启'**
  String get notificationBarCancel;

  /// No description provided for @notificationBarRoute.
  ///
  /// In zh, this message translates to:
  /// **'收信方式'**
  String get notificationBarRoute;

  /// No description provided for @notificationBarLiveRelay.
  ///
  /// In zh, this message translates to:
  /// **'前台接收 · 后台信号唤醒'**
  String get notificationBarLiveRelay;

  /// No description provided for @notificationBarLivePoll.
  ///
  /// In zh, this message translates to:
  /// **'前台接收 · 后台定期收取'**
  String get notificationBarLivePoll;

  /// No description provided for @notificationBarRelay.
  ///
  /// In zh, this message translates to:
  /// **'信号唤醒'**
  String get notificationBarRelay;

  /// No description provided for @notificationBarConnecting.
  ///
  /// In zh, this message translates to:
  /// **'连接中'**
  String get notificationBarConnecting;

  /// No description provided for @notificationBarPoll.
  ///
  /// In zh, this message translates to:
  /// **'定期收取'**
  String get notificationBarPoll;

  /// No description provided for @notificationBarRunning.
  ///
  /// In zh, this message translates to:
  /// **'服务运行中'**
  String get notificationBarRunning;

  /// No description provided for @notificationBarStopped.
  ///
  /// In zh, this message translates to:
  /// **'服务未运行'**
  String get notificationBarStopped;

  /// No description provided for @notificationBarChoice.
  ///
  /// In zh, this message translates to:
  /// **'通知栏开关'**
  String get notificationBarChoice;

  /// No description provided for @dreamModeSandboxTitle.
  ///
  /// In zh, this message translates to:
  /// **'自由'**
  String get dreamModeSandboxTitle;

  /// No description provided for @dreamModeSandboxHint.
  ///
  /// In zh, this message translates to:
  /// **'不带固定剧本，顺着此刻与设定自由入梦。'**
  String get dreamModeSandboxHint;

  /// No description provided for @dreamModeScenarioTitle.
  ///
  /// In zh, this message translates to:
  /// **'剧本'**
  String get dreamModeScenarioTitle;

  /// No description provided for @dreamModeScenarioHint.
  ///
  /// In zh, this message translates to:
  /// **'挑一个写好的故事，跟着章节往前走。'**
  String get dreamModeScenarioHint;

  /// No description provided for @dreamModeRpgTitle.
  ///
  /// In zh, this message translates to:
  /// **'跑团'**
  String get dreamModeRpgTitle;

  /// No description provided for @dreamModeRpgHint.
  ///
  /// In zh, this message translates to:
  /// **'主持人按剧本和规则推进，你可以和角色对话，也可以向主持人描述行动。'**
  String get dreamModeRpgHint;

  /// No description provided for @dreamModeMirrorTitle.
  ///
  /// In zh, this message translates to:
  /// **'心镜'**
  String get dreamModeMirrorTitle;

  /// No description provided for @dreamModeMirrorHint.
  ///
  /// In zh, this message translates to:
  /// **'依据近来的聊天氛围生成梦境，正在筹备中。'**
  String get dreamModeMirrorHint;

  /// No description provided for @dreamModeComingSoon.
  ///
  /// In zh, this message translates to:
  /// **'筹备中'**
  String get dreamModeComingSoon;

  /// No description provided for @dreamModeUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'暂未开放'**
  String get dreamModeUnavailable;

  /// No description provided for @dreamScenarioPickTitle.
  ///
  /// In zh, this message translates to:
  /// **'选择一个剧本'**
  String get dreamScenarioPickTitle;

  /// No description provided for @dreamScenarioLoading.
  ///
  /// In zh, this message translates to:
  /// **'正在找寻可用剧本…'**
  String get dreamScenarioLoading;

  /// No description provided for @dreamScenarioEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有可用剧本，可以先试试自然入梦。'**
  String get dreamScenarioEmpty;

  /// No description provided for @dreamScenarioLoadFailed.
  ///
  /// In zh, this message translates to:
  /// **'剧本列表暂时取不到，请重试。'**
  String get dreamScenarioLoadFailed;

  /// No description provided for @dreamRpgNeedsScript.
  ///
  /// In zh, this message translates to:
  /// **'请先为跑团选择一个剧本。'**
  String get dreamRpgNeedsScript;

  /// No description provided for @dreamRpgUnsupported.
  ///
  /// In zh, this message translates to:
  /// **'当前节点还未开放跑团模式。'**
  String get dreamRpgUnsupported;

  /// No description provided for @dreamScenarioNeedsScript.
  ///
  /// In zh, this message translates to:
  /// **'请先选择一个剧本。'**
  String get dreamScenarioNeedsScript;

  /// No description provided for @dreamEntryPrefsTitle.
  ///
  /// In zh, this message translates to:
  /// **'下次入梦偏好'**
  String get dreamEntryPrefsTitle;

  /// No description provided for @dreamEntryPrefsSubtitle.
  ///
  /// In zh, this message translates to:
  /// **'仅对下一场梦生效，入梦后不可调整'**
  String get dreamEntryPrefsSubtitle;

  /// No description provided for @modelRoutingReadOnlyHint.
  ///
  /// In zh, this message translates to:
  /// **'此处仅显示当前方案。如需切换，请前往电脑管理面板。'**
  String get modelRoutingReadOnlyHint;

  /// No description provided for @dreamSceneSave.
  ///
  /// In zh, this message translates to:
  /// **'记下此处'**
  String get dreamSceneSave;

  /// No description provided for @dreamSceneSaved.
  ///
  /// In zh, this message translates to:
  /// **'已记下这一刻。'**
  String get dreamSceneSaved;

  /// No description provided for @dreamSyncNeeded.
  ///
  /// In zh, this message translates to:
  /// **'还没读到本场最新进度，请刷新后继续。'**
  String get dreamSyncNeeded;

  /// No description provided for @dreamDeliveryCheck.
  ///
  /// In zh, this message translates to:
  /// **'未确认是否送达，已保留草稿。请先核对最新消息。'**
  String get dreamDeliveryCheck;

  /// No description provided for @dreamSceneChoiceExpired.
  ///
  /// In zh, this message translates to:
  /// **'选项已刷新，请看看最新画面。'**
  String get dreamSceneChoiceExpired;

  /// No description provided for @dreamPaceLabel.
  ///
  /// In zh, this message translates to:
  /// **'推进节奏'**
  String get dreamPaceLabel;

  /// No description provided for @dreamPaceFree.
  ///
  /// In zh, this message translates to:
  /// **'自由'**
  String get dreamPaceFree;

  /// No description provided for @dreamPaceGuided.
  ///
  /// In zh, this message translates to:
  /// **'引导'**
  String get dreamPaceGuided;

  /// No description provided for @dreamPaceStrict.
  ///
  /// In zh, this message translates to:
  /// **'严格'**
  String get dreamPaceStrict;

  /// No description provided for @dreamPacePaused.
  ///
  /// In zh, this message translates to:
  /// **'主线已暂停'**
  String get dreamPacePaused;

  /// No description provided for @dreamPaceResume.
  ///
  /// In zh, this message translates to:
  /// **'恢复推进'**
  String get dreamPaceResume;

  /// No description provided for @dreamPacePause.
  ///
  /// In zh, this message translates to:
  /// **'暂缓主线'**
  String get dreamPacePause;

  /// No description provided for @dreamPaceUpdatedFailed.
  ///
  /// In zh, this message translates to:
  /// **'节奏未能切换，已刷新当前状态。'**
  String get dreamPaceUpdatedFailed;

  /// No description provided for @dreamScenarioCompleted.
  ///
  /// In zh, this message translates to:
  /// **'这段故事已收束'**
  String get dreamScenarioCompleted;

  /// No description provided for @dreamGallerySummary.
  ///
  /// In zh, this message translates to:
  /// **'已收录 {count} 个结局'**
  String dreamGallerySummary(int count);

  /// No description provided for @dreamRpgLaneCharacter.
  ///
  /// In zh, this message translates to:
  /// **'角色'**
  String get dreamRpgLaneCharacter;

  /// No description provided for @dreamRpgLaneHost.
  ///
  /// In zh, this message translates to:
  /// **'主持人'**
  String get dreamRpgLaneHost;

  /// No description provided for @dreamRpgLaneShared.
  ///
  /// In zh, this message translates to:
  /// **'共同'**
  String get dreamRpgLaneShared;

  /// No description provided for @dreamRpgLoadEarlier.
  ///
  /// In zh, this message translates to:
  /// **'查看更早记录'**
  String get dreamRpgLoadEarlier;

  /// No description provided for @dreamRpgEmptyLane.
  ///
  /// In zh, this message translates to:
  /// **'这一边还没有记录。'**
  String get dreamRpgEmptyLane;

  /// No description provided for @dreamRpgCharacterInputHint.
  ///
  /// In zh, this message translates to:
  /// **'对角色说或行动…'**
  String get dreamRpgCharacterInputHint;

  /// No description provided for @dreamRpgHostInputHint.
  ///
  /// In zh, this message translates to:
  /// **'向主持人提问或说明意图…'**
  String get dreamRpgHostInputHint;

  /// No description provided for @dreamRpgCorrectionTitle.
  ///
  /// In zh, this message translates to:
  /// **'修正这一回合'**
  String get dreamRpgCorrectionTitle;

  /// No description provided for @dreamRpgCorrectionHint.
  ///
  /// In zh, this message translates to:
  /// **'补充细节或说明希望调整的地方'**
  String get dreamRpgCorrectionHint;

  /// No description provided for @dreamRpgOpClarify.
  ///
  /// In zh, this message translates to:
  /// **'补充说明'**
  String get dreamRpgOpClarify;

  /// No description provided for @dreamRpgOpRetcon.
  ///
  /// In zh, this message translates to:
  /// **'回溯修改'**
  String get dreamRpgOpRetcon;

  /// No description provided for @dreamRpgOpBranch.
  ///
  /// In zh, this message translates to:
  /// **'从此分叉'**
  String get dreamRpgOpBranch;

  /// No description provided for @dreamRpgReadOnlyNotice.
  ///
  /// In zh, this message translates to:
  /// **'当前局势需要恢复，暂时只能查看。'**
  String get dreamRpgReadOnlyNotice;

  /// No description provided for @dreamRpgPartialRead.
  ///
  /// In zh, this message translates to:
  /// **'部分记录未能读取，已保留可读内容。'**
  String get dreamRpgPartialRead;

  /// No description provided for @dreamRpgPartialTurn.
  ///
  /// In zh, this message translates to:
  /// **'世界结果已记下，但角色暂未回应。'**
  String get dreamRpgPartialTurn;

  /// No description provided for @dreamRpgRevisionConflict.
  ///
  /// In zh, this message translates to:
  /// **'场景刚有更新，已刷新。请确认后再提交。'**
  String get dreamRpgRevisionConflict;

  /// No description provided for @dreamRpgRetryConflict.
  ///
  /// In zh, this message translates to:
  /// **'这次提交与先前记录冲突，请重新输入。'**
  String get dreamRpgRetryConflict;

  /// No description provided for @dreamRpgSessionReloaded.
  ///
  /// In zh, this message translates to:
  /// **'梦境状态已切换，正在重新载入。'**
  String get dreamRpgSessionReloaded;

  /// No description provided for @dreamRpgHostUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'主持人暂时没有回应，你的草稿已保留。'**
  String get dreamRpgHostUnavailable;

  /// No description provided for @dreamRpgNotActive.
  ///
  /// In zh, this message translates to:
  /// **'当前没有进行中的跑团梦境。'**
  String get dreamRpgNotActive;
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
