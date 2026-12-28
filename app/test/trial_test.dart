import 'package:agendalo/data/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = DateTime(2026, 1, 1, 10);
  Business biz(String status) => Business(id: 'b', name: 'n', slug: 's', status: status, createdAt: start);
  DateTime day(int n) => start.add(Duration(days: n));

  test('la prueba dura 15 días', () {
    expect(biz('trial').trialDaysLeft(start), 15);
    expect(biz('trial').trialDaysLeft(day(14).add(const Duration(hours: 1))), 1);
    expect(biz('trial').blocked(day(14)), isFalse);
    expect(biz('trial').blocked(day(16)), isTrue);
    expect(biz('trial').trialDaysLeft(day(16)), 0);
  });

  test('activo no vence y suspendido siempre bloquea', () {
    expect(biz('active').blocked(day(100)), isFalse);
    expect(biz('suspended').blocked(start), isTrue);
  });
}
