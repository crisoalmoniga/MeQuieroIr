import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/member.dart';
import '../services/room_service.dart';
import '../theme/colors.dart';
import 'landing_view.dart';
import 'room_view.dart';

/// Umbral de inactividad para considerar a alguien "ausente" (spec §1: en
/// producción ~15-20 min; acá se deja el mismo valor de demo del prototipo
/// para poder probarlo rápido).
const _awayThreshold = Duration(seconds: 45);
const _heartbeatInterval = Duration(seconds: 8);

enum _Screen { loading, landing, room }

/// Widget raíz con toda la máquina de estados de la app, portada de
/// `Salimos.jsx`: landing (crear/unirse) ↔ sala (votar, ver presencia,
/// puerta animada). El estado del grupo se sincroniza en vivo vía Supabase
/// Realtime en lugar del polling del prototipo.
class SalimosHome extends StatefulWidget {
  const SalimosHome({super.key});

  @override
  State<SalimosHome> createState() => _SalimosHomeState();
}

class _SalimosHomeState extends State<SalimosHome> {
  final _roomService = RoomService(Supabase.instance.client);
  final _nameController = TextEditingController();
  final _codeController = TextEditingController();

  _Screen _screen = _Screen.loading;
  String? _roomCode;
  List<Member> _members = [];
  DateTime _now = DateTime.now();
  bool _busy = false;
  String? _error;
  bool _copied = false;

  Timer? _tickTimer;
  Timer? _heartbeatTimer;
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _tickTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() => _now = DateTime.now()),
    );
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      await _roomService.ensureSignedIn();
      final existingCode = await _roomService.findMyRoomCode();
      if (existingCode != null) {
        await _enterRoom(existingCode);
        return;
      }
    } catch (_) {
      // Sin red o sin sesión previa: arranca en landing igual.
    }
    if (mounted) setState(() => _screen = _Screen.landing);
  }

  Future<void> _enterRoom(String code) async {
    final members = await _roomService.fetchMembers(code);
    if (!mounted) return;
    setState(() {
      _roomCode = code;
      _members = members;
      _screen = _Screen.room;
      _error = null;
    });

    _channel = _roomService.subscribeToRoom(code, () async {
      final refreshed = await _roomService.fetchMembers(code);
      if (mounted) setState(() => _members = refreshed);
    });

    unawaited(_roomService.heartbeat(code));
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (_) {
      final c = _roomCode;
      if (c != null) unawaited(_roomService.heartbeat(c));
    });
  }

  Future<void> _createRoom() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Poné tu nombre.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final code = await _roomService.createRoom(name);
      await _enterRoom(code);
    } catch (_) {
      setState(() => _error = 'No se pudo crear el grupo. Probá de nuevo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _joinRoom() async {
    final name = _nameController.text.trim();
    final code = _codeController.text.trim().toUpperCase();
    if (name.isEmpty) {
      setState(() => _error = 'Poné tu nombre.');
      return;
    }
    if (code.isEmpty) {
      setState(() => _error = 'Poné el código de la sala.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _roomService.joinRoom(code, name);
      await _enterRoom(code);
    } on RoomException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Ocurrió un error. Probá de nuevo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleVote() async {
    final code = _roomCode;
    final myId = _roomService.deviceId;
    if (code == null) return;
    final me = _members.where((m) => m.deviceId == myId).firstOrNull;
    if (me == null) return;
    await _roomService.toggleVote(code, me.voted);
    final refreshed = await _roomService.fetchMembers(code);
    if (mounted) setState(() => _members = refreshed);
  }

  Future<void> _leaveRoom() async {
    final code = _roomCode;
    if (code != null) {
      await _roomService.leaveRoom(code);
    }
    _heartbeatTimer?.cancel();
    final channel = _channel;
    if (channel != null) await _roomService.unsubscribe(channel);
    _nameController.clear();
    _codeController.clear();
    if (!mounted) return;
    setState(() {
      _roomCode = null;
      _members = [];
      _screen = _Screen.landing;
    });
  }

  void _copyCode() {
    final code = _roomCode;
    if (code == null) return;
    Clipboard.setData(ClipboardData(text: code));
    setState(() => _copied = true);
    Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  void _shareCode() {
    final code = _roomCode;
    if (code == null) return;
    unawaited(
      SharePlus.instance.share(
        ShareParams(
          text: 'Unite a mi grupo en "Me quiero ir" con el código $code.',
        ),
      ),
    );
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _heartbeatTimer?.cancel();
    final channel = _channel;
    if (channel != null) unawaited(_roomService.unsubscribe(channel));
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: switch (_screen) {
        _Screen.loading => const Center(
            child: CircularProgressIndicator(color: AppColors.violet),
          ),
        _Screen.landing => LandingView(
            nameController: _nameController,
            codeController: _codeController,
            busy: _busy,
            error: _error,
            onCreateRoom: _createRoom,
            onJoinRoom: _joinRoom,
          ),
        _Screen.room => _buildRoom(),
      },
    );
  }

  Widget _buildRoom() {
    final myId = _roomService.deviceId;
    final withStatus = _members
        .map((m) => MemberStatus(m, m.isAwayAt(_now, _awayThreshold)))
        .toList();
    final ready = isRoomReady(withStatus);
    final me = _members.where((m) => m.deviceId == myId).firstOrNull;

    return RoomView(
      code: _roomCode ?? '',
      withStatus: withStatus,
      myDeviceId: myId,
      ready: ready,
      copied: _copied,
      iVoted: me?.voted ?? false,
      onCopyCode: _copyCode,
      onShareCode: _shareCode,
      onToggleVote: _toggleVote,
      onLeaveRoom: _leaveRoom,
    );
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
