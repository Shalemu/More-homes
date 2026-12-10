import 'package:flutter_test/flutter_test.dart';
import 'package:morehomesapp/core/network/api_result.dart';
import 'package:morehomesapp/core/updates/version_service.dart';
import 'package:morehomesapp/models/property_model.dart';

void main() {
  test('parses the standard API envelope with pagination', () {
    final result = ApiResult.fromResponse(200, {
      'success': true,
      'status_code': 200,
      'detail': 'success',
      'total_item': 1,
      'data': [
        {'uuid': 'a', 'name': 'Home', 'price': '1000.00', 'category': 'Rent', 'property_images': [{'id': 3, 'image_url': 'u'}]},
      ],
      'pagination': {'page': 1, 'page_size': 20, 'total_pages': 2, 'total_items': 21, 'has_next': true},
    });

    expect(result.success, isTrue);
    expect(result.pagination!.hasNext, isTrue);
    final property = PropertyModel.fromJson(result.dataList.first);
    expect(property.gallery.first.id, 3);
    expect(property.cover, 'u');
  });

  test('error envelope keeps the server message', () {
    final result = ApiResult.fromResponse(400, {'success': false, 'detail': 'Invalid phone', 'data': null});
    expect(result.success, isFalse);
    expect(result.message, 'Invalid phone');
  });

  test('version comparison is numeric and ignores the build number', () {
    expect(VersionService.compare('1.10.0', '1.9.9'), greaterThan(0));
    expect(VersionService.compare('1.2.0+15', '1.2.0'), 0);
    expect(VersionService.compare('1.0', '1.0.1'), lessThan(0));
  });
}
