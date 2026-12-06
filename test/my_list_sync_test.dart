import 'package:flutter_test/flutter_test.dart';
import 'package:movie_streaming_app/services/my_list_service.dart';

Map<String, dynamic> entry(int id, DateTime addedAt, {bool isMovie = true}) => {
      'id': id,
      'title': 'T$id',
      'is_movie': isMovie,
      'added_at': addedAt.toIso8601String(),
    };

void main() {
  final t0 = DateTime.utc(2026, 1, 1);
  final t1 = DateTime.utc(2026, 1, 2);
  final t2 = DateTime.utc(2026, 1, 3);

  test('first sync unions and uploads local-only items', () {
    final r = MyListService.mergeLists(
      local: [entry(1, t0)],
      remote: [entry(2, t1)],
    );
    expect(r.merged.map((e) => e['id']), [2, 1]);
    expect(r.toUpload.map((e) => e['id']), [1]);
  });

  test('later sync drops items removed on another device', () {
    final r = MyListService.mergeLists(
      local: [entry(1, t0)],
      remote: [],
      lastSyncAt: t1,
    );
    expect(r.merged, isEmpty);
    expect(r.toUpload, isEmpty);
  });

  test('later sync keeps and uploads items added offline', () {
    final r = MyListService.mergeLists(
      local: [entry(1, t2)],
      remote: [entry(2, t0)],
      lastSyncAt: t1,
    );
    expect(r.merged.map((e) => e['id']), [1, 2]);
    expect(r.toUpload.map((e) => e['id']), [1]);
  });

  test('movie and show with same id stay separate', () {
    final r = MyListService.mergeLists(
      local: [entry(1, t0, isMovie: false)],
      remote: [entry(1, t1)],
    );
    expect(r.merged.length, 2);
  });
}
