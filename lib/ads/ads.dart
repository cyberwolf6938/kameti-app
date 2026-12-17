import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// AdMob ads. Release builds use Kameti's own ad units; debug and profile
/// builds use Google's test units, so testing never counts as invalid
/// traffic.
///
/// Placements:
/// * banner at the bottom of the dashboard and of the committee sheet,
/// * an interstitial right after a new committee is created (never before),
/// * an app open ad on a cold start: never on the very first launch, at most
///   once every 4 hours, and never while a live draw is open.
///
/// The interstitial's 2-per-day frequency cap is set in the AdMob console.
class Ads {
  Ads._();

  static const _dashboardBannerId = 'ca-app-pub-7112673852880455/6900468035';
  static const _sheetBannerId = 'ca-app-pub-7112673852880455/2302747475';
  static const _newCommitteeInterstitialId = 'ca-app-pub-7112673852880455/4391880883';
  static const _appOpenId = 'ca-app-pub-7112673852880455/7127377945';

  // Google's public test units:
  // https://developers.google.com/admob/android/test-ads
  static const _testBannerId = 'ca-app-pub-3940256099942544/9214589741';
  static const _testInterstitialId = 'ca-app-pub-3940256099942544/1033173712';
  static const _testAppOpenId = 'ca-app-pub-3940256099942544/9257395921';

  static String get dashboardBanner => kReleaseMode ? _dashboardBannerId : _testBannerId;
  static String get sheetBanner => kReleaseMode ? _sheetBannerId : _testBannerId;
  static String get _interstitialUnit =>
      kReleaseMode ? _newCommitteeInterstitialId : _testInterstitialId;
  static String get _appOpenUnit => kReleaseMode ? _appOpenId : _testAppOpenId;

  static const _appOpenGap = Duration(hours: 4);
  static const _keyLaunched = 'ads.launchedBefore';
  static const _keyLastAppOpen = 'ads.lastAppOpenMs';

  /// True once consent is settled and the SDK may request ads.
  static final ValueNotifier<bool> ready = ValueNotifier(false);

  /// Whether the user can change their ad consent (EEA/UK users).
  static final ValueNotifier<bool> privacyOptionsRequired = ValueNotifier(false);

  /// Open live draw screens. No full-screen ad is shown while this is above 0.
  static int _drawsOpen = 0;
  static void drawOpened() => _drawsOpen++;
  static void drawClosed() => _drawsOpen = _drawsOpen > 0 ? _drawsOpen - 1 : 0;

  static bool _fullScreenShowing = false;
  static InterstitialAd? _interstitial;
  static bool _loadingInterstitial = false;

  static AppOpenAd? _appOpen;
  static bool _appOpenAllowed = false;
  static bool _appOpenDone = false;

  /// Runs once at start: asks for consent where the law requires it (UMP),
  /// then starts the ads SDK. Never throws; with no consent or no network the
  /// app simply shows no ads.
  static final Completer<void> _initDone = Completer<void>();

  static Future<void> init() async {
    try {
      await _init();
    } finally {
      if (!_initDone.isCompleted) _initDone.complete();
    }
  }

