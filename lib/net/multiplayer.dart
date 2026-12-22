import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

/// لعب جماعي محلي عبر UDP على نفس الشبكة / نقطة الاتصال، دون إنترنت.
///
/// السيناريو: لاعب يفعّل نقطة اتصال من هاتفه، والثاني يتصل بها،
/// ثم ينشئ أحدهما غرفة برمز 6 أرقام ويدخل الثاني الرمز.
/// المضيف يستمع على 0.0.0.0:47821، والضيف يبثّ اكتشافاً إلى
/// 255.255.255.255 وعناوين بث الشبكات الفرعية وعناوين بوابة
/// نقطة الاتصال الشائعة مباشرة، مع إعادة محاولات.
class Multiplayer {
  static const int port = 47821;

  /// عناوين بوابة نقطة اتصال شائعة (أندرويد وآيفون وويندوز وواي فاي دايركت).
  static const List<String> commonGateways = [
    '192.168.43.1', // نقطة اتصال أندرويد
    '172.20.10.1', // نقطة اتصال آيفون
    '192.168.49.1', // Wi-Fi Direct
    '192.168.137.1', // نقطة اتصال ويندوز
    '192.168.1.1',
    '10.0.0.1',
  ];

  static bool isValidRoomCode(String code) =>
      RegExp(r'^\d{6}$').hasMatch(code.trim());

  static String generateRoomCode([math.Random? rng]) {
    final r = rng ?? math.Random.secure();
    return (100000 + r.nextInt(900000)).toString();
  }

  /// عناوين البث لشبكة /24 من عنوان IPv4 (dart:io لا يعرض قناع الشبكة).
  static String subnetBroadcast(String ipv4) {
    final parts = ipv4.split('.');
    if (parts.length != 4) return '255.255.255.255';
    return '${parts[0]}.${parts[1]}.${parts[2]}.255';
  }

  /// كل وجهات الاكتشاف: بث عام + بث شبكات الجهاز + بوابات شائعة.
  static List<String> discoveryTargets(List<String> localAddresses) {
    final targets = <String>{'255.255.255.255'};
    for (final addr in localAddresses) {
      targets.add(subnetBroadcast(addr));
      final parts = addr.split('.');
      if (parts.length == 4) {
        targets.add('${parts[0]}.${parts[1]}.255.255');
      }
    }
    targets.addAll(commonGateways);
    return targets.toList();
  }

  static Future<List<String>> localIpv4Addresses() async {
    final result = <String>[];
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback) result.add(addr.address);
        }
      }
    } catch (_) {
      // تجاهل: سيعتمد الاكتشاف على البث العام والبوابات الشائعة.
    }
    return result;
  }
}

class PeerInfo {
  PeerInfo({required this.id, required this.name, required this.colorValue});
  final String id;
  String name;
  int colorValue;
  InternetAddress? address;
  int? port;
  DateTime lastSeen = DateTime.now();
}

typedef MessageHandler = void Function(
  Map<String, dynamic> msg,
  InternetAddress from,
  int fromPort,
);

/// جلسة UDP واحدة للمضيف أو الضيف.
class UdpSession {
  UdpSession({
    required this.playerId,
    required this.playerName,
    required this.colorValue,
    required this.onMessage,
    this.onError,
  });

  final String playerId;
  String playerName;
  int colorValue;
  MessageHandler onMessage;
  final void Function(String message)? onError;

  RawDatagramSocket? _socket;
  bool get isOpen => _socket != null;

  static String newPlayerId() {
    final r = math.Random.secure();
    return 'p${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}'
        '${r.nextInt(1 << 30).toRadixString(36)}';
  }

  Map<String, dynamic> _envelope(String type, Map<String, dynamic> data) => {
    't': type,
    'id': playerId,
    'name': playerName,
    'color': colorValue,
    ...data,
  };

  /// المضيف: الاستماع على كل الواجهات 0.0.0.0 والمنفذ الثابت.
  Future<void> openHost() async {
    await close();
    _socket = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      Multiplayer.port,
      reuseAddress: true,
    );
    _socket!.broadcastEnabled = true;
    _listen();
  }

  /// الضيف: منفذ مؤقت مع تفعيل البث.
  Future<void> openGuest() async {
    await close();
    _socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    _socket!.broadcastEnabled = true;
    _listen();
  }

  void _listen() {
    _socket!.listen(
      (event) {
        if (event != RawSocketEvent.read) return;
        final dg = _socket!.receive();
        if (dg == null) return;
        try {
          final msg = jsonDecode(utf8.decode(dg.data)) as Map<String, dynamic>;
          if (msg['id'] == playerId) return; // تجاهل صدى رسائلنا
          onMessage(msg, dg.address, dg.port);
        } catch (_) {
          // حزمة غير صالحة: تجاهلها.
        }
      },
      onError: (Object e) {
        onError?.call('حدث خطأ في اتصال الشبكة المحلية: $e');
      },
    );
  }

  void sendTo(
    InternetAddress address,
    int port,
    String type, [
    Map<String, dynamic> data = const {},
  ]) {
    final socket = _socket;
    if (socket == null) return;
    try {
      socket.send(
        utf8.encode(jsonEncode(_envelope(type, data))),
        address,
        port,
      );
    } catch (_) {
      // إرسال فاشل لحظياً لا يوقف اللعبة.
    }
  }

  /// بث اكتشاف الغرفة إلى كل الوجهات المحتملة في بيئة نقطة الاتصال.
  Future<void> broadcastDiscovery(String code) async {
    final locals = await Multiplayer.localIpv4Addresses();
    for (final target in Multiplayer.discoveryTargets(locals)) {
      try {
        sendTo(InternetAddress(target), Multiplayer.port, 'discover', {
          'code': code,
        });
      } catch (_) {
        // عنوان غير صالح: تخطَّه.
      }
    }
  }

  Future<void> close() async {
    _socket?.close();
    _socket = null;
  }
}
