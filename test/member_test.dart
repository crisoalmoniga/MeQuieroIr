import 'package:flutter_test/flutter_test.dart';
import 'package:mequieroir/models/member.dart';

Member _member({
  String deviceId = 'd1',
  String name = 'Ana',
  bool voted = false,
  required DateTime lastSeen,
}) {
  return Member(
    deviceId: deviceId,
    name: name,
    voted: voted,
    lastSeen: lastSeen,
  );
}

void main() {
  group('Member.isAwayAt', () {
    final now = DateTime(2026, 1, 1, 12);
    const threshold = Duration(minutes: 15);

    test('activo justo por debajo del umbral', () {
      final member = _member(lastSeen: now.subtract(const Duration(minutes: 14)));
      expect(member.isAwayAt(now, threshold), isFalse);
    });

    test('ausente justo por encima del umbral', () {
      final member = _member(lastSeen: now.subtract(const Duration(minutes: 16)));
      expect(member.isAwayAt(now, threshold), isTrue);
    });

    test('reingresa activo si vuelve a emitir señal de vida', () {
      final wentQuiet = now.subtract(const Duration(minutes: 20));
      expect(_member(lastSeen: wentQuiet).isAwayAt(now, threshold), isTrue);

      final backNow = now.subtract(const Duration(seconds: 1));
      expect(_member(lastSeen: backNow).isAwayAt(now, threshold), isFalse);
    });
  });

  group('isRoomReady (votación unánime, spec §1)', () {
    final now = DateTime(2026, 1, 1, 12);
    const threshold = Duration(minutes: 15);

    MemberStatus statusAt({
      required bool voted,
      required Duration since,
    }) {
      final member = _member(voted: voted, lastSeen: now.subtract(since));
      return MemberStatus(member, member.isAwayAt(now, threshold));
    }

    test('sala vacía nunca está lista', () {
      expect(isRoomReady(const []), isFalse);
    });

    test('no está lista si algún miembro activo no votó', () {
      final members = [
        statusAt(voted: true, since: const Duration(minutes: 1)),
        statusAt(voted: false, since: const Duration(minutes: 1)),
      ];
      expect(isRoomReady(members), isFalse);
    });

    test('lista cuando todos los miembros activos votaron', () {
      final members = [
        statusAt(voted: true, since: const Duration(minutes: 1)),
        statusAt(voted: true, since: const Duration(minutes: 2)),
      ];
      expect(isRoomReady(members), isTrue);
    });

    test('un ausente que no votó no bloquea la unanimidad', () {
      final members = [
        statusAt(voted: true, since: const Duration(minutes: 1)),
        statusAt(voted: false, since: const Duration(minutes: 30)),
      ];
      expect(isRoomReady(members), isTrue);
    });

    test('si todos están ausentes, no está lista', () {
      final members = [
        statusAt(voted: true, since: const Duration(minutes: 30)),
        statusAt(voted: true, since: const Duration(minutes: 45)),
      ];
      expect(isRoomReady(members), isFalse);
    });
  });
}
