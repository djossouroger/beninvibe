import 'package:beninvibe/core/constants/app_constants.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('app constants remain configured', () {
    expect(AppConstants.coinsPerView, 5);
    expect(AppConstants.videosCollection, 'videos');
  });
}
