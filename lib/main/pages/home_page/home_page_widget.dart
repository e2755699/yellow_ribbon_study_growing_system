import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../domain/utils/request_timeout.dart';
import '../../components/login/sign_out_button.dart';
import '../../../design_system/presentation/system_theme_scope.dart';
import '../../components/privacy/privacy_policy_view.dart';
import '../../components/privacy/show_privacy_policy.dart';
import 'package:get_it/get_it.dart';
import '../../../design_system/application/design_system_store.dart';
import '../../../design_system/presentation/system_theme.dart';
import '../../../design_system/domain/theme_definition.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yellow_ribbon_study_growing_system/main/theme/home_color_theme.dart';
import 'package:yellow_ribbon_study_growing_system/domain/enum/home_button.dart';
import 'package:yellow_ribbon_study_growing_system/flutter_flow/flutter_flow_theme.dart';

class HomePageWidget extends StatefulWidget {
  const HomePageWidget({super.key, this.onSignOut, this.managerAccess});
  final Future<void> Function()? onSignOut;

  /// 是否為管理者；是的話右上選單最後出現「系統設定」（FB-A10 #51）。
  final Stream<bool>? managerAccess;

  @override
  State<HomePageWidget> createState() => _HomePageWidgetState();
}

class _HomePageWidgetState extends State<HomePageWidget> {
  bool _signingOut = false;
  bool _isManager = false;
  StreamSubscription<bool>? _managerSubscription;

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    try {
      await (widget.onSignOut?.call() ?? FirebaseAuth.instance.signOut())
          .withRequestTimeout();
      // The existing Auth listener redirects to login and protects back/deep links.
      // Do not navigate before Firebase confirms the identity change.
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('登出未完成，請重試')));
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  String _themeId = HomeColorTheme.defaultTheme.name;
  HomeColorTheme get _colors => HomeColorTheme.fromPreference(_themeId);
  List<ThemeDefinition> get _themes =>
      _store?.themes ??
      HomeColorTheme.values.map((theme) => theme.definition).toList();
  bool _selectedByUser = false;
  Future<void> _pendingPreference = Future.value();
  DesignSystemStore? get _store => GetIt.I.isRegistered<DesignSystemStore>()
      ? GetIt.I<DesignSystemStore>()
      : null;
  // 跟隨實際明暗；強制 Light 會讓首頁與其中的 scope 元件混用兩種模式。
  SystemTheme? _tokensOf(BuildContext context) => _store == null
      ? null
      : SystemTheme(_store!.theme(_themeId),
          Theme.of(context).brightness == Brightness.dark);

  @override
  void initState() {
    super.initState();
    _restoreTheme();
    _store?.addListener(_catalogChanged);
    // 權限狀態不是業務資料；只決定選單是否顯示「系統設定」。
    _managerSubscription = widget.managerAccess?.listen((value) {
      if (mounted && value != _isManager) setState(() => _isManager = value);
    }, onError: (_) {
      if (mounted) setState(() => _isManager = false);
    });
  }

  void _catalogChanged() {
    if (mounted) {
      setState(() => _themeId = _store!.active.id);
    }
  }

  @override
  void dispose() {
    _store?.removeListener(_catalogChanged);
    _managerSubscription?.cancel();
    super.dispose();
  }

  Future<void> _restoreTheme() async {
    if (_store != null) {
      _themeId = _store!.active.id;
      return;
    }
    try {
      final preferences = await SharedPreferences.getInstance();
      if (mounted && !_selectedByUser) {
        setState(() => _themeId = HomeColorTheme.fromPreference(
                preferences.getString(HomeColorTheme.preferenceKey))
            .name);
      }
    } catch (_) {
      // A local preference failure must not prevent access to the homepage.
    }
  }

  void _selectTheme(String value) {
    _selectedByUser = true;
    setState(() => _themeId = value);
    if (_store != null) {
      _store!.select(value);
      return;
    }
    _pendingPreference = _pendingPreference.then((_) async {
      try {
        final preferences = await SharedPreferences.getInstance();
        final saved =
            await preferences.setString(HomeColorTheme.preferenceKey, value);
        if (!saved) throw StateError('Preference not saved');
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('配色已切換，這次未能記住選擇')));
        }
      }
    });
  }

  Widget _themeMenu(SystemTheme? tokens) {
    final surface =
        tokens?.color('secondaryBackground') ?? HomeColorTheme.controlSurface;
    final text = tokens?.color('primaryText') ?? HomeColorTheme.controlText;
    return Material(
      color: surface,
      borderRadius: BorderRadius.circular(22),
      child: PopupMenuButton<String>(
        enabled: !_signingOut,
        key: const Key('home-theme-menu'),
        tooltip: '切換首頁主題',
        initialValue: _themeId,
        color: surface,
        icon: Icon(Icons.palette_outlined,
            color: tokens?.color('detail') ?? _colors.detail),
        onSelected: (value) => switch (value) {
          '__designSystem' => context.push('/designSystem'),
          '__systemSettings' => context.push('/systemSettings'),
          _ => _selectTheme(value),
        },
        itemBuilder: (context) => [
          for (final colors in _themes)
            PopupMenuItem(
              value: colors.id,
              child: Row(children: [
                Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                        color: SystemTheme(colors, false).primary,
                        shape: BoxShape.circle)),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(colors.name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: text))),
                const SizedBox(width: 12),
                if (_themeId == colors.id)
                  Icon(Icons.check,
                      size: 20,
                      color: SystemTheme(colors, tokens?.dark ?? false)
                          .color('detail')),
              ]),
            ),
          const PopupMenuDivider(),
          PopupMenuItem(
              value: '__designSystem',
              child: Row(children: [
                Icon(Icons.tune, color: text),
                const SizedBox(width: 12),
                Text('Design System', style: TextStyle(color: text))
              ])),
          if (_isManager)
            PopupMenuItem(
                key: const Key('home-system-settings'),
                value: '__systemSettings',
                child: Row(children: [
                  Icon(Icons.admin_panel_settings_outlined, color: text),
                  const SizedBox(width: 12),
                  Text('系統設定', style: TextStyle(color: text))
                ])),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SystemThemeScope(builder: _buildPage);

  Widget _buildPage(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final tokens = _tokensOf(context);
    return Scaffold(
      backgroundColor: theme.primaryBackground,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/login_bg.webp'),
            fit: BoxFit.cover,
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(builder: (context, viewport) {
            final compact = viewport.maxWidth < 680;
            final outerPadding = compact ? 20.0 : 32.0;
            return Column(children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                    outerPadding,
                    SystemTheme.of(context).metric('spaceSmall'),
                    outerPadding,
                    0),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: SystemTheme.of(context).metric('spaceSmall'),
                    runSpacing: SystemTheme.of(context).metric('spaceSmall'),
                    children: [
                      PrivacyPolicyButton(
                          onPressed: _signingOut
                              ? null
                              : () => showPrivacyPolicy(context)),
                      _themeMenu(tokens),
                      SignOutButton(onPressed: _signOut, busy: _signingOut),
                    ],
                  ),
                ),
              ),
              Expanded(
                  child: LayoutBuilder(
                      builder: (context, content) => SingleChildScrollView(
                            key: const Key('home-scroll'),
                            padding: EdgeInsets.all(outerPadding),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight:
                                    (content.maxHeight - outerPadding * 2)
                                        .clamp(0, double.infinity),
                              ),
                              child: Center(
                                child: Container(
                                  constraints:
                                      const BoxConstraints(maxWidth: 800),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color:
                                        tokens?.color('secondaryBackground') ??
                                            theme.onPrimary,
                                    borderRadius: BorderRadius.circular(28),
                                  ),
                                  child:
                                      LayoutBuilder(builder: (context, panel) {
                                    final columns = compact ? 1 : 2;
                                    final width =
                                        (panel.maxWidth - (columns - 1) * 16) /
                                            columns;
                                    return Wrap(
                                        spacing: 16,
                                        runSpacing: 16,
                                        children: [
                                          for (final item in HomeButton.values)
                                            SizedBox(
                                              width: width,
                                              child: ElevatedButton(
                                                key: ValueKey(item),
                                                style: ElevatedButton.styleFrom(
                                                  foregroundColor:
                                                      tokens?.onPrimary ??
                                                          _colors.foreground,
                                                  padding: EdgeInsets.all(
                                                      compact ? 20 : 24),
                                                  minimumSize: Size(
                                                      0, compact ? 88 : 176),
                                                  shape: RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              24)),
                                                ).copyWith(
                                                  backgroundColor: WidgetStateProperty
                                                      .resolveWith(tokens
                                                              ?.backgroundFor ??
                                                          _colors
                                                              .backgroundFor),
                                                  overlayColor:
                                                      const WidgetStatePropertyAll(
                                                          HomeColorTheme
                                                              .transparent),
                                                ),
                                                onPressed: _signingOut
                                                    ? null
                                                    : () => context
                                                        .push(item.routeName),
                                                child: compact
                                                    ? Row(children: [
                                                        SvgPicture.asset(
                                                            'assets/images/${item.iconName}.svg',
                                                            colorFilter:
                                                                ColorFilter.mode(
                                                                    tokens?.onPrimary ??
                                                                        _colors
                                                                            .foreground,
                                                                    BlendMode
                                                                        .srcIn),
                                                            width: 44,
                                                            height: 44),
                                                        const SizedBox(
                                                            width: 20),
                                                        Expanded(
                                                            child: Text(
                                                                item.name,
                                                                style: const TextStyle(
                                                                    fontSize:
                                                                        22,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700))),
                                                      ])
                                                    : Column(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                            SvgPicture.asset(
                                                                'assets/images/${item.iconName}.svg',
                                                                colorFilter: ColorFilter.mode(
                                                                    tokens?.onPrimary ??
                                                                        _colors
                                                                            .foreground,
                                                                    BlendMode
                                                                        .srcIn),
                                                                width: 64,
                                                                height: 64),
                                                            const SizedBox(
                                                                height: 20),
                                                            Text(item.name,
                                                                textAlign:
                                                                    TextAlign
                                                                        .center,
                                                                style: const TextStyle(
                                                                    fontSize:
                                                                        24,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700)),
                                                          ]),
                                              ),
                                            ),
                                        ]);
                                  }),
                                ),
                              ),
                            ),
                          ))),
            ]);
          }),
        ),
      ),
    );
  }
}
