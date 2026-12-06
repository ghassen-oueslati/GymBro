import 'package:flutter_test/flutter_test.dart';
import 'package:overload_gym/logic/steps_logic.dart';

void main() {
  test('first reading only sets the baseline', () {
    final r = applyStepReading(days: {}, lastRaw: null, raw: 12000, today: 'd1');
    expect(r.days['d1'], 0);
    expect(r.lastRaw, 12000);
  });

  test('deltas accumulate into today', () {
    var r = applyStepReading(days: {}, lastRaw: 100, raw: 600, today: 'd1');
    r = applyStepReading(days: r.days, lastRaw: r.lastRaw, raw: 1100, today: 'd1');
    expect(r.days['d1'], 1000);
  });

  test('new day starts from zero and keeps yesterday', () {
    final r = applyStepReading(days: {'d1': 5000}, lastRaw: 5000, raw: 5300, today: 'd2');
    expect(r.days['d1'], 5000);
    expect(r.days['d2'], 300);
  });

  test('reboot (counter drops) counts the new raw value', () {
    final r = applyStepReading(days: {'d1': 4000}, lastRaw: 90000, raw: 250, today: 'd1');
    expect(r.days['d1'], 4250);
    expect(r.lastRaw, 250);
  });

  test('implausible jump is ignored and rebaselined', () {
    final r = applyStepReading(days: {'d1': 10}, lastRaw: 10, raw: 500000, today: 'd1');
    expect(r.days['d1'], 10);
    expect(r.lastRaw, 500000);
  });

  test('input map is not mutated', () {
    final days = {'d1': 1};
    applyStepReading(days: days, lastRaw: 0, raw: 5, today: 'd1');
    expect(days['d1'], 1);
  });

  test('compact labels', () {
    expect(compactSteps(950), '950');
    expect(compactSteps(8420), '8.4k');
    expect(compactSteps(12400), '12k');
  });
}
