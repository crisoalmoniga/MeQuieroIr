/// Un miembro de la sala, tal como lo devuelve la tabla `members`.
class Member {
  const Member({
    required this.deviceId,
    required this.name,
    required this.voted,
    required this.lastSeen,
  });

  factory Member.fromMap(Map<String, dynamic> map) {
    return Member(
      deviceId: map['device_id'] as String,
      name: map['name'] as String,
      voted: map['voted'] as bool? ?? false,
      lastSeen: DateTime.parse(map['last_seen'] as String).toLocal(),
    );
  }

  final String deviceId;
  final String name;
  final bool voted;
  final DateTime lastSeen;

  bool isAwayAt(DateTime now, Duration threshold) =>
      now.difference(lastSeen) > threshold;
}

/// Un miembro con su estado de presencia ya calculado contra un instante `now`.
class MemberStatus {
  const MemberStatus(this.member, this.away);

  final Member member;
  final bool away;

  String get name => member.name;
  bool get voted => member.voted;
  String get deviceId => member.deviceId;
}
