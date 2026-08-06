import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/member.dart';

/// Error de negocio (código inexistente, nombre inválido, etc.), para
/// distinguirlo de fallas de red/infra y mostrar un mensaje amigable.
class RoomException implements Exception {
  RoomException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Envoltorio sobre el cliente de Supabase con toda la lógica de sala
/// portada del prototipo web (crear, unirse, votar, heartbeat, salir,
/// reconexión) más la suscripción realtime que reemplaza al polling.
class RoomService {
  RoomService(this._client);

  final SupabaseClient _client;

  /// El id de la sesión anónima actual identifica a este dispositivo ante
  /// las políticas de RLS (`device_id = auth.uid()`). Persiste sola entre
  /// reinicios de la app vía el storage local de supabase_flutter, así que
  /// no hace falta guardar una identidad aparte a mano.
  String get deviceId {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw StateError('No hay sesión anónima activa.');
    }
    return user.id;
  }

  Future<void> ensureSignedIn() async {
    if (_client.auth.currentSession == null) {
      await _client.auth.signInAnonymously();
    }
  }

  /// Si este dispositivo ya es miembro de una sala, devuelve su código
  /// (reconexión automática al reabrir la app).
  Future<String?> findMyRoomCode() async {
    final rows = await _client
        .from('members')
        .select('room_code')
        .eq('device_id', deviceId)
        .limit(1);
    if (rows.isEmpty) return null;
    return rows.first['room_code'] as String;
  }

  Future<String> createRoom(String name) async {
    final response = await _client.rpc(
      'create_room',
      params: {'p_name': name},
    );
    return response as String;
  }

  Future<void> joinRoom(String code, String name) async {
    try {
      await _client.rpc(
        'join_room',
        params: {'p_code': code, 'p_name': name},
      );
    } on PostgrestException catch (e) {
      if (e.message.contains('room_not_found')) {
        throw RoomException('No existe una sala con ese código.');
      }
      if (e.message.contains('invalid_name')) {
        throw RoomException('Poné tu nombre.');
      }
      rethrow;
    }
  }

  Future<List<Member>> fetchMembers(String code) async {
    final rows = await _client
        .from('members')
        .select()
        .eq('room_code', code)
        .order('joined_at');
    return rows.map(Member.fromMap).toList();
  }

  Future<void> toggleVote(String code, bool currentlyVoted) async {
    await _client
        .from('members')
        .update({
          'voted': !currentlyVoted,
          'last_seen': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('room_code', code)
        .eq('device_id', deviceId);
  }

  Future<void> heartbeat(String code) async {
    await _client
        .from('members')
        .update({'last_seen': DateTime.now().toUtc().toIso8601String()})
        .eq('room_code', code)
        .eq('device_id', deviceId);
  }

  Future<void> leaveRoom(String code) async {
    await _client
        .from('members')
        .delete()
        .eq('room_code', code)
        .eq('device_id', deviceId);
  }

  /// Se suscribe a cambios de `members` para este `room_code`. `onChange`
  /// se llama con cada INSERT/UPDATE/DELETE — el llamador decide si
  /// refetchea la lista completa.
  RealtimeChannel subscribeToRoom(String code, void Function() onChange) {
    final channel = _client.channel('room:$code');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'members',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'room_code',
            value: code,
          ),
          callback: (_) => onChange(),
        )
        .subscribe();
    return channel;
  }

  Future<void> unsubscribe(RealtimeChannel channel) {
    return _client.removeChannel(channel);
  }
}
