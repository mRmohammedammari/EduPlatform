import 'package:flutter_test/flutter_test.dart';
import 'package:eduplatform_mobile/api_service.dart';

void main() {
  test('Course parses catalog data and ordered modules', () {
    final course = Course.fromJson({
      'id': 'course-1',
      'title': 'Introduction',
      'description': 'Course overview',
      'category': 'Development',
      'level': 'Beginner',
      'durationMinutes': 90,
      'thumbnailUrl': '',
      'price': 0,
      'modules': [
        {
          'id': 'module-1',
          'title': 'First lesson',
          'description': '',
          'durationMinutes': 15,
          'videoUrl': 'https://example.test/lesson.mp4',
          'order': 1,
        },
      ],
    });

    expect(course.id, 'course-1');
    expect(course.title, 'Introduction');
    expect(course.moduleCount, 1);
    expect(course.modules.single.order, 1);
    expect(course.modules.single.videoUrl, 'https://example.test/lesson.mp4');
  });
}