  static Future<void> _init() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      _appOpenDone = true;
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final firstLaunch = !(prefs.getBool(_keyLaunched) ?? false);
      await prefs.setBool(_keyLaunched, true);
      final lastMs = prefs.getInt(_keyLastAppOpen) ?? 0;
      final sinceLast = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(lastMs));
      _appOpenAllowed = !firstLaunch && sinceLast >= _appOpenGap;

      await _gatherConsent();
      if (!await ConsentInformation.instance.canRequestAds()) {
        _appOpenDone = true;
        return;
      }
      await MobileAds.instance.initialize();
      ready.value = true;
      if (_appOpenAllowed) _loadAppOpen();
      _loadInterstitial();
    } catch (e) {
      debugPrint('Ads not started: $e');
      _appOpenDone = true;
    }
  }

  static Future<void> _gatherConsent() {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        await ConsentForm.loadAndShowConsentFormIfRequired((error) {
          if (error != null) debugPrint('Consent form: ${error.message}');
        });
        await _updatePrivacyOptions();
        if (!done.isCompleted) done.complete();
      },
      (error) {
        debugPrint('Consent info: ${error.message}');
        if (!done.isCompleted) done.complete();
      },
    );
    return done.future;
  }

  static Future<void> _updatePrivacyOptions() async {
    final status = await ConsentInformation.instance.getPrivacyOptionsRequirementStatus();
    privacyOptionsRequired.value = status == PrivacyOptionsRequirementStatus.required;
  }

  /// Lets the user change their ad consent (shown in Profile when required).
  static Future<void> showPrivacyOptions() async {
    await ConsentForm.showPrivacyOptionsForm((error) {
      if (error != null) debugPrint('Privacy options: ${error.message}');
    });
    await _updatePrivacyOptions();
  }

  // ---------------------------------------------------------------- App open

  static final Completer<void> _appOpenSettled = Completer<void>();

  static void _settleAppOpen() {
    if (!_appOpenSettled.isCompleted) _appOpenSettled.complete();
  }

  static void _loadAppOpen() {
    AppOpenAd.load(
      adUnitId: _appOpenUnit,
      request: const AdRequest(),
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (ad) {
          if (_appOpenDone) {
            // Too late: the dashboard has been in use for a while.
            ad.dispose();
            return;
          }
          _appOpen = ad;
          _settleAppOpen();
        },
        onAdFailedToLoad: (error) {
          debugPrint('App open ad: ${error.message}');
          _appOpenDone = true;
          _settleAppOpen();
        },
      ),
    );
  }

  /// No app open ad this run (the user is not going straight to the
  /// dashboard, e.g. onboarding or login).
  static void skipAppOpen() {
    _appOpenDone = true;
    _appOpen?.dispose();
    _appOpen = null;
  }

  /// Called once when the signed-in dashboard first appears after a cold
  /// start. Waits a few seconds at most for the ad; if it is late, it is
  /// dropped rather than popping up in the middle of something.
  static Future<void> showAppOpenOnColdStart() async {
    if (_appOpenDone) return;
    // One budget for consent, start-up and loading together.
    final waited = Future.wait([_initDone.future, _appOpenSettled.future]);
    await waited.timeout(const Duration(seconds: 4), onTimeout: () => const []);
    if (_appOpenDone || !_appOpenAllowed) return;
    _appOpenDone = true;
    final ad = _appOpen;
    _appOpen = null;
    if (ad == null) return;
    if (_drawsOpen > 0 || _fullScreenShowing) {
      ad.dispose();
      return;
    }
    _fullScreenShowing = true;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(_keyLastAppOpen, DateTime.now().millisecondsSinceEpoch);
      },
      onAdDismissedFullScreenContent: (ad) {
        _fullScreenShowing = false;
        ad.dispose();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        _fullScreenShowing = false;
        ad.dispose();
      },
    );
    await ad.show();
  }

  // ------------------------------------------------------------ Interstitial

  static void _loadInterstitial() {
    if (!ready.value || _interstitial != null || _loadingInterstitial) return;
    _loadingInterstitial = true;
    InterstitialAd.load(
      adUnitId: _interstitialUnit,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _loadingInterstitial = false;
          _interstitial = ad;
        },
        onAdFailedToLoad: (error) {
          _loadingInterstitial = false;
          debugPrint('Interstitial: ${error.message}');
        },
      ),
    );
  }

  /// Shows the interstitial after a committee has been created. Does nothing
  /// if no ad is ready (the AdMob frequency cap can leave it empty).
  static void showAfterCommitteeCreated() {
    final ad = _interstitial;
    if (ad == null || _drawsOpen > 0 || _fullScreenShowing) {
      _loadInterstitial();
      return;
    }
    _interstitial = null;
    _fullScreenShowing = true;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        _fullScreenShowing = false;
        ad.dispose();
        _loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        _fullScreenShowing = false;
        ad.dispose();
        _loadInterstitial();
      },
    );
    ad.show();
  }
}

/// An adaptive banner across the full width. Takes no space until an ad has
/// loaded, so screens look the same when there is no ad.
class AdBanner extends StatefulWidget {
  const AdBanner({super.key, required this.adUnitId});

  final String adUnitId;

  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  BannerAd? _ad;
  bool _loaded = false;
  int? _width;

  @override
  void initState() {
    super.initState();
    Ads.ready.addListener(_onReady);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _onReady();
  }

  void _onReady() {
    if (!Ads.ready.value || !mounted) return;
    final width = MediaQuery.sizeOf(context).width.truncate();
    if (_ad != null && width == _width) return;
    _load(width);
  }

  Future<void> _load(int width) async {
    _width = width;
    final size = await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(width);
    if (size == null || !mounted) return;
    _ad?.dispose();
    _loaded = false;
    _ad = BannerAd(
      adUnitId: widget.adUnitId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, error) {
          debugPrint('Banner: ${error.message}');
          ad.dispose();
          if (identical(ad, _ad)) _ad = null;
          if (mounted) setState(() => _loaded = false);
        },
      ),
    )..load();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    Ads.ready.removeListener(_onReady);
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (ad == null || !_loaded) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: SizedBox(
        width: ad.size.width.toDouble(),
        height: ad.size.height.toDouble(),
        child: AdWidget(ad: ad),
      ),
    );
  }
}
