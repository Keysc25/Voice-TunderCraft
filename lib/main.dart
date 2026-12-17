import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'
    show LicenseRegistry, LicenseEntryWithLineBreaks;
import 'package:flutter/services.dart'
    show rootBundle, SystemUiOverlayStyle, PlatformException;
import 'package:url_launcher/url_launcher.dart';

import 'l10n/generated/app_localizations.dart';

import 'src/audio/audio_bridge.dart';
import 'src/audio/audio_gate.dart';
import 'src/audio/incoming_audio_handler.dart';
import 'src/diagnostics.dart';
import 'src/notification/call_notification_bridge.dart';
import 'src/protocol/connection_policy.dart';
import 'src/protocol/connection_target.dart';
import 'src/protocol/packets.dart';
import 'src/protocol/simple_voice_client.dart';
import 'src/server_config.dart';
import 'src/settings/credential_store.dart';
import 'src/ui/tunder_widgets.dart';

void main() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Press Start 2P',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
    yield LicenseEntryWithLineBreaks([
      'SimpleVoice-Geyser',
    ], await rootBundle.loadString('assets/SimpleVoice-Geyser-LICENSE.txt'));
    yield LicenseEntryWithLineBreaks([
      'Svg-App',
    ], await rootBundle.loadString('LICENSE'));
  });
  runApp(const TunderVoiceApp());
}

typedef SimpleVoiceClientFactory = SimpleVoiceClient Function(Uri uri);

const _joinConfirmationTimeout = Duration(seconds: 8);
const _joinConfirmationTimeoutMessage =
    'Connected to the server, but the app did not receive the login '
    'confirmation. Please try again.';
const _micDiagnosticsBatchSize = 25;
const _silentCodecFrames = 50;

enum _JoinField { username, password }

class TunderVoiceApp extends StatefulWidget {
  const TunderVoiceApp({
    super.key,
    this.initiallyConnected = false,
    this.audioBridge,
    this.notificationBridge,
    this.clientFactory,
    this.internetProbe = internetReachable,
    this.showOpeningSplash = true,
    this.credentialStore,
    this.server = voiceServer,
  });

  final bool initiallyConnected;
  final AudioBridge? audioBridge;
  final CallNotificationBridge? notificationBridge;
  final SimpleVoiceClientFactory? clientFactory;
  final Future<bool> Function() internetProbe;
  final bool showOpeningSplash;
  final CredentialStore? credentialStore;
  final String server;

  @override
  State<TunderVoiceApp> createState() => _TunderVoiceAppState();
}

class _TunderVoiceAppState extends State<TunderVoiceApp> {
  late final _store = widget.credentialStore ?? CredentialStore();
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: appTitle,
      debugShowCheckedModeBanner: false,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
        ),
        child: child!,
      ),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: tunderTheme(),
      home: _OpeningGate(
        showOpeningSplash:
            widget.showOpeningSplash && !widget.initiallyConnected,
        child: _HomeScreen(
          initiallyConnected: widget.initiallyConnected,
          audioBridge: widget.audioBridge,
          notificationBridge: widget.notificationBridge,
          clientFactory: widget.clientFactory,
          internetProbe: widget.internetProbe,
          store: _store,
          server: widget.server,
        ),
      ),
    );
  }
}

class _OpeningGate extends StatefulWidget {
  const _OpeningGate({required this.showOpeningSplash, required this.child});

  final bool showOpeningSplash;
  final Widget child;

  @override
  State<_OpeningGate> createState() => _OpeningGateState();
}

class _OpeningGateState extends State<_OpeningGate> {
  late bool _showSplash = widget.showOpeningSplash;

  @override
  Widget build(BuildContext context) {
    if (!_showSplash) return widget.child;
    return _OpeningSplash(
      onFinished: () {
        if (!mounted) return;
        setState(() => _showSplash = false);
      },
    );
  }
}

class _OpeningSplash extends StatefulWidget {
  const _OpeningSplash({required this.onFinished});

  final VoidCallback onFinished;

  @override
  State<_OpeningSplash> createState() => _OpeningSplashState();
}

