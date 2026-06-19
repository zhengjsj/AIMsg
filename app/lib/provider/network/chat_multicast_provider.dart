import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:common/model/dto/chat_notification_dto.dart';
import 'package:localsend_app/service/chat/chat_service.dart';
import 'package:logging/logging.dart';

final _logger = Logger('ChatMulticast');

/// Broadcasts and listens to AIMsg presence/notification packets on the
/// independent multicast group `224.0.0.168:53318`.
class ChatMulticast {
  ChatMulticast._({
    required List<RawDatagramSocket> sockets,
    required ChatService service,
    required String selfFingerprint,
    required String selfAlias,
    required int port,
  })  : _sockets = sockets,
        _service = service,
        _selfFp = selfFingerprint,
        _selfAlias = selfAlias,
        _port = port;

  final List<RawDatagramSocket> _sockets;
  final ChatService _service;
  String _selfFp;
  String _selfAlias;
  final int _port;

  static Future<ChatMulticast> start({
    required ChatService service,
    required String selfFingerprint,
    required String selfAlias,
    required int port,
    String multicastGroup = AiMsgProtocol.multicastGroup,
    int multicastPort = AiMsgProtocol.multicastPort,
  }) async {
    final sockets = await _bindAllInterfaces(multicastGroup, multicastPort);
    final instance = ChatMulticast._(
      sockets: sockets,
      service: service,
      selfFingerprint: selfFingerprint,
      selfAlias: selfAlias,
      port: port,
    );
    for (final socket in sockets) {
      socket.listen((_) {
        final datagram = socket.receive();
        if (datagram == null) return;
        instance._handleDatagram(datagram);
      });
    }
    instance.sendPresence();
    _logger.info(
      'ChatMulticast listening on $multicastGroup:$multicastPort',
    );
    return instance;
  }

  void updateIdentity({String? alias, String? fingerprint}) {
    if (alias != null) _selfAlias = alias;
    if (fingerprint != null) _selfFp = fingerprint;
  }

  static Future<List<RawDatagramSocket>> _bindAllInterfaces(
    String group,
    int port,
  ) async {
    final result = <RawDatagramSocket>[];
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
      includeLinkLocal: false,
    );
    for (final iface in interfaces) {
      try {
        final socket = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4,
          port,
          reuseAddress: true,
        );
        socket.multicastLoopback = false;
        for (final addr in iface.addresses) {
          try {
            socket.joinMulticast(InternetAddress(group), iface);
          } catch (_) {}
        }
        result.add(socket);
      } catch (e) {
        _logger.warning('Failed to bind on ${iface.name}', e);
      }
    }
    return result;
  }

  void _handleDatagram(Datagram datagram) {
    try {
      final raw = utf8.decode(datagram.data);
      final dto = ChatNotificationDto.decode(raw);
      if (dto.senderFp == _selfFp) return;
      _onPeerSeen(dto, datagram.address.address);
    } catch (e) {
      _logger.warning('Cannot parse multicast packet', e);
    }
  }

  void _onPeerSeen(ChatNotificationDto dto, String ip) {
    _service.onPeerSeen?.call(dto, ip);
  }

  /// Broadcast a presence announcement on the multicast group.
  Future<void> sendPresence() async {
    final dto = ChatNotificationDto(
      senderFp: _selfFp,
      senderAlias: _selfAlias,
      port: _port,
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
    final payload = utf8.encode(dto.encode());
    for (final socket in _sockets) {
      try {
        socket.send(payload, InternetAddress(AiMsgProtocol.multicastGroup),
            AiMsgProtocol.multicastPort);
      } catch (e) {
        _logger.warning('Failed to send presence', e);
      }
    }
  }

  /// Repeatedly broadcast presence to discover newly-joined peers.
  void startPeriodicBroadcast({Duration interval = const Duration(seconds: 3)}) {
    Timer.periodic(interval, (_) => sendPresence());
  }

  Future<void> stop() async {
    for (final socket in _sockets) {
      try {
        socket.close();
      } catch (_) {}
    }
    _sockets.clear();
    _logger.info('ChatMulticast stopped');
  }
}
