import 'package:autogate/tuya.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parseNames reads list, map and wrapped list', () {
    expect(
      TuyaClient.parseNames([
        {'identifier': 'switch_4', 'name': 'Mode gates Open/Close'},
      ]),
      {'switch_4': 'Mode gates Open/Close'},
    );
    expect(TuyaClient.parseNames({'switch_1': '2 Gate'}), {
      'switch_1': '2 Gate',
    });
    expect(
      TuyaClient.parseNames({
        'list': [
          {'code': 'switch_2', 'name': '1 Gate'},
        ],
      }),
      {'switch_2': '1 Gate'},
    );
    expect(TuyaClient.parseNames(null), isEmpty);
  });
}