class _OpeningSplashState extends State<_OpeningSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _iconOpacity;
  late final Animation<Offset> _iconOffset;
  Timer? _startTimer;
  Timer? _finishTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _iconOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.35, curve: Curves.easeOut),
    );
    _iconOffset = Tween<Offset>(
      begin: const Offset(0, 0.55),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _startTimer = Timer(
      const Duration(milliseconds: 200),
      () => _controller.forward(),
    );
    _finishTimer = Timer(const Duration(milliseconds: 2000), widget.onFinished);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _startTimer?.cancel();
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _startTimer?.cancel();
    _finishTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StormBackground(
        child: SafeArea(
          child: Stack(
            children: [
              Align(
                alignment: const Alignment(0, -0.52),
                child: Text(
                  appTitle,
                  textAlign: TextAlign.center,
                  style: pixelHeading.copyWith(color: tcGold, fontSize: 16),
                ),
              ),
              Align(
                alignment: const Alignment(0, 0.1),
                child: FadeTransition(
                  opacity: _iconOpacity,
                  child: SlideTransition(
                    position: _iconOffset,
                    child: Image.asset(
                      'assets/images/icon.png',
                      width: 120,
                      height: 120,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeScreen extends StatefulWidget {
  const _HomeScreen({
    required this.initiallyConnected,
    this.audioBridge,
    this.notificationBridge,
    this.clientFactory,
    required this.internetProbe,
    required this.store,
    required this.server,
  });

  final bool initiallyConnected;
  final AudioBridge? audioBridge;
  final CallNotificationBridge? notificationBridge;
  final SimpleVoiceClientFactory? clientFactory;
  final Future<bool> Function() internetProbe;
  final CredentialStore store;
  final String server;

  @override
  State<_HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<_HomeScreen> {
  late bool _connected = widget.initiallyConnected;
  bool _muted = false;
  bool _openMic = true;
  bool _pttActive = false;
  bool _transferring = false;
  bool _pttOverlayOpen = false;
  int _connectionGeneration = 0;
  int _micGeneration = 0;
  int _audioGeneration = 0;
  bool _micReady = false;
  bool _encodingMic = false;
  int _pendingAudioFrames = 0;
  Future<void> _audioQueue = Future.value();
  String _selectedMicFormat = 'pcm16le';
  AudioCodecSupport _codecSupport = const AudioCodecSupport();
  final _audioClock = Stopwatch()..start();
  Timer? _negotiationTimer;
  Timer? _reconnectTimer;
  Timer? _diagnosticsRefresh;
  int _reconnectAttempts = 0;
  bool _reconnecting = false;
  bool _fatalSeen = false;
  int _emptyEncodes = 0;
  final _pttAvailable = ValueNotifier<bool>(true);
  bool _notificationOpenMicOverride = false;
  bool _localAudioTest = false;
  bool _localAudioActive = false;
  bool _rememberPassword = false;
  bool _passwordVisible = false;
  bool _bedrock = true;
  bool _busy = false;
  bool _usernameFieldError = false;
  bool _passwordFieldError = false;
  int _tab = 0;
  int _usernameFieldShake = 0;
  int _passwordFieldShake = 0;
  int _micPacketsSentTotal = 0;
  int _micPacketsSinceDiagnosticsUpdate = 0;
  Timer? _joinConfirmationTimer;
  Timer? _notificationTransientTimer;
  SimpleVoiceClient? _client;
  StreamSubscription<Uint8List>? _micSubscription;
  StreamSubscription<CallNotificationAction>? _notificationSubscription;
  late final AudioBridge _audio = widget.audioBridge ?? NativeAudioBridge();
  late final IncomingAudioHandler _incomingAudio = IncomingAudioHandler(_audio);
  late final CallNotificationBridge _notification =
      widget.notificationBridge ?? NativeCallNotificationBridge();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _chatController = TextEditingController();
  final _usernameFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();
  CredentialStore get _store => widget.store;
  AppLocalizations get _l => AppLocalizations.of(context);
  final List<String> _timeline = [];
  late DiagnosticsSnapshot _diagnostics;

  @override
  void initState() {
    super.initState();
    _diagnostics = DiagnosticsSnapshot(
      state: widget.initiallyConnected
          ? AppConnectionState.connected
          : AppConnectionState.idle,
    );
    _notificationSubscription = _notification.actions.listen(
      _handleNotificationAction,
      onError: (_) {},
    );
    _usernameFocusNode.addListener(
      () => _validateFieldOnBlur(_JoinField.username),
    );
    _passwordFocusNode.addListener(
      () => _validateFieldOnBlur(_JoinField.password),
    );
    _loadSavedCredentials();
  }

  @override
  void dispose() {
    ++_connectionGeneration;
    ++_audioGeneration;
    ++_micGeneration;
    _negotiationTimer?.cancel();
    _reconnectTimer?.cancel();
    _diagnosticsRefresh?.cancel();
    _pttAvailable.dispose();
    _joinConfirmationTimer?.cancel();
    _notificationTransientTimer?.cancel();
    _usernameController.dispose();
    _passwordController.dispose();
    _chatController.dispose();
    _usernameFocusNode.dispose();
    _passwordFocusNode.dispose();
    unawaited(_micSubscription?.cancel());
    unawaited(_notificationSubscription?.cancel());
    unawaited(_notification.stop());
    unawaited(_audio.resetAudio());
    unawaited(_client?.disconnect());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _connected ? _joinedShell() : _joinScreen();
  }

  Future<void> _loadSavedCredentials() async {
    try {
      final saved = await _store.load();
      if (!mounted) return;
      setState(() {
        _bedrock = saved.username.isEmpty || saved.username.startsWith('.');
        _usernameController.text = saved.username.startsWith('.')
            ? saved.username.substring(1)
            : saved.username;
        _passwordController.text = saved.password;
        _rememberPassword = saved.password.isNotEmpty;
      });
    } catch (_) {}
  }

  void _validateFieldOnBlur(_JoinField field) {
    if (_focusNodeFor(field).hasFocus) return;
    if (!_fieldIsEmpty(field)) return;
    _markRequiredFieldError(field);
  }

  void _clearRequiredFieldError(_JoinField field) {
    if (!_hasRequiredFieldError(field) || _fieldIsEmpty(field)) return;
    setState(() => _setRequiredFieldError(field, false));
  }

  bool _validateRequiredJoinFields() {
    final missing = <_JoinField>[
      if (_fieldIsEmpty(_JoinField.username)) _JoinField.username,
      if (_fieldIsEmpty(_JoinField.password)) _JoinField.password,
    ];
    if (missing.isEmpty) return true;

    setState(() {
      for (final field in missing) {
        _setRequiredFieldError(field, true);
        _incrementFieldShake(field);
      }
    });
    _focusNodeFor(missing.first).requestFocus();
    return false;
  }

  bool _fieldIsEmpty(_JoinField field) {
    return switch (field) {
      _JoinField.username => _usernameController.text.trim().isEmpty,
      _JoinField.password => _passwordController.text.isEmpty,
    };
  }

  FocusNode _focusNodeFor(_JoinField field) {
    return switch (field) {
      _JoinField.username => _usernameFocusNode,
      _JoinField.password => _passwordFocusNode,
    };
  }

  bool _hasRequiredFieldError(_JoinField field) {
    return switch (field) {
      _JoinField.username => _usernameFieldError,
      _JoinField.password => _passwordFieldError,
    };
  }

  void _setRequiredFieldError(_JoinField field, bool value) {
    switch (field) {
      case _JoinField.username:
        _usernameFieldError = value;
        break;
      case _JoinField.password:
        _passwordFieldError = value;
        break;
    }
  }

  void _markRequiredFieldError(_JoinField field) {
    setState(() {
      _setRequiredFieldError(field, true);
      _incrementFieldShake(field);
    });
  }

  void _incrementFieldShake(_JoinField field) {
    switch (field) {
      case _JoinField.username:
        _usernameFieldShake++;
        break;
      case _JoinField.password:
        _passwordFieldShake++;
        break;
    }
  }

  Widget _shakingField({
    required String shakeKey,
    required int shake,
    required Widget child,
  }) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey('$shakeKey:$shake'),
      tween: Tween(begin: 1, end: 0),
      duration: const Duration(milliseconds: 180),
      builder: (context, value, child) {
        final offset = math.sin(value * math.pi * 4) * 4;
        return Transform.translate(offset: Offset(offset, 0), child: child);
      },
      child: child,
    );
  }

  Widget _joinScreen() {
    return Scaffold(
      body: StormBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 320),
                        child: AspectRatio(
                          // Ukuran tetap supaya layar tidak melompat saat logo dimuat.
                          aspectRatio: 1974 / 1567,
                          child: Image.asset(
                            'assets/images/logo.png',
                            semanticLabel: serverName,
                            filterQuality: FilterQuality.medium,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _loginCard(),
                    const SizedBox(height: 12),
                    _howToCard(),
                    const SizedBox(height: 12),
                    _linkRow(),
                    TextButton(
                      key: const Key('aboutButton'),
                      onPressed: _showAbout,
                      child: Text(_l.about),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _loginCard() => TunderCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _l.joinTitle,
          style: pixelHeading.copyWith(color: tcGold, fontSize: 13),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: _editionButton(_l.editionBedrock, true)),
            const SizedBox(width: 8),
            Expanded(child: _editionButton(_l.editionJava, false)),
          ],
        ),
        const SizedBox(height: 12),
        _shakingField(
          shakeKey: 'usernameField',
          shake: _usernameFieldShake,
          child: TextField(
            enabled: !_busy,
            key: const Key('usernameField'),
            controller: _usernameController,
            focusNode: _usernameFocusNode,
            autocorrect: false,
            textInputAction: TextInputAction.next,
            onChanged: (_) {
              _clearRequiredFieldError(_JoinField.username);
              setState(() {});
            },
            decoration: InputDecoration(
              labelText: _l.username,
              prefixIcon: const Icon(Icons.person_outline),
              helperText: _bedrock && _playerName.isNotEmpty
                  ? _l.loginAs(_playerName)
                  : null,
              errorText: _usernameFieldError ? _l.usernameRequired : null,
            ),
          ),
        ),
        const SizedBox(height: 12),
        _shakingField(
          shakeKey: 'passwordField',
          shake: _passwordFieldShake,
          child: TextField(
            enabled: !_busy,
            key: const Key('passwordField'),
            controller: _passwordController,
            focusNode: _passwordFocusNode,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (_) => _clearRequiredFieldError(_JoinField.password),
            onSubmitted: (_) {
              if (!_busy) unawaited(_connect());
            },
            decoration: InputDecoration(
              labelText: _l.password,
              prefixIcon: const Icon(Icons.lock_outline),
              errorText: _passwordFieldError ? _l.passwordRequired : null,
              suffixIcon: IconButton(
                key: const Key('passwordVisibilityButton'),
                tooltip: _passwordVisible ? _l.hidePassword : _l.showPassword,
                onPressed: () {
                  setState(() => _passwordVisible = !_passwordVisible);
                },
                icon: Icon(
                  _passwordVisible ? Icons.visibility : Icons.visibility_off,
                ),
              ),
            ),
            obscureText: !_passwordVisible,
          ),
        ),
        CheckboxListTile(
          value: _rememberPassword,
          onChanged: (value) {
            setState(() => _rememberPassword = value ?? false);
          },
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(_l.rememberPassword),
        ),
        const SizedBox(height: 4),
        TunderButton(
          key: const Key('joinButton'),
          label: _busy ? _l.connecting : _l.join,
          icon: Icons.bolt,
          primary: true,
          onPressed: _busy ? null : _connect,
        ),
        if (_busy && _diagnostics.state == AppConnectionState.connecting)
          TextButton(onPressed: _disconnect, child: Text(_l.cancel)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TunderButton(
                key: const Key('testAudioButton'),
                label: _localAudioTest ? _l.stopAudioTest : _l.testAudio,
                icon: _localAudioTest ? Icons.stop : Icons.hearing,
                onPressed: _busy ? null : _toggleLocalAudioTest,
              ),
            ),
            const SizedBox(width: 12),
            _speakerToggleButton(key: const Key('joinSpeakerToggleButton')),
          ],
        ),
        if (_localAudioTest) ...[
          const SizedBox(height: 12),
          _StatusLine(text: _localAudioStatusText()),
        ],
      ],
    ),
  );

  Widget _editionButton(String label, bool bedrock) {
    final selected = _bedrock == bedrock;
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        key: Key(bedrock ? 'editionBedrock' : 'editionJava'),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          backgroundColor: selected ? tcVoltDeep : tcField,
          foregroundColor: selected ? Colors.white : tcMuted,
          side: BorderSide(color: selected ? tcVolt : tcLine, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        onPressed: _busy ? null : () => setState(() => _bedrock = bedrock),
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }

  Widget _howToCard() => TunderCard(
    key: const Key('howToCard'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _l.howTitle,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        for (final (index, step) in [
          _l.howStep1,
          _l.howStep2,
          _l.howStep3,
        ].indexed) ...[
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${index + 1}', style: pixelHeading.copyWith(color: tcVolt)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  step,
                  style: const TextStyle(color: tcMuted, height: 1.4),
                ),
              ),
            ],
          ),
        ],
      ],
    ),
  );

  Widget _linkRow() => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (label, icon, url) in [
        (_l.store, Icons.storefront_outlined, storeUrl),
        (_l.vote, Icons.how_to_vote_outlined, voteUrl),
        (_l.discord, Icons.forum_outlined, discordUrl),
      ])
        TunderButton(
          label: label,
          icon: icon,
          onPressed: () => unawaited(_openLink(url)),
        ),
    ],
  );

  Future<void> _openLink(String url) async {
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } on PlatformException {
      opened = false;
    }
    if (!opened) _showToast(_l.linkError);
  }

  void _showAbout() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text(
          appTitle,
          style: pixelHeading.copyWith(color: tcGold, fontSize: 14),
        ),
        content: Text('${_l.aboutText}\n\n${_l.aboutCredits}'),
        actions: [
          TextButton(
            key: const Key('licensesButton'),
            onPressed: () =>
                showLicensePage(context: context, applicationName: appTitle),
            child: Text(_l.licenses),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(_l.close),
          ),
        ],
      ),
    );
  }

  Widget _joinedShell() {
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(appTitle, style: pixelHeading.copyWith(color: tcGold)),
        ),
        actions: [
          IconButton(
            key: const Key('diagnosticsButton'),
            tooltip: _l.diagnostics,
            onPressed: () => unawaited(_showDiagnostics()),
            icon: const Icon(Icons.info_outline),
          ),
          IconButton(
            tooltip: _l.leave,
            onPressed: _disconnect,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: StormBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _playerCard(),
                    const SizedBox(height: 12),
                    TunderCard(child: _callControls()),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TunderButton(
                            label: _l.voice,
                            icon: Icons.graphic_eq,
                            primary: _tab == 0,
                            onPressed: () => setState(() => _tab = 0),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TunderButton(
                            label: _l.chat,
                            icon: Icons.chat_bubble_outline,
                            primary: _tab == 1,
                            onPressed: () => setState(() => _tab = 1),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TunderCard(child: _tab == 0 ? _voiceTab() : _chatTab()),
                    const SizedBox(height: 12),
                    _linkRow(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _playerCard() {
    final live = !_muted && _diagnostics.micRunning && !_transferring;
    final healthy = _diagnostics.state == AppConnectionState.connected;
    return TunderCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: live ? tcGold : tcField,
                  border: Border.all(
                    color: live ? tcGoldSoft : tcLine,
                    width: 2,
                  ),
                ),
                child: Icon(
                  _muted ? Icons.mic_off : Icons.mic,
                  size: 30,
                  color: live ? tcNight : tcMuted,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _displayUsername(),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _connectionStatusText(),
                        style: TextStyle(color: healthy ? tcOk : tcGold),
                      ),
                    ),
                    const Text(serverName, style: TextStyle(color: tcMuted)),
                  ],
                ),
              ),
            ],
          ),
          if (_transferring) ...[
            const SizedBox(height: 12),
            Text(_l.transferHint),
          ],
        ],
      ),
    );
  }

  Widget _callControls() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_l.microphone),
              subtitle: Text(_muted ? _l.muted : _l.unmuted),
              value: !_muted,
              onChanged: _setMicEnabled,
            ),
          ),
          const SizedBox(width: 16),
          _speakerToggleButton(key: const Key('voiceSpeakerToggleButton')),
        ],
      ),
      SwitchListTile(
        key: const Key('openMicSwitch'),
        contentPadding: EdgeInsets.zero,
        title: Text(_l.openMic),
        subtitle: Text(_l.pttOnly),
        value: _openMic,
        onChanged: (value) {
          ++_micGeneration;
          setState(() {
            _openMic = value;
            _pttActive = false;
            _notificationOpenMicOverride = false;
          });
          unawaited(_updateCallNotification());
        },
      ),
      if (!_effectiveOpenMic) ...[
        const SizedBox(height: 8),
        HoldToTalk(
          key: const Key('inlinePtt'),
          available: _pttAvailable,
          enabled: !_muted && _diagnostics.micRunning,
          label: _l.holdToTalk,
          talkingLabel: _l.talking,
          hint: _l.pttAccessibleHint,
          onTalkingChanged: _setPttActive,
        ),
      ],
      const SizedBox(height: 8),
      TunderButton(
        key: const Key('openPttButton'),
        label: _l.fullscreenPtt,
        icon: Icons.fullscreen,
        onPressed: _transferring ? null : _showPtt,
      ),
    ],
  );

  Widget _voiceTab() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        _l.inVoiceChat,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      Text(
        _l.microphoneValue(_micStatusText()),
        style: const TextStyle(color: tcMuted),
      ),
      const SizedBox(height: 4),
      Text(
        _l.playbackValue(_playbackStatusText(), _audioRouteText()),
        style: const TextStyle(color: tcMuted),
      ),
      if (_diagnostics.audioError.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(
          _humanReadableAudioError(_diagnostics.audioError),
          style: const TextStyle(color: tcError),
        ),
      ],
    ],
  );

  Widget _chatTab() => Column(
    children: [
      Container(
        width: double.infinity,
        height: math.max(
          120,
          math.min(280, MediaQuery.sizeOf(context).height * 0.3),
        ),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: tcField,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: tcLine, width: 1.5),
        ),
        child: SingleChildScrollView(
          reverse: true,
          child: SelectableText(
            _timeline.isEmpty ? _l.serverChat : _timeline.join('\n'),
            style: TextStyle(
              color: _timeline.isEmpty ? tcMuted : tcText,
              fontSize: 15,
              height: 1.5,
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              key: const Key('chatInput'),
              controller: _chatController,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(hintText: _l.writeMessage),
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendChat(),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            key: const Key('sendChatButton'),
            tooltip: _l.send,
            onPressed: _transferring ? null : _sendChat,
            icon: const Icon(Icons.send),
          ),
        ],
      ),
    ],
  );

  void _setPttActive(bool talking) {
    ++_micGeneration;
    setState(
      () => _pttActive = talking && !_transferring && _connected && !_muted,
    );
  }

  void _showPtt() {
    ++_micGeneration;
    if (!_connected || _transferring) return;
    final previousOpenMic = _openMic;
    final previousMuted = _muted;
    setState(() {
      _openMic = false;
      _muted = false;
      _notificationOpenMicOverride = false;
      _pttActive = false;
    });
    _pttOverlayOpen = true;
    unawaited(_setMicEnabled(true));
    unawaited(_updateCallNotification());
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (context) => _PushToTalkOverlay(
        available: _pttAvailable,
        onTalkingChanged: (talking) {
          if (!mounted) return;
          _setPttActive(talking);
        },
      ),
    ).whenComplete(() {
      _pttOverlayOpen = false;
      if (!mounted || !_connected) return;
      setState(() {
        _openMic = previousOpenMic;
        _notificationOpenMicOverride = false;
        _pttActive = false;
      });
      unawaited(_setMicEnabled(!previousMuted));
    });
  }

  Future<void> _showDiagnostics() async {
    _flushMicPacketDiagnostics();
    await _audio.refreshAudioDebugInfo();
    if (!mounted) return;
    setState(() => _diagnostics = _withAudioState(_diagnostics));
    final tick = ValueNotifier<int>(0);
    _diagnosticsRefresh?.cancel();
    _diagnosticsRefresh = Timer.periodic(const Duration(seconds: 1), (_) {
      _flushMicPacketDiagnostics();
      tick.value++;
    });
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_l.diagnostics, style: pixelHeading),
                const SizedBox(height: 12),
                Text(_l.diagnosticsHint),
                const SizedBox(height: 16),
                ListenableBuilder(
                  listenable: tick,
                  builder: (_, _) => SelectableText(
                    _withAudioState(_diagnostics).redactedText(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(() {
      _diagnosticsRefresh?.cancel();
      tick.dispose();
    });
  }

  Future<void> _connect({bool automatic = false}) async {
    _reconnectTimer?.cancel();
    if (!automatic) {
      _reconnecting = false;
      _reconnectAttempts = 0;
    }
    _fatalSeen = false;
    final generation = ++_connectionGeneration;
    final server = widget.server;
    final username = _playerName;
    final password = _passwordController.text;
    var websocketText = '';
    if (!_validateRequiredJoinFields()) return;
    setState(() {
      _busy = true;
      _diagnostics = DiagnosticsSnapshot(
        serverUrl: server,
        state: AppConnectionState.connecting,
      );
    });

    try {
      final websocketUri = await websocketUriForServerWithDiscovery(server);
      if (!mounted || generation != _connectionGeneration) return;
      websocketText = websocketUri.toString();
      unawaited(
        _saveCredentials(
          serverUrl: server,
          username: username,
          password: password,
        ),
      );

      final discoveredVersion = await discoverServerVersion(websocketUri);
      if (!mounted || generation != _connectionGeneration) return;
      final codecSupport = await _audio.prepareCodecs();
      if (!mounted || generation != _connectionGeneration) return;
      _codecSupport = codecSupport;
      _incomingAudio.emptyOpusDecodes = 0;
      _emptyEncodes = 0;
      _micReady = false;
      ++_micGeneration;
      ++_audioGeneration;
      final client = widget.clientFactory == null
          ? SimpleVoiceClient(websocketUri)
          : widget.clientFactory!(websocketUri);
      _client = client;
      setState(() {
        _micPacketsSentTotal = 0;
        _micPacketsSinceDiagnosticsUpdate = 0;
        _diagnostics = DiagnosticsSnapshot(
          serverUrl: server,
          websocketUrl: websocketText,
          state: AppConnectionState.connecting,
          selectedAudioMode: 'legacy',
          decoderStatus: _codecSupport.decoder
              ? 'Native Opus ready'
              : 'Native Opus unavailable',
        );
      });
      await client.connect(
        username: username,
        password: password,
        discoveredVersion: discoveredVersion,
        onJoinAttempt: () {
          if (mounted && generation == _connectionGeneration) {
            _startJoinConfirmationTimer();
          }
        },
        onControlPacket: (packet) {
          if (generation == _connectionGeneration) _handleControlPacket(packet);
        },
        onAudioFrame: (bytes) {
          if (generation == _connectionGeneration) {
            unawaited(_handleAudioFrame(bytes));
          }
        },
        onClosed: (code, reason) {
          if (generation == _connectionGeneration) _handleClosed(code, reason);
        },
      );
    } catch (error) {
      if (!mounted || generation != _connectionGeneration) return;
      _joinConfirmationTimer?.cancel();
      final message = isNetworkDownError(error) && !await widget.internetProbe()
          ? _l.noInternet
          : _humanReadableConnectionError(error);
      if (!mounted || generation != _connectionGeneration) return;
      final retry =
          _reconnecting &&
          shouldReconnect(closeCode: null, attempts: _reconnectAttempts);
      setState(() {
        _busy = false;
        _connected = false;
        _diagnostics = DiagnosticsSnapshot(
          serverUrl: server,
          websocketUrl: websocketText,
          state: retry
              ? AppConnectionState.disconnected
              : AppConnectionState.fatalError,
          lastCloseReason: message,
        );
      });
      if (retry) {
        _scheduleReconnect();
      } else {
        _reconnecting = false;
        _showToast(message);
      }
    }
  }

  void _handleControlPacket(Map<String, Object?> packet) {
    if (!mounted) return;
    final type = controlPacketType(packet);
    final message = controlPacketMessage(packet);
    var becameConnected = false;
    var resumedTransfer = false;
    if (isFatalServerError(packet)) _fatalSeen = true;
    setState(() {
      if (type == 'chat' ||
          type == 'info' ||
          (type == 'status' &&
              !isConnectedStatusPacket(packet) &&
              !isTransferStatusPacket(packet))) {
        _timeline.add(message);
      }
      if (isConnectedStatusPacket(packet)) {
        _joinConfirmationTimer?.cancel();
        _busy = false;
        becameConnected = !_connected;
        if (becameConnected) {
          _reconnecting = false;
          _reconnectAttempts = 0;
          _localAudioTest = false;
          _localAudioActive = false;
        }
        final wasTransferring = _transferring;
        resumedTransfer = wasTransferring;
        _connected = true;
        _transferring = false;
        _pttAvailable.value = !_muted && _diagnostics.micRunning;
        if (becameConnected || wasTransferring) {
          _diagnostics = _diagnostics.copyWith(
            state:
                !becameConnected &&
                    (!_diagnostics.micPermissionGranted ||
                        !_diagnostics.playbackRunning ||
                        _diagnostics.audioError.isNotEmpty)
                ? AppConnectionState.degraded
                : AppConnectionState.connected,
          );
        }
      } else if (_connected && isTransferStatusPacket(packet)) {
        ++_micGeneration;
        ++_audioGeneration;
        _micReady = false;
        _negotiationTimer?.cancel();
        unawaited(_audio.resetCodecs());
        _transferring = true;
        _pttActive = false;
        _pttAvailable.value = false;
        _diagnostics = _diagnostics.copyWith(
          state: AppConnectionState.transferring,
        );
      } else if (type == 'error') {
        _joinConfirmationTimer?.cancel();
        _busy = false;
        _diagnostics = _diagnostics.copyWith(
          state: AppConnectionState.fatalError,
          lastCloseReason: message,
        );
      } else if (type == 'capabilities_ack') {
        _negotiationTimer?.cancel();
        final format = packet['selectedMicFormat'];
        _selectedMicFormat = format == 'opus' ? 'opus' : 'pcm16le';
        _micReady =
            (format == null ||
            format == 'pcm16le' ||
            (format == 'opus' && _codecSupport.encoder));
        ++_micGeneration;
        _diagnostics = _diagnostics.copyWith(
          selectedMicFormat: _selectedMicFormat,
          selectedAudioMode: selectedAudioModeFromCapabilitiesAck(packet),
        );
      } else if (type == 'chat') {
        _diagnostics = _diagnostics.copyWith(
          chatReceived: _diagnostics.chatReceived + 1,
        );
      }
    });
    if (type == 'error') _showToast(_humanReadableServerError(message));
    if (type == 'capabilities_ack' && !_micReady) {
      _showToast(_l.opusMicUnavailable);
    }
    if (type == 'capabilities_ack' &&
        packet['selectedMode'] == 'svg-v2' &&
        !_codecSupport.decoder) {
      _showToast(_l.unsupportedAudio);
    }
    if (becameConnected) {
      _advertiseCodecs();
      unawaited(_startConnectedAudio());
    } else if (_connected) {
      if (resumedTransfer && !_micReady) _startAudioNegotiationTimer();
      unawaited(_updateCallNotification());
    }
  }

  void _advertiseCodecs({bool renegotiate = false}) {
    _emptyEncodes = 0;
    _micReady = false;
    ++_micGeneration;
    _startAudioNegotiationTimer();
    _client?.sendCapabilities(
      opusEncoder: _codecSupport.encoder,
      opusDecoder: _codecSupport.decoder,
      renegotiate: renegotiate,
    );
  }

  void _withdrawDecoder() {
    _codecSupport = AudioCodecSupport(encoder: _codecSupport.encoder);
    setState(
      () => _diagnostics = _diagnostics.copyWith(
        decoderStatus: 'Native Opus failed; legacy requested',
      ),
    );
    _advertiseCodecs(renegotiate: true);
    _showToast(_l.unsupportedAudio);
  }

  void _withdrawEncoder() {
    _codecSupport = AudioCodecSupport(decoder: _codecSupport.decoder);
    _advertiseCodecs(renegotiate: true);
    _showToast(_l.opusMicFailed);
  }

  void _scheduleReconnect() {
    const delays = [2, 4, 8, 15, 15];
    _reconnecting = true;
    final delay = Duration(seconds: delays[_reconnectAttempts]);
    _reconnectAttempts++;
    _showToast(_l.reconnecting);
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(delay, () {
      if (mounted) unawaited(_connect(automatic: true));
    });
  }

  void _startAudioNegotiationTimer() {
    _negotiationTimer?.cancel();
    _negotiationTimer = Timer(const Duration(seconds: 8), () {
      if (!mounted || !_connected || _transferring || _micReady) return;
      _showToast(_l.audioNegotiationTimeout);
    });
  }

  Future<void> _handleAudioFrame(List<int> bytes) async {
    if (!mounted || !_connected || _transferring || _pendingAudioFrames >= 4) {
      return;
    }
    final generation = _audioGeneration;
    final received = _audioClock.elapsedMicroseconds;
    final previous = _audioQueue;
    final completed = Completer<void>();
    _audioQueue = completed.future;
    bool current() =>
        mounted &&
        _connected &&
        !_transferring &&
        generation == _audioGeneration;
    _pendingAudioFrames++;
    try {
      await previous;
      if (!current() || _audioClock.elapsedMicroseconds - received > 150000) {
        return;
      }
      final unsupportedOpusBefore = _diagnostics.unsupportedOpusFrames;
      final next = await _incomingAudio.handle(
        Uint8List.fromList(bytes),
        _diagnostics,
        opusDecoder: _codecSupport.decoder,
        isCurrent: current,
      );
      if (!current()) return;
      setState(() => _diagnostics = _withAudioState(next));
      if (next.unsupportedOpusFrames > unsupportedOpusBefore) {
        _showToast(_l.unsupportedAudio);
      }
      if (_incomingAudio.emptyOpusDecodes >= _silentCodecFrames) {
        _incomingAudio.emptyOpusDecodes = 0;
        _withdrawDecoder();
      }
    } on PlatformException {
      if (!current()) return;
      _withdrawDecoder();
    } finally {
      _pendingAudioFrames--;
      completed.complete();
    }
  }

  void _handleClosed(int? code, String reason) {
    if (!mounted) return;
    final retry =
        (_connected || _reconnecting) &&
        !_fatalSeen &&
        shouldReconnect(closeCode: code, attempts: _reconnectAttempts);
    ++_audioGeneration;
    ++_micGeneration;
    _micReady = false;
    _negotiationTimer?.cancel();
    ++_connectionGeneration;
    if (_pttOverlayOpen) Navigator.of(context).pop();
    _transferring = false;
    _pttAvailable.value = false;
    _joinConfirmationTimer?.cancel();
    _notificationTransientTimer?.cancel();
    unawaited(_notification.stop());
    unawaited(_stopRuntimeAudio());
    setState(() {
      _busy = false;
      _connected = false;
      _pttActive = false;
      _diagnostics = _diagnostics.copyWith(
        state: AppConnectionState.disconnected,
        lastCloseCode: code,
        lastCloseReason: reason,
      );
    });
    if (retry) {
      _scheduleReconnect();
      return;
    }
    final exhausted =
        _reconnecting && _reconnectAttempts >= maxReconnectAttempts;
    _reconnecting = false;
    final message =
        code == outdatedClientCloseCode &&
            reason.trim() == appProtocolUnsupportedReason
        ? _l.updateRequired
        : reason.trim() == unsupportedClientTypeReason
        ? _l.clientTypeBlocked
        : isOpusMicrophoneRequired(reason)
        ? _l.opusMicUnavailable
        : exhausted
        ? _l.connectionLost
        : reason.trim().isEmpty
        ? ''
        : reason.trim() == 'Replaced by new session'
        ? _l.replacedSession
        : reason.trim() == 'Server shutting down'
        ? _l.serverRestarting
        : _l.serverDisconnected(reason.trim());
    if (message.isNotEmpty) _showToast(message);
  }

  void _showToast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 5)),
      );
  }

  Future<void> _handleNotificationAction(CallNotificationAction action) async {
    switch (action.type) {
      case 'mute':
        await _setMicEnabled(false);
        return;
      case 'unmute':
        await _setMicEnabled(true, notificationOpenMicOverride: true);
        return;
      case 'speaker':
        await _setSpeakerphone(true);
        return;
      case 'earpiece':
        await _setSpeakerphone(false);
        return;
      case 'hangUp':
        await _disconnect();
        return;
      case 'reply':
        final sent = _sendChatMessage(action.message);
        if (sent) {
          await _updateCallNotification(transientStatus: _l.messageSent);
        }
        return;
      default:
        return;
    }
  }

  void _startJoinConfirmationTimer() {
    _joinConfirmationTimer?.cancel();
    _joinConfirmationTimer = Timer(_joinConfirmationTimeout, () {
      if (!mounted || !_busy || _connected) return;
      ++_connectionGeneration;
      unawaited(_client?.disconnect());
      setState(() {
        _busy = false;
        _connected = false;
        _diagnostics = _diagnostics.copyWith(
          state: AppConnectionState.fatalError,
          lastCloseReason: _joinConfirmationTimeoutMessage,
        );
      });
      _showToast(_l.joinTimeout);
    });
  }

  Future<void> _saveCredentials({
    required String serverUrl,
    required String username,
    required String password,
  }) async {
    try {
      await _store.save(
        serverUrl: serverUrl,
        username: username,
        password: password,
        rememberPassword: _rememberPassword,
      );
    } catch (_) {}
  }

  String _humanReadableConnectionError(Object error) {
    if (error is FormatException) {
      switch (error.message) {
        case invalidDiscoveryMessage:
          return _l.invalidDiscovery;
      }
      return _l.invalidAddress;
    }
    final text = error.toString();
    final lower = text.toLowerCase();
    if (lower.contains('connection closed before full header')) {
      return _l.earlyClose;
    }
    if (lower.contains('handshake') ||
        lower.contains('certificate') ||
        lower.contains('tls') ||
        lower.contains('ssl')) {
      return _l.secureConnectionError;
    }
    if (lower.contains('connection refused') ||
        lower.contains('failed host lookup') ||
        lower.contains('network is unreachable') ||
        lower.contains('websocket')) {
      return _l.connectionError;
    }
    return text;
  }

  String _humanReadableServerError(String message) {
    if (isOpusMicrophoneRequired(message)) {
      return _l.opusMicUnavailable;
    }
    if (message == appProtocolUnsupportedMessage) return _l.updateRequired;
    if (message == unsupportedClientTypeMessage) return _l.clientTypeBlocked;
    final lower = message.toLowerCase();
    if (lower.contains('too many failed login')) return _l.tooManyAttempts;
    if (lower.contains('join the server in time')) return _l.notInGame;
    if (lower.contains('web chat is disabled')) return _l.webChatDisabled;
    if (lower.contains('bad password') ||
        lower.contains('invalid username or password') ||
        lower.contains('invalid password') ||
        lower == 'authentication failed.') {
      return _l.loginRejected;
    }
    return message;
  }

  void _sendChat() {
    final sent = _sendChatMessage(_chatController.text);
    if (!sent) return;
    _chatController.clear();
  }

  bool _sendChatMessage(String rawMessage) {
    final message = rawMessage.trim();
    if (message.isEmpty) return false;
    if (!_connected || _transferring) return false;
    _client?.sendChat(message);
    setState(() {
      _diagnostics = _diagnostics.copyWith(chatSent: _diagnostics.chatSent + 1);
    });
    return true;
  }

  Future<void> _disconnect() async {
    ++_audioGeneration;
    ++_micGeneration;
    _micReady = false;
    _negotiationTimer?.cancel();
    _reconnectTimer?.cancel();
    _reconnecting = false;
    if (_pttOverlayOpen) Navigator.of(context).pop();
    ++_connectionGeneration;
    _connected = false;
    _busy = false;
    _transferring = false;
    _pttAvailable.value = false;
    _joinConfirmationTimer?.cancel();
    _flushMicPacketDiagnostics();
    _notificationTransientTimer?.cancel();
    await _client?.disconnect();
    unawaited(_notification.stop());
    await _stopRuntimeAudio();
    if (!mounted) return;
    setState(() {
      _connected = false;
      _busy = false;
      _client = null;
      _pttActive = false;
      _notificationOpenMicOverride = false;
      _localAudioTest = false;
      _localAudioActive = false;
      _diagnostics = _withAudioState(
        _diagnostics,
      ).copyWith(state: AppConnectionState.disconnected);
    });
  }

  Future<void> _startConnectedAudio() async {
    final generation = _connectionGeneration;
    await _subscribeMicPackets();
    if (!mounted || generation != _connectionGeneration || !_connected) return;
    final playbackStarted = await _audio.startPlayback();
    if (!mounted || generation != _connectionGeneration || !_connected) return;
    final micAllowed = await _audio.requestMicPermission();
    if (!mounted || generation != _connectionGeneration || !_connected) return;
    var micStarted = false;
    if (micAllowed && !_muted) {
      micStarted = await _audio.startMic();
    }
    if (!mounted || generation != _connectionGeneration || !_connected) return;
    _pttAvailable.value = !_muted && !_transferring && micStarted;
    setState(() {
      _diagnostics = _withAudioState(_diagnostics).copyWith(
        state: _transferring
            ? AppConnectionState.transferring
            : playbackStarted && micAllowed && (_muted || micStarted)
            ? AppConnectionState.connected
            : AppConnectionState.degraded,
        playbackRunning: playbackStarted,
        micPermissionGranted: micAllowed,
        micRunning: micStarted,
        audioError: _audio.state.lastError,
      );
    });
    if (!micAllowed) {
      _showToast(_l.micDenied);
    } else if (!micStarted && _audio.state.lastError.isNotEmpty) {
      _showToast(_humanReadableAudioError(_audio.state.lastError));
    } else if (!playbackStarted && _audio.state.lastError.isNotEmpty) {
      _showToast(_humanReadableAudioError(_audio.state.lastError));
    }
    await _startCallNotification();
  }

  Future<void> _subscribeMicPackets() async {
    if (_micSubscription != null) return;
    _micSubscription = _audio.micPackets.listen(
      _handleMicPacket,
      onError: (Object error) {
        if (!mounted) return;
        final message = _humanReadableAudioError(error.toString());
        setState(() {
          _diagnostics = _diagnostics.copyWith(
            state: AppConnectionState.degraded,
            audioError: message,
          );
        });
        _showToast(message);
      },
    );
  }

  void _handleMicPacket(Uint8List packet) {
    if (_localAudioTest) {
      unawaited(_audio.playPcm16(packet, channels: 1));
      if (mounted && !_localAudioActive) {
        setState(() => _localAudioActive = true);
      }
    }

    final gate = AudioGate(
      connected: _connected && !_transferring,
      muted: _muted,
      openMic: _effectiveOpenMic,
      pttActive: _pttActive,
    );
    if (!gate.shouldSend(packet) || !_micReady) return;
    if (_selectedMicFormat == 'opus') {
      unawaited(_sendOpusMic(packet));
    } else {
      _client?.sendMicPacket(packet);
      _recordMicPacketSent();
    }
  }

  Future<void> _sendOpusMic(Uint8List pcm) async {
    if (_encodingMic) return;
    _encodingMic = true;
    final generation = _micGeneration;
    final captured = _audioClock.elapsedMicroseconds;
    try {
      final packet = await _audio.encodeOpus(
        pcm,
        generation: generation,
        timestampUs: captured,
      );
      if (!mounted ||
          generation != _micGeneration ||
          !_connected ||
          _transferring ||
          !_micReady ||
          _muted ||
          !(_effectiveOpenMic || _pttActive) ||
          _audioClock.elapsedMicroseconds - captured > 150000) {
        return;
      }
      if (packet == null || packet.isEmpty || packet.lengthInBytes > 1275) {
        if (++_emptyEncodes >= _silentCodecFrames) _withdrawEncoder();
        return;
      }
      _emptyEncodes = 0;
      _client?.sendMicPacket(packet);
      _recordMicPacketSent();
    } on PlatformException {
      if (!mounted ||
          generation != _micGeneration ||
          !_connected ||
          _transferring) {
        return;
      }
      _withdrawEncoder();
    } finally {
      _encodingMic = false;
    }
  }

  void _recordMicPacketSent() {
    _micPacketsSentTotal++;
    _micPacketsSinceDiagnosticsUpdate++;
    if (!mounted ||
        _micPacketsSinceDiagnosticsUpdate < _micDiagnosticsBatchSize) {
      return;
    }
    _micPacketsSinceDiagnosticsUpdate = 0;
    setState(() {
      _diagnostics = _withAudioState(
        _diagnostics,
      ).copyWith(micPacketsSent: _micPacketsSentTotal);
    });
  }

  void _flushMicPacketDiagnostics() {
    if (!mounted ||
        _micPacketsSinceDiagnosticsUpdate == 0 ||
        _diagnostics.micPacketsSent == _micPacketsSentTotal) {
      return;
    }
    _micPacketsSinceDiagnosticsUpdate = 0;
    setState(() {
      _diagnostics = _withAudioState(
        _diagnostics,
      ).copyWith(micPacketsSent: _micPacketsSentTotal);
    });
  }

  Future<void> _setMicEnabled(
    bool enabled, {
    bool notificationOpenMicOverride = false,
  }) async {
    final generation = _connectionGeneration;
    if (!mounted) return;
    ++_micGeneration;
    setState(() {
      _muted = !enabled;
      _notificationOpenMicOverride = enabled
          ? notificationOpenMicOverride
          : false;
      if (_muted) _pttActive = false;
    });
    _pttAvailable.value = enabled && _connected && !_transferring;
    if (!enabled) {
      await _audio.stopMic();
    } else if (_connected || _localAudioTest) {
      await _subscribeMicPackets();
      final allowed = await _audio.requestMicPermission();
      if (!mounted || generation != _connectionGeneration) return;
      if (allowed) await _audio.startMic();
      if (!allowed) {
        _showToast(_l.micDenied);
      } else if (_audio.state.lastError.isNotEmpty) {
        _showToast(_humanReadableAudioError(_audio.state.lastError));
      }
    }
    if (!mounted) return;
    _pttAvailable.value =
        !_muted && _connected && !_transferring && _audio.state.micRunning;
    setState(() => _diagnostics = _withAudioState(_diagnostics));
    await _updateCallNotification();
  }

  Future<void> _setSpeakerphone(bool enabled) async {
    final applied = await _audio.setSpeakerphone(enabled);
    if (!mounted) return;
    final message = applied ? _audio.state.lastError : _l.routeError;
    setState(() {
      _diagnostics = _withAudioState(_diagnostics).copyWith(
        speakerphoneEnabled: applied && enabled,
        audioError: applied ? '' : message,
      );
    });
    if (!applied) _showToast(message);
    await _updateCallNotification();
  }

  Future<void> _toggleLocalAudioTest() async {
    if (_localAudioTest) {
      await _stopLocalAudioTest();
      return;
    }
    setState(() {
      _busy = true;
      _localAudioTest = true;
      _localAudioActive = false;
    });
    await _subscribeMicPackets();
    final playbackStarted = await _audio.startPlayback();
    final micAllowed = await _audio.requestMicPermission();
    final micStarted = micAllowed ? await _audio.startMic() : false;
    if (!mounted) return;
    setState(() {
      _busy = false;
      _diagnostics = _withAudioState(_diagnostics).copyWith(
        state: micAllowed && micStarted
            ? _diagnostics.state
            : AppConnectionState.degraded,
        playbackRunning: playbackStarted,
        micPermissionGranted: micAllowed,
        micRunning: micStarted,
        audioError: _audio.state.lastError,
      );
    });
    if (!micAllowed) {
      _showToast(_l.micDenied);
    } else if (!micStarted && _audio.state.lastError.isNotEmpty) {
      _showToast(_humanReadableAudioError(_audio.state.lastError));
    } else if (!playbackStarted && _audio.state.lastError.isNotEmpty) {
      _showToast(_humanReadableAudioError(_audio.state.lastError));
    }
  }

  Future<void> _stopLocalAudioTest() async {
    setState(() {
      _localAudioTest = false;
      _localAudioActive = false;
    });
    if (!_connected) {
      await _audio.resetAudio();
    }
    if (!mounted) return;
    setState(() => _diagnostics = _withAudioState(_diagnostics));
  }

  Future<void> _stopRuntimeAudio() async {
    _flushMicPacketDiagnostics();
    _notificationTransientTimer?.cancel();
    await _micSubscription?.cancel();
    _micSubscription = null;
    await _audio.resetAudio();
  }

  Future<void> _startCallNotification() async {
    if (!_connected) return;
    await _notification.requestPermission();
    if (!mounted || !_connected) return;
    await _notification.start(
      server: serverName,
      status: _transferring ? _l.changingServer : _micStatusText(),
      labels: _notificationLabels(),
      muted: _muted,
      speaker: _diagnostics.speakerphoneEnabled,
    );
  }

  Future<void> _updateCallNotification({String transientStatus = ''}) async {
    if (!_connected) return;
    _notificationTransientTimer?.cancel();
    await _notification.update(
      server: serverName,
      status: _transferring ? _l.changingServer : _micStatusText(),
      labels: _notificationLabels(),
      muted: _muted,
      speaker: _diagnostics.speakerphoneEnabled,
      transientStatus: transientStatus,
    );
    if (transientStatus.isNotEmpty) {
      _notificationTransientTimer = Timer(const Duration(seconds: 2), () {
        if (!mounted || !_connected) return;
        unawaited(_updateCallNotification());
      });
    }
  }

  Map<String, String> _notificationLabels() => {
    'title': _l.notificationTitle(serverName),
    'voiceActive': _l.voiceActive,
    'mute': _l.mute,
    'unmute': _l.unmute,
    'earpiece': _l.earpiece,
    'speaker': _l.speaker,
    'chat': _l.chat,
    'replyHint': _l.writeMessage,
    'hangUp': _l.hangUp,
    'channel': _l.notificationChannel,
    'channelDescription': _l.notificationChannelDescription,
  };

  DiagnosticsSnapshot _withAudioState(DiagnosticsSnapshot diagnostics) {
    final audioState = _audio.state;
    return diagnostics.copyWith(
      micPermissionGranted: audioState.micPermissionGranted,
      micRunning: audioState.micRunning,
      playbackRunning: audioState.playbackRunning,
      speakerphoneEnabled: audioState.speakerphoneEnabled,
      audioRoute: audioState.audioRoute,
      audioDebugInfo: audioState.audioDebugInfo,
      audioError: audioState.lastError,
    );
  }

  String _micStatusText() {
    if (_muted) return _l.micMuted;
    if (!_diagnostics.micPermissionGranted) {
      return _l.micPermissionNeeded;
    }
    if (_diagnostics.micRunning) {
      return _effectiveOpenMic ? _l.openMicOn : _l.pttReady;
    }
    return _l.micNotCapturing;
  }

  bool get _effectiveOpenMic => _openMic || _notificationOpenMicOverride;

  String get _playerName =>
      gameName(_usernameController.text, bedrock: _bedrock);

  String _displayUsername() => _playerName.isEmpty ? _l.user : _playerName;

  String _localAudioStatusText() {
    if (_diagnostics.audioError.isNotEmpty) {
      return _humanReadableAudioError(_diagnostics.audioError);
    }
    if (_diagnostics.state == AppConnectionState.degraded &&
        !_diagnostics.micPermissionGranted) {
      return _l.micDenied;
    }
    return _localAudioActive ? _l.audioTestActive : _l.waitingMic;
  }

  String _connectionStatusText() {
    if (_transferring) return _l.changingServer;
    switch (_diagnostics.state) {
      case AppConnectionState.idle:
        return _l.ready;
      case AppConnectionState.connecting:
        return _l.connectingStatus;
      case AppConnectionState.transferring:
        return _l.changingServer;
      case AppConnectionState.authenticated:
        return _l.signedIn;
      case AppConnectionState.connected:
        return _l.connected;
      case AppConnectionState.degraded:
        return _l.audioAttention;
      case AppConnectionState.fatalError:
        return _l.couldNotConnect;
      case AppConnectionState.disconnected:
        return _l.disconnected;
    }
  }

  String _playbackStatusText() {
    return _diagnostics.playbackRunning ? _l.playbackOn : _l.playbackOff;
  }

  String _audioRouteText() {
    switch (_diagnostics.audioRoute) {
      case 'speaker':
        return _l.speaker;
      case 'normal':
        return _l.earpiece;
      default:
        return _l.routeUnavailable;
    }
  }

  String _humanReadableAudioError(String message) {
    final lower = message.toLowerCase();
    if (lower.contains('permission') && lower.contains('denied')) {
      return _l.micDenied;
    }
    if (lower.contains('microphone capture failed')) {
      return _l.micStartError;
    }
    if (lower.contains('microphone read failed')) {
      return _l.micReadError;
    }
    if (lower.contains('pcm playback failed')) {
      return _l.playbackError;
    }
    if (lower.contains('audio route')) {
      return _l.routeError;
    }
    return message;
  }

  Widget _speakerToggleButton({required Key key}) {
    final selected = _diagnostics.speakerphoneEnabled;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filledTonal(
          key: key,
          tooltip: selected ? _l.useEarpiece : _l.useSpeaker,
          isSelected: selected,
          selectedIcon: const Icon(Icons.volume_up),
          icon: const Icon(Icons.volume_up_outlined),
          style: IconButton.styleFrom(
            backgroundColor: selected ? tcGold : tcField,
            foregroundColor: selected ? tcNight : tcText,
            side: BorderSide(color: selected ? tcGold : tcLine, width: 1.5),
          ),
          onPressed: () => _setSpeakerphone(!selected),
        ),
        const SizedBox(height: 4),
        Text(_l.speaker, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: tcField,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(text),
    );
  }
}

class _PushToTalkOverlay extends StatelessWidget {
  const _PushToTalkOverlay({
    required this.onTalkingChanged,
    required this.available,
  });
  final ValueChanged<bool> onTalkingChanged;
  final ValueNotifier<bool> available;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Dialog.fullscreen(
      child: StormBackground(
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back),
                  label: Text(l.back),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text(
                  l.holdToTalk,
                  textAlign: TextAlign.center,
                  style: pixelHeading.copyWith(color: Colors.white),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: TunderCard(
                    child: HoldToTalk(
                      key: const Key('pttHoldZone'),
                      available: available,
                      enabled: true,
                      label: l.micOff,
                      talkingLabel: l.talking,
                      hint: l.pttAccessibleHint,
                      onTalkingChanged: onTalkingChanged,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
