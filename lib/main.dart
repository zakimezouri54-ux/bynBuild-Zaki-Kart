// ignore_for_file: deprecated_member_use
// material.dart مقصود للتوافق مع إصدارات Flutter الأقدم لدى المستخدم.
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'game/engine.dart';
import 'game/painter.dart';
import 'game/track.dart';
import 'net/multiplayer.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  runApp(const DesertRacingApp());
}

const carColors = <int>[
  0xFFD63A2F, // أحمر
  0xFF2470C9, // أزرق
  0xFFF2A81D, // برتقالي
  0xFF2FA84F, // أخضر
  0xFF7B3FC9, // بنفسجي
  0xFF22252B, // أسود
  0xFFF2F2F2, // أبيض
  0xFFE75480, // وردي
];

String formatTime(double seconds) {
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return '$m:${s.toStringAsFixed(2).padLeft(5, '0')}';
}

class DesertRacingApp extends StatelessWidget {
  const DesertRacingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'سباق الصحراء',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFD97A2B),
          brightness: Brightness.dark,
        ),
        fontFamily: 'Roboto',
      ),
      home: const MenuPage(),
    );
  }
}

class MenuPage extends StatefulWidget {
  const MenuPage({super.key});
  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> {
  int _color = carColors.first;
  final _nameController = TextEditingController(text: 'زكي');

  String get _name => _nameController.text.trim().isEmpty
      ? 'لاعب'
      : _nameController.text.trim();

  void _startSingle() {
    final track = Track.build();
    final racers = <Racer>[
      Racer(id: 'me', name: _name, colorValue: _color, isPlayer: true),
      Racer(id: 'ai1', name: 'سالم', colorValue: 0xFF2470C9, skill: 0.93),
      Racer(id: 'ai2', name: 'ليلى', colorValue: 0xFFE75480, skill: 0.962),
      Racer(id: 'ai3', name: 'عمر', colorValue: 0xFF2FA84F, skill: 0.985),
    ];
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RacePage(
          engine: RaceEngine(track: track, racers: racers)..reset(),
        ),
      ),
    );
  }

  void _openMultiplayer() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MultiplayerPage(playerName: _name, colorValue: _color),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF3E7CB1), Color(0xFFF2C078), Color(0xFFE8C07A)],
            stops: [0, 0.55, 1],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              children: [
                const SizedBox(height: 18),
                const Text(
                  'سباق الصحراء',
                  style: TextStyle(
                    fontSize: 44,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    shadows: [Shadow(color: Colors.black45, blurRadius: 10)],
                  ),
                ),
                const Text(
                  'مضمار ملتوي • منصات قفز خشبية • 3 لفات',
                  style: TextStyle(color: Colors.white, fontSize: 16),
                ),
                SizedBox(
                  height: 150,
                  child: CustomPaint(
                    size: const Size(300, 150),
                    painter: _CarPreviewPainter(_color),
                  ),
                ),
                // اختيار لون السيارة
                Wrap(
                  spacing: 10,
                  children: [
                    for (final c in carColors)
                      GestureDetector(
                        onTap: () => setState(() => _color = c),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: Color(c),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _color == c
                                  ? Colors.white
                                  : Colors.black26,
                              width: _color == c ? 3.5 : 1.5,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: 260,
                  child: TextField(
                    controller: _nameController,
                    textAlign: TextAlign.center,
                    decoration: const InputDecoration(
                      labelText: 'اسمك في السباق',
                      filled: true,
                      fillColor: Colors.white70,
                      border: OutlineInputBorder(),
                    ),
                    style: const TextStyle(color: Colors.black87),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 14,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: _startSingle,
                      icon: const Icon(Icons.flag),
                      label: const Text(
                        'سباق فردي',
                        style: TextStyle(fontSize: 19),
                      ),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 30,
                          vertical: 16,
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _openMultiplayer,
                      icon: const Icon(Icons.wifi_tethering),
                      label: const Text(
                        'لعب جماعي بنقطة اتصال',
                        style: TextStyle(fontSize: 19),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF7A3E14),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 30,
                          vertical: 16,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    'التحكم: أزرار اللمس على الشاشة، أو الأسهم / WASD، '
                    'ومسافة أو Shift للنيترو. اقفز من المنصات الخشبية بسرعة!',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF5A3A14), fontSize: 15),
                  ),
                ),
                const SizedBox(height: 22),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CarPreviewPainter extends CustomPainter {
  _CarPreviewPainter(this.colorValue);
  final int colorValue;
  @override
  void paint(Canvas canvas, Size size) {
    RacePainter.drawCar(
      canvas,
      centerX: size.width / 2,
      bottomY: size.height * 0.96,
      width: size.width * 0.72,
      color: Color(colorValue),
      detailed: true,
    );
  }

  @override
  bool shouldRepaint(covariant _CarPreviewPainter old) =>
      old.colorValue != colorValue;
}

// ---------------------------------------------------------------------------
// اللعب الجماعي: نقطة اتصال + رمز 6 أرقام
// ---------------------------------------------------------------------------

class MultiplayerPage extends StatefulWidget {
  const MultiplayerPage({
    super.key,
    required this.playerName,
    required this.colorValue,
  });
  final String playerName;
  final int colorValue;
  @override
  State<MultiplayerPage> createState() => _MultiplayerPageState();
}

enum _LobbyRole { none, host, guest }

class _MultiplayerPageState extends State<MultiplayerPage> {
  final _codeController = TextEditingController();
  UdpSession? _session;
  _LobbyRole _role = _LobbyRole.none;
  String _roomCode = '';
  String _status = '';
  String? _error;
  PeerInfo? _peer;
  bool _searching = false;
  bool _starting = false;
  Timer? _discoveryTimer;
  Timer? _timeoutTimer;
  final String _playerId = UdpSession.newPlayerId();

  @override
  void dispose() {
    _discoveryTimer?.cancel();
    _timeoutTimer?.cancel();
    if (!_starting) _session?.close();
    _codeController.dispose();
    super.dispose();
  }

  UdpSession _newSession() {
    return UdpSession(
      playerId: _playerId,
      playerName: widget.playerName,
      colorValue: widget.colorValue,
      onMessage: _onMessage,
      onError: (m) => setState(() => _error = m),
    );
  }

  Future<void> _createRoom() async {
    setState(() {
      _error = null;
      _peer = null;
      _role = _LobbyRole.host;
      _roomCode = Multiplayer.generateRoomCode();
      _status = 'بانتظار انضمام اللاعب الثاني…';
    });
    _session = _newSession();
    try {
      await _session!.openHost();
    } catch (e) {
      setState(
        () => _error =
            'تعذّر فتح منفذ الشبكة (${Multiplayer.port}). أغلق أي نسخة أخرى من اللعبة وحاول مجدداً.',
      );
    }
  }

  Future<void> _joinRoom() async {
    final code = _codeController.text.trim();
    if (!Multiplayer.isValidRoomCode(code)) {
      setState(() => _error = 'أدخل رمز الغرفة المكوّن من 6 أرقام بالضبط.');
      return;
    }
    setState(() {
      _error = null;
      _peer = null;
      _role = _LobbyRole.guest;
      _roomCode = code;
      _searching = true;
      _status = 'جارٍ البحث عن الغرفة على الشبكة المحلية…';
    });
    _session = _newSession();
    try {
      await _session!.openGuest();
    } catch (e) {
      setState(() {
        _searching = false;
        _error = 'تعذّر فتح اتصال الشبكة المحلية على هذا الجهاز.';
      });
      return;
    }
    // إعادة محاولات الاكتشاف حتى نجد المضيف.
    _discoveryTimer?.cancel();
    _discoveryTimer = Timer.periodic(const Duration(milliseconds: 700), (_) {
      if (_peer == null) {
        _session?.broadcastDiscovery(code);
      } else if (_searching) {
        // أعد إرسال طلب الانضمام حتى يصل الترحيب.
        final p = _peer!;
        if (p.address != null && p.port != null) {
          _session?.sendTo(p.address!, p.port!, 'join', {'code': code});
        }
      }
    });
    _session?.broadcastDiscovery(code);
    _timeoutTimer?.cancel();
    _timeoutTimer = Timer(const Duration(seconds: 16), () {
      if (mounted && _searching) {
        _discoveryTimer?.cancel();
        setState(() {
          _searching = false;
          _error =
              'لم يُعثر على الغرفة. تأكد من الخطوات: '
              '١) أحد الهاتفين فعّل نقطة الاتصال، '
              '٢) الهاتف الثاني متصل بتلك النقطة (وليس بشبكة أخرى)، '
              '٣) الرمز صحيح، ٤) اللعبة مفتوحة عند المضيف على شاشة الغرفة. '
              'ثم حاول مجدداً.';
          _status = '';
        });
      }
    });
  }

  void _onMessage(
    Map<String, dynamic> msg,
    InternetAddress from,
    int fromPort,
  ) {
    final type = msg['t'] as String?;
    final code = msg['code'] as String?;
    switch (type) {
      case 'discover':
        if (_role == _LobbyRole.host && code == _roomCode) {
          _session?.sendTo(from, fromPort, 'host', {'code': _roomCode});
        }
      case 'join':
        if (_role == _LobbyRole.host && code == _roomCode) {
          final peer =
              PeerInfo(
                  id: msg['id'] as String? ?? 'guest',
                  name: msg['name'] as String? ?? 'ضيف',
                  colorValue: (msg['color'] as num?)?.toInt() ?? 0xFF2470C9,
                )
                ..address = from
                ..port = fromPort;
          _session?.sendTo(from, fromPort, 'welcome', {'code': _roomCode});
          if (mounted) {
            setState(() {
              _peer = peer;
              _status = 'انضم ${peer.name}! اضغط «ابدأ السباق».';
              _error = null;
            });
          }
        }
      case 'host':
        if (_role == _LobbyRole.guest && code == _roomCode && _peer == null) {
          final peer =
              PeerInfo(
                  id: msg['id'] as String? ?? 'host',
                  name: msg['name'] as String? ?? 'مضيف',
                  colorValue: (msg['color'] as num?)?.toInt() ?? 0xFFD63A2F,
                )
                ..address = from
                ..port = fromPort;
          _peer = peer;
          _session?.sendTo(from, fromPort, 'join', {'code': _roomCode});
          if (mounted) {
            setState(() => _status = 'وجدنا الغرفة! جارٍ الانضمام…');
          }
        }
      case 'welcome':
        if (_role == _LobbyRole.guest && code == _roomCode) {
          _discoveryTimer?.cancel();
          _timeoutTimer?.cancel();
          if (mounted) {
            setState(() {
              _searching = false;
              _status =
                  'متصل بالمضيف ${_peer?.name ?? ''}. بانتظار بدء السباق…';
              _error = null;
            });
          }
        }
      case 'start':
        if (_role == _LobbyRole.guest && !_starting) {
          final delay = (msg['delayMs'] as num?)?.toInt() ?? 900;
          _launchRace(delayMs: delay);
        }
      case 'bye':
        if (mounted) {
          setState(() {
            _peer = null;
            _status = 'غادر اللاعب الآخر الغرفة.';
          });
        }
    }
  }

  Future<void> _hostStart() async {
    final peer = _peer;
    if (peer?.address == null || peer?.port == null) return;
    // إرسال إشارة البدء عدة مرات لضمان وصولها، ثم البدء بعد مهلة متفق عليها.
    for (var i = 0; i < 3; i++) {
      _session?.sendTo(peer!.address!, peer.port!, 'start', {'delayMs': 900});
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }
    _launchRace(delayMs: 660);
  }

  void _launchRace({required int delayMs}) {
    if (_starting || _peer == null || _session == null) return;
    _starting = true;
    _discoveryTimer?.cancel();
    _timeoutTimer?.cancel();
    final peer = _peer!;
    final session = _session!;
    final isHost = _role == _LobbyRole.host;
    Future<void>.delayed(Duration(milliseconds: delayMs), () {
      if (!mounted) return;
      final track = Track.build();
      final racers = <Racer>[
        Racer(
          id: _playerId,
          name: widget.playerName,
          colorValue: widget.colorValue,
          isPlayer: true,
        ),
        Racer(
          id: peer.id,
          name: peer.name,
          colorValue: peer.colorValue,
          isRemote: true,
        ),
        Racer(id: 'ai1', name: 'سالم', colorValue: 0xFF2FA84F, skill: 0.94),
        Racer(id: 'ai2', name: 'ليلى', colorValue: 0xFFF2A81D, skill: 0.97),
      ];
      final engine = RaceEngine(track: track, racers: racers)
        ..simulateAi = isHost
        ..reset();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => RacePage(
            engine: engine,
            session: session,
            peer: peer,
            isHost: isHost,
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('لعب جماعي بنقطة اتصال')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'كيف نلعب معاً؟ (بدون إنترنت)',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 10),
                      Text(
                        '١) أحد اللاعبين يفعّل «نقطة الاتصال» (Hotspot) '
                        'من إعدادات هاتفه.',
                      ),
                      Text(
                        '٢) اللاعب الثاني يتصل بتلك النقطة من إعدادات '
                        'الواي فاي في هاتفه.',
                      ),
                      Text(
                        '٣) أحد اللاعبين يضغط «إنشاء غرفة» هنا فيحصل '
                        'على رمز من 6 أرقام.',
                      ),
                      Text(
                        '٤) اللاعب الثاني يدخل الرمز نفسه ويضغط '
                        '«انضمام».',
                      ),
                      Text(
                        '٥) عندما يظهر اسم اللاعب الثاني عند منشئ '
                        'الغرفة، يضغط «ابدأ السباق».',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (_role != _LobbyRole.host)
                FilledButton.icon(
                  onPressed: _searching ? null : _createRoom,
                  icon: const Icon(Icons.add_circle),
                  label: const Text(
                    'إنشاء غرفة',
                    style: TextStyle(fontSize: 18),
                  ),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                ),
              if (_role == _LobbyRole.host) ...[
                Card(
                  color: const Color(0xFF3A2A14),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        const Text(
                          'رمز الغرفة — أعطِه للاعب الثاني:',
                          style: TextStyle(fontSize: 16),
                        ),
                        const SizedBox(height: 6),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            _roomCode,
                            style: const TextStyle(
                              fontSize: 52,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 10,
                              color: Color(0xFFFFC61A),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _peer == null ? null : _hostStart,
                  icon: const Icon(Icons.flag),
                  label: const Text(
                    'ابدأ السباق',
                    style: TextStyle(fontSize: 19),
                  ),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              const Divider(),
              const SizedBox(height: 12),
              const Text(
                'أو انضم إلى غرفة صديقك:',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: TextField(
                        controller: _codeController,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 26, letterSpacing: 8),
                        decoration: const InputDecoration(
                          hintText: '123456',
                          counterText: '',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: _searching ? null : _joinRoom,
                    icon: _searching
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.login),
                    label: const Text('انضمام', style: TextStyle(fontSize: 18)),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 16,
                      ),
                    ),
                  ),
                ],
              ),
              if (_status.isNotEmpty) ...[
                const SizedBox(height: 18),
                Row(
                  children: [
                    if (_searching ||
                        (_role == _LobbyRole.host && _peer == null))
                      const Padding(
                        padding: EdgeInsetsDirectional.only(end: 10),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    Expanded(
                      child: Text(
                        _status,
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                  ],
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 14),
                Card(
                  color: const Color(0xFF5A1F1F),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      _error!,
                      style: const TextStyle(fontSize: 15, height: 1.5),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// شاشة السباق
// ---------------------------------------------------------------------------

class RacePage extends StatefulWidget {
  const RacePage({
    super.key,
    required this.engine,
    this.session,
    this.peer,
    this.isHost = false,
  });

  final RaceEngine engine;
  final UdpSession? session;
  final PeerInfo? peer;
  final bool isHost;

  bool get multiplayer => session != null;

  @override
  State<RacePage> createState() => _RacePageState();
}

class _RacePageState extends State<RacePage>
    with SingleTickerProviderStateMixin {
  final InputState _input = InputState();
  final ValueNotifier<int> _frame = ValueNotifier(0);
  final FocusNode _focusNode = FocusNode();
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  double _accumulator = 0;
  bool _paused = false;
  RacePhase _lastPhase = RacePhase.countdown;
  Timer? _netTimer;
  DateTime _lastRemotePacket = DateTime.now();
  bool _disconnectShown = false;
  bool _rematchWaiting = false;

  RaceEngine get engine => widget.engine;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
    if (widget.multiplayer) {
      widget.session!.onMessage = _onNetMessage;
      _netTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
        _sendState();
        _checkDisconnect();
      });
    }
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _focusNode.requestFocus(),
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    _netTimer?.cancel();
    _frame.dispose();
    _focusNode.dispose();
    if (widget.multiplayer) {
      final peer = widget.peer;
      if (peer?.address != null && peer?.port != null) {
        widget.session!.sendTo(peer!.address!, peer.port!, 'bye');
      }
      widget.session!.close();
    }
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;
    if (_paused) return;
    _accumulator += math.min(dt, 0.1);
    const step = 1 / 120;
    while (_accumulator >= step) {
      engine.update(step, _input);
      _accumulator -= step;
    }
    _frame.value++;
    if (engine.phase != _lastPhase) {
      _lastPhase = engine.phase;
      if (mounted) setState(() {});
      if (engine.phase == RacePhase.finished && widget.multiplayer) {
        _sendState();
      }
    }
  }

  void _sendState() {
    final peer = widget.peer;
    final session = widget.session;
    if (peer?.address == null || peer?.port == null || session == null) {
      return;
    }
    final p = engine.player;
    session.sendTo(peer!.address!, peer.port!, 'state', {
      'progress': p.progress,
      'offset': p.offset,
      'speed': p.speed,
      'jumpY': p.jumpY,
      'finished': p.finished,
      'raceTime': engine.raceTime,
    });
    if (widget.isHost) {
      for (final r in engine.racers) {
        if (r.isPlayer || r.isRemote) continue;
        session.sendTo(peer.address!, peer.port!, 'state', {
          'racerId': r.id,
          'progress': r.progress,
          'offset': r.offset,
          'speed': r.speed,
          'jumpY': r.jumpY,
          'finished': r.finished,
        });
      }
    }
  }

  void _onNetMessage(
    Map<String, dynamic> msg,
    InternetAddress from,
    int fromPort,
  ) {
    final type = msg['t'] as String?;
    if (type == 'state') {
      _lastRemotePacket = DateTime.now();
      if (_disconnectShown && mounted) {
        setState(() => _disconnectShown = false);
      }
      engine.remoteConnected = true;
      final racerId = (msg['racerId'] as String?) ?? msg['id'] as String?;
      if (racerId == null) return;
      engine.applyRemoteState(
        racerId,
        (msg['progress'] as num?)?.toDouble() ?? 0,
        (msg['offset'] as num?)?.toDouble() ?? 0,
        (msg['speed'] as num?)?.toDouble() ?? 0,
        (msg['jumpY'] as num?)?.toDouble() ?? 0,
        msg['finished'] as bool? ?? false,
      );
    } else if (type == 'rematch') {
      if (mounted) {
        setState(() {
          _rematchWaiting = false;
          engine.reset();
          _lastPhase = RacePhase.countdown;
        });
      }
    } else if (type == 'bye') {
      engine.remoteConnected = false;
      if (mounted) setState(() => _disconnectShown = true);
    }
  }

  void _checkDisconnect() {
    if (engine.phase == RacePhase.racing &&
        DateTime.now().difference(_lastRemotePacket).inSeconds > 5 &&
        !_disconnectShown) {
      engine.remoteConnected = false;
      if (mounted) setState(() => _disconnectShown = true);
    }
  }

  void _restart() {
    if (widget.multiplayer && !widget.isHost) {
      setState(() => _rematchWaiting = true);
      return;
    }
    if (widget.multiplayer) {
      final peer = widget.peer;
      if (peer?.address != null && peer?.port != null) {
        for (var i = 0; i < 3; i++) {
          widget.session!.sendTo(peer!.address!, peer.port!, 'rematch');
        }
      }
    }
    setState(() {
      engine.reset();
      _lastPhase = RacePhase.countdown;
      _paused = false;
      _lastRemotePacket = DateTime.now();
      _disconnectShown = false;
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final down = event is KeyDownEvent || event is KeyRepeatEvent;
    final key = event.logicalKey;
    var handled = true;
    if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.keyA) {
      _input.left = down;
    } else if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.keyD) {
      _input.right = down;
    } else if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.keyW) {
      _input.gas = down;
    } else if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.keyS) {
      _input.brake = down;
    } else if (key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.shiftLeft ||
        key == LogicalKeyboardKey.shiftRight) {
      _input.nitro = down;
    } else if (key == LogicalKeyboardKey.keyX ||
        key == LogicalKeyboardKey.controlLeft) {
      _input.drift = down;
    } else if (key == LogicalKeyboardKey.escape && event is KeyDownEvent) {
      setState(() => _paused = !_paused);
    } else {
      handled = false;
    }
    return handled ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Focus(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: RacePainter(engine, repaint: _frame),
              size: Size.infinite,
            ),
            _buildHud(),
            _buildTouchControls(),
            if (_disconnectShown)
              Positioned(
                top: 64,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF5A1F1F).withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'انقطع الاتصال باللاعب الآخر — أكمل السباق ضد المنافسين الآليين',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
            AnimatedBuilder(
              animation: _frame,
              builder: (context, _) {
                if (engine.phase == RacePhase.countdown) {
                  final n = engine.countdown.ceil().clamp(1, 3);
                  return Center(
                    child: Text(
                      '$n',
                      style: const TextStyle(
                        fontSize: 110,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        shadows: [
                          Shadow(color: Colors.black54, blurRadius: 16),
                        ],
                      ),
                    ),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
            if (_paused) _buildPauseOverlay(),
            if (engine.phase == RacePhase.finished) _buildFinishOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _buildHud() {
    return SafeArea(
      child: AnimatedBuilder(
        animation: _frame,
        builder: (context, _) {
          return Stack(
            children: [
              // الخريطة المصغرة أعلى اليسار (موضع صريح).
              Positioned(
                left: 12,
                top: 10,
                child: Container(
                  width: 118,
                  height: 92,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: CustomPaint(
                    painter: MinimapPainter(engine, repaint: _frame),
                  ),
                ),
              ),
              // المركز واللفة أعلى اليمين.
              Positioned(
                right: 12,
                top: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'المركز ${engine.playerPosition} / ${engine.racers.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'اللفة ${engine.currentLap} / ${Track.totalLaps}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        'الوقت ${formatTime(engine.raceTime)}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                      if (engine.bestLap != null)
                        Text(
                          'أفضل لفة ${formatTime(engine.bestLap!)}',
                          style: const TextStyle(
                            color: Color(0xFFFFC61A),
                            fontSize: 14,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              // عداد السرعة والنيترو أسفل المنتصف.
              Positioned(
                left: 0,
                right: 0,
                bottom: 12,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${engine.speedKmh.round()} كم/س',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
                      ),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      width: 190,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: engine.nitro,
                          minHeight: 10,
                          backgroundColor: Colors.black.withValues(alpha: 0.45),
                          color: const Color(0xFF39C2FF),
                        ),
                      ),
                    ),
                    const Text(
                      'نيترو',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
              // زر الإيقاف المؤقت.
              Positioned(
                left: 140,
                top: 10,
                child: IconButton.filled(
                  onPressed: () => setState(() => _paused = true),
                  icon: const Icon(Icons.pause),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.45),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// أزرار لمس بمواضع صريحة LTR حتى لا تنعكس مع الواجهة العربية:
  /// يسار أقصى اليسار، يمين بجانبه، بنزين أقصى اليمين، فرملة بجانبه.
  Widget _buildTouchControls() {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          Positioned(
            left: 16,
            bottom: 26,
            child: _TouchButton(
              icon: Icons.arrow_back,
              label: 'يسار',
              onChanged: (v) => _input.left = v,
            ),
          ),
          Positioned(
            left: 112,
            bottom: 26,
            child: _TouchButton(
              icon: Icons.arrow_forward,
              label: 'يمين',
              onChanged: (v) => _input.right = v,
            ),
          ),
          Positioned(
            right: 16,
            bottom: 26,
            child: _TouchButton(
              icon: Icons.keyboard_arrow_up,
              label: 'بنزين',
              big: true,
              color: const Color(0xFF2FA84F),
              onChanged: (v) => _input.gas = v,
            ),
          ),
          Positioned(
            right: 122,
            bottom: 26,
            child: _TouchButton(
              icon: Icons.keyboard_arrow_down,
              label: 'فرملة',
              color: const Color(0xFFD63A2F),
              onChanged: (v) => _input.brake = v,
            ),
          ),
          Positioned(
            right: 24,
            bottom: 140,
            child: _TouchButton(
              icon: Icons.local_fire_department,
              label: 'نيترو',
              small: true,
              color: const Color(0xFF2470C9),
              onChanged: (v) => _input.nitro = v,
            ),
          ),
          Positioned(
            left: 24,
            bottom: 140,
            child: _TouchButton(
              icon: Icons.rotate_right,
              label: 'انجراف',
              small: true,
              color: const Color(0xFF7B3FC9),
              onChanged: (v) => _input.drift = v,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPauseOverlay() {
    return Container(
      color: Colors.black.withValues(alpha: 0.55),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'إيقاف مؤقت',
              style: TextStyle(
                color: Colors.white,
                fontSize: 34,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 12,
              children: [
                FilledButton.icon(
                  onPressed: () => setState(() => _paused = false),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('استئناف'),
                ),
                FilledButton.icon(
                  onPressed: _restart,
                  icon: const Icon(Icons.replay),
                  label: const Text('إعادة السباق'),
                ),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.home),
                  label: const Text(
                    'القائمة',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFinishOverlay() {
    final standings = engine.standings;
    final playerPos = standings.indexOf(engine.player) + 1;
    return Container(
      color: Colors.black.withValues(alpha: 0.5),
      child: Center(
        child: Card(
          margin: const EdgeInsets.all(20),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  playerPos == 1 ? '🏆 فزت بالسباق!' : 'انتهى السباق',
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  'مركزك: $playerPos من ${standings.length}',
                  style: const TextStyle(fontSize: 18),
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < standings.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${i + 1}. ',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Container(
                          width: 16,
                          height: 16,
                          decoration: BoxDecoration(
                            color: Color(standings[i].colorValue),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          standings[i].name,
                          style: TextStyle(
                            fontWeight: standings[i].isPlayer
                                ? FontWeight.w900
                                : FontWeight.normal,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Text(
                          standings[i].finishTime != null
                              ? formatTime(standings[i].finishTime!)
                              : 'لم ينهِ بعد',
                        ),
                      ],
                    ),
                  ),
                if (engine.bestLap != null) ...[
                  const SizedBox(height: 8),
                  Text('أفضل لفة: ${formatTime(engine.bestLap!)}'),
                ],
                if (_rematchWaiting) ...[
                  const SizedBox(height: 10),
                  const Text('بانتظار أن يبدأ المضيف سباقاً جديداً…'),
                ],
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  children: [
                    FilledButton.icon(
                      onPressed: _restart,
                      icon: const Icon(Icons.replay),
                      label: Text(
                        widget.multiplayer && !widget.isHost
                            ? 'طلب إعادة'
                            : 'سباق جديد',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.home),
                      label: const Text('القائمة'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TouchButton extends StatefulWidget {
  const _TouchButton({
    required this.icon,
    required this.label,
    required this.onChanged,
    this.color = const Color(0xFF3A3F47),
    this.big = false,
    this.small = false,
  });

  final IconData icon;
  final String label;
  final ValueChanged<bool> onChanged;
  final Color color;
  final bool big;
  final bool small;

  @override
  State<_TouchButton> createState() => _TouchButtonState();
}

class _TouchButtonState extends State<_TouchButton> {
  bool _pressed = false;

  void _set(bool v) {
    if (_pressed == v) return;
    setState(() => _pressed = v);
    widget.onChanged(v);
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.big ? 92.0 : (widget.small ? 68.0 : 82.0);
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: widget.color.withValues(alpha: _pressed ? 0.95 : 0.55),
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: _pressed ? 0.95 : 0.5),
            width: 2,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(widget.icon, color: Colors.white, size: size * 0.38),
            Text(
              widget.label,
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
