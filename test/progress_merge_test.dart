import 'package:english_learning_app/services/progress_merge.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('mergeProgress', () {
    test('unions completed lessons and favorites', () {
      const local = ProgressSnapshot(
        completedLessons: {'a', 'b'},
        favoriteLessons: {'a'},
        favoritePhrases: {'p1'},
      );
      const cloud = ProgressSnapshot(
        completedLessons: {'b', 'c'},
        favoriteLessons: {'d'},
        favoritePhrases: {'p2'},
      );
      final merged = mergeProgress(local, cloud);
      expect(merged.completedLessons, {'a', 'b', 'c'});
      expect(merged.favoriteLessons, {'a', 'd'});
      expect(merged.favoritePhrases, {'p1', 'p2'});
    });

    test('keeps highest streak and latest activity day', () {
      const local = ProgressSnapshot(
        streakDays: 3,
        lastActiveDay: '2026-12-20',
        lastLessonId: 'local-lesson',
      );
      const cloud = ProgressSnapshot(
        streakDays: 7,
        lastActiveDay: '2026-12-22',
        lastLessonId: 'cloud-lesson',
      );
      final merged = mergeProgress(local, cloud);
      expect(merged.streakDays, 7);
      expect(merged.lastActiveDay, '2026-12-22');
      expect(merged.lastLessonId, 'cloud-lesson');
    });

    test('keeps local device preferences', () {
      const local = ProgressSnapshot(darkMode: true, speechRate: 0.6);
      const cloud = ProgressSnapshot(darkMode: false, speechRate: 0.35);
      final merged = mergeProgress(local, cloud);
      expect(merged.darkMode, isTrue);
      expect(merged.speechRate, 0.6);
    });

    test('row round-trip preserves data', () {
      const snapshot = ProgressSnapshot(
        completedLessons: {'x'},
        favoritePhrases: {'p'},
        streakDays: 5,
        lastActiveDay: '2026-12-23',
        lastLessonId: 'x',
      );
      final restored = ProgressSnapshot.fromRow(snapshot.toRow('user-1'));
      expect(restored.completedLessons, {'x'});
      expect(restored.favoritePhrases, {'p'});
      expect(restored.streakDays, 5);
      expect(restored.lastLessonId, 'x');
    });
  });
}
