import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/data/radar_service.dart';

void main() {
  test('non-JSON Overpass body is rejected without FormatException', () {
    expect(RadarService.decodeOverpassBody('<html>rate limited</html>'),
        isNull);
    expect(RadarService.decodeOverpassBody(''), isNull);
    expect(RadarService.decodeOverpassBody('[]'), isNull);
  });

  test('valid Overpass JSON decodes', () {
    final decoded =
        RadarService.decodeOverpassBody('{"elements":[{"id":1}]}');
    expect(decoded, isNotNull);
    expect(decoded!['elements'], hasLength(1));
  });
}
