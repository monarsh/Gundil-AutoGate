import 'package:flutter_test/flutter_test.dart';
import 'package:autogate/home_page.dart';

void main() {
  test('seek messages are not fatal', () {
    expect(isFatalPlayerError('Cannot seek in this stream.'), isFalse);
    expect(
      isFatalPlayerError("You can force it with '--force-seekable=yes'."),
      isFalse,
    );
    expect(isFatalPlayerError('Failed to open rtsp://x'), isTrue);
  });
}
