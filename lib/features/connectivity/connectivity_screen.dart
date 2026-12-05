import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/services/connectivity_service.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/main_navigation.dart';
import '../../core/widgets/ui/state_views.dart';

/// Network verification splash screen that gates entry into [MainNavigation]
/// and automatically continues when connectivity is restored.
class ConnectivityScreen extends StatefulWidget {
  final ConnectivityService? connectivityService;
  final WidgetBuilder? mainAppBuilder;

  const ConnectivityScreen({
    super.key,
    this.connectivityService,
    this.mainAppBuilder,
  });

  @override
  State<ConnectivityScreen> createState() => _ConnectivityScreenState();
}

class _ConnectivityScreenState extends State<ConnectivityScreen>
    with SingleTickerProviderStateMixin {
  late final ConnectivityService _connectivityService;
  StreamSubscription<bool>? _connectivitySub;

  bool _isChecking = true;
  bool _isConnected = false;
  bool _hasCheckedOnce = false;
  bool _hasNavigated = false;
  bool _animationStarted = false;

  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _connectivityService = widget.connectivityService ?? ConnectivityService();

    _animationController = AnimationController(
      duration: AppDurations.focal,
      vsync: this,
    );

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: AppCurves.enter,
      ),
    );

    _scaleAnimation = Tween<double>(
      begin: 0.94,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: AppCurves.enter,
      ),
    );

    _connectivitySub = _connectivityService.connectivityStream.listen(
      (bool connected) {
        if (!mounted || _hasNavigated) return;
        if (connected && _hasCheckedOnce) {
          setState(() {
            _isConnected = true;
            _isChecking = false;
          });
          _navigateToMainApp();
        }
      },
    );

    _startConnectivityCheck();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_animationStarted) {
      _animationStarted = true;
      if (AppMotion.reduceMotion(context)) {
        _animationController.value = 1.0;
      } else {
        _animationController.forward();
      }
    }
  }

  Future<void> _startConnectivityCheck() async {
    _connectivityService.startListening();

    final bool isConnected = await _connectivityService.checkConnectivity();

    if (!mounted) return;
    setState(() {
      _isConnected = isConnected;
      _isChecking = false;
      _hasCheckedOnce = true;
    });

    if (isConnected) {
      _navigateToMainApp();
    }
  }

  Future<void> _retryConnectivityCheck() async {
    setState(() {
      _isChecking = true;
    });

    final bool isConnected = await _connectivityService.checkConnectivity();

    if (!mounted) return;
    setState(() {
      _isConnected = isConnected;
      _isChecking = false;
      _hasCheckedOnce = true;
    });

    if (isConnected) {
      _navigateToMainApp();
    }
  }

  void _navigateToMainApp() {
    if (!mounted || _hasNavigated) return;
    _hasNavigated = true;

    final WidgetBuilder builder =
        widget.mainAppBuilder ?? (_) => const MainNavigation();
    final Duration transitionDuration = AppMotion.duration(
      context,
      AppDurations.sheet,
    );

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (BuildContext ctx, Animation<double> _, Animation<double> __) =>
            builder(ctx),
        transitionsBuilder: (
          BuildContext _,
          Animation<double> animation,
          Animation<double> __,
          Widget child,
        ) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: transitionDuration,
      ),
    );
  }

  void _exitApp() {
    SystemNavigator.pop();
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpace.xl,
                vertical: AppSpace.lg,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - AppSpace.xl)
                      .clamp(0.0, double.infinity),
                ),
                child: Center(
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: ScaleTransition(
                      scale: _scaleAnimation,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsetsDirectional.all(
                                AppSpace.lg,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerLow,
                                shape: BoxShape.circle,
                                border: Border.all(color: scheme.outlineVariant),
                              ),
                              child: Image.asset(
                                'assets/images/logo.png',
                                height: 108,
                                width: 108,
                              ),
                            ),
                            const SizedBox(height: AppSpace.lg),
                            Text(
                              'مواصلاتي',
                              textAlign: TextAlign.center,
                              style: textTheme.headlineMedium?.copyWith(
                                color: scheme.onSurface,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: AppSpace.xs),
                            Text(
                              'شبكة خطوط النقل العام — صنعاء',
                              textAlign: TextAlign.center,
                              style: textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppSpace.xxl),
                            if (_isChecking)
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    'جاري التحقق من الاتصال...',
                                    textAlign: TextAlign.center,
                                    style: textTheme.titleMedium?.copyWith(
                                      color: scheme.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpace.lg),
                                  ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxWidth: 220),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.pill,
                                      ),
                                      child: LinearProgressIndicator(
                                        minHeight: 4,
                                        color: scheme.secondary,
                                        backgroundColor:
                                            scheme.surfaceContainerHighest,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            else if (!_isConnected && _hasCheckedOnce)
                              ErrorStateView(
                                compact: true,
                                icon: Icons.wifi_off_rounded,
                                title: 'يرجى التحقق من اتصال الإنترنت',
                                subtitle:
                                    'يحتاج التطبيق إلى اتصال بالإنترنت للعمل بشكل صحيح',
                                primaryLabel: 'إعادة المحاولة',
                                onPrimary: _retryConnectivityCheck,
                                secondaryLabel: 'إغلاق التطبيق',
                                onSecondary: _exitApp,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
